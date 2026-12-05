`timescale 1ns/1ps

// FP32 multiplier for finite normalized operands and signed zero.
// Round-to-nearest, ties-to-even. Subnormal operands/results and NaN/Inf
// are intentionally outside this project's supported numeric domain.
module fp32_multiply (
    input  wire [31:0] a,
    input  wire [31:0] b,
    output reg  [31:0] result
);
    reg [23:0] sig_a, sig_b;
    reg [47:0] product;
    reg [24:0] rounded_sig;
    reg [8:0] exponent_work;
    reg guard_bit, round_bit, sticky_bit, round_up;
    reg sign_result;
    integer exp_calc;

    always @* begin
        result = 32'b0;
        sig_a = {1'b1, a[22:0]};
        sig_b = {1'b1, b[22:0]};
        product = 48'b0;
        rounded_sig = 25'b0;
        exponent_work = 0;
        guard_bit = 0;
        round_bit = 0;
        sticky_bit = 0;
        round_up = 0;
        sign_result = a[31] ^ b[31];
        exp_calc = 0;

        if (a[30:23] == 0 || b[30:23] == 0) begin
            result = {sign_result, 31'b0};
        end else if (a[30:23] == 8'hff || b[30:23] == 8'hff) begin
            result = 32'b0;
        end else begin
            product = sig_a * sig_b;
            if (product[47]) begin
                exp_calc = a[30:23];
                exp_calc = exp_calc + b[30:23] - 126;
                exponent_work = exp_calc;
                rounded_sig = {1'b0, product[47:24]};
                guard_bit = product[23];
                round_bit = product[22];
                sticky_bit = |product[21:0];
            end else begin
                exp_calc = a[30:23];
                exp_calc = exp_calc + b[30:23] - 127;
                exponent_work = exp_calc;
                rounded_sig = {1'b0, product[46:23]};
                guard_bit = product[22];
                round_bit = product[21];
                sticky_bit = |product[20:0];
            end
            round_up = guard_bit &&
                       (round_bit || sticky_bit || rounded_sig[0]);
            if (round_up)
                rounded_sig = rounded_sig + 1'b1;
            if (rounded_sig[24]) begin
                rounded_sig = rounded_sig >> 1;
                exponent_work = exponent_work + 1'b1;
                exp_calc = exp_calc + 1;
            end
            if (exp_calc >= 255)
                result = {sign_result, 8'hff, 23'b0};
            else if (exp_calc <= 0)
                result = {sign_result, 31'b0};
            else
                result = {sign_result, exponent_work[7:0], rounded_sig[22:0]};
        end
    end
endmodule
