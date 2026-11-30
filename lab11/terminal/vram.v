module vram(
    input        clk,
    input        we,
    input [11:0] waddr,
    input  [7:0] wdata,
    input [11:0] raddr,
    output [7:0] rdata
);
    (* ram_style = "distributed" *) reg [7:0] mem [0:2239];   // 32x70 环形显存

    always @(posedge clk)
        if (we) mem[waddr] <= wdata;

    assign rdata = mem[raddr];
endmodule
