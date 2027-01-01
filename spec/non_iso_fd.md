# Bosch non-ISO CAN FD

Set `non_iso_fd` on each active `can_responder_if` before traffic. The setting applies to the responder and to a CAN FD UVM driver bound to that interface, including retransmission and reception after arbitration loss. Set `monitor_non_iso_fd` on the separate passive `can_cfg`. Change the format only while the bus and the VIP services are idle. ISO CAN FD remains the default.

This mode follows the Bosch pre-ISO wire format. FD CRC17 or CRC21 starts from zero and covers the dynamically stuffed wire bits through the payload. The CRC field begins with a fixed complement bit and inserts another fixed complement after each four CRC bits. The mode omits the ISO stuff-count and parity field. Bit-rate switching, ESI, ACK, arbitration and error confinement still use the existing paths. Classical CAN framing is unchanged.

A responder's FD packet sets `meta[5]` for this configured format. The monitor sets `non_iso_fd` and reports the observed dynamic `stuff_count`; `stuff_code` remains zero because no count field was present on the wire. Use a consistent FD format for every participating node and monitor on the test bus.

[Bosch CAN FD protocol specification, April 2012, CRC and coding sections](https://pranav083.github.io/images/CAN_and_Debugging_Guide/can_fd_spec.pdf)
