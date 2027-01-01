# CAN selective wake-up frames

`can_selective_wake_if` adds a Classical CAN wake-up frame filter to the passive CAN monitor. Connect the monitor's `can_if.rx` directly to the resolved bus. Assign the selective wake interface to `can_cfg.selective_wake` and configure the monitor's nominal and data rates to match the bus. Give the interface to one monitor only. It never drives the bus or supplies ACK. A separate active node can provide an ACK when the sender expects one.

Configure the interface with Standby low, then assert Standby to arm it. A frame must start while armed. Hold mode changes through a monitor reference-clock edge. The filter confirms a matching frame after CRC and the recessive CRC delimiter. It excludes the ACK, EOF and intermission from the wake decision.

| Filter | Acceptance |
| --- | --- |
| ID only | Configured 11-bit or 29-bit format and all nonmasked identifier bits. Data and remote frames may wake the node. |
| ID, DLC and data | The same ID and format match, a data frame, exact DLC from 0 to 8, and a set bit in both payload and data mask at the same position. DLC 0 requires only the format, identifier and length match. |

A 1 in the identifier mask ignores that bit. In the byte mask, bits 63:56 apply to the last wire byte, bits 55:48 to the preceding byte, and so on. For DLC 2, the two bytes use mask bits 55:48 and 63:56 in wire order.

~~~systemverilog
can_selective_wake_if wake_filter(standby);

// In bench setup, with standby driven low:
if(!wake_filter.configure(0,29'h321,29'h0,1,4'd2,64'h8000_0000_0000_0000))
  $fatal(1,"Invalid CAN selective wake configuration");
cfg.vif=bus_tap;
cfg.selective_wake=wake_filter;
~~~

This example accepts ID 321h with DLC 2 when bit 7 of the second byte is set. The filter sets `wake_detected` on a match. Reset or a sampled exit from Standby clears the indication and re-arms the filter for the next Standby session. `last_classical_valid` reports the validity of the latest classified Classical frame. It is independent of its ID or data mask match.

## Wake on frame errors

A decode error before the end of the CRC delimiter increments `frame_errors` once for that attempt. A valid Classical frame decreases the count by one, down to zero, even when it does not match the filter. The 32nd net error sets `wake_detected` and `wake_by_error` if a wake has not already been reported. By default CAN FD frames are ignored. Set `fd_tolerant=0` in the configuration call to count a detected FD format as one error. A nonzero `silence` argument clears the error count after that many consecutive recessive reference samples. The wake indication remains latched.

## Standby link integration

Use `can_standby_link` with `PATTERN_WAKE_ENABLE=0` for a node with selective wake configured. This keeps normal bus drive, startup timing and TXD timeout available. In a combined bench, use `bus_tap.rx` for the raw bus monitor and drive the local controller RX from the link's RXD in Normal mode. While in Standby, drive the local RX pin low from `wake_filter.wake_detected` to model a latched wake interrupt. For a separate predicted interrupt, use the filter output directly.

The filter models the digital partial-networking wake decision, error count and FD tolerance. It uses bench configuration in place of a transceiver SPI register interface. Runtime qualification remains NOT_RUN.

[NXP TJA1445 datasheet, sections 7.3.2.2 and 7.4](https://www.nxp.com/docs/en/data-sheet/TJA1445.pdf#page=17)
