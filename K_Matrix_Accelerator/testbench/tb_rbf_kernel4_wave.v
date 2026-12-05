`timescale 1ns/1ps

// Waveform-oriented demonstration of one 4-feature RBF kernel evaluation.
// Open rbf_kernel4_demo.vcd in Surfer and inspect the datapath stages.
module tb_rbf_kernel4_wave;

    reg [31:0] x0, x1, x2, x3;
    reg [31:0] z0, z1, z2, z3;
    wire [31:0] k;

    // Expose internal datapath stages at testbench scope for easy waveform viewing.
    wire [31:0] diff0, diff1, diff2, diff3;
    wire [31:0] sq0, sq1, sq2, sq3;
    wire [31:0] distance;
    wire [31:0] exponent_arg;

    reg [1:0] test_case;
    integer errors;

    rbf_kernel4 dut (
        .x0(x0), .x1(x1), .x2(x2), .x3(x3),
        .z0(z0), .z1(z1), .z2(z2), .z3(z3),
        .k(k)
    );

    // Hierarchical aliases: same RTL nets, promoted for convenient viewing.
    assign diff0 = dut.diff0;
    assign diff1 = dut.diff1;
    assign diff2 = dut.diff2;
    assign diff3 = dut.diff3;
    assign sq0 = dut.sq0;
    assign sq1 = dut.sq1;
    assign sq2 = dut.sq2;
    assign sq3 = dut.sq3;
    assign distance = dut.distance;
    assign exponent_arg = dut.exponent_arg;

    task show_case;
        input [31:0] expected_k;
        input [8*64-1:0] description;
        begin
            // Allow the combinational datapath to settle before checking.
            #100;
            $display("--------------------------------------------------");
            $display("CASE: %0s", description);
            $display("diffs       = %h %h %h %h", diff0, diff1, diff2, diff3);
            $display("squares     = %h %h %h %h", sq0, sq1, sq2, sq3);
            $display("distance    = %h (expected FP32: %h)", distance,
                     (test_case == 2'd2) ? 32'h40640000 :
                     (test_case == 2'd1) ? 32'h00000000 : 32'h40800000);
            $display("exponent    = %h (expected FP32: %h)", exponent_arg,
                     (test_case == 2'd2) ? 32'hBFE40000 :
                     (test_case == 2'd1) ? 32'h80000000 : 32'hC0000000);
            $display("kernel K    = %h", k);
            $display("expected K  = %h", expected_k);
            if (k !== expected_k) begin
                $display("RESULT: FAIL");
                errors = errors + 1;
            end else begin
                $display("RESULT: PASS");
            end
            // Keep each case visible in the waveform before changing inputs.
            #400;
        end
    endtask

    initial begin
        $dumpfile("rbf_kernel4_demo.vcd");
        $dumpvars(0, tb_rbf_kernel4_wave);

        errors = 0;
        test_case = 2'd0;

        // CASE 1: Identical vectors.
        // Differences = [0, 0, 0, 0], distance = 0, exponent = -0,
        // and the LUT returns exp(0) = 1.0.
        x0 = 32'h3F800000; // 1.0
        x1 = 32'h40000000; // 2.0
        x2 = 32'h40400000; // 3.0
        x3 = 32'h40800000; // 4.0
        z0 = 32'h3F800000;
        z1 = 32'h40000000;
        z2 = 32'h40400000;
        z3 = 32'h40800000;
        test_case = 2'd1;
        show_case(32'h3F800000, "Identical vectors: K = 1");

        // CASE 2: Unequal feature differences [1, 0.5, 1.5, 0.25].
        // Squares = [1, 0.25, 2.25, 0.0625], distance = 3.5625,
        // exponent = -1.78125. LUT address = floor(1.78125 * 32) = 57.
        // LUT result at address 57 is 0x3E2C7841.
        x0 = 32'h40000000; // 2.0
        x1 = 32'h40200000; // 2.5
        x2 = 32'h40900000; // 4.5
        x3 = 32'h40880000; // 4.25
        z0 = 32'h3F800000; // 1.0
        z1 = 32'h40000000; // 2.0
        z2 = 32'h40400000; // 3.0
        z3 = 32'h40800000; // 4.0
        test_case = 2'd2;
        show_case(32'h3E2C7841,
                  "Unequal differences [1, 0.5, 1.5, 0.25]");

        // CASE 3: Negative unit differences.
        // Differences = [-1, -1, -1, -1]; squares = [1, 1, 1, 1],
        // distance = 4, exponent = -2, and K is the LUT value at address 64.
        x0 = 32'h3F800000; // 1.0
        x1 = 32'h40000000; // 2.0
        x2 = 32'h40400000; // 3.0
        x3 = 32'h40800000; // 4.0
        z0 = 32'h40000000; // 2.0
        z1 = 32'h40400000; // 3.0
        z2 = 32'h40800000; // 4.0
        z3 = 32'h40A00000; // 5.0
        test_case = 2'd3;
        show_case(32'h3E0A9555, "Negative unit differences");

        $display("==================================================");
        if (errors == 0)
            $display("ALL RBF KERNEL WAVEFORM DEMONSTRATION CASES PASSED");
        else
            $display("RBF KERNEL WAVEFORM DEMONSTRATION FAILED: %0d errors", errors);
        $display("VCD written to rbf_kernel4_demo.vcd");
        $finish;
    end
endmodule
