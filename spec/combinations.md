# CAN · CAN FD real-time transmit, SJW, error flags and recovery

## Usage

Set nominal_ns and data_ns, then set nominal_sjw_ns and data_sjw_ns below both portions of the corresponding bit. Early and late falling edges adjust the receive interval. fd_send uses the chosen data rate, samples ACK at nominal_sample and returns to nominal timing. Error flags and recovery use nominal_ns. Zero time settings select existing tick timing.

## Integration

Use positive tick counts for fallback. Select timing according to the configured transceiver and simulator precision.

Use sim/can_vip.f from the VIP root with the UVM library available. Instantiate optional interfaces explicitly. Assign one owner per driven signal and provide reset and a testbench timeout.

## Implementation

- [hdl/can_responder_if.sv](../hdl/can_responder_if.sv)

See [advanced modes](modes.md), [profile API](profiles.md), [earlier extensions](extensions.md), [responder](responder.md) and [transfer tasks](block_api.md).

## Status

Design reference — Bosch CAN 2.0 and ISO CAN FD frame profile. Runtime qualification is NOT_RUN. Stimulus policies cannot serve as independent RTL DUTs.


## CAN FD arbitration loss, bit-error reporting and retry

See the [peer and monitor API](peer_modes.md). Runtime qualification is deferred.

## Arbitration handoff

See [winner reception, ACK, retry and transmit completion](arbitration.md).

## Fault confinement

See [CAN fault confinement and recovery](confinement.md) for sampled error flags, retry timing, counter snapshots and can_fd_recover_seq.

## Mixed CAN operation

See [Classical transmission and listening windows](listening.md) for data and remote frames, receive-only commands and optional reception while waiting to transmit.

## Receive acceptance and RTR replies

See [filtered reception](acceptance.md) for masked frame selection, retained background records and response timeouts.

## Mixed-bus remote replies

See [automatic RTR replies](mixed_rtr.md) for per-ID, format and DLC rules on a mixed CAN receiver.

## Local CAN arbitration

Use [can_mailbox_seq](mailbox.md) to schedule mixed Classical, RTR and FD traffic with receive and recovery barriers. Runtime qualification remains NOT_RUN.

## Dual-rate sampling

See [Separate nominal and data sampling for tick-based CAN FD nodes and monitors](dual_sampling.md). Runtime qualification remains NOT_RUN.

## Ordered receive filters

See [Filter CAN listen windows with ordered masked receive rules](receive_filters.md). Runtime qualification remains NOT_RUN.

## Receive filters during transmission

See [Classify CAN arbitration winners and background frames during transmission](transmit_receive_filters.md). Runtime qualification remains NOT_RUN.

## RTR receive classification

See [Keep CAN receive classification active during RTR exchanges](rtr_filters.md). Runtime qualification remains NOT_RUN.

## RTR reply arbitration priority

See [Schedule pending CAN RTR replies by optional arbitration priority](rtr_priority.md). Runtime qualification remains NOT_RUN.

## Per-cause CAN retry budgets

See [Budget CAN timing-aware retries separately by failure cause](retry_budgets.md). Runtime qualification remains NOT_RUN.

## Mixed CAN RTR reply tickets

See [Ticketed Classical RTR replies on a mixed CAN bus](mixed_rtr_tickets.md). Runtime qualification remains NOT_RUN.

## Transmitter delay compensation

See [manual and automatic CAN FD SSP timing](transmitter_delay_compensation.md). Runtime qualification remains NOT_RUN.

## Overload frames and restricted operation

See [nominal overload intermission and ACK-only restricted reception](overload_restricted.md). Runtime qualification remains NOT_RUN.

## Non-ISO CAN FD

See [Bosch non-ISO CAN FD](non_iso_fd.md) for the optional predecessor frame format.
