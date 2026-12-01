`include "bfloat16.v"

module top_bfloat(output [15:0]led, input [15:0]sw, input clk, input rst);

    reg [15:0] a;
    reg [15:0] b;
    reg oprnd;

    wire [1:0]  sel;
    wire [15:0] data;
    wire [15:0] result;

    assign sel  = sw[15:14];
    assign data = {sw[13:0], 2'b00};

    bfloat16 CORE (.result(result), .a(a), .b(b), .oprnd(oprnd));

    always @(posedge clk) 
    begin
        if (rst == 1'b1) 
        begin
            a  <= 16'd0;
            b  <= 16'd0;
            oprnd <= 1'b0;
        end else 
        begin
            case (sel)
                2'b00:   a  <= data;
                2'b01:   b  <= data;
                2'b10:   oprnd <= sw[0];
                default: oprnd <= oprnd;
            endcase
        end
    end

    assign led = result;

endmodule