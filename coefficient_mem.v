module coefficient_mem  #(
    parameter WIDTH = 12,
    parameter Q     = 32'd3329,
    parameter N     = 256
)(
    input  wire                          clk,
    input  wire                          rst_n,
    input  wire                          mode, // read = 1, wirte = 0  same for WEN
    input  wire [$clog2(N) - 1 : 0]      addr_u,
    input  wire [$clog2(N) - 1 : 0]      addr_v,
    input  wire [WIDTH-1:0]              u_in,
    input  wire [WIDTH-1:0]              v_in,
    output wire [WIDTH-1:0]              u_out,
    output wire [WIDTH-1:0]              v_out
);

    wire [WIDTH-1:0] u_out_o;
    wire [WIDTH-1:0] v_out_o;

    wire CEN;
    wire WEN;
    //CEN
    assign CEN = (!rst_n)       ? 1'b1 : 1'b0;
    assign WEN = (mode == 1'd0) ? 1'b0 : 1'b1;

    SRAM_256_12 u_sram_0(
        .CLK   (clk    ) , 
        .CEN   (CEN    ) , 
        .WEN   (WEN    ) , 
        .A     (addr_u ) , 
        .D     (u_in   ) , 
        .Q     (u_out  ) ,

        // fix (dont change)
        .CENY  (       ) ,
        .WENY  (       ) ,
        .AY    (       ) ,
        .DY    (       ) ,
        .EMA   (3'b0   ) ,
        .EMAW  (2'b0   ) ,
        .EMAS  (1'b0   ) ,
        .TEN   (1'b1   ) ,
        .BEN   (1'b1   ) ,
        .TCEN  (1'b1   ) ,
        .TWEN  (1'b1   ) ,
        .TA    (7'b0   ) ,
        .TD    (12'b0  ) ,
        .TQ    (12'd0  ) ,
        .RET1N (1'b1   ) ,
        .STOV  (1'b0   )
    );

    SRAM_256_12 u_sram_1(
        .CLK   (clk    ) , 
        .CEN   (CEN    ) , 
        .WEN   (WEN    ) , 
        .A     (addr_v ) , 
        .D     (v_in   ) , 
        .Q     (v_out  ) ,

        // fix (dont change)
        .CENY  (       ) ,
        .WENY  (       ) ,
        .AY    (       ) ,
        .DY    (       ) ,
        .EMA   (3'b0   ) ,
        .EMAW  (2'b0   ) ,
        .EMAS  (1'b0   ) ,
        .TEN   (1'b1   ) ,
        .BEN   (1'b1   ) ,
        .TCEN  (1'b1   ) ,
        .TWEN  (1'b1   ) ,
        .TA    (7'b0   ) ,
        .TD    (12'b0  ) ,
        .TQ    (12'd0  ) ,
        .RET1N (1'b1   ) ,
        .STOV  (1'b0   )
    );

endmodule