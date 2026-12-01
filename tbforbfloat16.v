module tbforbfloat16();
    reg  [15:0] a;
    reg  [15:0] b;
    reg oprnd;
    wire [15:0] result;

    bfloat16 DUT (.result(result), .a(a), .b(b), .oprnd(oprnd));

    initial 
    begin
        $dumpfile("bfloat16.vcd");
        $dumpvars(0, tbforbfloat16);
    end

    initial 
    begin
        $monitor("Time = %0t || a = %h || b = %h || operand = %b || result = %h", $time, a, b, oprnd, result);

        // Basic addition and subtraction
        a = 16'h40a0; b = 16'h4040; oprnd = 1'b0; //  5.0 +  3.0 =  8.0 (0x4100)
        #10 oprnd = 1'b1; //  5.0 -  3.0 =  2.0 (0x4000)
        #10 a = 16'h4040; b = 16'h40a0; oprnd = 1'b1; //  3.0 -  5.0 = -2.0 (0xc000)
        #10 a = 16'h3fc0; b = 16'h4010; oprnd = 1'b0; //  1.5 + 2.25 = 3.75 (0x4070)
        #10 a = 16'h42c8; b = 16'h3c23; oprnd = 1'b0; // 100.0 + ~0.01 (large exp diff)

        // Exact cancellation to zero
        #10 a = 16'h40a0; b = 16'h40a0; oprnd = 1'b1; //  5.0 -  5.0 =  0.0 (0x0000)
        #10 a = 16'h40a0; b = 16'hc0a0; oprnd = 1'b0; //  5.0 + (-5.0) = 0.0 (0x0000)

        // Zero operands and negative signs
        #10 a = 16'h0000; b = 16'h4040; oprnd = 1'b0; //  0.0 +  3.0 =  3.0 (0x4040)
        #10 a = 16'h4040; b = 16'h0000; oprnd = 1'b1; //  3.0 -  0.0 =  3.0 (0x4040)
        #10 a = 16'hc080; b = 16'h4040; oprnd = 1'b0; // -4.0 +  3.0 = -1.0 (0xbf80)
        #10 a = 16'hc080; b = 16'hc040; oprnd = 1'b0; // -4.0 + (-3.0) = -7.0 (0xc0e0)
        #10 a = 16'hc080; b = 16'h4040; oprnd = 1'b1; // -4.0 -  3.0 = -7.0 (0xc0e0)

        // Close magnitudes / normalization shift cases
        #10 a = 16'h3f80; b = 16'h3f81; oprnd = 1'b1; // 1.0 - 1.0078125 = -0.0078125
        #10 a = 16'h4000; b = 16'h3f80; oprnd = 1'b1; // 2.0 - 1.0 =  1.0 (0x3f80)

        // Overflow toward +/- infinity
        #10 a = 16'h7f61; b = 16'h7f61; oprnd = 1'b0; // Large +bfloat16 addition -> +inf (0x7f80)
        #10 a = 16'hff61; b = 16'hff61; oprnd = 1'b0; // Large -bfloat16 addition -> -inf (0xff80)

        #10 $finish;
    end
endmodule