`timescale 1ns/1ps

// 4x4 RBF covariance-matrix engine for Nexys A7 UART demonstration.
// UART: 8-N-1, little-endian FP32.
// RX packet: X[4x4] row-major (16 words), Z[4x4] row-major (16 words),
//            kernel_scale (1 word), signal_variance (1 word) = 136 bytes.
// TX packet: K[4x4] row-major (16 words) = 64 bytes.
// kernel_scale is normally -1/(2*l*l); signal_variance is sigma_f squared.
module k_matrix_uart_top #(
    parameter integer CLKS_PER_BIT = 868,
    // Clock cycles the combinational kernel datapath is given to settle
    // before its result is captured. The datapath (sub -> square -> adder
    // tree -> multiply -> exp LUT -> multiply) is far longer than one 10 ns
    // clock period, so it must not be sampled every cycle.
    parameter integer SETTLE_CYCLES = 64
)(
    input  wire clk,
    input  wire rst,
    input  wire uart_rx_pin,
    output wire uart_tx_pin,
    output reg  done,
    output wire busy
);
    localparam [2:0] RX_LOAD=3'd0, COMPUTE=3'd1,
                     TX_LAUNCH=3'd2, TX_WAIT=3'd3, FINISHED=3'd4;
    reg [2:0] state;

    wire [7:0] rx_byte;
    wire rx_valid;
    reg [7:0] tx_byte;
    reg tx_start;
    wire tx_busy, tx_done;

    reg [31:0] x_mem [0:15];
    reg [31:0] z_mem [0:15];
    reg [31:0] k_mem [0:15];
    reg [31:0] word_shift;
    reg [31:0] kernel_scale;
    reg [31:0] signal_variance;
    reg [1:0] byte_index;
    reg [5:0] input_word_count; // 0..33
    reg [4:0] compute_index;    // 0..15
    reg [7:0] settle_count;     // 0..SETTLE_CYCLES-1
    reg [4:0] output_word_index;// 0..15
    reg [1:0] output_byte_index;

    wire [31:0] kernel_result;
    wire [3:0] x_base = {compute_index[3:2], 2'b00};
    wire [3:0] z_base = {compute_index[1:0], 2'b00};

    uart_rx #(.CLKS_PER_BIT(CLKS_PER_BIT)) receiver (
        .clk(clk), .rst(rst), .serial_in(uart_rx_pin),
        .data_out(rx_byte), .data_valid(rx_valid)
    );

    uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT)) transmitter (
        .clk(clk), .rst(rst), .start(tx_start), .data_in(tx_byte),
        .serial_out(uart_tx_pin), .busy(tx_busy), .done(tx_done)
    );

    assign busy = (state != RX_LOAD) || (input_word_count != 0) ||
                  (byte_index != 0);

    rbf_kernel4 kernel (
        .x0(x_mem[x_base]), .x1(x_mem[x_base + 1'b1]),
        .x2(x_mem[x_base + 2'd2]), .x3(x_mem[x_base + 2'd3]),
        .z0(z_mem[z_base]), .z1(z_mem[z_base + 1'b1]),
        .z2(z_mem[z_base + 2'd2]), .z3(z_mem[z_base + 2'd3]),
        .kernel_scale(kernel_scale), .signal_variance(signal_variance),
        .k(kernel_result)
    );

    always @(posedge clk) begin
        if (rst) begin
            state <= RX_LOAD;
            word_shift <= 0;
            kernel_scale <= 32'hBF000000; // reset default -0.5
            signal_variance <= 32'h3F800000; // reset default 1.0
            byte_index <= 0;
            input_word_count <= 0;
            compute_index <= 0;
            settle_count <= 0;
            output_word_index <= 0;
            output_byte_index <= 0;
            tx_byte <= 0;
            tx_start <= 0;
            done <= 0;
        end else begin
            tx_start <= 0;
            done <= 0;
            case (state)
                RX_LOAD: begin
                    if (rx_valid) begin
                        word_shift[byte_index*8 +: 8] <= rx_byte;
                        if (byte_index == 2'd3) begin
                            byte_index <= 0;
                            case (input_word_count)
                                0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15:
                                    x_mem[input_word_count[3:0]] <=
                                        {rx_byte, word_shift[23:0]};
                                16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31:
                                    z_mem[input_word_count[3:0]] <=
                                        {rx_byte, word_shift[23:0]};
                                32: kernel_scale <= {rx_byte, word_shift[23:0]};
                                33: signal_variance <= {rx_byte, word_shift[23:0]};
                                default: ;
                            endcase
                            if (input_word_count == 6'd33) begin
                                input_word_count <= 0;
                                compute_index <= 0;
                                settle_count <= 0;
                                state <= COMPUTE;
                            end else begin
                                input_word_count <= input_word_count + 1'b1;
                            end
                        end else begin
                            byte_index <= byte_index + 1'b1;
                        end
                    end
                end

                COMPUTE: begin
                    // The kernel datapath is combinational and selected by
                    // compute_index. Hold compute_index steady for
                    // SETTLE_CYCLES clocks so the result is valid, then
                    // capture one element and advance.
                    if (settle_count == SETTLE_CYCLES-1) begin
                        settle_count <= 0;
                        k_mem[compute_index[3:0]] <= kernel_result;
                        if (compute_index == 5'd15) begin
                            output_word_index <= 0;
                            output_byte_index <= 0;
                            state <= TX_LAUNCH;
                        end else begin
                            compute_index <= compute_index + 1'b1;
                        end
                    end else begin
                        settle_count <= settle_count + 1'b1;
                    end
                end

                TX_LAUNCH: begin
                    if (!tx_busy) begin
                        tx_byte <= k_mem[output_word_index[3:0]]
                                   [output_byte_index*8 +: 8];
                        tx_start <= 1'b1;
                        state <= TX_WAIT;
                    end
                end

                TX_WAIT: begin
                    if (tx_done) begin
                        if (output_byte_index == 2'd3) begin
                            output_byte_index <= 0;
                            if (output_word_index == 5'd15) begin
                                state <= FINISHED;
                            end else begin
                                output_word_index <= output_word_index + 1'b1;
                                state <= TX_LAUNCH;
                            end
                        end else begin
                            output_byte_index <= output_byte_index + 1'b1;
                            state <= TX_LAUNCH;
                        end
                    end
                end

                FINISHED: begin
                    done <= 1'b1;
                    state <= RX_LOAD;
                    input_word_count <= 0;
                    byte_index <= 0;
                end
                default: state <= RX_LOAD;
            endcase
        end
    end
endmodule
