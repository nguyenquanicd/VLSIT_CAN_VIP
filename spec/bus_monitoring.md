# CAN Bus Monitoring Mode

Call `set_bus_monitoring(1)` on `can_responder_if` before starting reception, or during idle between calls. It applies to both the continuously serving responder and a `can_fd_source` bound to that interface. Use `set_bus_monitoring(0)` to return to normal services. A running responder resynchronizes after the mode change. The mode survives the VIP's normal reset.

The node continuously drives a recessive value at its physical TX output while monitoring. It can decode Classical CAN data and remote frames and ISO or Bosch-format FD using the configured bit timing. On a valid frame for which the receive path would acknowledge, `local_ack_intent` records the local decision. The observed ACK level remains the resolved bus level. Use another node to supply actual ACKs when traffic requires them.

Error and overload flags are suppressed and no automatic RTR reply is sent. Entering the mode cancels pending RTR responses and their tickets. Receive decode errors remain visible, and the model's receive confinement rules still apply unless restricted mode is also set. Bus-off recovery, when requested, observes the bus without transmitting. A transmit, retry or RTR exchange command returns `BUS_MONITORING` before attempting transmission. The direct retry status is 17.

The passive UVM monitor remains available for independent pin observation. Use a listening UVM sequence on the active node to collect its received frames and local ACK intent without taking ownership of the bus.

[Bosch M_CAN User's Manual §3.1.6](https://www.bosch-semiconductors.com/media/ip_modules/pdf_2/m_can/mcan_users_manual_v331.pdf#page=71)
