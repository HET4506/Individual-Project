`timescale 1ns/1ps

// 8-N-1 UART receiver. Data is sampled near the centre of each bit.
module uart_rx #(
    parameter integer CLKS_PER_BIT = 868
)(
    input wire clk,
    input wire rst,
    input wire serial_in,
    output reg [7:0] data_out,
    output reg data_valid
);
    localparam [1:0] IDLE=2'd0, START=2'd1, DATA=2'd2, STOP=2'd3;
    reg [1:0] state;
    integer clk_count;
    reg [2:0] bit_index;
    reg [7:0] data_shift;

    always @(posedge clk) begin
        if (rst) begin
            state <= IDLE;
            clk_count <= 0;
            bit_index <= 0;
            data_shift <= 0;
            data_out <= 0;
            data_valid <= 0;
        end else begin
            data_valid <= 1'b0;
            case (state)
                IDLE: begin
                    clk_count <= 0;
                    bit_index <= 0;
                    if (serial_in == 1'b0)
                        state <= START;
                end
                START: begin
                    if (clk_count == (CLKS_PER_BIT-1)/2) begin
                        clk_count <= 0;
                        if (serial_in == 1'b0)
                            state <= DATA;
                        else
                            state <= IDLE;
                    end else
                        clk_count <= clk_count + 1;
                end
                DATA: begin
                    if (clk_count == CLKS_PER_BIT-1) begin
                        clk_count <= 0;
                        data_shift[bit_index] <= serial_in;
                        if (bit_index == 3'd7) begin
                            bit_index <= 0;
                            state <= STOP;
                        end else
                            bit_index <= bit_index + 1'b1;
                    end else
                        clk_count <= clk_count + 1;
                end
                STOP: begin
                    if (clk_count == CLKS_PER_BIT-1) begin
                        clk_count <= 0;
                        data_out <= data_shift;
                        data_valid <= 1'b1;
                        state <= IDLE;
                    end else
                        clk_count <= clk_count + 1;
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule
