# CAN transmit mailboxes

Run can_mailbox_seq on the timing-aware can_fd_source sequencer. Populate pending with can_fd_item handles. The sequence clones all entries before requesting a lock. Reusing a template gives each request separate results. A null entry is fatal. Use valid frames as described in [mixed node operation](listening.md). The driver validates each request when issued.

With priority_order enabled, contiguous transmit requests are sorted by unsigned arbitration fields. Compare the 11-bit base first, then RTR or SRR, IDE, extended identifier and final RTR or RRS. Standard data precedes standard remote and then extended frames with the same base. Equal fields keep FIFO order. Local ordering does not resolve incompatible simultaneous data frames with identical arbitration fields from different physical nodes.

* Set priority_order to zero for FIFO. Listen and recovery-only commands always preserve their position and separate independently sorted groups. An RTR request and its optional response window execute together. Driver retries finish before another mailbox is selected. Set known_idle only if valid at actual dispatch time.
* exclusive defaults to one and locks the local sequencer for the batch. External nodes can still win [wire arbitration](arbitration.md). Set exclusive to zero to allow other local sequences between items.
* completed[k] is the returned snapshot for pending[order[k]], including counters, winners and background frames. failed lists original indices with results other than ACKED, RTR_RESPONSE, LISTEN_DONE or RECOVERED. This includes NOT_BUS_OFF for an unnecessary recovery. unissued lists remaining indices in dispatch order.
* stop_on_error defaults to one. Clear it to continue after ordinary failures. Reset abort and watchdog always end the batch and release the lock.

The example schedules indices 2, 1, 0 and 3 if no abort occurs. Configure timing and connect the resolved bus before starting.

~~~systemverilog
  import can_vip_pkg::*;
  task automatic example(can_fd_source node);
    can_mailbox_seq batch=new();
    can_fd_item ext=new("extended_fd");
    can_fd_item remote=new("remote");
    can_fd_item base=new("base");
    can_fd_item listen=new("listen");
    ext.ide=1; ext.identifier={11'h245,18'h33}; ext.brs=1;
    ext.dlc=1; ext.payload='{8'h81}; ext.follow_winner=1;
    remote.classical=1; remote.rtr=1; remote.identifier='h245;
    remote.dlc=1; remote.wait_response=1;
    base.classical=1; base.identifier='h245; base.dlc=1;
    base.payload='{8'h35};
    listen.listen_count=1; listen.ack_idle=0;
    batch.pending='{ext,remote,base,listen};
    batch.stop_on_error=0;
    batch.start(node.sequencer);
  endtask
~~~

Runtime qualification remains NOT_RUN.

## Ordered receive filters

See [Filter CAN listen windows with ordered masked receive rules](receive_filters.md). Runtime qualification remains NOT_RUN.

## Receive filters during transmission

See [Classify CAN arbitration winners and background frames during transmission](transmit_receive_filters.md). Runtime qualification remains NOT_RUN.

## RTR reply arbitration priority

See [Schedule pending CAN RTR replies by optional arbitration priority](rtr_priority.md). Runtime qualification remains NOT_RUN.

## Per-cause CAN retry budgets

See [Budget CAN timing-aware retries separately by failure cause](retry_budgets.md). Runtime qualification remains NOT_RUN.
