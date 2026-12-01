`timescale 1ns/1ps
// 字符终端自测：模拟 PS/2 帧流，检查显存内容、光标位置和 VGA 像素
module tb_top;
    reg clk = 1'b0;
    reg clrn;
    reg kbd_clk = 1'b1, kbd_data = 1'b1;
    integer errors = 0;

    wire [3:0] VGA_R, VGA_G, VGA_B;
    wire VGA_HS, VGA_VS;

    top dut(
        .CLK100MHZ(clk), .CPU_RESETN(clrn),
        .PS2_CLK(kbd_clk), .PS2_DATA(kbd_data),
        .VGA_R(VGA_R), .VGA_G(VGA_G), .VGA_B(VGA_B),
        .VGA_HS(VGA_HS), .VGA_VS(VGA_VS), .LED()
    );

    always #5 clk = ~clk;                       // 100 MHz

    // PS/2 device -> host：起始位 + 8 数据位（LSB 先）+ 奇校验 + 停止位
    task tx_bit(input b);
        begin
            kbd_data = b;
            #200 kbd_clk = 1'b0;
            #200 kbd_clk = 1'b1;
        end
    endtask

    task send(input [7:0] d);
        integer i;
        begin
            tx_bit(1'b0);
            for (i = 0; i < 8; i = i + 1) tx_bit(d[i]);
            tx_bit(~^d);
            tx_bit(1'b1);
            #1000;
        end
    endtask

    task tap(input [7:0] mk);                   // 一次完整的按下-抬起
        begin
            send(mk); send(8'hF0); send(mk);
        end
    endtask

    task press(input [7:0] mk);                 // 只发 make（修饰键）
        send(mk);
    endtask

    task lift(input [7:0] mk);
        begin send(8'hF0); send(mk); end
    endtask

    wire [4:0] base = dut.u_terminal.base;

    function [11:0] celladdr;
        input [4:0] r;
        input [6:0] c;
        begin
            celladdr = {7'd0, (r + base) & 5'h1F} * 12'd70 + c;
        end
    endfunction

    task expect_cell(input [4:0] r, input [6:0] c, input [7:0] e);
        begin
            if (dut.u_terminal.u_vram.mem[celladdr(r, c)] !== e) begin
                errors = errors + 1;
                $display("  FAIL cell(%0d,%0d) = %02h, expect %02h",
                         r, c, dut.u_terminal.u_vram.mem[celladdr(r, c)], e);
            end
            else $display("  pass cell(%0d,%0d) = %02h", r, c, e);
        end
    endtask

    task expect_pos(input [4:0] er, input [6:0] ec);
        begin
            if (dut.u_terminal.row !== er || dut.u_terminal.col !== ec) begin
                errors = errors + 1;
                $display("  FAIL cursor (%0d,%0d), expect (%0d,%0d)",
                         dut.u_terminal.row, dut.u_terminal.col, er, ec);
            end
            else $display("  pass cursor (%0d,%0d)", er, ec);
        end
    endtask

    task expect_pixel(input [9:0] h, input [9:0] v, input on);
        begin
            force dut.h_addr = h;
            force dut.v_addr = v;
            force dut.u_vga.valid = 1'b1;
            #10;
            if ({VGA_R, VGA_G, VGA_B} !== (on ? 12'hFFF : 12'h000)) begin
                errors = errors + 1;
                $display("  FAIL pixel(%0d,%0d) = %03h, expect %s",
                         h, v, {VGA_R, VGA_G, VGA_B}, on ? "white" : "black");
            end
            else $display("  pass pixel(%0d,%0d) = %s", h, v, on ? "white" : "black");
            release dut.h_addr;
            release dut.v_addr;
            release dut.u_vga.valid;
        end
    endtask

    task expect_color(input [9:0] h, input [9:0] v, input [11:0] c);
        begin
            force dut.h_addr = h;
            force dut.v_addr = v;
            force dut.u_vga.valid = 1'b1;
            #10;
            if ({VGA_R, VGA_G, VGA_B} !== c) begin
                errors = errors + 1;
                $display("  FAIL pixel(%0d,%0d) = %03h, expect %03h",
                         h, v, {VGA_R, VGA_G, VGA_B}, c);
            end
            else $display("  pass pixel(%0d,%0d) = %03h", h, v, c);
            release dut.h_addr;
            release dut.v_addr;
            release dut.u_vga.valid;
        end
    endtask

    integer i;
    initial begin
        clrn = 1'b0; #200;
        clrn = 1'b1;
        wait (dut.u_terminal.state == 2'd0);    // 等清屏结束
        #100;

        $display("reset/prompt");
        expect_cell(0, 0, "$");
        expect_cell(0, 1, 8'h00);
        expect_pos(0, 1);

        $display("prompt cannot be deleted");
        tap(8'h66);
        #2000;
        expect_cell(0, 0, "$"); expect_pos(0, 1);

        $display("prompt is green");
        expect_color(10'd1, 10'd3, 12'h0F0);   // '$' 第 3 行 bit1 亮
        expect_color(10'd0, 10'd3, 12'h000);   // bit0 不亮

        $display("type Hello (shift+h)");
        press(8'h12);
        tap(8'h33);
        lift(8'h12);
        tap(8'h24); tap(8'h4B); tap(8'h4B); tap(8'h44);
        #2000;
        expect_cell(0, 1, "H"); expect_cell(0, 2, "e");
        expect_cell(0, 3, "l"); expect_cell(0, 4, "l");
        expect_cell(0, 5, "o"); expect_pos(0, 6);

        $display("display pixel of H (row2, col1)");
        expect_pixel(10'd10, 10'd2, 1'b1);      // bit1 -> 白
        expect_pixel(10'd9,  10'd2, 1'b0);      // bit0 -> 黑

        $display("enter and type 123");
        tap(8'h5A);
        #2000;
        expect_cell(1, 0, "$"); expect_pos(1, 1);
        tap(8'h66);                              // 提示符不可删
        #2000;
        expect_cell(1, 0, "$"); expect_pos(1, 1);
        tap(8'h16); tap(8'h1E); tap(8'h26);
        #2000;
        expect_cell(1, 1, "1"); expect_cell(1, 2, "2"); expect_cell(1, 3, "3");
        expect_pos(1, 4);

        $display("backspace");
        tap(8'h66);
        #2000;
        expect_cell(1, 3, 8'h00); expect_pos(1, 3);

        $display("hold key: two makes without break");
        send(8'h22); send(8'h22);
        send(8'hF0); send(8'h22);
        #2000;
        expect_cell(1, 3, "x"); expect_cell(1, 4, "x"); expect_pos(1, 5);

        $display("arrow key must not type a character");
        send(8'hE0); send(8'h75);
        send(8'hE0); send(8'hF0); send(8'h75);
        #2000;
        expect_cell(1, 5, 8'h00); expect_pos(1, 5);

        $display("caps lock");
        tap(8'h58);
        tap(8'h1C);
        tap(8'h58);
        #2000;
        expect_cell(1, 5, "A"); expect_pos(1, 6);

        $display("auto wrap at col 70");
        for (i = 0; i < 64; i = i + 1) tap(8'h22);
        #2000;
        expect_cell(1, 69, "x"); expect_cell(2, 0, 8'h00); expect_pos(2, 0);

        $display("delete first char of wrapped line, then one backspace crosses");
        tap(8'h1C);                              // 续行第一个字符 'a'
        #2000;
        expect_cell(2, 0, "a"); expect_pos(2, 1);
        tap(8'h66);                              // 删除续行第一个字符
        #2000;
        expect_cell(2, 0, 8'h00); expect_pos(2, 0);
        tap(8'h66);                              // 一次退格直接删掉上一行行尾
        #2000;
        expect_cell(1, 69, 8'h00); expect_pos(1, 69);

        tap(8'h5A);                              // 回车，新行带提示符
        #2000;
        expect_cell(2, 0, "$"); expect_pos(2, 1);

        $display("scroll at bottom line");
        for (i = 0; i < 27; i = i + 1) tap(8'h5A);
        #2000;
        expect_pos(29, 1);
        if (base !== 5'd0) begin
            errors = errors + 1;
            $display("  FAIL base = %0d, expect 0", base);
        end
        tap(8'h5A);
        #2000;
        if (base !== 5'd1) begin
            errors = errors + 1;
            $display("  FAIL base = %0d, expect 1", base);
        end
        expect_cell(29, 0, "$");                    // 新的底行有提示符
        expect_cell(0, 0, "$");                     // 旧第 1 行滚到第 0 行
        expect_cell(1, 0, "$");                     // 旧第 2 行滚到第 1 行
        expect_pos(29, 1);

        $display("prompt line stops backspace at column 1");
        tap(8'h22); tap(8'h22);
        #2000;
        expect_pos(29, 3);
        tap(8'h66); tap(8'h66);
        #2000;
        expect_cell(29, 1, 8'h00); expect_cell(29, 2, 8'h00);
        expect_pos(29, 1);
        tap(8'h66); tap(8'h66);                     // 提示符不可删
        #2000;
        expect_cell(29, 0, "$"); expect_pos(29, 1);

        if (errors == 0) $display("ALL PASS");
        else             $display("%0d ERROR(S)", errors);
        $finish;
    end
endmodule
