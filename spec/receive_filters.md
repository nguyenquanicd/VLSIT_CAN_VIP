# Ordered receive filters

Put one or more can_responder_pkg::rx_rule_t entries in filter_rules on a timing-aware listen item. A nonempty list takes precedence over the single filter_enabled rule. Use listen_count to specify the required number of delivered frames. A mailbox sequence can schedule this item between transmit groups. Direct seek_bus callers can supply the same list on rx_filter.rules.

Each rule has ID, metadata and DLC values and masks. Set a mask bit to compare the corresponding field bit. The first matching rule decides whether to deliver the frame. A clear deliver bit rejects it. Traffic with no matching rule or decode errors does not count toward listen_count. The decoder, error handling and ACK policy still process the bus independently of acceptance.

Inspect background for all observed frames and accepted_indices for delivered entries. The filter_rule field gives the zero-based first match even for an excluded frame. It is minus one for unmatched traffic, invalid frames and the legacy single-rule path. Result objects keep the frame order. Use the normal receive timeout when too few frames pass the filter.

The example ignores standard ID 341h and accepts the remaining standard IDs from 340h through 34Fh. The IDE mask excludes extended frames. Configure nominal and data timing before starting the sequence.

~~~systemverilog
  import can_vip_pkg::*;
  import can_responder_pkg::*;
  task automatic example(can_fd_source node);
    can_fd_listen_seq seq=new();
    rx_rule_t reject_one,accept_range;
    reject_one='0; reject_one.id_value='h341; reject_one.id_mask='1;
    reject_one.meta_mask=5'b00100;
    accept_range=reject_one; accept_range.id_value='h340; accept_range.id_mask='h7f0;
    accept_range.deliver=1;
    seq.command.filter_rules='{reject_one,accept_range};
    seq.command.listen_count=3;
    seq.start(node.sequencer);
  endtask
~~~


Runtime qualification remains NOT_RUN.

## Receive filters during transmission

See [Classify CAN arbitration winners and background frames during transmission](transmit_receive_filters.md). Runtime qualification remains NOT_RUN.

## RTR receive classification

See [Keep CAN receive classification active during RTR exchanges](rtr_filters.md). Runtime qualification remains NOT_RUN.
