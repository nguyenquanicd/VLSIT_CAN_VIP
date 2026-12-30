# CAN · Real-time Classical and FD sampling

## Usage

Set nominal_ns and data_ns to positive bit durations for fd_receive or fd_run. Set nominal_sample and data_sample to fractions between zero and one. Leave either duration zero for tick-based resynchronization.

## Integration

Use positive tick counts for fallback. Select timing according to the configured transceiver and simulator precision.

Use sim/can_vip.f from the VIP root with the UVM library available. Instantiate optional interfaces explicitly. Assign one owner per driven signal and provide reset and a testbench timeout.

## Implementation

- [hdl/can_responder_if.sv](../hdl/can_responder_if.sv)

See [profile API](profiles.md), [earlier extensions](extensions.md), [responder](responder.md) and [transfer tasks](block_api.md).

## Status

Design reference — Bosch CAN 2.0 and ISO CAN FD frame profile. Runtime qualification is NOT_RUN. Stimulus policies cannot serve as independent RTL DUTs.


## CAN FD real-time transmit, SJW, error flags and recovery

See the [combined mode API](combinations.md). Runtime qualification is deferred.


## CAN FD arbitration loss, bit-error reporting and retry

See the [peer and monitor API](peer_modes.md). Runtime qualification is deferred.

## Arbitration handoff

See [winner reception, ACK, retry and transmit completion](arbitration.md).
