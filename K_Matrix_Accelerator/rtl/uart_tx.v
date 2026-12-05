`timescale 1ns/1ps

// 8-N-1 UART transmitter. Sends data least-significant bit first.
module uart_tx #(
    parameter integer CLKS_PER_BIT = 868
)(
    input wire clk,
    input wire rst,
    input wire start,
    input wire [7:0] data_in,
    output reg serial_out,
    output reg busy,
    output reg done
);
    localparam [1:0] IDLE=2'd0, START=2'd1, DATA=2'd2, STOP=2'd3;
    reg [1:0] state;
    integer clk_count;
    reg [2:0] bit_index;
    reg [7:0] data_latched;

    always @(posedge clk) begin
        if (rst) begin
            state <= IDLE;
            clk_count <= 0;
            bit_index <= 0;
            data_latched <= 0;
            serial_out <= 1'b1;
            busy <= 1'b0;
            done <= 1'b0;
        end else begin
            done <= 1'b0;
            case (state)
                IDLE: begin
                    serial_out <= 1'b1;
                    busy <= 1'b0;
                    clk_count <= 0;
                    bit_index <= 0;
                    if (start) begin
                        data_latched <= data_in;
                        busy <= 1'b1;
                        serial_out <= 1'b0;
                        state <= START;
                    end
                end
                START: begin
                    if (clk_count == CLKS_PER_BIT-1) begin
                        clk_count <= 0;
                        bit_index <= 0;
                        serial_out <= data_latched[0];
                        state <= DATA;
                    end else
                        clk_count <= clk_count + 1;
                end
                DATA: begin
                    if (clk_count == CLKS_PER_BIT-1) begin
                        clk_count <= 0;
                        if (bit_index == 3'd7) begin
                            serial_out <= 1'b1;
                            state <= STOP;
                        end else begin
                            bit_index <= bit_index + 1'b1;
                            serial_out <= data_latched[bit_index+1'b1];
                        end
                    end else
                        clk_count <= clk_count + 1;
                end
                STOP: begin
                    if (clk_count == CLKS_PER_BIT-1) begin
                        clk_count <= 0;
                        serial_out <= 1'b1;
                        busy <= 1'b0;
                        done <= 1'b1;
                        state <= IDLE;
                    end else
                        clk_count <= clk_count + 1;
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule
