module terminal(
    input             clk,
    input             rst,        // 高有效
    input             key_press,  // 与 ascii_key 对齐的按键脉冲
    input      [7:0]  ascii_key,
    input      [9:0]  h_addr,
    input      [9:0]  v_addr,
    output     [11:0] vga_data
);

    localparam IDLE = 2'd0, CLR = 2'd1, SCROLL = 2'd2, SCAN = 2'd3;
    localparam COLS = 70, ROWS = 30;      // 70x30 字符，9x16 点阵

    (* rom_style = "distributed" *) reg [11:0] font [0:4095];
    initial $readmemh("vga_font.txt", font);

    reg [1:0]  state;
    reg [11:0] cnt;
    reg [6:0]  col;
    reg [4:0]  row, base, clr_row;
    reg        prompt;
    reg        we;
    reg [11:0] waddr;
    reg [7:0]  wdata;
    reg [31:0] pline;              // 物理行行首是否为系统提示符
    wire       key_valid = key_press && (ascii_key != 8'd0);

    // 逻辑行 r 的物理起始地址（环形显存，32 行取模）
    function [11:0] line_addr;
        input [4:0] r;
        begin
            line_addr = {7'd0, (r + base) & 5'h1F} * 12'd70;
        end
    endfunction

    // 扫描坐标 -> 字符坐标；显存单读口：平时给显示，SCAN 时给退格扫描
    wire [6:0]  cx        = h_addr / 10'd9;
    wire [3:0]  px        = h_addr - cx * 10'd9;
    wire [4:0]  cy        = v_addr[8:4];
    wire [3:0]  py        = v_addr[3:0];
    wire [6:0]  cx_ok     = (cx < COLS) ? cx : 7'd0;
    wire [11:0] disp_addr = {7'd0, (cy + base) & 5'h1F} * 12'd70 + cx_ok;
    wire [11:0] scan_addr = line_addr(row) + cnt[6:0];
    wire [11:0] raddr     = (state == SCAN) ? scan_addr : disp_addr;
    wire [7:0]  ch;
    wire        cur_has_prompt = pline[(row + base) & 5'h1F];

    vram u_vram(.clk(clk), .we(we), .waddr(waddr), .wdata(wdata),
                .raddr(raddr), .rdata(ch));

    always @(posedge clk) begin
        we <= 1'b0;
        if (rst) begin
            state <= CLR;
            cnt   <= 12'd0;
            col   <= 7'd0;
            row   <= 5'd0;
            base  <= 5'd0;
            pline <= 32'd0;
        end
        else case (state)
            CLR: begin
                we <= 1'b1;
                if (cnt == 12'd2240) begin
                    waddr <= 12'd0;
                    wdata <= ">";
                    pline[0] <= 1'b1;
                    col   <= 7'd1;
                    state <= IDLE;
                end
                else begin
                    waddr <= cnt;
                    wdata <= 8'd0;
                    cnt   <= cnt + 1'b1;
                end
            end
            IDLE: if (key_valid) begin
                case (ascii_key)
                    8'h0D:                                        // 回车
                        if (row == ROWS - 1) begin
                            clr_row <= (base + 5'd30) & 5'h1F;
                            cnt     <= 12'd0;
                            prompt  <= 1'b1;
                            state   <= SCROLL;
                        end
                        else begin
                            we    <= 1'b1;
                            waddr <= line_addr(row + 5'd1);
                            wdata <= ">";
                            pline[(row + base + 5'd1) & 5'h1F] <= 1'b1;
                            row   <= row + 1'b1;
                            col   <= 7'd1;
                        end
                    8'h08:                                        // 退格
                        if (col > 7'd1) begin
                            we    <= 1'b1;
                            waddr <= line_addr(row) + col - 7'd1;
                            wdata <= 8'd0;
                            col   <= col - 1'b1;
                        end
                        else if (col == 7'd1 && !cur_has_prompt) begin
                            we    <= 1'b1;                        // 续行第一个字符
                            waddr <= line_addr(row);
                            wdata <= 8'd0;
                            col   <= 7'd0;
                        end
                        else if (col == 7'd0 && row > 5'd0) begin
                            row   <= row - 1'b1;                  // 续行回到上一行
                            cnt   <= 12'd69;
                            state <= SCAN;
                        end
                    default:
                        if (ascii_key >= 8'h20 && ascii_key < 8'h7F) begin
                            if (col == COLS) begin             // 行尾之后的待换行位置
                                we    <= 1'b1;
                                waddr <= line_addr(row + 5'd1);
                                wdata <= ascii_key;
                                pline[(row + base + 5'd1) & 5'h1F] <= 1'b0;
                                row   <= row + 1'b1;
                                col   <= 7'd1;
                            end
                            else begin
                                we    <= 1'b1;
                                waddr <= line_addr(row) + col;
                                wdata <= ascii_key;
                                if (col == COLS - 1) begin
                                    col <= 7'd0;
                                    if (row == ROWS - 1) begin
                                        clr_row <= (base + 5'd30) & 5'h1F;
                                        cnt     <= 12'd0;
                                        prompt  <= 1'b0;
                                        state   <= SCROLL;
                                    end
                                    else begin
                                        row <= row + 1'b1;
                                        pline[(row + base + 5'd1) & 5'h1F] <= 1'b0;
                                    end
                                end
                                else col <= col + 1'b1;
                            end
                        end
                endcase
            end
            SCROLL: begin                                     // 清空即将成为底行的 70 字节
                if (cnt < 12'd70) begin
                    we    <= 1'b1;
                    waddr <= {7'd0, clr_row} * 12'd70 + cnt;
                    wdata <= 8'd0;
                    cnt   <= cnt + 1'b1;
                end
                else begin
                    if (prompt) begin
                        we    <= 1'b1;
                        waddr <= {7'd0, clr_row} * 12'd70;
                        wdata <= ">";
                        col   <= 7'd1;
                    end
                    else col <= 7'd0;
                    pline[clr_row] <= prompt;
                    base  <= base + 1'b1;
                    row   <= ROWS - 1;
                    state <= IDLE;
                end
            end
            SCAN: begin                                       // 删回车：回到上一行最后一个非空字符后
                if (ch != 8'd0) begin
                    col   <= (cnt == 12'd69) ? 7'd70 : cnt[6:0] + 7'd1;
                    state <= IDLE;
                end
                else if (cnt == 12'd0) begin
                    col   <= 7'd0;
                    state <= IDLE;
                end
                else cnt <= cnt - 1'b1;
            end
        endcase
    end

    // 字模组合读出，零延迟
    wire [11:0] glyph = font[{ch, py}];
    wire        pix   = glyph[px];

    reg  blink;
    wire tick_2hz;
    tickgen #(.tick_freq(2)) u_blink(.clk(clk), .rst(rst), .en(1'b1), .tick(tick_2hz));
    always @(posedge clk)
        if (rst) blink <= 1'b1;
        else if (tick_2hz) blink <= ~blink;

    wire [6:0] cur_col = (col == COLS) ? COLS - 1 : col;   // col=70 时停在最后一格
    wire cursor = blink & (cx == cur_col) & (cy == row) & (py >= 4'd14);
    assign vga_data = (cx < COLS) ? ((pix | cursor) ? 12'hFFF : 12'h000) : 12'h000;

endmodule
