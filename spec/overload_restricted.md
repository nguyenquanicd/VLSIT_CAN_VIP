# CAN overload frames and restricted operation

These options use the timed CAN controller and mixed-frame receiver. They apply to Classical CAN and CAN FD traffic and work with nominal tick or real-time nominal timing. The overload flag and delimiter always use the nominal rate.

## Overload frames

Set `overload_enabled` on `can_responder_if` before starting the node. Call `request_overload(1)` or `request_overload(2)` after reset and before the end of a valid reception to queue a receiver-requested overload. The request starts on the first expected intermission bit. The node also reacts to a dominant first or second intermission bit, a dominant last EOF bit seen as a receiver, and a dominant last error or overload delimiter bit. In these cases the overload flag begins on the next bit.

Each flag drives six dominant bits. Release the bus, wait for the first recessive bit in the superposed flags, then sample seven more recessive delimiter bits. The node sends at most two flags before the next data or remote frame. It keeps a sampled dominant third intermission bit for the next frame decoder as SOF. `overload_budget` bounds nominal flag and delimiter sampling in one gap. On malformed or exhausted spacing the node releases TX and requires an idle run before decoding a new frame.

Use `overload_sent`, `overload_reactive` and `overload_timeouts` to inspect the active node. An ordinary overload trigger leaves TEC and REC unchanged. Bit errors in the transmitted overload flag and excessive dominant runs use the existing fault-confinement penalties. On a passive UVM agent set `can_cfg.monitor_overload` to observe flags and delimiters after a decoded valid EOF and distinguish an early SOF. Read `overload_frames` and `overload_malformed` on that monitor. Set `monitor_error_spacing` as well to observe [error-delimiter-triggered overloads](passive_error_spacing.md) after a detected nominal-rate violation.

## Restricted operation

Call `set_restricted_operation(1)` before traffic or between transactions on an idle bus. The receiver waits for 11 consecutive recessive nominal bits to synchronize on entry and after an error or overload condition. The mixed-frame receiver continues decoding and can ACK valid Classical data, Classical remote, and FD frames. The transmit service returns `can_fd_item::RESTRICTED` for data or remote transmit requests. Automatic RTR replies, active and passive error flags, and overload flags are suppressed. Normal frame and fault events do not update TEC or REC in this mode. Disable the mode on an idle bus with `set_restricted_operation(0)`.

Enable the mode on a receive-capable responder, or use a CAN FD source listen sequence with ACK enabled. The restricted-mode setting does not turn a passive monitor into a bus driver.

Runtime qualification is deferred.

[Bosch CAN 2.0 Part B, overload and interframe spacing](https://ptacts.uspto.gov/ptacts/public-informations/petitions/1513935/download-documents?artifactId=Ds9KdCdqg6fsTsvFP9IYLRq7ENGrtOCQ12F2-agfmbxgf92MpnmdF4o#page=53)

[Bosch M_CAN user manual, restricted operation mode](https://www.bosch-semiconductors.com/media/ip_modules/pdf_2/m_can/mcan_users_manual_v331.pdf#page=71)
