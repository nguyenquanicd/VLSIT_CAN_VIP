# Automatic Classical replies on a mixed CAN bus

Set mixed_fd_rx and a positive rtr_capacity before serve(). The default capacity of zero preserves receive-only mixed operation. The original Classical-only responder still uses filter_mask, filter_id and the external reply policy. Connect rx to the resolved bus including the node's own tx.

```systemverilog
  logic clk,rst_n,rx;
  wire tx;
  can_responder_if node(clk,rst_n,rx,tx);
  initial begin
    node.mixed_fd_rx=1;
    node.rx_nominal_ticks=16;
    node.rx_data_ticks=4;
    node.rtr_capacity=8;
    node.rtr_search_limit=256;
    if(!node.set_rtr_reply(11'h245,0,4,'{8'h12,8'h34,8'h56,8'h78}))
      $fatal(1,"Invalid standard response");
    if(!node.set_rtr_reply(29'h245,1,2,'{8'hde,8'had}))
      $fatal(1,"Invalid extended response");
    node.serve();
  end
```

## Selection and ownership

set_rtr_reply(identifier,ide,dlc,payload) installs or replaces an exact rule. The payload is a queue of known eight-bit values. Standard and extended identifiers with the same numeric value have separate rules. Match the raw four-bit DLC, with eight payload bytes for DLC 9 through 15. Invalid arguments return false without changing the previous rule. remove_rtr_reply(identifier,ide,dlc) returns false for absent rules. The UVM can_responder exposes both calls after build.

Only successfully decoded Classical remote frames can select a rule. FD and Classical data frames still participate in ACK and observation. Each match snapshots the current payload and request ticket. Rule updates affect subsequent requests. The node drives a Classical data frame with the same identifier, IDE and raw DLC. The mixed responder owns the transmitter. Keep other transmit drivers disconnected.

## Arbitration and limits

The interface enables reception and ACK during idle searches and after losing arbitration. A matching request seen in either path enters the same FIFO. This avoids a second transmitter or recursive response during decoding. Normal retry_limit, defer_bits, error confinement and sampling settings apply. rtr_search_limit bounds nominal search samples per attempt. Frame processing is outside that budget.

rtr_capacity includes the active reply. When full, the newest matching request is still observed and counted in rtr_overflow but gets no automatic reply. rtr_matches includes overflow. Reset cancels outstanding work, retains rules and preserves counters. Bus-off cancels queued replies when the dispatcher encounters it.

After each attempted reply, rtr_finished signals an update to last_rtr_ticket and last_rtr_status. Correlate the ticket with the observed request. Status follows fd_retry, with zero for an acknowledged send. rtr_sent and rtr_failed count terminal results. rtr_cancelled counts discarded queued work. No additional receive packet is fabricated for local completion.

For the requester see [filtered reception and remote requests](acceptance.md). Runtime qualification remains NOT_RUN.

## RTR reply arbitration priority

See [Schedule pending CAN RTR replies by optional arbitration priority](rtr_priority.md). Runtime qualification remains NOT_RUN.

## Per-cause CAN retry budgets

See [Budget CAN timing-aware retries separately by failure cause](retry_budgets.md). Runtime qualification remains NOT_RUN.

## Mixed CAN RTR reply tickets

See [Ticketed Classical RTR replies on a mixed CAN bus](mixed_rtr_tickets.md). Runtime qualification remains NOT_RUN.
