// =============================================================
// 256-point NTT (ML-KEM, q = 3329) using register-file memories
//
//  - Coefficients : 2 x coefficient_mem (ping-pong), each 2 x rf_sp_128
//                   parity banked. Input preloaded in c0 with loadmem.
//  - Twiddles     : twiddle_factor_mem (1 x rf_sp_128)
//  - One BFU, out-of-place, 7 stages (len = 128 .. 2)
//
//  Ping-pong buffer:
//    even stage : read c0, write c1
//    odd  stage : read c1, write c0
//    -> read and write never hit the same single-port RF, so a new
//       butterfly is issued every cycle.
//    7 stages (odd) -> final result is in c1.
//  Between stages a 5-cycle drain is kept: the next stage reads the memory
//  that is still receiving the last writes (single port, RAW).
//  -> 7 x (128 + 5) = 931 cycles per NTT
// =============================================================
module ntt_256point #(
    parameter WIDTH = 12,
    parameter Q     = 32'd3329
)(
    input  wire                 clk,
    input  wire                 rst_n,
    input  wire                 start,   // coefficients already loaded in c
    output wire [256*WIDTH-1:0] out,     // simulation only (reads RF model)
    output reg                  done
);

    localparam N           = 256;
    localparam AW          = $clog2(N);        // 8 : coefficient address width
    localparam PW          = $clog2(N >> 1);   // 7 : pair / twiddle index width
    localparam SW          = $clog2(AW);       // 3 : stage width
    localparam NUM_STAGE   = AW - 1;           // 7 stages (0 .. 6)
    localparam BFU_LATENCY = 5;                // 1 (RF read) + 4 (BFU)

    // FSM states
    localparam [1:0] S_IDLE  = 2'd0,   // wait for start
                     S_RUN   = 2'd1,   // issue 128 butterflies of a stage
                     S_DRAIN = 2'd2;   // wait for last write of the stage

    reg [1:0]      state;
    reg [SW-1:0]   stage;
    reg [PW-1:0]   pair_cnt;    // 0 .. 127 (butterfly in stage)
    reg [2:0]      drain_cnt;   // 1 .. 5

    wire last_pair  = (pair_cnt == {PW{1'b1}});
    wire last_stage = (stage == NUM_STAGE - 1);
    wire issue      = (state == S_RUN);         // 1 butterfly every cycle

    // ping-pong select: stage[0] = 0 -> read c0 / write c1
    //                   stage[0] = 1 -> read c1 / write c0

    wire rd_sel = stage[0];

    // -------------------------------------------------------------
    // Address generator
    // -------------------------------------------------------------
    wire [AW-1:0] addr_u, addr_v;
    wire [PW-1:0] tw_idx;

    ntt_addr_gen #(.N(N)) addr_gen (
        .stage      (stage),
        .pair_idx   (pair_cnt),
        .addr_u     (addr_u),
        .addr_v     (addr_v),
        .twiddle_idx(tw_idx)
    );

    // -------------------------------------------------------------
    // 5-cycle delay line : write address & write enable
    // -------------------------------------------------------------
    reg [AW-1:0] addr_u_d1, addr_u_d2, addr_u_d3, addr_u_d4, addr_u_d5;
    reg [AW-1:0] addr_v_d1, addr_v_d2, addr_v_d3, addr_v_d4, addr_v_d5;
    reg          wr_en_d1,  wr_en_d2,  wr_en_d3,  wr_en_d4,  wr_en_d5;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            addr_u_d1 <= {AW{1'b0}};
            addr_u_d2 <= {AW{1'b0}};
            addr_u_d3 <= {AW{1'b0}};
            addr_u_d4 <= {AW{1'b0}};
            addr_u_d5 <= {AW{1'b0}};
            addr_v_d1 <= {AW{1'b0}};
            addr_v_d2 <= {AW{1'b0}};
            addr_v_d3 <= {AW{1'b0}};
            addr_v_d4 <= {AW{1'b0}};
            addr_v_d5 <= {AW{1'b0}};
            wr_en_d1  <= 1'b0;
            wr_en_d2  <= 1'b0;
            wr_en_d3  <= 1'b0;
            wr_en_d4  <= 1'b0;
            wr_en_d5  <= 1'b0;
        end else begin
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
            wr_en_d1  <= issue;
            wr_en_d2  <= wr_en_d1;
            wr_en_d3  <= wr_en_d2;
            wr_en_d4  <= wr_en_d3;
            wr_en_d5  <= wr_en_d4;
        end
    end

    // -------------------------------------------------------------
    // Coefficient memories (ping-pong)
    //   read  memory : always reading at addr_u / addr_v (current issue)
    //   write memory : writes BFU result at the 5-cycle delayed address
    //                  when wr_en_d5, otherwise idle read
    // -------------------------------------------------------------
    wire [WIDTH-1:0] u_next, v_next;    // BFU result
    wire [WIDTH-1:0] u_out0, v_out0;    // c0 read data, 1 cycle after address
    wire [WIDTH-1:0] u_out1, v_out1;    // c1 read data, 1 cycle after address
    wire [WIDTH-1:0] u_out,  v_out;     // read data of the current read memory

    wire wr0 = wr_en_d5 &  rd_sel;      // odd  stage writes c0
    wire wr1 = wr_en_d5 & ~rd_sel;      // even stage writes c1

    coefficient_mem #(
        .WIDTH(WIDTH),
        .Q    (Q),
        .N    (N)
    ) c0 (
        .clk   (clk),
        .rst_n (rst_n),
        .mode  (!wr0),                          // read = 1, write = 0
        .addr_u(wr0 ? addr_u_d5 : addr_u),
        .addr_v(wr0 ? addr_v_d5 : addr_v),
        .u_in  (u_next),
        .v_in  (v_next),
        .u_out (u_out0),
        .v_out (v_out0)
    );

    coefficient_mem #(
        .WIDTH(WIDTH),
        .Q    (Q),
        .N    (N)
    ) c1 (
        .clk   (clk),
        .rst_n (rst_n),
        .mode  (!wr1),                          // read = 1, write = 0
        .addr_u(wr1 ? addr_u_d5 : addr_u),
        .addr_v(wr1 ? addr_v_d5 : addr_v),
        .u_in  (u_next),
        .v_in  (v_next),
        .u_out (u_out1),
        .v_out (v_out1)
    );

    assign u_out = rd_sel ? u_out1 : u_out0;
    assign v_out = rd_sel ? v_out1 : v_out0;

    // -------------------------------------------------------------
    // Twiddle memory : w_in valid 1 cycle after tw_idx
    // -------------------------------------------------------------
    wire [WIDTH-1:0] w_in;

    twiddle_factor_mem #(
        .WIDTH(WIDTH),
        .Q    (Q),
        .N    (N)
    ) tw1 (
        .clk   (clk),
        .rst_n (rst_n),
        .tw_idx(tw_idx),
        .w_in  (w_in)
    );

    // -------------------------------------------------------------
    // Butterfly unit (Cooley-Tukey)
    // -------------------------------------------------------------
    wire bfu_done;

    BFU #(.WIDTH(WIDTH), .Q(Q), .OP(1)) u_bfu (
        .clk  (clk),
        .rst_n(rst_n),
        .A    (u_out),
        .B    (v_out),
        .W    (w_in),
        .W_inv({WIDTH{1'b0}}),
        .start(wr_en_d1),        // issue delayed 1 cycle = when u_out/v_out/w_in valid
        .U    (u_next),
        .V    (v_next),
        .done (bfu_done)
    );

    // -------------------------------------------------------------
    // FSM
    //   IDLE --start--> RUN --128 butterflies--> DRAIN --5 cycles-->
    //        RUN (next stage)  or  IDLE + done (last stage)
    // -------------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state     <= S_IDLE;
            stage     <= {SW{1'b0}};
            pair_cnt  <= {PW{1'b0}};
            drain_cnt <= 3'd0;
            done      <= 1'b0;
        end else begin
            done  <= 1'b0;

            case (state)
                S_IDLE: begin
                    if (start) begin
                        stage    <= {SW{1'b0}};
                        pair_cnt <= {PW{1'b0}};
                        state    <= S_RUN;
                    end
                end

                S_RUN: begin
                    if (issue) begin
                        pair_cnt <= pair_cnt + 1'b1;    // 127 -> 0 wraps
                        if (last_pair) begin
                            drain_cnt <= 3'd1;
                            state     <= S_DRAIN;
                        end
                    end
                end

                S_DRAIN: begin
                    if (drain_cnt == BFU_LATENCY) begin // last write happens this cycle
                        if (last_stage) begin
                            done  <= 1'b1;
                            state <= S_IDLE;
                        end else begin
                            stage <= stage + 1'b1;
                            state <= S_RUN;
                        end
                    end else begin
                        drain_cnt <= drain_cnt + 1'b1;
                    end
                end

                default: state <= S_IDLE;
            endcase
        end
    end

    // -------------------------------------------------------------
    // Output (simulation only: reads inside the rf_sp_128 model)
    //   result is in the memory written by the last stage:
    //   NUM_STAGE odd -> c1, even -> c0
    //   coefficient a -> bank ^a, row r = a[7:1]
    //   rf_sp_128 mem[0:15] x 96 bit (mux 8): row r -> mem[r>>3], bit j at j*8 + r[2:0]
    // -------------------------------------------------------------
    function automatic [WIDTH-1:0] rf_word(input [95:0] row, input [2:0] col);
        integer j;
        for (j = 0; j < WIDTH; j = j + 1)
            rf_word[j] = row[j*8 + col];
    endfunction

    genvar k;
    generate
        for (k = 0; k < N; k = k + 1) begin : g_out
            localparam [AW-1:0] A = k;
            if (NUM_STAGE % 2) begin : g_c1
                if (^A)
                    assign out[k*WIDTH +: WIDTH] = rf_word(c1.u_rf_1.mem[A[7:4]], A[3:1]);
                else
                    assign out[k*WIDTH +: WIDTH] = rf_word(c1.u_rf_0.mem[A[7:4]], A[3:1]);
            end else begin : g_c0
                if (^A)
                    assign out[k*WIDTH +: WIDTH] = rf_word(c0.u_rf_1.mem[A[7:4]], A[3:1]);
                else
                    assign out[k*WIDTH +: WIDTH] = rf_word(c0.u_rf_0.mem[A[7:4]], A[3:1]);
            end
        end
    endgenerate

endmodule
