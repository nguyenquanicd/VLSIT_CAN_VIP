# Filtered CAN reception and remote requests

Use the [mixed CAN node](listening.md) and its existing sequencer. The receive filter controls which completed decodes count toward the requested number. The decoder still processes all traffic, updates confinement state and applies the configured ACK and error signaling policy independently of acceptance.

## Listen for matching frames

Set filter_enabled on a can_fd_listen_seq command. Each mask bit set to one requires equality with its corresponding value.

| Value | Mask | Compared bits |
|---|---|---|
| filter_id | filter_id_mask | Identifier bits 28 through 0. Standard identifiers are zero extended |
| filter_meta | filter_meta_mask | FD, RTR, IDE, BRS and ESI in descending order from bit 4 |
| filter_dlc | filter_dlc_mask | Four-bit wire DLC before payload length conversion |

An enabled filter with all masks clear accepts every successfully decoded frame. With filtering disabled the original listen_count includes failed decodes. The driver stores all completed decodes in background. For filtered reception accepted_indices contains the zero-based positions of matching frames in arrival order. LISTEN_TIMEOUT preserves partial results. Filtering also applies to enabled reception paths during transmission and to the RTR response window. Use ack_idle to choose whether to participate in ACK even for unmatched frames.

## Request a Classical data frame

can_rtr_exchange_seq initializes classical, rtr and wait_response, disables BRS and enables ACK during reception. Set identifier, ide and dlc, and leave the payload empty. The normal transmission policy applies through retries and arbitration losses. A plain RTR command without wait_response retains the link-only result.

After an acknowledged request the driver sets request_acked and starts receiving at the end of intermission without releasing the sequencer grant. It stops at the first successfully decoded Classical data frame with exactly matching identifier, IDE and raw DLC. Pre-transmit background traffic and arbitration winners cannot satisfy the request. CAN has no transaction tag, so another matching publication during this window is indistinguishable from a solicited reply.

* RTR_RESPONSE identifies the data at background[response_index]. The attempt number matches the successful send.
* RTR_TIMEOUT indicates an acknowledged request with no match before the search budget expired. No automatic retransmission follows this timeout. Unmatched records remain available.
* Transmission failures retain their original outcomes. A reset or watchdog can interrupt either phase. Check outcome before using the data. Each new grant clears previous results.
* Set response_limit to a positive number of nominal search samples. idle_limit still applies before each transmit attempt. Frame bodies and error signaling consume watchdog time outside the search budget. Size the driver watchdog for the entire operation.

## Example

First collect two standard FD frames with BRS in the identifier range 240h through 24Fh. Then request four bytes from standard identifier 245h. The listen sequence defaults to silent observation. Supply an independent ACK participant for that window and a responding node for the remote request.

~~~systemverilog
  import can_vip_pkg::*;
  task automatic read_frames(can_fd_source node);
    can_fd_listen_seq listen=new();
    can_rtr_exchange_seq ask=new();
    listen.command.filter_enabled=1;
    listen.command.filter_id='h240; listen.command.filter_id_mask='h7f0;
    listen.command.filter_meta=5'b10010; listen.command.filter_meta_mask=5'b10110;
    listen.command.listen_count=2; listen.command.idle_limit=8192;
    listen.start(node.sequencer);
    foreach(listen.command.accepted_indices[j]) begin
      int i=listen.command.accepted_indices[j];
      $display("FD identifier %h",listen.command.background[i].identifier);
    end
    ask.command.identifier='h245; ask.command.dlc=4;
    ask.command.listen_idle=1; ask.command.follow_winner=1;
    ask.command.retries=2; ask.command.response_limit=4096;
    ask.start(node.sequencer);
    if(ask.command.outcome==can_fd_item::RTR_RESPONSE) begin
      int i=ask.command.response_index;
      $display("Classical reply %p",ask.command.background[i].payload);
    end
  endtask
~~~

Runtime qualification remains deferred.

## Mixed-bus remote replies

See [automatic RTR replies](mixed_rtr.md) for per-ID, format and DLC rules on a mixed CAN receiver.

## RTR receive classification

See [Keep CAN receive classification active during RTR exchanges](rtr_filters.md). Runtime qualification remains NOT_RUN.

## RTR reply arbitration priority

See [Schedule pending CAN RTR replies by optional arbitration priority](rtr_priority.md). Runtime qualification remains NOT_RUN.
