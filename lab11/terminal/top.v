module top(
    input        CLK100MHZ,
    input        CPU_RESETN,
    input        PS2_CLK,
    input        PS2_DATA,
    output [3:0] VGA_R,
    output [3:0] VGA_G,
    output [3:0] VGA_B,
    output       VGA_HS,
    output       VGA_VS,
    output [3:0] LED
);

    // 时基生成模块
    wire tick_25mhz;
    tickgen #(.tick_freq(25000000)) u_tick_25mhz ( // VGA扫描时基
        .clk(CLK100MHZ), .rst(1'b0), .en(1'b1), .tick(tick_25mhz)
    );

    // 键盘控制器（复用 lab06，增加与 ascii_key 对齐的 key_press）
    wire [7:0] cur_key, ascii_key;
    wire       key_press;
    keyboard u_keyboard (
        .clk(CLK100MHZ),
        .clrn(CPU_RESETN),
        .ps2_clk(PS2_CLK),
        .ps2_data(PS2_DATA),
        .l_shift(LED[0]),
        .ctrl(LED[1]),
        .l_alt(LED[2]),
        .caps(LED[3]),
        .key_count(),
        .cur_key(cur_key),
        .ascii_key(ascii_key),
        .key_press(key_press)
    );

    // 字符终端：显存 + 字模 + 编辑控制
    wire [9:0]  h_addr, v_addr;
    wire [11:0] vga_data;
    terminal u_terminal (
        .clk(CLK100MHZ),
        .rst(~CPU_RESETN),
        .key_press(key_press),
        .ascii_key(ascii_key),
        .h_addr(h_addr),
        .v_addr(v_addr),
        .vga_data(vga_data)
    );

    // 核心逻辑 - vga_ctrl 模块（复用 lab07）
    vga_ctrl u_vga (
        .clk(CLK100MHZ),
        .tick_25mhz(tick_25mhz),
        .reset(~CPU_RESETN),
        .vga_data(vga_data),
        .h_addr(h_addr),
        .v_addr(v_addr),
        .hsync(VGA_HS),
        .vsync(VGA_VS),
        .valid(),
        .vga_r(VGA_R),
        .vga_g(VGA_G),
        .vga_b(VGA_B)
    );

endmodule
