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

    // bank = parity of address. u and v of a butterfly differ in one bit,
    // so they are always in different banks (row = addr[7:1])
    wire swap = ^addr_u; // 1 : u in rf_1, v in rf_0

    // read data comes 1 cycle after address -> remember swap of the read
    reg swap_q;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            swap_q <= 1'b0;
        else if (mode)
            swap_q <= swap;
    end

    assign u_out = swap_q ? v_out_o : u_out_o;
    assign v_out = swap_q ? u_out_o : v_out_o;

    rf_sp_128 u_rf_0(
        .CLK   (clk    ) ,
        .CEN   (CEN    ) ,
        .WEN   (WEN    ) ,
        .A     (swap ? addr_v[7:1] : addr_u[7:1] ) ,
        .D     (swap ? v_in : u_in ) ,
        .Q     (u_out_o) ,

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
        .RET1N (1'b1   )
    );

    rf_sp_128 u_rf_1(
        .CLK   (clk    ) ,
        .CEN   (CEN    ) ,
        .WEN   (WEN    ) ,
        .A     (swap ? addr_u[7:1] : addr_v[7:1] ) ,
        .D     (swap ? u_in : v_in ) ,
        .Q     (v_out_o) ,

        // fix (dont change)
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
        .RET1N (1'b1   )
    );

endmodule