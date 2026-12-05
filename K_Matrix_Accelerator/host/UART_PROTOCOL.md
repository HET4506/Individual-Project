# UART protocol — 4x4 RBF matrix

- UART: 115200 baud, 8-N-1
- FP32 words: little-endian
- Matrix order: row-major

## Host to FPGA (136 bytes)

1. X: 4 rows × 4 features = 16 FP32 words (64 bytes)
2. Z: 4 rows × 4 features = 16 FP32 words (64 bytes)
3. kernel_scale: 1 FP32 word (4 bytes), normally `-1/(2*l*l)`
4. signal_variance: 1 FP32 word (4 bytes), normally `sigma_f^2`

## FPGA to host (64 bytes)

K: 4 rows × 4 inducing points = 16 FP32 words (64 bytes), row-major.

No framing, checksum, acknowledgement, or retransmission is implemented. The host must send exactly one full input packet and then read exactly one full output packet.
