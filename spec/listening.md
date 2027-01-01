# Mixed CAN node operation

A single can_fd_source owns the resolved bus connection. Use its sequencer for all three operations below. Keep rx connected to the resolved bus including the node's own contribution. No concurrent fd_run or second driver on this interface.

| can_fd_item selection | Wire format | Payload bytes |
| --- | --- | --- |
| classical=0, rtr=0 | FD, optional BRS | FD DLC mapping |
| classical=1, rtr=0, brs=0 | Classical data | min(DLC,8) |
| classical=1, rtr=1, brs=0 | Classical remote request | zero, DLC retained |

Set classical and rtr before randomizing. Both identifier widths use the shared arbitration, retry, ACK and fault handling. Classical frames include CRC-15 in dynamic stuffing. By default RTR completion reports link status only. Set wait_response or use can_rtr_exchange_seq for a matching receive window. Direct fd_send and fd_retry accept trailing classical and rtr switches, both defaulting to zero.

## Receiving

* can_fd_listen_seq requests one decode by default. Increase listen_count for a bounded batch. ack_idle defaults to zero here and suppresses both ACK and local error flag transmission during these decodes. Decoder status and receive counters remain observable.
* Set listen_idle on a transmit command to decode traffic before an attempt. Here ack_idle defaults to one. defer_bits adds extra idle time after the normal gap. follow_winner and ack_winner independently control reception after losing arbitration.
* At an unknown bus phase the search requires ten consecutive nominal recessive samples before accepting a dominant start. Set known_idle only when starting on an already idle bus. A successfully decoded EOF allows recognition after two recessive intermission bits. The transmitter waits for all three. A request starting mid-frame can miss traffic during synchronization.
* idle_limit budgets search samples including SOF per attempt or listen window. Frame bodies and error signaling use the outer watchdog. A completed decode counts even on error. Check decode_status for each entry. LISTEN_TIMEOUT retains completed entries. LISTEN_DONE means the requested count was reached.
* background records carry attempt zero for standalone reception or the pending attempt number during transmission. meta bits 4 through 0 carry FD, RTR, IDE, BRS and ESI. A loss_index of all ones marks reception outside arbitration. winners holds arbitration results separately.
* Direct listen_window accepts nominal ticks, data ticks, search budget, count, ACK enable, initial idle state and output result. Outside UVM ownership the interface publishes through notify_request. Add an external timeout for stalled clocks.

~~~systemverilog
  import can_vip_pkg::*;
  task automatic observe_and_send(can_fd_source node);
    can_fd_listen_seq observe=new();
    can_fd_seq send=new();
    observe.command.listen_count=2;
    observe.command.idle_limit=4096;
    observe.command.ack_idle=1;
    observe.start(node.sequencer);
    foreach(observe.command.background[i])
      $display("observed %h status %0d",observe.command.background[i].identifier,
               observe.command.background[i].decode_status);
    send.command.identifier='h245; send.command.dlc=1;
    send.command.payload='{8'h65};
    send.command.listen_idle=1; send.command.ack_idle=1;
    send.command.defer_bits=4; send.command.follow_winner=1;
    send.command.retries=2;
    send.start(node.sequencer);
    send.command.classical=1; send.command.brs=0;
    send.command.rtr=1; send.command.payload=new[0];
    send.start(node.sequencer);
  endtask
~~~

The example requires other nodes for traffic and ACK. Windows end with the command and do not cover gaps between commands. Functional qualification remains pending.

## Receive acceptance and RTR replies

See [filtered reception](acceptance.md) for masked frame selection, retained background records and response timeouts.

## Local CAN arbitration

Use [can_mailbox_seq](mailbox.md) to schedule mixed Classical, RTR and FD traffic with receive and recovery barriers. Runtime qualification remains NOT_RUN.

## Dual-rate sampling

See [Separate nominal and data sampling for tick-based CAN FD nodes and monitors](dual_sampling.md). Runtime qualification remains NOT_RUN.

## Ordered receive filters

See [Filter CAN listen windows with ordered masked receive rules](receive_filters.md). Runtime qualification remains NOT_RUN.

## Node-wide bus monitoring

Use [Bus Monitoring Mode](bus_monitoring.md) for persistent recessive-only output across all active services.
