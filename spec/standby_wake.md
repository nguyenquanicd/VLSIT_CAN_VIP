# CAN and CAN FD standby wake-up

`can_standby_link` sits between a CAN controller or VIP endpoint and a resolved digital bus. Use a pull-up for recessive and one open-drain assignment per node. In Normal mode, low TXD requests dominant drive and RXD tracks the resolved bus. Assert `standby` to release the bus and arm wake detection. The node stays in Standby until the bench or controller deasserts the pin. `NORMAL_START_TICKS` optionally delays receiver and transmitter enable after the mode change. RXD is recessive during that delay.

~~~systemverilog
tri1 bus;
wire rxd, drive_dominant, normal_ready, wake_detected, wake_pulse, txd_timed_out;
assign bus = drive_dominant ? 1'b0 : 1'bz;

can_standby_link #(
  .DOMINANT_TICKS(10), .RECESSIVE_TICKS(10), .RX_FILTER_TICKS(10),
  .WINDOW_TICKS(30_000), .NORMAL_START_TICKS(250),
  .TXD_DOMINANT_LIMIT(30_000)
) phy (
  .clk(ref_clk), .rst_n(rst_n), .standby(standby), .txd(controller_tx),
  .bus_rx(bus), .rxd(rxd), .drive_dominant(drive_dominant),
  .normal_ready(normal_ready), .wake_detected(wake_detected),
  .wake_pulse(wake_pulse), .txd_timed_out(txd_timed_out)
);
~~~

Use the resolved bus for `bus_rx` and route `rxd` to the local endpoint's RX input. The example uses a 100 ns reference period, giving a 1 µs sample filter, a 3 ms wake window, a 25 µs startup delay and a 3 ms TXD timeout. Select thresholds from the part's timing configuration. Samples are taken on rising reference edges and can quantize a transition by one period. Keep mode transitions stable through a reference edge and drive timed stimuli away from that edge.

## Wake detection and observation

The default pattern requires qualified dominant, recessive and dominant phases in that order. `DOMINANT_TICKS` and `RECESSIVE_TICKS` specify the respective numbers of consecutive samples. Short runs during the pattern are ignored as phase changes. An unknown bus sample drops any incomplete pattern. A nonzero `WINDOW_TICKS` limits the total sample span from the first dominant sample through the final qualifying sample, inclusive. Expiry resets progress and requires a fresh qualified dominant run. Zero selects a profile without a pattern timeout. `SINGLE_DOMINANT_WAKE` selects basic wake filtering without the recessive and second dominant phases.

Upon qualification, `wake_pulse` asserts for one sample period and `wake_detected` stays set until reset or until Standby is sampled inactive. RXD goes dominant when the pattern qualifies. Further known levels reach RXD after `RX_FILTER_TICKS` consecutive samples. This filters bus activity independently of the packet decoder, so the same link works with Classical CAN and CAN FD. Instantiate `can_wake_monitor` alone to passively observe a resolved bus and an external node's standby state. Its `standby_rxd` output is the digital prediction for the low-power receiver.

## TXD dominant timeout

Set a nonzero `TXD_DOMINANT_LIMIT` to release the bus after that many consecutive dominant TXD samples in Normal mode. The local drive remains disabled until TXD is sampled recessive, Normal mode is exited or reset occurs. `txd_timed_out` exposes the fault. A different node can still hold the bus dominant. A zero limit leaves the dominant timeout disabled.

The link models digital bus levels and timing. Frame-selective wake, electrical characteristics and device-specific power pins remain outside this implementation. Runtime qualification remains NOT_RUN.

[NXP TJA1044 datasheet, Standby, wake-up window and TXD dominant timeout](https://www.nxp.com/docs/en/data-sheet/TJA1044.pdf#page=6)

[TI TCAN1042 datasheet, wake-up pattern profile without a timeout](https://www.ti.com/lit/ds/symlink/tcan1042h.pdf#page=24)

[NXP TJA1042 basic wake filtering](https://docs.nxp.com/bundle/TJA1042/page/topics/standby_mode.html)
