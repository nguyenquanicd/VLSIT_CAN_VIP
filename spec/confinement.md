# CAN fault confinement and recovery

Connect the dominant-low resolved bus back to rx. Use only one active owner per can_responder_if. Enable auto_error_flags before traffic for wire-level flag handling. The default remains off. The counter and flag rules follow the [Bosch CAN fault confinement description](https://www.circuitstate.com/wp-content/uploads/2023/01/CAN-Bus-Specifications-2.0-Bosch.pdf#page=64). The mixed receive path handles Classical and FD frames. The UVM source transmits FD frames.

## Counter transitions and wire behavior

* The state before the fault determines the type of flag. Crossing 128 on TEC or REC still produces an active flag for the triggering error if the node was active. TEC of 256 or more prevents further transmission.
* An active flag drives six dominant bits. A passive flag releases the bus and waits for six consecutive samples of equal polarity. A passive ACK miss leaves TEC unchanged unless the bus overwrites the passive flag with a dominant level. Without automatic flags the caller must report any exceptional bus observations through the existing confinement API.
* A recessive arbitration stuff bit sampled dominant is a bit error with no ordinary TEC increment. Arbitration loss does not add a transmit error. The two outcomes remain distinct.
* The node samples the error delimiter, accounts for the first dominant bit following a receiver flag and adds penalties for additional groups of eight dominant samples. A transmitter observes three intermission bits and eight more suspend bits when passive. An uninterrupted gap permits an immediate retry. A dominant interruption requires fresh idle acquisition.
* Select the real-time sample point with nominal_sample or the tick sample point with sample_percent. Recovery, error flags and the retry idle search use nominal timing. One-tick sampling needs simulator resolution of 1 ps or better. Keep a watchdog for stalled clocks and a bus that never releases.

## UVM recovery

~~~systemverilog
  import can_vip_pkg::*;
  task automatic restart(can_fd_source node);
    can_fd_recover_seq recovery=new();
    can_fd_seq tx=new();
    recovery.command.recovery_budget=4096;
    recovery.start(node.sequencer);
    if(!(recovery.command.outcome inside {can_fd_item::RECOVERED,can_fd_item::NOT_BUS_OFF}))
      return;
    tx.command.identifier='h243;
    tx.command.dlc=1;
    tx.command.payload='{8'h35};
    tx.command.recover_before_send=1;
    tx.start(node.sequencer);
    $display("TEC %0d REC %0d passive %0b off %0b",tx.command.tx_errors,
             tx.command.rx_errors,tx.command.error_passive,tx.command.bus_off);
  endtask
~~~

Use can_fd_recover_seq for an explicit request with no transmitted frame. The command returns NOT_BUS_OFF when the node is online. In bus-off the interface releases TX and counts nonoverlapping runs of eleven recessive samples. Dominant and unknown samples discard only the partial run. After 128 complete groups the node clears TEC and REC and returns RECOVERED. The default recovery_budget of 4096 counts nominal bits. Zero is invalid on the UVM recovery path. Set the source watchdog in reference clocks above the entire operation, including any following transmission.

A recovery timeout returns RECOVERY_TIMEOUT and leaves the node offline. Each new request starts a fresh observation window because the sequencer does not track the bus in between. recovery_groups, recovery_run and recovery_samples report a completed window. The direct recover_window task also accepts zero for an unbounded wait. The existing responder receive loops use that mode.

Set recover_before_send on a normal can_fd_seq to request one recovery window if already offline on entry. It does not initiate another window after a fault during the same command. recovered reports whether recovery succeeded. The outcome field then reports the transmission result. Existing callers that leave the option clear retain OFFLINE behavior.

Inspect initial_tec, initial_rec, tx_errors, rx_errors, error_passive and bus_off on the completed item. active_flags, passive_flags, flag_errors and long_dominant_events are cumulative snapshots since node initialization or reset. An outer watchdog or reset can interrupt an operation before its window results are copied. Observe the corresponding outcome before consuming the data.

Set listen_idle to receive frames during the idle search. Use a separate passive observer for continuous monitoring. Functional qualification is pending.

## Mixed CAN operation

See [Classical transmission and listening windows](listening.md) for data and remote frames, receive-only commands and optional reception while waiting to transmit.
