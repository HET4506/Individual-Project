# RBF kernel waveform demonstration

This testbench is intended for a clear, poster-friendly waveform of the **single 4-feature RBF kernel datapath**. It does not exercise the UART or the full matrix controller.

## Files

- Testbench: `testbench/tb_rbf_kernel4_wave.v`
- DUT: `rtl/rbf_kernel4.v`
- Arithmetic dependencies: `fp32_subtract.v`, `fp32_square.v`, `fp32_add_positive.v`, `fp32_adder_tree4.v`, `fp32_mul_neg_half.v`, `fp32_exp_lut.v`

## Run with Icarus Verilog

From the repository root:

```bash
git pull origin main

iverilog -g2012 -o sim_rbf_wave \
  K_Matrix_Accelerator/rtl/fp32_subtract.v \
  K_Matrix_Accelerator/rtl/fp32_square.v \
  K_Matrix_Accelerator/rtl/fp32_add_positive.v \
  K_Matrix_Accelerator/rtl/fp32_adder_tree4.v \
  K_Matrix_Accelerator/rtl/fp32_mul_neg_half.v \
  K_Matrix_Accelerator/rtl/fp32_exp_lut.v \
  K_Matrix_Accelerator/rtl/rbf_kernel4.v \
  K_Matrix_Accelerator/testbench/tb_rbf_kernel4_wave.v

vvp sim_rbf_wave
```

The simulation writes `rbf_kernel4_demo.vcd` in the current working directory. Open it with Surfer.

## Signals to add to the waveform

The testbench promotes the internal DUT nets to top-level testbench signals, so they are easy to find:

1. Inputs: `x0..x3`, `z0..z3`
2. Parallel subtractors: `diff0..diff3`
3. Parallel squaring units: `sq0..sq3`
4. Adder-tree output: `distance`
5. Scale-by-negative-half output: `exponent_arg`
6. Exponential LUT output: `k`
7. Scenario marker: `test_case`

All arithmetic values are 32-bit IEEE-754 FP32 bit patterns. In Surfer, select hexadecimal display for these buses to match the expected values below. Where supported, also add a floating-point interpretation for readability.

## Three easy-to-explain scenarios

| Scenario | Differences | Squares | Distance | Exponent | Expected K |
|---|---|---|---|---|---|
| Identical vectors | 0, 0, 0, 0 | 0, 0, 0, 0 | 0 | −0 | 1.0 |
| Four +1 differences | 1, 1, 1, 1 | 1, 1, 1, 1 | 4 | −2 | ≈0.135335 |
| Four −1 differences | −1, −1, −1, −1 | 1, 1, 1, 1 | 4 | −2 | ≈0.135335 |

Useful FP32 hexadecimal values:

- 0.0 = `00000000`
- 1.0 = `3F800000`
- 4.0 = `40800000`
- −2.0 = `C0000000`
- exp(−2) LUT result = `3E0A9555`

## How to explain the waveform

For the second scenario, explain the datapath from left to right:

1. Four feature pairs are presented simultaneously.
2. Four subtractors calculate the feature differences in parallel.
3. Four squaring units calculate the squared differences in parallel.
4. The adder tree adds the four squared values to obtain the squared Euclidean distance.
5. The scaler multiplies the distance by −0.5.
6. The exponential LUT approximates the exponential and produces the kernel value.

This DUT is combinational: there is no clock, pipeline latency, or valid/ready handshake in this single-kernel test. The testbench holds each scenario long enough to inspect the settled signals. This waveform demonstrates the arithmetic datapath, not the UART-controlled 4×4 matrix engine or on-board FPGA operation.
