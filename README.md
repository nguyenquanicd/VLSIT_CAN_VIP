# CAN · can_vip

**Development preview · NOT_RUN · no approved gates**

Classical CAN base and extended identifiers, data and remote frames, DLC 0–8, CRC-15, stuffing, arbitration loss and ACK, Classical CAN receive with de-stuffing, CRC and delimiter checks. See [current limits](spec/responder.md).

[Draft contract](spec/can_vip_spec.md) · [Interface and transfer task](hdl/can_if.sv) · [Active example](examples/quickstart/can_quickstart.sv) · [Passive example](examples/passive/can_passive.sv)

Compile UVM first and expose its macro headers. From this root use sim/quickstart.f or sim/passive.f. From an external directory use `python /path/to/sim/run.py quickstart vlog -sv +incdir+/path/to/uvm/src` with UVM mapped. Instantiate can_if(clk,rst_n) in your top, connect the peer pins, create the example environment in your test and set its virtual interface using the vif key. The active example issues one default request. The passive environment relies on the enclosing test for phase duration.

The sample stream is agent.monitor.samples. The item test checks constructor defaults only. No simulation, interoperability, coverage closure or release claim.

[Checker](hdl/can_checker.sv) · [Preview configuration](spec/vip_config.json) · [Parent catalog](https://github.com/nguyenquanicd/VLSIT_OPEN_VIP_CORE)

The preview configuration documents the source interface. It has not been approved as a flow input. The self-test covers item construction only. The shared base snapshot comes from VLSIT_ASIC_VIP_DESIGN_AI_FLOW d27f1da35e6d.

## Extended transfers

[Block API, protocol options and limitations](spec/block_api.md) · Development source, verification deferred.


## Frame capture

Set transaction.capture to 1. It takes priority over extended_mode. Start before SOF with a recessive bus. The receiver stays recessive and never acknowledges. Words hold bytes. Responses contain IDE at bit 30, RTR at bit 29 and identifier in bits 28:0, followed by DLC and the observed ACK slot.


## Responder extension

Classical CAN acknowledging peer, filtered remote replies, retry budget, error counters and CAN FD transmit framing. [Integration and limitations](spec/responder.md). Verification deferred.


Run fd_send on a separate idle bus with nominal_ticks and data_ticks sized in reference clocks per bit. The Classical CAN responder uses one reference tick per bit.

**Current limits** — Use positive tick counts for fallback. Select timing according to the configured transceiver and simulator precision.


## Extended profile

[CAN FD reception, bit timing, fault states and bus-off recovery](spec/extensions.md). The extended profile documents optional modes beyond the baseline above. Verification is deferred.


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


## CAN FD source and bit-rate transitions

See [timing, ownership and UVM example](spec/serial_timing.md).

## Arbitration handoff

See [winner reception, ACK, retry and transmit completion](spec/arbitration.md).

## Fault confinement

See [CAN fault confinement and recovery](spec/confinement.md) for sampled error flags, retry timing, counter snapshots and can_fd_recover_seq.

## Mixed CAN operation

See [Classical transmission and listening windows](spec/listening.md) for data and remote frames, receive-only commands and optional reception while waiting to transmit.

See [Transmit Pause](spec/transmit_pause.md) for the optional two-bit holdoff after a successful local transmission.

## Receive acceptance and RTR replies

See [filtered reception](spec/acceptance.md) for masked frame selection, retained background records and response timeouts.

## Base pin checks

See the [property inventory](spec/pin_checks.md) for strict_pins configuration, signal assumptions and runtime status.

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
