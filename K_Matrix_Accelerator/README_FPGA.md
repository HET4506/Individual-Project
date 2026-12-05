# RBF covariance FPGA demonstration

## Hardware target

The board wrapper and XDC target the Digilent Nexys A7-100T:
- FPGA: XC7A100T-1CSG324C
- Clock: 100 MHz
- UART: 115200 baud, 8-N-1
- UART divider: 868 clocks per bit

Confirm the exact board variant and revision before using the constraints.

## RTL architecture

`nexys_a7_rbf_top.v` is the board-level top. It synchronizes centre-button reset, instantiates the UART matrix engine, and maps busy/done to LEDs.

The engine receives a complete 4x4 workload, computes sixteen RBF values using one combinational four-feature kernel lane, stores the results, then transmits them. Input vectors are not embedded in the synthesizable datapath.

RBF equation:

`K(x,z) = sigma_f^2 * exp(kernel_scale * sum((x_j-z_j)^2))`

The host supplies runtime FP32 values:
- `kernel_scale = -1/(2*l*l)`
- `signal_variance = sigma_f^2`

The exponential is approximated by the existing LUT.

## UART packet

All words are IEEE-754 FP32, little-endian byte order, row-major matrices.

| Direction | Contents | Size |
|---|---|---:|
| Host -> FPGA | X (16 words), Z (16 words), kernel_scale (1), signal_variance (1) | 136 bytes |
| FPGA -> Host | K (16 words) | 64 bytes |

No packet header, checksum, acknowledgement, or retransmission is implemented. Send exactly 136 bytes per transaction and read exactly 64 bytes back.

## Vivado setup

1. Create an RTL project for the exact board part.
2. Add all files in `rtl/` as Design Sources: `fp32_subtract.v`, `fp32_square.v`, `fp32_add_positive.v`, `fp32_adder_tree4.v`, `fp32_multiply.v`, `fp32_exp_lut.v`, `rbf_kernel4.v`, `uart_rx.v`, `uart_tx.v`, `k_matrix_uart_top.v`, and `nexys_a7_rbf_top.v`.
3. Add `constraints/nexys_a7_100t_rbf.xdc`.
4. Set `nexys_a7_rbf_top` as synthesis top.
5. Run Synthesis, Implementation, and Generate Bitstream.
6. Program the FPGA and connect the USB-UART interface to the host.

## Simulation

Use `testbench/tb_k_matrix_uart_top.v` as simulation top. It sends the same 136-byte packet over UART RX and receives all 64 response bytes over UART TX. Reference values are calculated from the transmitted FP32 inputs using real arithmetic; the testbench does not force internal datapath signals or hardcode expected K words.

From repository root:

```bash
iverilog -g2012 -o sim_rbf_uart \
  K_Matrix_Accelerator/rtl/fp32_subtract.v \
  K_Matrix_Accelerator/rtl/fp32_square.v \
  K_Matrix_Accelerator/rtl/fp32_add_positive.v \
  K_Matrix_Accelerator/rtl/fp32_adder_tree4.v \
  K_Matrix_Accelerator/rtl/fp32_multiply.v \
  K_Matrix_Accelerator/rtl/fp32_exp_lut.v \
  K_Matrix_Accelerator/rtl/rbf_kernel4.v \
  K_Matrix_Accelerator/rtl/uart_rx.v \
  K_Matrix_Accelerator/rtl/uart_tx.v \
  K_Matrix_Accelerator/rtl/k_matrix_uart_top.v \
  K_Matrix_Accelerator/testbench/tb_k_matrix_uart_top.v
vvp sim_rbf_uart
```

Open `k_matrix_uart_top.vcd` in Surfer to inspect UART and internal signals.

## Numeric limitations

The arithmetic blocks are a first FPGA prototype, not fully IEEE-754-compliant floating-point IP. Subnormal inputs/results are flushed to zero; NaN and infinity are unsupported. The exponential LUT uses 1/32 input spacing, no interpolation, and clamps sufficiently negative inputs to zero. The testbench compares against a software reference with approximation tolerance.

The combinational RBF datapath is reused sequentially for sixteen matrix entries. This prioritizes a complete, inspectable board-level transaction over maximum clock frequency. Check timing reports and resource utilization after implementation.
