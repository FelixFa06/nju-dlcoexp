module keyboard(
    input clk,
	input clrn,
	input ps2_clk,
	input ps2_data,
    output reg l_shift,
    output reg ctrl,
    output reg l_alt,
    output reg caps,
	output reg [7:0] key_count,
	output reg [7:0] cur_key,
	output [7:0] ascii_key,
    output wire key_press
);

// add your definitions here
localparam IDLE = 4'b0001,
           PRESS = 4'b0010,
           BREAK = 4'b0100,
           EXT   = 4'b1000;
reg [3:0] state = IDLE;
reg press_src;
reg [1:0] press_pipe;
assign key_press = press_pipe[1];  // ascii_key 的两级寄存延迟
wire ready;
wire overflow;
reg nextdata_n;
wire [7:0] keydata;

//----DO NOT CHANGE BEGIN----
//scancode to ascii conversion, will be initialized by the testbench
scancode_ram myram(clk, cur_key, l_shift, caps, ascii_key);
//PS2 interface, you may need to specify the inputs and outputs
ps2_keyboard mykey(clk, clrn, ps2_clk, ps2_data, keydata, ready, nextdata_n, overflow);
//----DO NOT CHANGE END-----

// add your code here
always @(posedge clk) begin
    press_src <= 1'b0;
    if (!clrn) begin
        state <= IDLE;
        nextdata_n <= 1'b1;
        cur_key <= 8'd0;
        key_count <= 8'd0;
        l_shift <= 1'b0;
        ctrl <= 1'b0;
        l_alt <= 1'b0;
        caps <= 1'b0;
    end
    else if (!ready)
        nextdata_n <= 1'b1;
    else if (nextdata_n)
        nextdata_n <= 1'b0;
    else begin
        nextdata_n <= 1'b1;
        case (state)
            IDLE: begin
                case (keydata)
                    8'hf0: begin cur_key <= 8'd0; state <= BREAK; end
                    8'he0: begin cur_key <= 8'd0; state <= EXT; end
                    8'h12: begin cur_key <= 8'd0; l_shift <= 1'b1; end
                    8'h14: begin cur_key <= 8'd0; ctrl <= 1'b1; end
                    8'h11: begin cur_key <= 8'd0; l_alt <= 1'b1; end
                    8'h58: begin cur_key <= 8'd0; caps <= ~caps; end
                    default: begin
                        cur_key <= keydata;
                        key_count <= key_count + 1;
                        press_src <= 1'b1;
                        state <= PRESS;
                    end
                endcase
            end
            PRESS: begin
                if (keydata == 8'hf0) begin
                    cur_key <= 8'd0;
                    state <= BREAK;
                end
                else if (keydata == 8'he0) begin
                    cur_key <= 8'd0;
                    state <= EXT;
                end
                else begin
                    cur_key <= keydata;
                    press_src <= 1'b1;   // 连发 make
                    state <= PRESS;
                end
            end
            EXT: begin
                cur_key <= 8'd0;
                state <= (keydata == 8'hf0) ? BREAK : IDLE;   // 扩展键整个吞掉
            end
            BREAK: begin
                case (keydata)
                    8'h12: begin l_shift <= 1'b0; state <= IDLE; end
                    8'h14: begin ctrl <= 1'b0; state <= IDLE; end
                    8'h11: begin l_alt <= 1'b0; state <= IDLE; end
                    default: begin cur_key <= 8'd0; state <= IDLE; end
                endcase
            end
            default: ;
        endcase
    end
end

always @(posedge clk)
    if (!clrn) press_pipe <= 2'b00;
    else press_pipe <= {press_pipe[0], press_src};

endmodule


// standard ps2 interface, you can keep this
module ps2_keyboard(clk,clrn,ps2_clk,ps2_data,data,ready,nextdata_n,overflow);
    input clk,clrn,ps2_clk,ps2_data;
	input nextdata_n;
    output [7:0] data;
    output reg ready;
    output reg overflow;     // fifo overflow  
    // internal signal, for test
    reg [9:0] buffer;        // ps2_data bits
    reg [7:0] fifo[7:0];     // data fifo
	reg [2:0] w_ptr,r_ptr;   // fifo write and read pointers	
    reg [3:0] count;  // count ps2_data bits
    // detect falling edge of ps2_clk
    reg [2:0] ps2_clk_sync;
    
    always @(posedge clk) begin
        ps2_clk_sync <=  {ps2_clk_sync[1:0],ps2_clk};
    end

    wire sampling = ps2_clk_sync[2] & ~ps2_clk_sync[1];
    
    always @(posedge clk) begin
        if (clrn == 0) begin // reset 
            count <= 0; w_ptr <= 0; r_ptr <= 0; overflow <= 0; ready<= 0;
        end 
		else if (sampling) begin
            if (count == 4'd10) begin
                if ((buffer[0] == 0) &&  // start bit
                    (ps2_data)       &&  // stop bit
                    (^buffer[9:1])) begin      // odd  parity
                    fifo[w_ptr] <= buffer[8:1];  // kbd scan code
                    w_ptr <= w_ptr+3'b1;
                    ready <= 1'b1;
                    overflow <= overflow | (r_ptr == (w_ptr + 3'b1));
                end
                count <= 0;     // for next
            end else begin
                buffer[count] <= ps2_data;  // store ps2_data 
                count <= count + 3'b1;
            end      
        end
        if ( ready ) begin // read to output next data
			if(nextdata_n == 1'b0) //read next data
				begin
				   r_ptr <= r_ptr + 3'b1; 
					if(w_ptr==(r_ptr+1'b1)) //empty
					    ready <= 1'b0;
				end           
        end
    end

    assign data = fifo[r_ptr];
endmodule 

//simple scancode converter
module scancode_ram(clk, addr, l_shift, caps, outdata);
    input clk;
    input [7:0] addr;
    input l_shift;
    input caps;
    output reg [7:0] outdata;

    reg [7:0] ascii_tab[255:0];
    initial $readmemh("scancode.txt", ascii_tab);
    reg [7:0] shift_tab[255:0];
    initial $readmemh("shift_ascii.txt", shift_tab);

    reg [7:0] ascii_code;
    always @(posedge clk)
        ascii_code <= ascii_tab[addr];

    wire shift = (ascii_code >= 8'h61 && ascii_code <= 8'h7a) ? (l_shift ^ caps) : l_shift;
    always @(posedge clk)
        outdata <= shift ? shift_tab[ascii_code] : ascii_code;
endmodule