module tb_coefficient_mem;
    parameter WIDTH = 12;
    parameter Q     = 32'd3329;
    parameter N     = 256;

    reg                          clk;
    reg                          rst_n;
    reg                          mode; // read = 1, wirte = 0  same for WEN
    reg  [$clog2(N) - 1 : 0]     addr_u;
    reg  [$clog2(N) - 1 : 0]     addr_v;
    reg  [WIDTH-1:0]             u_in;
    reg  [WIDTH-1:0]             v_in;
    wire [WIDTH-1:0]             u_out;
    wire [WIDTH-1:0]             v_out;


coefficient_mem #(
    .WIDTH(WIDTH),
    .Q(Q),
    .N(N)
) c(
    .clk(clk),
    .rst_n(rst_n),
    .mode(mode),
    .addr_u(addr_u),
    .addr_v(addr_v),
    .u_in(u_in),
    .v_in(v_in),
    .u_out(u_out),
    .v_out(v_out)
);
task read;
@(posedge clk)
        rst_n = 1;
        mode = 1;
        for(int i = 0; i < 256; i++)begin
            addr_u = i;
            @(posedge clk);
            $display("twiddle value %0d is %h",i,u_out);
        end
endtask
task write;
@(posedge clk)
        rst_n = 1;
        mode = 0;
        for(int i = 0; i < 256; i++)begin
            addr_u = i;
            u_in = i + 1;
            @(posedge clk);
            // $display("twiddle value %0d is %h",i,u_out);
        end
endtask
initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    initial begin 
        rst_n = 0;
        c.u_sram_0.loadmem("ntt256_input.hex");
        
       write;
       read;

     $finish;
end

endmodule