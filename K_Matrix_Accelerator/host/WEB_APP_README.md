# RBF covariance FPGA web monitor

A local Flask application for configuring two 4×4 matrices, sending them to the Nexys A7 over UART, and displaying the returned 4×4 RBF covariance matrix.

## Important RTL compatibility note

This application targets the **4 input vectors × 4 inducing points** protocol:

- Host → FPGA: 16 FP32 values for X followed by 16 FP32 values for Z = **128 bytes**.
- FPGA → Host: 16 FP32 values for K = **64 bytes**.
- Values: IEEE-754 single-precision (FP32), little-endian, row-major.
- UART: 115200 baud, 8-N-1 by default.

The currently committed `rtl/k_matrix_uart_top.v` is still the earlier **16×5** implementation (336 input bytes and 320 output bytes). It is not wire-compatible with this 4×4 web app yet. The RTL top, testbench, and UART protocol document must be updated to 4×4 before connecting this application to the board. Do not use this app against the old 16×5 top.

## Setup

From the repository root:

```bash
python3 -m venv .venv
source .venv/bin/activate
# Windows PowerShell: .venv\\Scripts\\Activate.ps1
python -m pip install -r K_Matrix_Accelerator/host/requirements.txt
python K_Matrix_Accelerator/host/web_app.py
```

Open http://127.0.0.1:5000 in your browser. The app binds to localhost because it controls a local serial port.

## Use

1. Connect the Nexys A7 USB-UART interface to the laptop.
2. Select the serial port and confirm the baud rate matches the FPGA UART clock divider.
3. Enter X and Z, or load example/sample matrices.
4. Select **Send to FPGA & calculate**.
5. The returned K matrix is displayed alongside a Python reference and maximum absolute error.
6. Download the FPGA matrix as CSV if needed.

## Notes

- Python rounds each input to FP32 before transmission. This is the precision conversion for the current FP32 RTL, not fixed-point Q-format quantisation.
- The first UART protocol is fixed-length and has no packet header, checksum, acknowledgement or retransmission.
- Opening a serial port can toggle a USB-UART bridge reset line; the host waits 1.5 seconds after opening it.
- If the board does not return the complete result, check board reset, serial port selection, baud divider, and the matching 4×4 RTL top.
