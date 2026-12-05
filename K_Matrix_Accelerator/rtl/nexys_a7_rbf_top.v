`timescale 1ns/1ps

module nexys_a7_rbf_top #(
    parameter integer CLKS_PER_BIT = 868
)(
    input wire clk100mhz, input wire btnC, input wire uart_rxd,
    output wire uart_txd, output wire [1:0] led
);
    reg [1:0] reset_sync = 2'b11;
    always @(posedge clk100mhz) reset_sync <= {reset_sync[0], btnC};
    wire rst = reset_sync[1];
    wire done, busy;
    k_matrix_uart_top #(.CLKS_PER_BIT(CLKS_PER_BIT)) engine (
        .clk(clk100mhz), .rst(rst), .uart_rx_pin(uart_rxd),
        .uart_tx_pin(uart_txd), .done(done), .busy(busy)
    );
    assign led[0] = busy;
    assign led[1] = done;
endmodule
