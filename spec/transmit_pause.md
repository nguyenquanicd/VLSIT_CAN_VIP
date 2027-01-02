# CAN Transmit Pause

Set `transmit_pause_enable=1` on `can_responder_if` before starting the timed source or mixed-wire responder. The default is zero. The setting applies to Classical, ISO CAN FD and Bosch non-ISO CAN FD transmissions through that interface, including automatic mixed-bus RTR replies. UVM uses the same setting on its virtual interface.

After a successful local transmission, the node completes intermission and waits for two nominal bit times of bus idle before starting another frame. A peer can start a frame during the pause. The integrated idle search decodes it and follows the existing ACK policy. Successful reception releases the pause and permits transmission after the received frame's normal intermission. An ACK miss, arbitration loss or transmit error does not start a new pause. Overload handling remains governed by `overload_enabled`. The eight-bit error-passive transmit suspend starts at the same boundary and still applies after a successful local transmission if the node remains error-passive.

`fd_retry` uses its existing `idle_limit` during admission. An immediate repeat call to `fd_send` uses its optional `pause_search_limit` when a pause is pending. The packed `can_if` transfers have their existing fixed idle search. Keep the receive service active while driving a continuous bus if every intervening SOF must be captured. If traffic passes while the source is idle and unowned, the next call qualifies bus idle again before driving. Reset clears the pending pause and preserves the configuration.

Protocol reference is the [Infineon M_TTCAN Transmit Pause description](https://documentation.infineon.com/psoccontrolc3/docs/dhc1732124148496) and Bosch M_CAN `CCCR.TXP`. Runtime qualification remains `NOT_RUN`.
