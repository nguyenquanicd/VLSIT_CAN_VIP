# CAN · Classical and FD frame extraction

## Usage

Use resolved RX. From SOF the decoder removes dynamic stuffing, extracts base or extended ID, remote, FDF, BRS, ESI, DLC and payload, then records stuffed count, FD stuff code, CRC and acknowledgement. A record closes on EOF.

Connect agent.monitor.transfers to a subscriber of can_transfer. The existing samples port continues to publish can_sample on the reference clock. Set cfg.en_monitor_ap to zero to suppress decoded publication. cfg.en_cov controls pin coverage construction and cfg.trace_en enables transaction logging.

The monitor holds an objection while a transfer is open. Its outstanding_ap publishes the current count, and in_reset records sampled reset state. cfg.drain_time_ns adds phase drain time. cfg.decode_limit defaults to 200000 sample clocks and zero disables expiration. Expiration flushes partial records with malformed set. Sampled reset publishes unfinished records with aborted_by_reset set before clearing the decoder.

For serial links choose a reference rate that resolves every protocol transition. Only the fields visible at sampled edges can be reconstructed.

The base driver calls item_done at completion, including cancellation. The completion enum distinguishes OK, ERROR, ABORTED_BY_RESET and TIMEOUT. The existing status is the BFM return code. Subclasses can override pre_drive, post_drive and post_observe. Payload comparison excludes timing, completion and diagnostic metadata. All scalar and queue payload fields retain physical positions. For a list of fields consult do_compare in the item and monitor sources.

Each published object is a new observation. Call clone() before retaining or modifying a received transaction.

For overloads that follow a nominal-rate error, enable [passive error-spacing observation](passive_error_spacing.md).

## Integration

Set nominal_ticks, data_ticks and sample_percent. Use a common integer reference clock. CRC is the received value.

Use sim/can_vip.f from the VIP root with the UVM library available. Instantiate optional interfaces explicitly. Assign one owner per driven signal and provide reset and a testbench timeout.

## Implementation

- [uvm/can_agent.svh](../uvm/can_agent.svh)
- [uvm/can_cfg.svh](../uvm/can_cfg.svh)
- [uvm/can_driver.svh](../uvm/can_driver.svh)
- [uvm/can_item.svh](../uvm/can_item.svh)
- [uvm/can_monitor.svh](../uvm/can_monitor.svh)

See [target behavior](peer_modes.md), [combined transfers](combinations.md), [advanced modes](modes.md), [profile API](profiles.md), [earlier extensions](extensions.md), [responder](responder.md) and [transfer tasks](block_api.md).

## Status

Design reference — Bosch CAN 2.0 and ISO CAN FD frame profile. Runtime qualification is NOT_RUN. Stimulus policies cannot serve as independent RTL DUTs.


## Classic and FD frame integrity

The decoder computes CRC15 from the destuffed classic body. For FD it includes the dynamically stuffed body and transmitted stuff count in CRC17 or CRC21. It checks the Gray-coded count and parity independently. Inspect malformed and reason before using a packet.


## CAN FD source and bit-rate transitions

See [timing, ownership and UVM example](serial_timing.md).

## Dual-rate sampling

See [Separate nominal and data sampling for tick-based CAN FD nodes and monitors](dual_sampling.md). Runtime qualification remains NOT_RUN.
