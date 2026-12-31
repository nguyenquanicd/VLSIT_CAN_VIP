# CAN FD source and bit-rate transitions

Instantiate a can_responder_if as a dedicated transmit node. Connect its TX to the shared digital bus and feed the resolved bus back to RX. Set the virtual interface on can_fd_source with uvm_config_db #(virtual can_responder_if) and key vif. The source owns that node. A separate node can run serve with mixed_fd_rx enabled. Supply an independent ACK peer. Do not run fd_run, serve or a second driver on a node owned by the source.

Set rx_nominal_ticks and rx_data_ticks before build. These specify the two periods for both transmission and reception. Select a sample_percent from 1 to 99. Alternatively supply positive nominal_ns and data_ns with nominal_sample and data_sample fractions strictly between zero and one. Use periods and sample points resolvable by the simulator. Keep the reference clock running even with absolute delays. The source watchdog counts reference cycles across the complete request. The passive monitor uses tick timing, so it requires an aligned reference clock and matching nominal_ticks, data_ticks and sample_percent.

BRS uses nominal timing up to the sample point. A recessive sample selects data timing for the rest of the bit. The CRC delimiter starts at data timing and ends with the nominal post-sample interval. This follows the [CAN FD timing discussion from Kvaser](https://kvaser.com/can-fd-protocol-tutorial/).

In FD mode the item constrains 11-bit or 29-bit identifiers and maps DLC to 0–8, 12, 16, 20, 24, 32, 48 or 64 payload bytes. Set retries to the number of additional attempts after a transmission failure. The idle search is limited by idle_limit in nominal bits. ESI follows the node error state. Inspect outcome, attempts, lost_at and tx_errors after completion. BUS_BUSY and OFFLINE end the sequence without retry. A watchdog releases the driver. A reset clears the error counters. A transmitted frame is not proof of delivery to the intended application.

## UVM example

~~~systemverilog
task automatic send_fd(input can_vip_pkg::can_fd_source source);
  can_vip_pkg::can_fd_seq seq=new();
  if(!seq.command.randomize() with { ide==1; identifier=='h1abc;
      brs==1; dlc==10; }) $fatal(1,"Frame constraint conflict");
  seq.command.retries=2;
  seq.command.idle_limit=1024;
  seq.start(source.sequencer);
  $display("Result %s attempts %0d",seq.command.outcome.name(),seq.command.attempts);
endtask
~~~

Static compilation only. Runtime qualification is deferred.

## Mixed CAN operation

See [Classical transmission and listening windows](listening.md) for data and remote frames, receive-only commands and optional reception while waiting to transmit.

## Dual-rate sampling

See [Separate nominal and data sampling for tick-based CAN FD nodes and monitors](dual_sampling.md). Runtime qualification remains NOT_RUN.
