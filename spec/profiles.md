# CAN · Mixed Classical and FD receive service with timed dominant pulses

## Usage

Run fd_run with both bit periods. The receiver classifies the frame while de-stuffing. meta bits 4 through 0 encode FD, remote, extended, BRS and ESI. Use can_fault_if.pulse(offset_ns,duration_ns) on an additional dominant-only driver. Arm while idle. Offset starts at the next falling edge.

## Integration

Use positive tick counts for fallback. Select timing according to the configured transceiver and simulator precision.

Use sim/can_vip.f from the VIP root with the UVM library available. Instantiate optional interfaces explicitly. Assign one owner per driven signal and provide reset and a testbench timeout.

## Implementation

- [hdl/can_responder_if.sv](../hdl/can_responder_if.sv)
- [hdl/can_profile.sv](../hdl/can_profile.sv)

See [earlier extensions](extensions.md), [responder](responder.md) and [transfer tasks](block_api.md).

## Status

Design reference — Bosch CAN 2.0 and ISO CAN FD frame profile. Runtime qualification is NOT_RUN. Stimulus policies cannot serve as independent RTL DUTs.


## Real-time Classical and FD sampling

See the [advanced mode API and configuration](modes.md). Runtime qualification is deferred.


## CAN FD real-time transmit, SJW, error flags and recovery

See the [combined mode API](combinations.md). Runtime qualification is deferred.


## CAN FD arbitration loss, bit-error reporting and retry

See the [peer and monitor API](peer_modes.md). Runtime qualification is deferred.
