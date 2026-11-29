module tm(
    input  clk,
	input  [7:0] datain,
	input  reset,
	output reg [7:0] dataout,
	output reg move,
	output reg halt
);

    localparam  S0 = 6'b000001,
                S1 = 6'b000010,
                S2 = 6'b000100,
                S3 = 6'b001000,
                S4 = 6'b010000,
                S7 = 6'b100000;

    reg [5:0] state;
    always @(posedge clk) begin
        if (reset) begin
            state <= S0;
            dataout <= 8'h0;
            move <= 1'b0;
            halt <= 1'b0;
        end
        else begin
            dataout <= 8'h0;
            move <= 1'b0;
            case (state)
                S0: case (datain)
                    8'h0: begin state <= S7; dataout <= "T"; halt <= 1'b1; end
                    "(":  begin state <= S1; end
                    ")":  begin state <= S7; dataout <= "F"; halt <= 1'b1; end
                endcase
                S1: case (datain)
                    8'h0: begin state <= S7; dataout <= "F"; halt <= 1'b1; end
                    "(":  begin state <= S1; dataout <= "("; end
                    ")":  begin state <= S2; dataout <= ")"; end
                endcase
                S2: case (datain)
                    8'h0: begin state <= S3; move <= 1'b1; end
                    "(":  begin state <= S7; dataout <= "F"; halt <= 1'b1; end
                    ")":  begin state <= S2; dataout <= ")"; end
                endcase
                S3: begin state <= S4; move <= 1'b1; end
                S4: case (datain)
                    8'h0: begin state <= S0; end
                    "(":  begin state <= S4; dataout <= "("; move <= 1'b1; end
                    ")":  begin state <= S4; dataout <= ")"; move <= 1'b1; end
                endcase
            endcase
        end
    end

endmodule
