# CAN · Real-time Classical and FD sampling

## Usage

Set nominal_ns and data_ns to positive bit durations for fd_receive or fd_run. Set nominal_sample and data_sample to fractions between zero and one. Leave either duration zero for tick-based resynchronization.

## Integration

Real-time sampling uses fixed sample fractions and 1 ps precision. Use tick mode for SJW adjustment. Error flags and bus-off recovery still use nominal_ticks.

Use sim/can_vip.f from the VIP root with the UVM library available. Instantiate optional interfaces explicitly. Assign one owner per driven signal and provide reset and a testbench timeout.

## Implementation

- [hdl/can_responder_if.sv](../hdl/can_responder_if.sv)

See [profile API](profiles.md), [earlier extensions](extensions.md), [responder](responder.md) and [transfer tasks](block_api.md).

## Status

Design reference — Bosch CAN 2.0 and ISO CAN FD frame profile. Runtime qualification is NOT_RUN. Stimulus policies cannot serve as independent RTL DUTs.
