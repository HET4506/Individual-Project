`timescale 1ns/1ps
// Direct RBF datapath test. Only input operands/hyperparameters are driven.
// Reference K is calculated at runtime from those inputs; no expected K
// constants are embedded in the testbench.
module tb_rbf_kernel4_wave;
    reg [31:0] x0,x1,x2,x3,z0,z1,z2,z3;
    reg [31:0] kernel_scale, signal_variance;
    wire [31:0] k;
    wire [31:0] diff0,diff1,diff2,diff3;
    wire [31:0] sq0,sq1,sq2,sq3,distance,exponent_arg;
    real d, expected_k, observed_k, err;
    integer errors, case_id;

    rbf_kernel4 dut (
        .x0(x0),.x1(x1),.x2(x2),.x3(x3),
        .z0(z0),.z1(z1),.z2(z2),.z3(z3),
        .kernel_scale(kernel_scale),
        .signal_variance(signal_variance),.k(k)
    );
    assign diff0=dut.diff0; assign diff1=dut.diff1;
    assign diff2=dut.diff2; assign diff3=dut.diff3;
    assign sq0=dut.sq0; assign sq1=dut.sq1;
    assign sq2=dut.sq2; assign sq3=dut.sq3;
    assign distance=dut.distance;
    assign exponent_arg=dut.exponent_arg;

    function real fp32_to_real;
        input [31:0] value;
        integer e,n;
        real m,p;
        begin
            e=value[30:23];
            m=1.0+(value[22:0]/8388608.0);
            p=1.0;
            if(e==0) fp32_to_real=0.0;
            else begin
                for(n=0;n<((e>127)?e-127:127-e);n=n+1) p=p*2.0;
                if(e>=127) m=m*p; else m=m/p;
                fp32_to_real=value[31]?-m:m;
            end
        end
    endfunction

    task check_case;
        begin
            #100;
            d=(fp32_to_real(x0)-fp32_to_real(z0))**2+
              (fp32_to_real(x1)-fp32_to_real(z1))**2+
              (fp32_to_real(x2)-fp32_to_real(z2))**2+
              (fp32_to_real(x3)-fp32_to_real(z3))**2;
            expected_k=fp32_to_real(signal_variance)*
                       $exp(fp32_to_real(kernel_scale)*d);
            observed_k=fp32_to_real(k);
            err=(observed_k>expected_k)?observed_k-expected_k:expected_k-observed_k;
            $display("CASE %0d",case_id);
            $display("diffs=%h %h %h %h",diff0,diff1,diff2,diff3);
            $display("squares=%h %h %h %h",sq0,sq1,sq2,sq3);
            $display("distance=%h exponent=%h",distance,exponent_arg);
            $display("K=%h observed=%f reference=%f abs_error=%f",k,observed_k,expected_k,err);
            if(err>0.04) errors=errors+1;
            #300;
        end
    endtask

    initial begin
        $dumpfile("rbf_kernel4_demo.vcd");
        $dumpvars(0,tb_rbf_kernel4_wave);
        errors=0;
        kernel_scale=32'hBF000000; // runtime input: -0.5
        signal_variance=32'h3F800000; // runtime input: 1.0

        // Example A: identical vectors.
        x0=32'h3F800000; x1=32'h40000000; x2=32'h40400000; x3=32'h40800000;
        z0=32'h3F800000; z1=32'h40000000; z2=32'h40400000; z3=32'h40800000;
        case_id=1; check_case();

        // Example B: mixed fractional differences.
        x0=32'h40000000; x1=32'h40200000; x2=32'h40900000; x3=32'h40880000;
        z0=32'h3F800000; z1=32'h40000000; z2=32'h40400000; z3=32'h40800000;
        case_id=2; check_case();

        // Example C: negative differences, different variance and scale.
        x0=32'h3F800000; x1=32'h40000000; x2=32'h40400000; x3=32'h40800000;
        z0=32'h40000000; z1=32'h40400000; z2=32'h40800000; z3=32'h40A00000;
        kernel_scale=32'hBE800000; // -0.25
        signal_variance=32'h40000000; // 2.0
        case_id=3; check_case();

        if(errors==0) $display("RBF DIRECT DATAPATH TEST PASSED");
        else $display("RBF DIRECT DATAPATH TEST FAILED: %0d errors",errors);
        $finish;
    end
endmodule
