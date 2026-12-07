module tb_twiddle_factor_mem;
    parameter WIDTH = 12;
    parameter Q     = 32'd3329;
    parameter N     = 256;

    reg clk;
    reg rst_n;
    reg [$clog2(N >> 1) - 1 : 0] tw_idx;
    wire [WIDTH-1:0]               w_in;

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
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    initial begin 
        rst_n = 0;
        tw1.rf_0.loadmem("data/twiddle_rom.bin");
        @(negedge clk)
       
        @(negedge clk)
        rst_n = 1;
        for(int i = 0; i < 128; i++)begin
            tw_idx = i;
            @(negedge clk);
            $display("twiddle value %0d is %h",i,w_in);
        end

     $finish;
    end
endmodule