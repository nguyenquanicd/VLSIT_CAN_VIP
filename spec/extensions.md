# CAN · CAN FD reception, bit timing, fault states and bus-off recovery

## API

Run fd_receive for an individual FD frame or fd_run for a dedicated FD peer instead of serve. Configure reference ticks per bit, sjw and sample_percent. A frame contains identifier, DLC, IDE/BRS/ESI metadata, payload and observed ACK. Code 2 flags an unknown sample, 3 stuffing, 4 form, 5 count and 6 CRC errors. The receiver handles dynamic and fixed stuff, Gray count, CRC17 and CRC21. Use node_state, confinement_event and recover for fault-state stimulus. Recovery counts 128 groups of eleven recessive bits.

## Integration limits

Use positive tick counts for fallback. Select timing according to the configured transceiver and simulator precision.

Use the updated sim/can_vip.f from the repository root with UVM compiled first. Additional standalone interfaces and modules require explicit instantiation. The default UVM agent does not automatically enable them. Run standalone tasks only while their pins have no other active driver. Provide external reset and timeout handling.

## Source map

- [hdl/can_responder_if.sv](../hdl/can_responder_if.sv)
- [hdl/can_if.sv](../hdl/can_if.sv)
- [hdl/can_block.svh](../hdl/can_block.svh)

## Reference and evidence

Design reference — Bosch CAN 2.0 and ISO CAN FD frame profile. Development source only. Simulation, conformance, coverage, mutation and independent RTL qualification are NOT_RUN. Never substitute these stimulus utilities for a separately sourced RTL DUT.


## Mixed Classical and FD receive service with timed dominant pulses

See the [profile API and configuration](profiles.md). Runtime qualification is deferred.


## Real-time Classical and FD sampling

See the [advanced mode API and configuration](modes.md). Runtime qualification is deferred.


## CAN FD real-time transmit, SJW, error flags and recovery

See the [combined mode API](combinations.md). Runtime qualification is deferred.


## CAN FD arbitration loss, bit-error reporting and retry

See the [peer and monitor API](peer_modes.md). Runtime qualification is deferred.
