# UART interface for the 16x5 RBF K-matrix engine

## RTL files

- `rtl/uart_rx.v`: 8-N-1 UART receiver, LSB first.
- `rtl/uart_tx.v`: 8-N-1 UART transmitter, LSB first.
- `rtl/k_matrix_uart_top.v`: fixed-size 16x5 K-matrix controller and datapath wrapper.
- `testbench/tb_k_matrix_uart_top.v`: serial end-to-end testbench.
- `host/k_matrix_uart.py`: laptop-side CSV-to-UART and UART-to-CSV utility.

## Wire protocol (initial prototype)

UART configuration: 115200 baud, 8 data bits, no parity, 1 stop bit (8-N-1).

There is no packet header, checksum, acknowledgement, or retransmission in this first protocol. After reset, the FPGA expects exactly 336 bytes:

1. 64 little-endian IEEE-754 FP32 values for X, row-major (16 rows x 4 features).
2. 20 little-endian IEEE-754 FP32 values for Z, row-major (5 rows x 4 features).

The FPGA then computes 80 kernel elements in row-major K order and transmits exactly 320 bytes: 80 little-endian FP32 values (16 rows x 5 columns).

The host must not send another matrix until it has received the full 320-byte response. Reset the FPGA before a new transfer if the previous transaction was interrupted.

## Memory organisation

The top-level wrapper stores each feature in its own register array. This gives the kernel datapath four X feature values and four Z feature values in parallel. The K output buffer contains 80 FP32 words.

## Build / host usage

The top-level parameter `CLKS_PER_BIT` must match the FPGA clock and UART baud rate:

`CLKS_PER_BIT = round(FPGA_clock_hz / baud_rate)`

For a 100 MHz clock and 115200 baud, use 868. The actual board clock must be confirmed and the parameter changed if necessary.

Install the host dependency:

```bash
python3 -m pip install pyserial
```

Run:

```bash
python3 K_Matrix_Accelerator/host/k_matrix_uart.py \
  --port /dev/cu.usbserial-XXXX \
  --x-csv X.csv \
  --z-csv Z.csv \
  --out-csv K_matrix_fpga.csv
```

On Windows, the port may look like `COM5`.

## Important limitations before hardware demonstration

- This is a board-independent RTL top. It does not include board pin constraints (XDC), clock pin mapping, or a board-specific reset/USB-UART wrapper.
- Confirm the actual FPGA board, oscillator frequency, UART bridge wiring, and I/O voltage before programming.
- The arithmetic blocks are first-pass FP32 implementations with restricted special-value/subnormal handling, as documented in their RTL.
- The exponential unit uses a 1/32 input grid over [-8, 0], nearest-entry lookup without interpolation, and maps inputs below -8 to zero.
- This initial UART protocol assumes an uninterrupted fixed-length transfer. It is not robust against byte loss or interrupted transactions.
- The end-to-end testbench uses X=0 and Z=1 for all entries, so each expected K value is exp(-2), approximately 0.135335. This validates the transport, indexing, repeated computation, and output order for that test pattern; broader numerical testing is still required.
