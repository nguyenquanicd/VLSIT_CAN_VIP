# RTR reply arbitration priority

Set `rtr_priority_order=1` on a mixed-mode CAN responder with a positive RTR queue capacity. At each dispatch it selects the pending reply whose identifier and format have the highest CAN arbitration priority. Standard and extended replies with the same base identifier follow their wire ordering. Equal arbitration fields retain arrival order. The default remains FIFO.

The selected reply stays in the queue and occupies capacity until its transmit and retry sequence ends. New remote requests can be observed and queued during that sequence. They become eligible at the next dispatch. Selection changes local ordering only. Transport still uses the resolved bus, where another node may win arbitration.

Rule snapshots, request tickets, overflow counters and completion notifications retain their existing behavior. The controller mailbox and responder use the same arbitration key. The example installs matching standard and extended RTR rules with the same 11-bit base identifier.


~~~systemverilog

  import can_vip_pkg::*;
  logic clk,rst_n,rx;
  wire tx;
  can_responder_if node(clk,rst_n,rx,tx);
  task automatic configure();
    node.mixed_fd_rx=1;
    node.rx_nominal_ticks=16;
    node.rx_data_ticks=4;
    node.rtr_capacity=8;
    node.rtr_priority_order=1;
    if(!node.set_rtr_reply(11'h245,0,2,'{8'h12,8'h34}) ||
       !node.set_rtr_reply({11'h245,18'h1},1,2,'{8'h56,8'h78}))
      $fatal(1,"Invalid RTR reply rules");
  endtask

~~~


Runtime qualification remains NOT_RUN.
