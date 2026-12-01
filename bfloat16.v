module bfloat16(output reg [15:0] result, input [15:0] a, input [15:0] b, input oprnd);

    // Unpacking
    wire sign_a;
    wire sign_b;
    wire [7:0] exponent_a;
    wire [7:0] exponent_b;
    wire [9:0] manti_a;
    wire [9:0] manti_b;

    // Comparison
    wire a_greaterthan_b;
    wire same_sign;
    wire sign_large;

    // Exponent difference and mantissa swapping
    wire [7:0] exponent_large;
    wire [7:0] exponent_diff;
    wire [9:0] manti_large;
    wire [9:0] manti_small;

    // Mantissa shifting and operation
    wire [9:0] manti_shifted;
    wire [10:0] manti_sum;

    // Normalisation
    reg [3:0] shift;
    reg [9:0] manti_norm;
    reg [8:0] exponent_norm;

    assign sign_a = a[15];
    assign sign_b = b[15] ^ oprnd;

    assign exponent_a = a[14:7];
    assign exponent_b = b[14:7];

    assign manti_a = (exponent_a == 8'd0) ? 10'd0 : {1'b1, a[6:0], 2'b00};
    assign manti_b = (exponent_b == 8'd0) ? 10'd0 : {1'b1, b[6:0], 2'b00};

    assign a_greaterthan_b = (a[14:0] >= b[14:0]);
    assign same_sign = (sign_a == sign_b);

    assign sign_large = a_greaterthan_b ? sign_a : sign_b;
    assign exponent_large = a_greaterthan_b ? exponent_a : exponent_b;
    assign exponent_diff = a_greaterthan_b ? (exponent_a - exponent_b) : (exponent_b - exponent_a);
    assign manti_large = a_greaterthan_b ? manti_a : manti_b;
    assign manti_small = a_greaterthan_b ? manti_b : manti_a;

    assign manti_shifted = manti_small >> exponent_diff;

    assign manti_sum = same_sign ? (manti_large + manti_shifted) : (manti_large - manti_shifted);

    always @(*)
    begin
        casez (manti_sum[9:0])
            10'b1?????????: shift = 4'd0;
            10'b01????????: shift = 4'd1;
            10'b001???????: shift = 4'd2;
            10'b0001??????: shift = 4'd3;
            10'b00001?????: shift = 4'd4;
            10'b000001????: shift = 4'd5;
            10'b0000001???: shift = 4'd6;
            10'b00000001??: shift = 4'd7;
            10'b000000001?: shift = 4'd8;
            10'b0000000001: shift = 4'd9;
            default: shift = 4'd0;
        endcase
    end
 
    always @(*)
    begin
        if (manti_sum[10] == 1'b1)
            begin
                manti_norm = manti_sum[10:1];
                exponent_norm = {1'b0, exponent_large} + 9'd1;
            end
        else if ({1'b0, exponent_large} > {5'd0, shift})
            begin
                manti_norm = manti_sum[9:0] << shift;
                exponent_norm = {1'b0, exponent_large} - {5'd0, shift};
            end
        // Mantissa zero case and Subnormal case flushing to zero
        else
            begin
                manti_norm = 10'd0;
                exponent_norm = 9'd0;
            end
    end

    always @(*)
    begin
        if (manti_norm == 10'd0)
            result = 16'd0;
        else if (exponent_norm > 9'd254)
            result = {sign_large, 8'hff, 7'd0};
        else
            result = {sign_large, exponent_norm[7:0], manti_norm[8:2]};
    end

endmodule
