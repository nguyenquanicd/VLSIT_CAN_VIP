# CAN · CAN FD arbitration loss, bit-error reporting and retry

## Usage

Use fd_retry(frame,ide,brs,nominal_ticks,data_ticks,idle_limit,result). The idle budget is in nominal bits per attempt. retry_limit bounds retries. The sender samples the resolved bus, releases it on loss and records lost_at as the stuffed wire index. Result 0 indicates ACK, 1 invalid arguments, 2 no ACK, 3 arbitration loss, 4 bus off, 5 idle timeout and 6 a data mismatch.

## Integration

Feed the resolved bus back to rx. Only one transmit or receive service may own the node driver at a time.

Use sim/can_vip.f from the VIP root with the UVM library available. Instantiate optional interfaces explicitly. Assign one owner per driven signal and provide reset and a testbench timeout.

## Implementation

- [hdl/can_responder_if.sv](../hdl/can_responder_if.sv)

See [combined transfers](combinations.md), [advanced modes](modes.md), [profile API](profiles.md), [earlier extensions](extensions.md), [responder](responder.md) and [transfer tasks](block_api.md).

## Status

Design reference — Bosch CAN 2.0 and ISO CAN FD frame profile. Runtime qualification is NOT_RUN. Stimulus policies cannot serve as independent RTL DUTs.

## Arbitration handoff

See [winner reception, ACK, retry and transmit completion](arbitration.md).

## Fault confinement

See [CAN fault confinement and recovery](confinement.md) for sampled error flags, retry timing, counter snapshots and can_fd_recover_seq.

## Mixed CAN operation

See [Classical transmission and listening windows](listening.md) for data and remote frames, receive-only commands and optional reception while waiting to transmit.

## Per-cause CAN retry budgets

See [Budget CAN timing-aware retries separately by failure cause](retry_budgets.md). Runtime qualification remains NOT_RUN.
