# RTR receive classification

A Classical remote-request item can specify `filter_rules` or the legacy filter masks while `wait_response` is enabled. The custom filter classifies decoded traffic before and after transmission, including captured arbitration winners where enabled. All decoded observations are retained. Accepted index queues identify observations selected by the classification filter.

A dedicated matcher completes the response wait on the first valid Classical data frame with the requested identifier, IDE and raw DLC. A custom filter can reject that frame or accept unrelated messages without affecting the response outcome. ACK policy and error handling continue to follow the bus reception path.

On `RTR_RESPONSE`, read `background[response_index]` for the matched reply. The index is all ones when the item has no matched reply. Without a custom filter, the matching reply also retains its legacy entry in `accepted_indices`. Mailboxes copy the response index with the other returned fields.

The example classifies a range disjoint from the dedicated response identifier.


~~~systemverilog

  import can_vip_pkg::*;
  import can_responder_pkg::*;
  task automatic filtered_rtr(can_fd_source node);
    can_rtr_exchange_seq seq=new();
    rx_rule_t rule='0;
    seq.command.identifier=29'h523;
    seq.command.dlc=3;
    seq.command.response_limit=4096;
    seq.command.listen_idle=1;
    seq.command.follow_winner=1;
    rule.id_value=29'h100;
    rule.id_mask=29'h700;
    rule.deliver=1;
    seq.command.filter_rules='{rule};
    seq.start(node.sequencer);
    if(seq.command.outcome==can_fd_item::RTR_RESPONSE) begin
      can_arbitration_rx reply;
      reply=seq.command.background[seq.command.response_index];
    end
  endtask

~~~


Runtime qualification remains NOT_RUN.

## RTR reply arbitration priority

See [Schedule pending CAN RTR replies by optional arbitration priority](rtr_priority.md). Runtime qualification remains NOT_RUN.
