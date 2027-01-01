# Unreleased

Added optional passive tracking of CAN error delimiters and overloads triggered at the delimiter boundary.

Initial unverified initiator and pin monitor preview.

## Unreleased block API

Classical CAN base and extended identifiers, data and remote frames, DLC 0–8, CRC-15, stuffing, arbitration loss and ACK. Verification deferred.


## Responder extension

Classical CAN acknowledging peer, filtered remote replies, retry budget, error counters and CAN FD transmit framing. [Integration and limitations](spec/responder.md). Verification deferred.


## Unreleased extended profile

CAN FD reception, bit timing, fault states and bus-off recovery. See [integration notes](spec/extensions.md).


## Mixed Classical and FD receive service with timed dominant pulses

See the [profile API and configuration](spec/profiles.md). Runtime qualification is deferred.


## Real-time Classical and FD sampling

See the [advanced mode API and configuration](spec/modes.md). Runtime qualification is deferred.


## CAN FD real-time transmit, SJW, error flags and recovery

See the [combined mode API](spec/combinations.md). Runtime qualification is deferred.


## CAN FD arbitration loss, bit-error reporting and retry

See the [peer and monitor API](spec/peer_modes.md). Runtime qualification is deferred.


## Classical and FD frame extraction

See the [decoded transfer API](spec/monitor.md). Clone any published transaction before retaining or modifying it. Runtime qualification is deferred.


## Constrained stimulus and functional coverage

See [sequence classes and monitor coverage](spec/stimulus.md). Runtime qualification remains deferred.


## Sequenced operations

See [multi-step UVM operations](spec/services.md) for command fields and an example.


## Classic and FD frame integrity

The decoder computes CRC15 from the destuffed classic body. For FD it includes the dynamically stuffed body and transmitted stuff count in CRC17 or CRC21. It checks the Gray-coded count and parity independently. Inspect malformed and reason before using a packet.

Runtime qualification remains deferred.


## Filtered remote replies and mixed FD receive

In classic mode only filtered remote requests open tickets. Supply the DLC number of bytes. Alternatively select mixed_fd_rx before serve and set rx_nominal_ticks and rx_data_ticks above zero. This runs the mixed classic and FD receive loop under the responder reset guard. It publishes observations without opening tickets. Do not start another fd_run on the same bus.

See [response policy and reset behavior](spec/responder.md).


## CAN FD source and bit-rate transitions

See [timing, ownership and UVM example](spec/serial_timing.md).

## Arbitration handoff

See [winner reception, ACK, retry and transmit completion](spec/arbitration.md).

## Fault confinement

See [CAN fault confinement and recovery](spec/confinement.md) for sampled error flags, retry timing, counter snapshots and can_fd_recover_seq.

## Mixed CAN operation

See [Classical transmission and listening windows](spec/listening.md) for data and remote frames, receive-only commands and optional reception while waiting to transmit.

## Receive acceptance and RTR replies

See [filtered reception](spec/acceptance.md) for masked frame selection, retained background records and response timeouts.

## Mixed-bus remote replies

See [automatic RTR replies](spec/mixed_rtr.md) for per-ID, format and DLC rules on a mixed CAN receiver.

## Local CAN arbitration

Use [can_mailbox_seq](spec/mailbox.md) to schedule mixed Classical, RTR and FD traffic with receive and recovery barriers. Runtime qualification remains NOT_RUN.

## Dual-rate sampling

See [Separate nominal and data sampling for tick-based CAN FD nodes and monitors](spec/dual_sampling.md). Runtime qualification remains NOT_RUN.

## Ordered receive filters

See [Filter CAN listen windows with ordered masked receive rules](spec/receive_filters.md). Runtime qualification remains NOT_RUN.

## Receive filters during transmission

See [Classify CAN arbitration winners and background frames during transmission](spec/transmit_receive_filters.md). Runtime qualification remains NOT_RUN.

## RTR receive classification

See [Keep CAN receive classification active during RTR exchanges](spec/rtr_filters.md). Runtime qualification remains NOT_RUN.

## RTR reply arbitration priority

See [Schedule pending CAN RTR replies by optional arbitration priority](spec/rtr_priority.md). Runtime qualification remains NOT_RUN.

## Per-cause CAN retry budgets

See [Budget CAN timing-aware retries separately by failure cause](spec/retry_budgets.md). Runtime qualification remains NOT_RUN.

## Mixed CAN RTR reply tickets

See [Ticketed Classical RTR replies on a mixed CAN bus](spec/mixed_rtr_tickets.md). Runtime qualification remains NOT_RUN.

## CAN FD transmitter delay compensation

Added automatic loop-delay measurement, manual offset, multi-bit SSP scheduling, and UVM transmit diagnostics. Added FD transmitter tolerance for a second CRC delimiter bit before ACK. [Integration](spec/transmitter_delay_compensation.md). Runtime qualification deferred.

## CAN overload and restricted operation

Added requested and reactive overload flags, bounded delimiter and intermission recovery, optional passive overload decoding, and restricted reception with ACK and frozen fault counters. [Integration](spec/overload_restricted.md). Runtime qualification deferred.

## Bosch non-ISO CAN FD

Add optional predecessor-format transmission, reception and passive CRC decoding. See [non-ISO CAN FD](spec/non_iso_fd.md).

## CAN Bus Monitoring Mode

Keep the bus output recessive during receive, suppress automatic replies and reject transmit commands while monitoring. See [bus monitoring](spec/bus_monitoring.md).
