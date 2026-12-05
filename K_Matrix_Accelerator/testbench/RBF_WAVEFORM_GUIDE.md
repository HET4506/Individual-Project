# RBF kernel datapath waveform test

This testbench drives the four-feature RBF kernel directly. It supplies X, Z, kernel_scale and signal_variance as inputs, then calculates its software reference from those input values at runtime. It does not force internal datapath signals or hardcode expected K outputs.

## Files

- Testbench: `testbench/tb_rbf_kernel4_wave.v`
- DUT: `rtl/rbf_kernel4.v`
- Dependencies: `fp32_subtract.v`, `fp32_square.v`, `fp32_add_positive.v`, `fp32_adder_tree4.v`, `fp32_multiply.v`, `fp32_exp_lut.v`

## Run

```bash
iverilog -g2012 -o sim_rbf_wave \
  K_Matrix_Accelerator/rtl/fp32_subtract.v \
  K_Matrix_Accelerator/rtl/fp32_square.v \
  K_Matrix_Accelerator/rtl/fp32_add_positive.v \
  K_Matrix_Accelerator/rtl/fp32_adder_tree4.v \
  K_Matrix_Accelerator/rtl/fp32_multiply.v \
  K_Matrix_Accelerator/rtl/fp32_exp_lut.v \
  K_Matrix_Accelerator/rtl/rbf_kernel4.v \
  K_Matrix_Accelerator/testbench/tb_rbf_kernel4_wave.v
vvp sim_rbf_wave
```

The simulation writes `rbf_kernel4_demo.vcd`. Open it in Surfer.

## Signals

1. Inputs: `x0..x3`, `z0..z3`, `kernel_scale`, `signal_variance`
2. Subtractors: `diff0..diff3`
3. Squarers: `sq0..sq3`
4. Adder-tree output: `distance`
5. Runtime scale product: `exponent_arg`
6. Exponential LUT and variance multiplication output: `k`

All datapath values are FP32 bit patterns. Use hexadecimal display and FP32 interpretation in Surfer where available.

## Datapath equation

`K(x,z) = signal_variance * exp(kernel_scale * sum((x_j-z_j)^2))`

The testbench includes identical vectors, mixed fractional differences, and a case with a different runtime scale and variance. The expected result is calculated from the actual inputs using real arithmetic; a tolerance is allowed because the exponential LUT is quantized.

This direct test checks the arithmetic lane only. For the complete host-to-FPGA-to-host path, use `tb_k_matrix_uart_top.v`.
