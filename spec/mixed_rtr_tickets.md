# Ticketed Classical RTR replies on a mixed CAN bus

Enable mixed_fd_rx, ticket_mode and a positive rtr_capacity. Use set_rtr_ticket with an exact identifier, IDE and raw DLC to reserve a ticket rule. Use set_rtr_reply for an automatic reply at other keys. The two APIs replace the rule at the selected key. The UVM responder exposes both methods.

An admitted ticket appears in requests with needs_reply set. Call reply_to with the observed handle and a response packet containing min(DLC, 8) known bytes. The interface snapshots the accepted response and uses the identifier, IDE and raw DLC decoded on the wire. A nonzero response code declines the ticket. Set delay_cycles to zero and control response timing by choosing when to answer. Other frames and capacity overflows publish observations without tickets.

```systemverilog
import can_responder_pkg::*;

task automatic answer_remote(virtual can_responder_if node);
  packet request_handle, reply;
  forever begin
    node.requests.get(request_handle);
    if(request_handle.needs_reply) begin
      reply=new();
      repeat(request_handle.count > 8 ? 8 : request_handle.count)
        reply.data.push_back(8'h5a);
      if(!node.reply_to(request_handle,reply))
        $error("CAN RTR ticket expired or reply was invalid");
    end
  end
endtask
```

Waiting for a testbench reply does not pause the mixed receiver. An accepted response becomes eligible for the existing transmit queue and arbitration or FIFO policy at the next dispatch. One dispatcher owns the bus for reception, ACK and replies. The capacity includes unanswered tickets, ready replies and the active transmission. Reset and bus-off invalidate unanswered work. Terminal transmission results use rtr_finished and the original request ticket.

CAN FD data traffic remains observable and acknowledged. Classical remote frames only select ticket rules. See [Bosch M_CAN, transmit buffer element](https://www.bosch-semiconductors.com/media/ip_modules/pdf_2/m_can/mcan_users_manual_v331.pdf#page=58).

Runtime qualification remains NOT_RUN.
