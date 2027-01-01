# CAN responder

Classical CAN acknowledging peer, filtered remote replies, retry budget, error counters and CAN FD transmit framing.

## Connection

Compile sim/can_vip.f with UVM. Use can_responder_if on the peer side and connect external pins by name. clk is the reference clock and rst_n is asynchronous active low. The can_responder component in can_vip_pkg is a separate active component. Do not attach another active driver to its outputs. For non-default interface parameters, call serve directly from the testbench instead of using the default-width component.

~~~systemverilog
// In the build phase of an environment that owns a virtual interface named bus
uvm_config_db #(virtual can_responder_if)::set(this,"peer","vif",bus);
peer = can_vip_pkg::can_responder::type_id::create("peer",this);
~~~

Declare peer as can_vip_pkg::can_responder. The enclosing test owns phase objections. In UVM, subscribe to peer.observed. In direct mode, fork bus.serve() once and consume bus.requests directly. Do not use both consumers concurrently.

## Response policy

Use can_responder_pkg::packet for exchanges. The fields data, mask and side are 32-bit queues. Transfer ownership after posting. The default next_reply policy consumes a preloaded bus.replies entry or returns an empty zero-delay packet. Set blocking_reply only when a policy is ready to supply packets before their deadline. Missing data reads as zero. A reset cancels the in-flight task. Legacy queue contents persist by default. Set flush_on_reset to discard stale policy entries.

Wire RX to the resolved bus. fd_send is a separate single-sender task for an idle bus with service stopped. Count is DLC. Supply one data byte per entry. Bit rate changes are quantized to whole clock ticks.

## Limits

Use positive tick counts for fallback. Select timing according to the configured transceiver and simulator precision. See [extension API](extensions.md) for details. No qualification results.

## Companion API

Run fd_send on a separate idle bus with nominal_ticks and data_ticks sized in reference clocks per bit. The Classical CAN responder uses one reference tick per bit.

Use standalone interface tasks only with the corresponding driver quiescent, reset released and an external timeout. Do not run a second service loop on the same pins.


## Extended profile

[CAN FD reception, bit timing, fault states and bus-off recovery](extensions.md). The extended profile documents optional modes beyond the baseline above. Verification is deferred.


## Mixed Classical and FD receive service with timed dominant pulses

See the [profile API and configuration](profiles.md). Runtime qualification is deferred.


## Real-time Classical and FD sampling

See the [advanced mode API and configuration](modes.md). Runtime qualification is deferred.


## CAN FD real-time transmit, SJW, error flags and recovery

See the [combined mode API](combinations.md). Runtime qualification is deferred.


## CAN FD arbitration loss, bit-error reporting and retry

See the [peer and monitor API](peer_modes.md). Runtime qualification is deferred.


## Filtered remote replies and mixed FD receive

In classic mode only filtered remote requests open tickets. Supply the DLC number of bytes. Alternatively select mixed_fd_rx before serve and set rx_nominal_ticks and rx_data_ticks above zero. This runs the mixed classic and FD receive loop under the responder reset guard. Mixed reception opens tickets for admitted Classical remote requests when a matching ticket rule is configured. Do not start another fd_run on the same bus.

Set bus.ticket_mode before starting serve. The default is FIFO. When ticket mode is enabled, respond once to each published packet whose needs_reply flag is set. Use the original handle delivered through peer.observed or bus.requests. Keep all published packets read-only. A missing reply waits until reset. A response submitted with post cannot resolve a ticket.

~~~systemverilog
// In a subscriber with access to peer and the observed request q
can_responder_pkg::packet r = new();
r.data.push_back(32'h12);
if (q.needs_reply && !peer.reply_to(q,r))
  $warning("Stale or duplicate request");
~~~

reply_to returns zero for a foreign, duplicate, stale or unissued handle. It copies an accepted response before returning. Reset revokes outstanding tickets and their answers even when legacy queues persist. Direct interfaces provide the same reply_to function.

### Reset and ownership

Each observation is a packet snapshot with a monotonically increasing ticket and the current reset epoch. The UVM post method copies its argument. Configure flush_on_reset before service to discard pending requests and queued responses at an asserted reset during service. This includes any keyed policies, AXI read replies, UART mirror or USB endpoint queues present in this interface. Configuration tables and mapped storage remain separate. The default retains queued traffic. Direct users can call discard_queued while service is quiescent. Runtime qualification remains deferred.


## CAN FD source and bit-rate transitions

See [timing, ownership and UVM example](serial_timing.md).

## Arbitration handoff

See [winner reception, ACK, retry and transmit completion](arbitration.md).

## Fault confinement

See [CAN fault confinement and recovery](confinement.md) for sampled error flags, retry timing, counter snapshots and can_fd_recover_seq.

## Mixed CAN operation

See [Classical transmission and listening windows](listening.md) for data and remote frames, receive-only commands and optional reception while waiting to transmit.

## Mixed-bus remote replies

See [automatic RTR replies](mixed_rtr.md) for per-ID, format and DLC rules on a mixed CAN receiver.

## Ordered receive filters

See [Filter CAN listen windows with ordered masked receive rules](receive_filters.md). Runtime qualification remains NOT_RUN.

## Mixed CAN RTR reply tickets

See [Ticketed Classical RTR replies on a mixed CAN bus](mixed_rtr_tickets.md). Runtime qualification remains NOT_RUN.
