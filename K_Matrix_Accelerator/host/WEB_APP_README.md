# RBF covariance FPGA web monitor

A local Flask application for configuring two 4x4 matrices, sending them to the Nexys A7 over UART, and displaying the returned 4x4 RBF covariance matrix.

## Current RTL protocol

This application is compatible with the 4x4 UART engine in `rtl/k_matrix_uart_top.v`.

- Host -> FPGA: X (16 FP32 words), Z (16 FP32 words), kernel_scale, signal_variance = **136 bytes**.
- FPGA -> Host: 16 FP32 K values = **64 bytes**.
- Values: IEEE-754 single-precision (FP32), little-endian, row-major.
- UART: 115200 baud, 8-N-1 by default.

The kernel is `K = signal_variance * exp(kernel_scale * sum((x-z)^2))`. The dashboard sends kernel_scale (normally `-1/(2*l*l)`) and signal_variance (normally `sigma_f^2`) as runtime FP32 values.

## Setup

From the repository root:

```bash
python3 -m venv .venv
source .venv/bin/activate
# Windows PowerShell: .venv\\Scripts\\Activate.ps1
python -m pip install -r K_Matrix_Accelerator/host/requirements.txt
python K_Matrix_Accelerator/host/web_app.py
```

Open http://127.0.0.1:5000. The app binds to localhost because it controls a local serial port.

## Use

1. Program the Nexys A7 with the `nexys_a7_rbf_top` bitstream.
2. Connect the board's USB-UART interface to the laptop.
3. Select the serial port and confirm the baud rate matches the FPGA clock divider.
4. Enter X and Z, kernel scale and signal variance.
5. Select **Send to FPGA & calculate**.
6. The returned K matrix is displayed alongside a Python reference and maximum absolute error.

## Notes

- Python rounds inputs and runtime hyperparameters to FP32 before transmission.
- The first UART protocol is fixed-length and has no packet header, checksum, acknowledgement or retransmission.
- Opening some USB-UART bridges toggles a reset line; the host waits 1.5 seconds after opening it.
- The FPGA exponential LUT is approximate, so the Python comparison reports a nonzero numerical error.
