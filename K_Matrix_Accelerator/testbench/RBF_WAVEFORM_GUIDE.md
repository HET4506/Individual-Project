# RBF kernel waveform demonstration

This testbench demonstrates one evaluation of the **single 4-feature RBF kernel datapath**. It does not exercise the UART or the full matrix controller.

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

## Signals to inspect

1. Inputs: `x0..x3`, `z0..z3`
2. Parallel subtractors: `diff0..diff3`
3. Parallel squaring units: `sq0..sq3`
4. Adder-tree output: `distance`
5. Scale-by-negative-half output: `exponent_arg`
6. Exponential LUT output: `k`
7. Scenario marker: `test_case`

All arithmetic buses are IEEE-754 FP32 bit patterns. In Surfer, use hexadecimal display; where supported, add an FP32 interpretation.

## Three test scenarios

| Scenario | Differences | Squares | Distance | Exponent | LUT output |
|---|---|---|---:|---:|---:|
| Identical vectors | 0, 0, 0, 0 | 0, 0, 0, 0 | 0 | −0 | `3F800000` = 1.0 |
| Unequal differences | 1, 0.5, 1.5, 0.25 | 1, 0.25, 2.25, 0.0625 | 3.5625 | −1.78125 | `3E2C7841` ≈ 0.168427 |
| Negative unit differences | −1, −1, −1, −1 | 1, 1, 1, 1 | 4 | −2 | `3E0A9555` ≈ 0.135335 |

### Test case 2: exact stage values

- Differences: `3F800000 3F000000 3FC00000 3E800000`
- Squares: `3F800000 3E800000 40100000 3D800000`
- Distance: `40640000` = 3.5625
- Exponent: `BFE40000` = −1.78125
- LUT address: `floor(1.78125 × 32) = 57`
- LUT output: `3E2C7841` ≈ 0.168427

The exponential LUT uses a 1/32 input grid and no interpolation. Since −1.78125 lies exactly on that grid, address 57 is selected.

## How to explain the datapath

1. Four feature pairs are presented simultaneously.
2. Four subtractors calculate feature differences in parallel.
3. Four squaring units calculate squared differences in parallel.
4. The adder tree sums the four squared values to obtain squared Euclidean distance.
5. The scaler multiplies the distance by −0.5.
6. The exponential LUT approximates the exponential and produces the kernel value.

This DUT is combinational: there is no clock, pipeline latency, or valid/ready handshake. The testbench holds each scenario long enough to inspect the settled signals. It demonstrates the arithmetic datapath, not the UART-controlled 4×4 matrix engine or on-board FPGA operation.
