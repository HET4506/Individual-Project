#!/usr/bin/env python3
"""Local web dashboard for the 4x4 RBF K-matrix FPGA demonstration."""
from __future__ import annotations
import csv, math, struct, time
from io import StringIO
from flask import Flask, jsonify, render_template, request, Response
try:
    import serial
    from serial.tools import list_ports
except ImportError:
    serial = None
    list_ports = None

app = Flask(__name__)
N = 4
INPUT_BYTES = 136
OUTPUT_BYTES = 64

def checked_matrix(value, label):
    if not isinstance(value, list) or len(value) != N:
        raise ValueError(f"{label} must contain exactly 4 rows.")
    result = []
    for r, row in enumerate(value):
        if not isinstance(row, list) or len(row) != N:
            raise ValueError(f"{label}, row {r+1} must contain exactly 4 values.")
        out = []
        for c, item in enumerate(row):
            try:
                number = float(item)
                if not math.isfinite(number):
                    raise ValueError()
                # Match the precision of the FP32 wire representation.
                number = struct.unpack("<f", struct.pack("<f", number))[0]
            except (TypeError, ValueError, OverflowError, struct.error):
                raise ValueError(f"{label}[{r+1},{c+1}] must be a finite FP32 number.")
            out.append(number)
        result.append(out)
    return result

def pack_matrix(matrix):
    return b"".join(struct.pack("<f", v) for row in matrix for v in row)

def checked_scalar(value, label):
    try:
        number = float(value)
        if not math.isfinite(number):
            raise ValueError()
        return struct.unpack("<f", struct.pack("<f", number))[0]
    except (TypeError, ValueError, OverflowError, struct.error):
        raise ValueError(f"{label} must be a finite FP32 number.")

def reference_kernel(x, z, kernel_scale, signal_variance):
    return [[signal_variance * math.exp(kernel_scale *
             sum((x[i][f] - z[j][f]) ** 2 for f in range(N)))
             for j in range(N)] for i in range(N)]

@app.get("/")
def index():
    return render_template("index.html")

@app.get("/api/ports")
def ports():
    if list_ports is None:
        return jsonify(error="pyserial is missing. Install host/requirements.txt."), 500
    return jsonify(ports=[{"device": p.device, "description": p.description or p.device}
                          for p in list_ports.comports()])

@app.post("/api/run")
def run():
    if serial is None:
        return jsonify(error="pyserial is missing. Install host/requirements.txt."), 500
    data = request.get_json(silent=True) or {}
    port_name = str(data.get("port", "")).strip()
    if not port_name:
        return jsonify(error="Select the Nexys A7 serial port."), 400
    try:
        baud = int(data.get("baud", 115200))
        timeout = float(data.get("timeout", 25))
        if baud <= 0 or timeout <= 0 or timeout > 120:
            raise ValueError("Invalid baud rate or timeout.")
        x = checked_matrix(data.get("x"), "X")
        z = checked_matrix(data.get("z"), "Z")
        kernel_scale = checked_scalar(data.get("kernel_scale", -0.5), "Kernel scale")
        signal_variance = checked_scalar(data.get("signal_variance", 1.0), "Signal variance")
        if kernel_scale > 0 or signal_variance < 0:
            raise ValueError("Kernel scale must be non-positive and signal variance must be non-negative.")
    except (ValueError, TypeError) as exc:
        return jsonify(error=str(exc)), 400

    payload = (pack_matrix(x) + pack_matrix(z) +
               struct.pack("<f", kernel_scale) + struct.pack("<f", signal_variance))
    if len(payload) != INPUT_BYTES:
        return jsonify(error="Internal input packet length error."), 500
    try:
        # Opening some USB-UART bridges toggles the FPGA reset line.
        with serial.Serial(port_name, baudrate=baud, timeout=0.25,
                           write_timeout=timeout, bytesize=8,
                           parity=serial.PARITY_NONE, stopbits=serial.STOPBITS_ONE) as dev:
            time.sleep(1.5)
            dev.reset_input_buffer()
            dev.write(payload)
            dev.flush()
            received = bytearray()
            deadline = time.monotonic() + timeout
            while len(received) < OUTPUT_BYTES and time.monotonic() < deadline:
                chunk = dev.read(OUTPUT_BYTES - len(received))
                if chunk:
                    received.extend(chunk)
            if len(received) != OUTPUT_BYTES:
                raise TimeoutError(f"Received {len(received)} of {OUTPUT_BYTES} result bytes. Check FPGA reset, clock divider, baud rate and 4x4 RTL compatibility.")

        values = struct.unpack("<16f", bytes(received))
        k = [list(values[r*N:(r+1)*N]) for r in range(N)]
        if not all(math.isfinite(v) for row in k for v in row):
            raise ValueError("FPGA returned a non-finite value.")
        ref = reference_kernel(x, z, kernel_scale, signal_variance)
        errors = [[abs(k[r][c] - ref[r][c]) for c in range(N)] for r in range(N)]
        max_error = max(map(max, errors))
        # First-release acceptance threshold matches the documented LUT
        # approximation budget. Receipt of bytes alone is not a pass.
        tolerance = 0.04
        validation = "PASS" if max_error <= tolerance else "FAIL"
        return jsonify(status="complete", validation=validation,
                       validation_tolerance=tolerance,
                       validation_message=("FPGA results agree with the Python reference."
                                           if validation == "PASS" else
                                           "FPGA returned data, but the numerical result is outside tolerance."),
                       x_fp32=x, z_fp32=z, k=k, reference=ref,
                       absolute_error=errors, max_absolute_error=max_error,
                       kernel_scale=kernel_scale, signal_variance=signal_variance,
                       bytes_sent=len(payload), bytes_received=len(received), baud=baud)
    except serial.SerialException as exc:
        return jsonify(error="Serial connection failed: " + str(exc)), 502
    except TimeoutError as exc:
        return jsonify(error=str(exc)), 504
    except (ValueError, struct.error) as exc:
        return jsonify(error=str(exc)), 502

@app.post("/api/export")
def export():
    data = request.get_json(silent=True) or {}
    try:
        matrix = checked_matrix(data.get("matrix"), "K")
    except ValueError as exc:
        return jsonify(error=str(exc)), 400
    stream = StringIO()
    csv.writer(stream).writerows(matrix)
    return Response(stream.getvalue(), mimetype="text/csv",
                    headers={"Content-Disposition": "attachment; filename=covariance_matrix_fpga.csv"})

if __name__ == "__main__":
    # Keep the serial-control dashboard local to this computer.
    app.run(host="127.0.0.1", port=5000, debug=False)
