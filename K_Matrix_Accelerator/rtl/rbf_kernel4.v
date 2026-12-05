`timescale 1ns/1ps

// One four-feature RBF kernel element.
// K(x,z) = variance * exp(kernel_scale * sum((x_j-z_j)^2)).
// kernel_scale is supplied at runtime (normally -1/(2*l^2)).
// variance is supplied at runtime (normally sigma_f^2).
module rbf_kernel4 (
    input  wire [31:0] x0, x1, x2, x3,
    input  wire [31:0] z0, z1, z2, z3,
    input  wire [31:0] kernel_scale,
    input  wire [31:0] signal_variance,
    output wire [31:0] k
);
    wire [31:0] diff0, diff1, diff2, diff3;
    wire [31:0] sq0, sq1, sq2, sq3;
    wire [31:0] distance;
    wire [31:0] exponent_arg;
    wire [31:0] exp_value;

    fp32_subtract sub0 (.a(x0), .b(z0), .result(diff0));
    fp32_subtract sub1 (.a(x1), .b(z1), .result(diff1));
    fp32_subtract sub2 (.a(x2), .b(z2), .result(diff2));
    fp32_subtract sub3 (.a(x3), .b(z3), .result(diff3));

    fp32_square square0 (.a(diff0), .result(sq0));
    fp32_square square1 (.a(diff1), .result(sq1));
    fp32_square square2 (.a(diff2), .result(sq2));
    fp32_square square3 (.a(diff3), .result(sq3));

    fp32_adder_tree4 sum_squares (
        .d0(sq0), .d1(sq1), .d2(sq2), .d3(sq3), .sum(distance)
    );

    fp32_multiply scale_distance (
        .a(distance), .b(kernel_scale), .result(exponent_arg)
    );

    fp32_exp_lut exponential (.x(exponent_arg), .result(exp_value));

    fp32_multiply scale_variance (
        .a(exp_value), .b(signal_variance), .result(k)
    );
endmodule
