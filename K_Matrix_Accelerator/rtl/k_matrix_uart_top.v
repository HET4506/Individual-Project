// Board-independent UART-controlled 16x5 RBF K-matrix engine.
// Protocol (8-N-1, raw binary, little-endian FP32):
//   Host sends 64 X words in row-major order, then 20 Z words row-major.
//   FPGA returns 80 K words in row-major order.
// No header, checksum, flow control or command packet in this first version.
// Host must send exactly 336 input bytes, then wait for 320 output bytes.
module k_matrix_uart_top #(
    parameter integer CLKS_PER_BIT = 868
)(
    input wire clk,
    input wire rst,
    input wire uart_rx_pin,
    output wire uart_tx_pin,
    output reg done,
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

    // Feature-banked storage: each feature lane has its own row array.
    reg [31:0] x0_mem [0:15];
    reg [31:0] x1_mem [0:15];
    reg [31:0] x2_mem [0:15];
    reg [31:0] x3_mem [0:15];
    reg [31:0] z0_mem [0:4];
    reg [31:0] z1_mem [0:4];
    reg [31:0] z2_mem [0:4];
    reg [31:0] z3_mem [0:4];
    reg [31:0] k_mem  [0:79];

    reg [31:0] word_shift;
    reg [1:0] byte_index;
    reg [6:0] input_word_count; // 0..83
    reg [3:0] x_row;
    reg [2:0] z_row;
    reg [4:0] x_index;
    reg [2:0] z_index;
    reg [4:0] output_row;
    reg [2:0] output_col;
    reg [6:0] output_word_index;
    reg [1:0] output_byte_index;

    wire [31:0] kernel_result;
    wire [3:0] unused_dummy;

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
        .x0(x0_mem[x_index]), .x1(x1_mem[x_index]),
        .x2(x2_mem[x_index]), .x3(x3_mem[x_index]),
        .z0(z0_mem[z_index]), .z1(z1_mem[z_index]),
        .z2(z2_mem[z_index]), .z3(z3_mem[z_index]),
        .k(kernel_result)
    );

    always @(posedge clk) begin
        if (rst) begin
            state <= RX_LOAD;
            word_shift <= 0;
            byte_index <= 0;
            input_word_count <= 0;
            x_index <= 0;
            z_index <= 0;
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
                            if (input_word_count < 7'd64) begin
                                x_row = input_word_count[5:2];
                                case (input_word_count[1:0])
                                    2'd0: x0_mem[x_row] <= {rx_byte, word_shift[23:0]};
                                    2'd1: x1_mem[x_row] <= {rx_byte, word_shift[23:0]};
                                    2'd2: x2_mem[x_row] <= {rx_byte, word_shift[23:0]};
                                    2'd3: x3_mem[x_row] <= {rx_byte, word_shift[23:0]};
                                endcase
                            end else begin
                                z_row = (input_word_count - 7'd64) >> 2;
                                case (input_word_count[1:0])
                                    2'd0: z0_mem[z_row] <= {rx_byte, word_shift[23:0]};
                                    2'd1: z1_mem[z_row] <= {rx_byte, word_shift[23:0]};
                                    2'd2: z2_mem[z_row] <= {rx_byte, word_shift[23:0]};
                                    2'd3: z3_mem[z_row] <= {rx_byte, word_shift[23:0]};
                                endcase
                            end

                            if (input_word_count == 7'd83) begin
                                input_word_count <= 0;
                                x_index <= 0;
                                z_index <= 0;
                                state <= COMPUTE;
                            end else
                                input_word_count <= input_word_count + 1'b1;
                        end else
                            byte_index <= byte_index + 1'b1;
                    end
                end

                COMPUTE: begin
                    // One combinational kernel result is captured per clock.
                    k_mem[(x_index * 5) + z_index] <= kernel_result;
                    if (z_index == 3'd4) begin
                        z_index <= 0;
                        if (x_index == 5'd15) begin
                            output_word_index <= 0;
                            output_byte_index <= 0;
                            state <= TX_LAUNCH;
                        end else
                            x_index <= x_index + 1'b1;
                    end else
                        z_index <= z_index + 1'b1;
                end

                TX_LAUNCH: begin
                    if (!tx_busy) begin
                        tx_byte <= k_mem[output_word_index][output_byte_index*8 +: 8];
                        tx_start <= 1'b1;
                        state <= TX_WAIT;
                    end
                end

                TX_WAIT: begin
                    if (tx_done) begin
                        if (output_byte_index == 2'd3) begin
                            output_byte_index <= 0;
                            if (output_word_index == 7'd79) begin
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
                    // Return to receive state after the one-cycle done pulse.
                    state <= RX_LOAD;
                    input_word_count <= 0;
                    byte_index <= 0;
                end

                default: state <= RX_LOAD;
            endcase
        end
    end
endmodule
