# Passive CAN error spacing

Set `can_cfg.monitor_error_spacing` before building the passive monitor. On a sampled dominant stuff violation or a dominant bit in a fixed recessive field at the nominal rate, the decoder publishes the interrupted frame as malformed and enters error-spacing observation. For CAN FD, this includes fixed recessive fields after switching back to nominal timing.

The monitor counts the next run of eight recessive nominal samples as an error delimiter. A dominant eighth sample can start overload observation on the following bit when `monitor_overload` is also enabled. After a complete delimiter the monitor applies its existing intermission and early SOF handling, then resumes ordinary frame decoding.

| Monitor counter | Observation |
| --- | --- |
| `error_delimiters` | Complete eight-bit error delimiters after detected violations |
| `error_spacing_malformed` | Interrupted recessive delimiter runs, unknown levels or recovery budget exhaustion |
| `overload_after_error_delimiter` | Overload triggers at the last expected error delimiter bit |

Set `monitor_error_budget` to bound recovery observation, in nominal bits, after the detected violation. The default is 64 bits. Global reset clears the counters. This is an observer of resolved bus levels. A passive error flag can be electrically indistinguishable from ordinary recessive bits, and errors during the fast FD data phase do not trigger this recovery state.

[Bosch CAN 2.0 Part B, overload frame and error delimiter](https://www.circuitstate.com/wp-content/uploads/2023/01/CAN-Bus-Specifications-2.0-Bosch.pdf#page=53)

Runtime qualification remains NOT_RUN.
