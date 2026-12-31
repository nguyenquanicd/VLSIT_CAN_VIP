# Receive after CAN FD arbitration loss

Connect tx through a dominant-low resolved bus back to rx. Run a single driver on each node. With follow_winner enabled, fd_send releases the line at loss and feeds the already sampled wire prefix, including the dominant bit that won arbitration, into the mixed Classical CAN and CAN FD decoder. The decoder resumes sampling at the next bit boundary without waiting for another SOF. It uses the winner's IDE, FDF, BRS and DLC to determine layout, rate and CRC.

A loss requires a recessive arbitration bit read back dominant. A mismatch on a dynamic stuff bit is a bit error. The recessive arbitration stuff exception suppresses the normal TEC increment. Arbitration loss leaves the transmit error counter unchanged. Reception of the winner updates the receive counter. Set ack_winner to zero to withhold the local ACK. This option does not suppress independently enabled automatic error flags.

## UVM

~~~systemverilog
  import can_vip_pkg::*;
  task automatic compete(can_fd_source node);
    can_fd_seq seq=new();
    seq.command.identifier=29'h1234567; seq.command.ide=1; seq.command.brs=1;
    seq.command.dlc=2; seq.command.payload='{8'h18,8'h42};
    seq.command.follow_winner=1; seq.command.ack_winner=1;
    seq.command.retries=2;
    seq.start(node.sequencer);
    foreach(seq.command.winners[i]) begin
      can_arbitration_rx w=seq.command.winners[i];
      $display("attempt %0d lost at %0d winner %h decode %0d",
               w.attempt,w.loss_index,w.identifier,w.decode_status);
    end
  endtask
~~~

follow_winner defaults to zero and ack_winner defaults to one. A completed decode appends a snapshot to command.winners, including failed decodes. attempt starts at one and loss_index starts at zero including SOF and stuff bits. decode_status is the receiver packet code. Inspect payload only on code zero. ack_level is the resolved ACK slot, or X when unavailable. In meta, bit 4 indicates FD, bit 2 indicates an extended identifier, bit 3 identifies a Classical remote request, and FD bits 1 and 0 carry BRS and ESI.

The transmit outcome describes the local frame. A later successful retry retains earlier winner snapshots. Budget the watchdog for all attempts and received winners. An interrupted decode does not append a partial snapshot.

## Direct interface

Set follow_winner and ack_winner on can_responder_if before fd_send or fd_retry. last_winner holds the last attempt's decode until another send starts. Consume requests to obtain a snapshot per decoded winner. The UVM FD source stores snapshots directly on the sequence item and avoids duplicate mailbox traffic.

Following a successful decode, fd_retry counts three recessive intermission bits before retrying. A dominant interruption restarts idle acquisition. Enable listen_idle to receive other frames during idle acquisition. For continuous reception use fd_run on a separately owned node.

## Transmit completion

The transmitter compares fixed stuff bits, the stuff count field and CRC against the resolved bus. It samples the CRC delimiter, ACK slot, ACK delimiter and EOF. An ACK alone cannot complete a transmission. A mismatch reports BIT_ERROR with the stuffed wire index in lost_at. NO_ACK reports a recessive ACK slot. Enable auto_error_flags to emit flags on errors. A clock or bus that stops needs an external timeout.

Functional qualification remains deferred.

## Fault confinement

See [CAN fault confinement and recovery](confinement.md) for sampled error flags, retry timing, counter snapshots and can_fd_recover_seq.

## Mixed CAN operation

See [Classical transmission and listening windows](listening.md) for data and remote frames, receive-only commands and optional reception while waiting to transmit.

## Receive acceptance and RTR replies

See [filtered reception](acceptance.md) for masked frame selection, retained background records and response timeouts.

## Receive filters during transmission

See [Classify CAN arbitration winners and background frames during transmission](transmit_receive_filters.md). Runtime qualification remains NOT_RUN.

## Per-cause CAN retry budgets

See [Budget CAN timing-aware retries separately by failure cause](retry_budgets.md). Runtime qualification remains NOT_RUN.
