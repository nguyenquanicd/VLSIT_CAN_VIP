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

Use can_responder_pkg::packet for exchanges. The fields data, mask and side are 32-bit queues. Transfer ownership after posting. The default next_reply policy consumes a preloaded bus.replies entry or returns an empty zero-delay packet. Set blocking_reply only when a policy is ready to supply packets before their deadline. Missing data reads as zero. A reset cancels the in-flight task. Queue contents persist across reset so the testbench must remove stale policy entries before deassertion.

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
