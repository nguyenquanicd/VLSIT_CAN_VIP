# CAN FD Protocol Exception

The ISO CAN FD receive path examines the destuffed `res` bit immediately after a recessive FDF bit. With `protocol_exception_enable=1` (the default), a recessive `res` produces receive status `CAN_FD_PROTOCOL_EXCEPTION` (18). The node releases TX, leaves TEC and REC unchanged, and waits for 11 consecutive recessive nominal bit intervals before resuming. Dominant activity between nominal samples resets integration. The exception header is available as a diagnostic packet without payload or ACK intent.

Set `protocol_exception_enable=0` for the form-error policy. The receiver reports status 4 in the nominal control field and applies the existing receive error-confinement rules. When `auto_error_flags` is enabled, the automatic responder or listen service uses the existing error flag policy. The Bosch non-ISO FD profile uses the form-error path for a recessive `res`.

The active interface exposes `protocol_exception_events`, `protocol_exception_integrating`, and `protocol_exception_idle_bits`. The passive UVM monitor defaults to the integration policy and offers `monitor_protocol_exception_enable` for the form-error policy. Its observation carries `protocol_exception` for an ISO exception and marks the form-error variant malformed. An enabled protocol exception is a diagnostic observation and does not contribute valid-frame coverage.

See [Bosch M_CAN CAN FD operation](https://www.bosch-semiconductors.com/media/ip_modules/pdf_2/m_can/mcan_users_manual_v331.pdf#page=68) and the [CTU CAN FD discussion of protocol exceptions and bus integration](https://canbus.pages.fel.cvut.cz/ctucanfd_ip_core/doc/Datasheet.pdf#page=18).

## FD-tolerant Classical node

Set `fd_tolerant_classical=1` before starting the responder or source. The node transmits Classical data and remote frames, and the send path rejects FD transmit items. The same profile handles Classical reception, ACKs and configured RTR responses through the existing mixed-wire decoder.

With Protocol Exception handling enabled, a recessive FDF at the base or extended header position triggers integration before `res` or BRS can be sampled as control bits. TX remains recessive during integration, including when the header was observed after local arbitration loss or during an idle search. TEC and REC are preserved. The node resumes Classical operation after 11 consecutive recessive nominal bit intervals. Select `monitor_fd_tolerant_classical` on the passive monitor to observe this interpretation.

See [ISO 11898-1:2015 §10.4.2.4](https://previewnorm.com/iso/ISO%2011898-1-2015%20PDF.pdf#page=39) and [CTU CAN FD node profiles](https://canbus.pages.fel.cvut.cz/ctucanfd_ip_core/doc/Datasheet.pdf#page=18).
