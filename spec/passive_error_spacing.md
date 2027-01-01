# Passive CAN error spacing

Set `can_cfg.monitor_error_spacing` before building the passive monitor. On a sampled dominant stuff violation or a dominant bit in a fixed recessive field at the configured sample point, the decoder publishes the interrupted frame as malformed and enters error-spacing observation. For CAN FD with BRS, a dominant dynamic stuff violation, a dominant fixed stuff violation in the CRC sequence, or a dominant CRC delimiter can trigger recovery while the decoder is still on the data-rate timing. The resolved bus is then observed at reference-tick granularity. The dominant-to-recessive edge after the error flag anchors the nominal sample point. If the bus goes dominant before that sample, the monitor waits for the next rising edge within the same recovery budget.

The monitor counts the next run of eight recessive nominal samples as an error delimiter. A dominant eighth sample can start overload observation on the following bit when `monitor_overload` is also enabled. After a complete delimiter the monitor applies its existing intermission and early SOF handling, then resumes ordinary frame decoding.

| Monitor counter | Observation |
| --- | --- |
| `error_delimiters` | Complete eight-bit error delimiters after detected violations |
| `fast_error_reacquisitions` | Complete eight-bit nominal error delimiters recovered after fast-phase violations |
| `error_spacing_malformed` | Interrupted recessive delimiter runs, unknown levels or recovery budget exhaustion |
| `overload_after_error_delimiter` | Overload triggers at the last expected error delimiter bit |

Set `monitor_error_budget` to bound recovery observation, in nominal bits, after the detected violation. For a fast-phase violation, this budget also covers the wait for a timing edge. The default is 64 bits. Global reset clears the counters. This is an observer of resolved bus levels. A passive error flag can be electrically indistinguishable from ordinary recessive bits. Recovery from the fast phase requires a sampled dominant violation and an observable dominant-to-recessive transition.

[Bosch CAN 2.0 Part B, overload frame and error delimiter](https://www.circuitstate.com/wp-content/uploads/2023/01/CAN-Bus-Specifications-2.0-Bosch.pdf#page=53)

[Bosch M_CAN User Manual, CAN FD bit timing](https://www.bosch-semiconductors.com/media/ip_modules/pdf_2/m_can/mcan_users_manual_v331.pdf#page=69)

Runtime qualification remains NOT_RUN.
