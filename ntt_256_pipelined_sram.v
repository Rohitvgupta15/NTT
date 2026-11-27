module ntt_256point #(
    parameter WIDTH = 12,
    parameter Q     = 32'd3329
)(
    input  wire                 clk,
    input  wire                 rst_n,
    input  wire                 start,
    input  wire [256*WIDTH-1:0] in,
    output wire [256*WIDTH-1:0] out,
    output reg                  done
);

    localparam N           = 256;
    localparam NUM_STAGE   = $clog2(N) - 1; // 0 to 7 stages for N=256
    localparam BFU_LATENCY = 5; // 1 (SRAM/operand register) + 4 (BFU)

    
    // Single original working memory
    reg [WIDTH-1:0] mem [0:N-1];

    // Counters & Status
    reg [$clog2($clog2(N)) - 1 : 0] stage;      
    reg [$clog2(N >> 1) - 1 : 0] pair_cnt;   // 0 to 127 (128 butterflies per stage)
    reg [2:0] drain_cnt;  // 0 to 4 (drains pipeline at end of each stage)
    reg       running;
    reg       draining;

    // Address Generator
    wire [$clog2(N) - 1 : 0] addr_u, addr_v;
    wire [$clog2(N >> 1) - 1 : 0] tw_idx;

    ntt_addr_gen #(.N(N)) addr_gen (
        .stage(stage),
        .pair_idx(pair_cnt),
        .addr_u(addr_u),
        .addr_v(addr_v),
        .twiddle_idx(tw_idx)
    );

    // Twiddle SRAM: synchronous read, w_in is valid 1 cycle after tw_idx
    wire [WIDTH-1:0] w_in;

    twiddle_factor_mem #(
        .WIDTH(WIDTH),
        .Q(Q),
        .N(N)
    )tw1(
        .clk(clk),
        .rst_n(rst_n),
        .tw_idx(tw_idx),
        .w_in(w_in)
    );
    // 5-cycle address & write-enable delay line (scalar registers)
    reg [$clog2(N) - 1 : 0] addr_u_d1, addr_u_d2, addr_u_d3, addr_u_d4, addr_u_d5;
    reg [$clog2(N) - 1 : 0] addr_v_d1, addr_v_d2, addr_v_d3, addr_v_d4, addr_v_d5;
    reg       wr_en_d1,  wr_en_d2,  wr_en_d3,  wr_en_d4,  wr_en_d5;

    // Operands are registered 1 cycle so they line up with the SRAM twiddle
    reg [WIDTH-1:0] u_in, v_in;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            u_in <= {WIDTH{1'b0}};
            v_in <= {WIDTH{1'b0}};
        end else begin
            u_in <= mem[addr_u];
            v_in <= mem[addr_v];
        end
    end

    wire [WIDTH-1:0] u_next, v_next;
    wire             bfu_done;

    BFU #(.WIDTH(WIDTH), .Q(Q), .OP(1)) u_bfu (
        .clk(clk),
        .rst_n(rst_n),
        .A(u_in),
        .B(v_in),
        .W(w_in),
        .W_inv({WIDTH{1'b0}}),
        .start(wr_en_d1),   // 'running' delayed 1 cycle to match u_in/v_in/w_in
        .U(u_next),
        .V(v_next),
        .done(bfu_done)
    );

    // -------------------------------------------------------------
    // Pipelined Sequencing Logic
    // -------------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            stage      <= 3'd0;
            pair_cnt   <= 7'd0;
            drain_cnt  <= 3'd0;
            running    <= 1'b0;
            draining   <= 1'b0;
            done       <= 1'b0;

            addr_u_d1  <= 8'd0; addr_u_d2 <= 8'd0; addr_u_d3 <= 8'd0; addr_u_d4 <= 8'd0; addr_u_d5 <= 8'd0;
            addr_v_d1  <= 8'd0; addr_v_d2 <= 8'd0; addr_v_d3 <= 8'd0; addr_v_d4 <= 8'd0; addr_v_d5 <= 8'd0;
            wr_en_d1   <= 1'b0; wr_en_d2  <= 1'b0; wr_en_d3  <= 1'b0; wr_en_d4  <= 1'b0; wr_en_d5  <= 1'b0;
        end else begin
            // 5-stage pipeline shift for write addresses and write enable
            addr_u_d1 <= addr_u;
            addr_u_d2 <= addr_u_d1;
            addr_u_d3 <= addr_u_d2;
            addr_u_d4 <= addr_u_d3;
            addr_u_d5 <= addr_u_d4;

            addr_v_d1 <= addr_v;
            addr_v_d2 <= addr_v_d1;
            addr_v_d3 <= addr_v_d2;
            addr_v_d4 <= addr_v_d3;
            addr_v_d5 <= addr_v_d4;

            wr_en_d1  <= running;
            wr_en_d2  <= wr_en_d1;
            wr_en_d3  <= wr_en_d2;
            wr_en_d4  <= wr_en_d3;
            wr_en_d5  <= wr_en_d4;

            if (start) begin
                stage     <= 3'd0;
                pair_cnt  <= 7'd0;
                running   <= 1'b1;
                draining  <= 1'b0;
                drain_cnt <= 3'd0;
                done      <= 1'b0;
            end else if (running) begin
                if (pair_cnt == 7'd127) begin
                    pair_cnt  <= 7'd0;
                    running   <= 1'b0; // Stop reading, let pipe drain
                    draining  <= 1'b1;
                    drain_cnt <= 3'd1;
                end else begin
                    pair_cnt <= pair_cnt + 1'b1;
                end
            end else if (draining) begin
                if (drain_cnt == BFU_LATENCY) begin
                    draining  <= 1'b0;
                    drain_cnt <= 3'd0;

                    if (stage == NUM_STAGE - 1) begin
                        done <= 1'b1;
                    end else begin
                        stage   <= stage + 1'b1;
                        running <= 1'b1; // Start next stage immediately
                    end
                end else begin
                    drain_cnt <= drain_cnt + 1'b1;
                end
            end else begin
                done <= 1'b0;
            end
        end
    end

    // -------------------------------------------------------------
    // In-Place Memory Write
    // -------------------------------------------------------------
    integer i;
    always @(posedge clk) begin
        if (start) begin
            for (i = 0; i < N; i = i + 1) begin
                mem[i] <= in[i*WIDTH +: WIDTH];
            end
        end else if (wr_en_d5) begin
            // Same working memory written 5 cycles after read
            mem[addr_u_d5] <= u_next;
            mem[addr_v_d5] <= v_next;
        end
    end

    // Output assignments
    genvar k;
    generate
        for (k = 0; k < N; k = k + 1) begin : g_out
            assign out[k*WIDTH +: WIDTH] = mem[k];
        end
    endgenerate

endmodule