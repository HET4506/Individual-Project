#!/usr/bin/env python3
"""Send X (16x4) and Z (5x4) CSV matrices to the FPGA and read K (16x5).

Requires: pip install pyserial
Wire protocol: raw little-endian FP32, X row-major then Z row-major;
FPGA replies with 80 little-endian FP32 values in K row-major order.
"""
import argparse
import csv
import struct
import sys
import time
from pathlib import Path

ROWS_X, COLS_X = 16, 4
ROWS_Z, COLS_Z = 5, 4
ROWS_K, COLS_K = 16, 5


def read_matrix(path, rows, cols, label):
    with open(path, newline="", encoding="utf-8") as handle:
        matrix = [[float(value) for value in row] for row in csv.reader(handle) if row]
    if len(matrix) != rows or any(len(row) != cols for row in matrix):
        raise ValueError(f"{label} must contain exactly {rows} rows x {cols} columns")
    return matrix


def pack_matrix(matrix):
    return b"".join(struct.pack("<f", value) for row in matrix for value in row)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", required=True, help="Serial port, e.g. COM5 or /dev/cu.usbserial-XXXX")
    parser.add_argument("--baud", type=int, default=115200)
    parser.add_argument("--x-csv", required=True, help="CSV containing 16x4 X matrix")
    parser.add_argument("--z-csv", required=True, help="CSV containing 5x4 Z matrix")
    parser.add_argument("--out-csv", default="K_matrix_fpga.csv")
    parser.add_argument("--timeout", type=float, default=30.0)
    args = parser.parse_args()

    try:
        import serial
    except ImportError:
        sys.exit("pyserial is required. Install it with: python3 -m pip install pyserial")

    x = read_matrix(args.x_csv, ROWS_X, COLS_X, "X")
    z = read_matrix(args.z_csv, ROWS_Z, COLS_Z, "Z")
    payload = pack_matrix(x) + pack_matrix(z)
    if len(payload) != 336:
        raise RuntimeError("Internal protocol error: expected 336 input bytes")

    print(f"Opening {args.port} at {args.baud} baud")
    with serial.Serial(args.port, args.baud, timeout=args.timeout, write_timeout=args.timeout) as port:
        # Some USB-UART bridges toggle reset when the serial port opens.
        time.sleep(2.0)
        port.reset_input_buffer()
        port.write(payload)
        port.flush()
        print("Sent 336 bytes (X: 64 FP32, Z: 20 FP32). Waiting for 320-byte K matrix...")

        response = bytearray()
        while len(response) < 320:
            chunk = port.read(320 - len(response))
            if not chunk:
                raise TimeoutError(f"Timed out after receiving {len(response)} of 320 output bytes")
            response.extend(chunk)

    values = struct.unpack("<80f", response)
    k = [list(values[r * COLS_K:(r + 1) * COLS_K]) for r in range(ROWS_K)]
    with open(args.out_csv, "w", newline="", encoding="utf-8") as handle:
        writer = csv.writer(handle)
        writer.writerows(k)
    print(f"Received complete K matrix and saved it to {Path(args.out_csv).resolve()}")
    for row in k:
        print(", ".join(f"{value:.7g}" for value in row))


if __name__ == "__main__":
    main()
