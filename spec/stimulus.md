# CAN stimulus and coverage

Block sequences send classic frames. Use can_capture_seq for reception. For FD timing and recovery see the separate CAN FD interface.

The active agent supplies cfg to its sequencer. Use the block sequence for combinations or a named variant for a fixed constraint. The sequence randomizes at start if the caller has not randomized it. Each start consumes one configuration. Read last_item after completion. A window holds the sequencer until all slots complete or the watchdog aborts it. Set max_cycles for the entire request. Span counts decoded words.

The opt-in can_error_seq drives UNKNOWN_TX for one sample and restores idle. Its exp_chk_id names can_chk_pkg::CHECK_ID. Use a four-state simulator for X injection. A peer can accept an invalid transfer or remain stalled. Isolate negative traffic and reset the peer before resuming normal operation. An expected ID does not suppress or confirm the assertion.

## Sequence classes

- can_block_seq
- can_base_frame_seq
- can_extended_seq
- can_remote_seq
- can_data_seq
- can_empty_seq
- can_capture_seq
- can_error_seq

## Example inside a UVM task

```systemverilog
can_block_seq s = new();
if (!s.randomize() with { count == 1; }) $fatal;
s.start(agent.sequencer);
```

## Coverage

With en_cov enabled the monitor supplies the subscriber independently of external listeners. COV-CAN-OUTCOME samples malformed and reset-aborted records. COV-CAN-MODES excludes those records and crosses fd with span and each remaining field individually.

Observed fields include fd, extended_id, remote_frame, brs, dlc, acknowledged. These are coverage definitions. No coverage percentage or compliance result is available.

## Source files

- [hdl/can_checker.sv](../hdl/can_checker.sv)
- [uvm/can_agent.svh](../uvm/can_agent.svh)
- [uvm/can_coverage.svh](../uvm/can_coverage.svh)
- [uvm/can_driver.svh](../uvm/can_driver.svh)
- [uvm/can_item.svh](../uvm/can_item.svh)
- [uvm/can_monitor.svh](../uvm/can_monitor.svh)
- [uvm/can_vip_pkg.sv](../uvm/can_vip_pkg.sv)
- [uvm/seq/can_library.svh](../uvm/seq/can_library.svh)


## Sequenced operations

See [multi-step UVM operations](services.md) for command fields and an example.
