`timescale 1ns/1ps

module tb_k_matrix_uart_top;
    localparam integer CLKS_PER_BIT = 16;
    localparam integer BIT_TIME = CLKS_PER_BIT;
    reg clk=0;
    reg rst=1;
    reg serial_in=1;
    wire serial_out;
    wire done;
    wire busy;
    integer i, b, errors;
    reg [31:0] word;
    reg [7:0] received_byte;
    reg [31:0] received_word;
    integer output_count;

    k_matrix_uart_top #(.CLKS_PER_BIT(CLKS_PER_BIT)) dut (
        .clk(clk), .rst(rst), .uart_rx_pin(serial_in),
        .uart_tx_pin(serial_out), .done(done), .busy(busy)
    );

    always #5 clk=~clk;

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

    task receive_byte;
        integer bitnum;
        begin
            wait(serial_out===1'b0);
            repeat(BIT_TIME + BIT_TIME/2) @(posedge clk);
            for(bitnum=0;bitnum<8;bitnum=bitnum+1) begin
                received_byte[bitnum]=serial_out;
                repeat(BIT_TIME) @(posedge clk);
            end
            repeat(BIT_TIME) @(posedge clk); // stop bit
        end
    endtask

    initial begin
        errors=0;
        output_count=0;
        $dumpfile("k_matrix_uart_top.vcd");
        $dumpvars(0,tb_k_matrix_uart_top);
        repeat(5) @(posedge clk);
        rst=0;
        // X = all zeros. Z = all ones. Therefore every distance is 4
        // and every expected K value is exp(-2) ~= 0.135335.
        for(i=0;i<64;i=i+1) begin
            word=32'h00000000;
            for(b=0;b<4;b=b+1) send_byte(word[b*8 +: 8]);
        end
        for(i=0;i<20;i=i+1) begin
            word=32'h3F800000;
            for(b=0;b<4;b=b+1) send_byte(word[b*8 +: 8]);
        end

        for(i=0;i<80;i=i+1) begin
            received_word=0;
            for(b=0;b<4;b=b+1) begin
                receive_byte();
                received_word[b*8 +: 8]=received_byte;
            end
            if(received_word !== 32'h3E0A9555) begin
                $display("FAIL K[%0d]: expected 3E0A9555 got %h",i,received_word);
                errors=errors+1;
            end
            output_count=output_count+1;
        end

        if(errors==0)
            $display("UART K-MATRIX END-TO-END TEST PASSED: %0d outputs",output_count);
        else
            $display("UART K-MATRIX END-TO-END TEST FAILED: %0d errors",errors);
        $finish;
    end
endmodule
