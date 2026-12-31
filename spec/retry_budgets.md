# Per-cause CAN retry budgets

Set `retry_budget.no_ack`, `retry_budget.lost_arbitration` and `retry_budget.bit_error` on a timing-aware CAN transmit item. These are limits on additional attempts admitted after the corresponding failure. Zero suppresses retries for that cause. The existing `retries` value still limits all additional attempts combined. The default per-cause budgets retain the original total-only policy.

Inspect `retry_admissions` for the number of retries admitted per cause. An admitted retry can later end in idle timeout or bus-off before transmitting on the wire. `attempts` still reports transmitted attempts. Confinement counters, optional error flags, observation of the winner and RTR response matching retain their existing processing. A local mailbox preserves the limits and admissions when copying its item.

Direct `fd_retry` calls and the mixed-mode responder's automatic RTR replies use the interface fields `timed_retry_budget` and `timed_retry_admissions`. The interface's `retry_limit` remains the combined cap. The original untimed responder path continues using its existing total retry count.

The example permits retries after arbitration loss or one bit error and stops after an unacknowledged attempt.


~~~systemverilog

  import can_vip_pkg::*;
  task automatic send_with_retry_budget(can_fd_source node);
    can_fd_seq seq=new();
    seq.command.identifier=29'h123;
    seq.command.classical=1;
    seq.command.dlc=2;
    seq.command.payload='{8'h61,8'h42};
    seq.command.retries=4;
    seq.command.retry_budget.no_ack=0;
    seq.command.retry_budget.lost_arbitration=4;
    seq.command.retry_budget.bit_error=1;
    seq.start(node.sequencer);
  endtask

~~~


Runtime qualification remains NOT_RUN.
