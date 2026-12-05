`timescale 1ns/1ps
// UART-level integration test. Inputs are transmitted exactly like the host;
// expected K values are calculated from the transmitted FP32 inputs in real
// arithmetic. No internal datapath values or precomputed K outputs are forced.
module tb_k_matrix_uart_top;
    localparam integer CLKS_PER_BIT = 16;
    localparam integer BIT_TIME = CLKS_PER_BIT;
    reg clk=0, rst=1, serial_in=1;
    wire serial_out, done, busy;
    reg [31:0] x_data [0:15];
    reg [31:0] z_data [0:15];
    reg [31:0] scale_word, variance_word;
    reg [7:0] rx_byte;
    reg [31:0] received_word;
    integer i, b, errors;
    real distance, expected_k, received_k, max_error, error_value;

    k_matrix_uart_top #(.CLKS_PER_BIT(CLKS_PER_BIT)) dut (
        .clk(clk), .rst(rst), .uart_rx_pin(serial_in),
        .uart_tx_pin(serial_out), .done(done), .busy(busy)
    );
    always #5 clk=~clk;

    function real fp32_to_real;
        input [31:0] value;
        integer e, n;
        real m, p;
        begin
            e = value[30:23];
            m = 1.0 + (value[22:0] / 8388608.0);
            p = 1.0;
            if (e == 0) begin
                fp32_to_real = 0.0;
            end else begin
                for (n=0; n<((e>127)?e-127:127-e); n=n+1)
                    p = p * 2.0;
                if (e >= 127) m = m * p;
                else m = m / p;
                fp32_to_real = value[31] ? -m : m;
            end
        end
    endfunction

    task send_byte;
        input [7:0] value;
        integer bitnum;
        begin
            serial_in=0; repeat(BIT_TIME) @(posedge clk);
            for(bitnum=0;bitnum<8;bitnum=bitnum+1) begin
                serial_in=value[bitnum];
                repeat(BIT_TIME) @(posedge clk);
            end
            serial_in=1; repeat(BIT_TIME) @(posedge clk);
        end
    endtask

    task send_word;
        input [31:0] value;
        begin
            send_byte(value[7:0]);
            send_byte(value[15:8]);
            send_byte(value[23:16]);
            send_byte(value[31:24]);
        end
    endtask

    task receive_byte;
        integer bitnum;
        begin
            wait(serial_out===1'b0);
            repeat(BIT_TIME + BIT_TIME/2) @(posedge clk);
            for(bitnum=0;bitnum<8;bitnum=bitnum+1) begin
                rx_byte[bitnum]=serial_out;
                repeat(BIT_TIME) @(posedge clk);
            end
            repeat(BIT_TIME) @(posedge clk);
        end
    endtask

    initial begin
        errors=0;
        max_error=0.0;
        $dumpfile("k_matrix_uart_top.vcd");
        $dumpvars(0,tb_k_matrix_uart_top);

        // Non-identical, non-symmetric data makes row/column ordering errors
        // visible. All values are ordinary normalized FP32 numbers.
        x_data[0]=32'h00000000; x_data[1]=32'h3F800000; x_data[2]=32'h40000000; x_data[3]=32'h40400000;
        x_data[4]=32'h3F000000; x_data[5]=32'h3FC00000; x_data[6]=32'h40100000; x_data[7]=32'h40800000;
        x_data[8]=32'hBF800000; x_data[9]=32'h00000000; x_data[10]=32'h3F800000; x_data[11]=32'h40000000;
        x_data[12]=32'h40400000; x_data[13]=32'h40800000; x_data[14]=32'h40A00000; x_data[15]=32'h40C00000;

        z_data[0]=32'h00000000; z_data[1]=32'h3F000000; z_data[2]=32'h3F800000; z_data[3]=32'h40000000;
        z_data[4]=32'h40000000; z_data[5]=32'h40400000; z_data[6]=32'h40800000; z_data[7]=32'h40A00000;
        z_data[8]=32'hBF800000; z_data[9]=32'hBF000000; z_data[10]=32'h00000000; z_data[11]=32'h3F000000;
        z_data[12]=32'h3F800000; z_data[13]=32'h40000000; z_data[14]=32'h40400000; z_data[15]=32'h40800000;

        // Runtime hyperparameters: kernel_scale=-0.5, signal_variance=1.0.
        scale_word=32'hBF000000;
        variance_word=32'h3F800000;

        repeat(5) @(posedge clk);
        rst=0;
        for(i=0;i<16;i=i+1) send_word(x_data[i]);
        for(i=0;i<16;i=i+1) send_word(z_data[i]);
        send_word(scale_word);
        send_word(variance_word);

        for(i=0;i<16;i=i+1) begin
            received_word=0;
            for(b=0;b<4;b=b+1) begin
                receive_byte();
                received_word[b*8 +: 8]=rx_byte;
            end

            distance=0.0;
            for(b=0;b<4;b=b+1)
                distance = distance +
                    (fp32_to_real(x_data[(i/4)*4+b]) -
                     fp32_to_real(z_data[(i%4)*4+b])) *
                    (fp32_to_real(x_data[(i/4)*4+b]) -
                     fp32_to_real(z_data[(i%4)*4+b]));
            expected_k = fp32_to_real(variance_word) *
                         $exp(fp32_to_real(scale_word)*distance);
            received_k = fp32_to_real(received_word);
            error_value = (received_k > expected_k) ?
                          received_k-expected_k : expected_k-received_k;
            if(error_value > max_error) max_error=error_value;
            $display("K[%0d,%0d] received=%h (%f) reference=%f abs_error=%f",
                     i/4, i%4, received_word, received_k, expected_k, error_value);
            // LUT truncation is an intentional approximation; allow 0.025.
            if(error_value > 0.025) begin
                $display("FAIL at K[%0d,%0d]",i/4,i%4);
                errors=errors+1;
            end
        end

        if(errors==0)
            $display("UART 4x4 END-TO-END TEST PASSED. max_abs_error=%f",max_error);
        else
            $display("UART 4x4 END-TO-END TEST FAILED: %0d errors. max_abs_error=%f",errors,max_error);
        $finish;
    end
endmodule
