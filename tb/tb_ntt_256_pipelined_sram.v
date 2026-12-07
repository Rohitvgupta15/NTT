module tb_ntt_256point;

    parameter WIDTH = 12;
    parameter Q     = 32'd3329;
    parameter N     = 256;

    reg                    clk;
    reg                    rst_n;
    reg                    start;
    reg  [N*WIDTH-1:0]     in;
    wire [N*WIDTH-1:0]     out;
    wire                   done;

    ntt_256point #(
        .WIDTH(WIDTH), 
        .Q(Q)) 
    uut (
        .clk(clk), 
        .rst_n(rst_n), 
        .start(start),
        .done(done)
    );

    // Clock: period 10
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    // Test vectors (hex, coefficient 0 first)
    reg [WIDTH-1:0] in_vec [0:N-1];   // ntt256_input.hex
    reg [WIDTH-1:0] golden [0:N-1];   // ntt256_golden.hex

    integer i;
    integer errors = 0;

    // coefficient i of a packed 256 x WIDTH bus
    function [WIDTH-1:0] coef(input [N*WIDTH-1:0] bus, input integer idx);
        coef = bus[idx*WIDTH +: WIDTH];
    endfunction

    // give a 1-clock start pulse, wait for done
    task run_ntt;
        begin
            @(posedge clk);
            start = 1;
            @(posedge clk);
            start = 0;
            @(posedge done);
            #1;
        end
    endtask

    task print_vec(input [8*8-1:0] name, input [N*WIDTH-1:0] bus);
        begin
            $display("%0s :", name);
            for (i = 0; i < N; i = i + 1) begin
                $write("%h ", coef(bus, i));
                if (i % 16 == 15) $write("\n");
            end
        end
    endtask


    initial begin
        $readmemh("data/ntt256_input.hex",  in_vec);
        $readmemh("data/ntt256_golden.hex", golden);

        rst_n = 0;
        start = 0;
        in    = 0;
        #1;                                          // CEN must be 1 for loadmem
        uut.tw1.rf_0.loadmem("data/twiddle_rom.bin");
        uut.c0.u_rf_0.loadmem("data/ntt_256_input_bank0.bin");  // coefficients -> ping buffer c0, parity bank 0
        uut.c0.u_rf_1.loadmem("data/ntt_256_input_bank1.bin");  // coefficients -> ping buffer c0, parity bank 1
        repeat (2) @(posedge clk);
        rst_n = 1;

        // apply input vector
        for (i = 0; i < N; i = i + 1)
            in[i*WIDTH +: WIDTH] = in_vec[i];

        run_ntt;

        // compare with golden reference
        for (i = 0; i < N; i = i + 1)
            if (coef(out, i) !== golden[i]) begin
                if (errors < 20)
                    $display("MISMATCH out[%0d] = %h  golden = %h", i, coef(out, i), golden[i]);
                errors = errors + 1;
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
                    assign out[k*WIDTH +: WIDTH] = rf_word(uut.c1.u_rf_1.mem[A[7:4]], A[3:1]);
                else
                    assign out[k*WIDTH +: WIDTH] = rf_word(uut.c1.u_rf_0.mem[A[7:4]], A[3:1]);
            end else begin : g_c0
                if (^A)
                    assign out[k*WIDTH +: WIDTH] = rf_word(uut.c0.u_rf_1.mem[A[7:4]], A[3:1]);
                else
                    assign out[k*WIDTH +: WIDTH] = rf_word(uut.c0.u_rf_0.mem[A[7:4]], A[3:1]);
            end
        end
    endgenerate

        $display("==================================================");
        $display("NTT completed at t=%0t", $time);
        print_vec("Input ", in);
        $display("--------------------------------------------------");
        print_vec("Output", out);
        $display("==================================================");

        if (errors == 0) $display("*** PASS : output matches golden reference ***");
        else             $display("*** FAIL : %0d / %0d coefficients mismatch ***", errors, N);
        #20
         $finish;
    end

    // Timeout so the sim never hangs if done never comes
    initial begin
        #200000;
        $display("TIMEOUT: done never asserted");
        $finish;
    end

    // Waveform dump
    initial begin
        $dumpfile("build/ntt_256point.vcd");
        $dumpvars(0, tb_ntt_256point);
    end

endmodule
