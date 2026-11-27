module twiddle_factor_mem #(
    parameter WIDTH = 12,
    parameter Q     = 32'd3329,
    parameter N     = 256
)(
    input  wire                          clk,
    input  wire                          rst_n,
    input  wire [$clog2(N >> 1) - 1 : 0] tw_idx,
    output reg [WIDTH-1:0]               w_in
);

    wire [WIDTH-1:0] w_in_o;
    wire CEN,WEN;
    //CEN
    assign CEN = (!rst_n) ? 1'b1 : 1'b0;
    //wen
    assign WEN = 1'b1; // for read 

    always @(*) begin
        w_in = w_in_o;
    end
    SRAM_128_12 u_sram_0(
        .CLK   (clk    ) , 
        .CEN   (CEN    ) , 
        .WEN   (WEN    ) , 
        .A     (tw_idx ) , 
        .D     (12'd0  ) , 
        .Q     (w_in_o ) ,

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