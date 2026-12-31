# CAN sequenced operations

The initial classic CAN attempt is followed by at most p_retry_limit additional attempts. Status 3 retries bus busy or arbitration loss. Enable p_retry_errors for status 2. p_history contains one status per attempt. This policy does not track FD node error counters.

## Example inside a UVM task

```systemverilog
can_retry_frame_seq s = new();
s.command.p_identifier='h321;
s.command.p_dlc=2;
s.command.p_payload='{1,2};
s.command.p_retry_limit=3;
s.command.p_backoff_ticks=12;
s.start(agent.sequencer);
```

[Service commands](../uvm/can_services.svh)

| Sequence | Inputs | In/out | Outputs |
|---|---|---|---|
| can_retry_frame_seq | p_identifier, p_extended_id, p_remote_frame, p_dlc, p_payload, p_retry_limit, p_backoff_ticks, p_retry_errors | — | p_attempts, p_status, p_history |

## Dependent operations

Queue distinct can_item instances or the corresponding command classes (replace the final _seq with _cmd) in can_chain_seq.requests. The sequence locks the sequencer, clones each request and stores the completed copy in results. Override prepare_step to consume earlier results before sending the next request. first_error is zero based and defaults to −1. Set stop_on_error to zero to continue after a device error. Reset or watchdog abort always stops the chain.

Each service uses the existing active driver's hooks and watchdog. Configure all arguments explicitly. Use command.completion and command.status first. Output and in/out arguments may be stale after cancellation. Inspect protocol fields for device outcomes. Sequencer ownership does not imply a continuous chip select or a bus lock.


Runtime qualification remains deferred.


## CAN FD source and bit-rate transitions

See [timing, ownership and UVM example](serial_timing.md).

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
