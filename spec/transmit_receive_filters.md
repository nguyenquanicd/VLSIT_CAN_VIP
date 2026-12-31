# Classify received CAN frames during transmission

A transmit item can use filter_rules or the legacy filter_enabled fields when listen_idle, follow_winner or wait_response is enabled. The same masks and first-match semantics apply as in [ordered receive filters](receive_filters.md). Each decoded frame retains its record whether accepted or rejected. The filter classifies received traffic independently of transmission.

For listen_idle, accepted_indices points into background. For follow_winner, accepted_winner_indices points into winners. Every record retains its attempt number, diagnostics and matched rule index. Without a custom filter, the RTR response window uses the dedicated response matcher for accepted_indices. A record captured after a failed arbitration attempt can be accepted while the original frame is still pending for retry.

ACK policy, arbitration results, TEC and REC updates, and retry decisions still use the bus events. Filters remain separate from the dedicated RTR response matcher. A request using wait_response may classify traffic with a custom filter. Recovery-only items still exclude receive filters.

The example sends an FD frame through a mailbox sequence. It marks received standard frames in 100h through 1FFh while listening before transmission or following the winning transmitter.

~~~systemverilog
  import can_vip_pkg::*;
  import can_responder_pkg::*;
  task automatic example(can_fd_source node);
    can_mailbox_seq batch=new();
    can_fd_item tx=new();
    rx_rule_t rule='0;
    rule.id_value='h100; rule.id_mask='h700;
    rule.meta_mask=5'b00100; rule.deliver=1;
    tx.identifier='h245; tx.dlc=1; tx.brs=1;
    tx.payload='{8'h81}; tx.listen_idle=1; tx.follow_winner=1; tx.retries=2;
    tx.filter_rules='{rule};
    batch.pending='{tx};
    batch.start(node.sequencer);
  endtask
~~~


Runtime qualification remains NOT_RUN.

## RTR receive classification

See [Keep CAN receive classification active during RTR exchanges](rtr_filters.md). Runtime qualification remains NOT_RUN.
