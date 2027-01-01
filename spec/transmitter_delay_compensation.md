# CAN FD transmitter delay compensation

Enable transmitter delay compensation (TDC) on the transmit-capable `can_responder_if` before starting traffic. Direct calls to `fd_send` and `fd_retry`, and UVM transfers from `can_fd_source`, use the same setting. Configure positive nominal and data bit periods in ns and sample fractions that leave a nonzero interval on both sides of the primary sample point.

~~~systemverilog
import can_responder_pkg::*;

initial begin
  bus.nominal_ns=1000.0;
  bus.data_ns=125.0;
  if (!bus.configure_tx_tdc(TDC_AUTOMATIC, 55.0, 0.0, 70.0))
    $fatal(1, "Invalid TDC configuration");
end
~~~

- `TDC_AUTOMATIC` measures the falling FDF-to-res edge from TX to RX for each FD transmission with BRS set. The optional filter argument sets a minimum secondary sample-point position. The measurement must resolve by the nominal res sample point.
- `TDC_MANUAL` uses the third argument as the loop delay in ns. Use a measured value when modeling a fixed transceiver path.
- `TDC_DISABLED` is the default. Classical CAN, FD without BRS, arbitration and ACK continue to use primary sample points.

The secondary sample point is the loop delay plus the configured offset in the delayed RX bit. Set that offset within one data bit and keep the sum below six data bits. The time-based model schedules comparisons to 1 ps and supports a loop delay longer than one data bit. It compares the original transmitted bit, including stuffed bits, against delayed RX. A mismatch is acted on at the next primary sample point, using the existing nominal-rate fault path. The transmitter ends compensation at the primary sample point of the first CRC delimiter. It accepts one additional recessive delimiter bit before the nominal ACK slot for FD frames.

For a meaningful timing model, connect TX through the local transceiver or an equivalent testbench path before feeding the resolved result back to RX. A constant direct TX-to-RX connection models zero loop delay. The receive service and passive bus decoder have their own primary timing. TDC requires real-time timing configuration. Tick-only CAN traffic remains available with TDC disabled.

Inspect `tdc_valid`, `tdc_delay_ns`, `tdc_ssp_ns` and `tdc_comparisons` on the interface. UVM source items expose the delay and SSP in picoseconds together with the validity flag, comparison count and configuration status for the last attempt. Missing or out-of-range automatic measurement uses the transmitter bit-error path. Invalid local timing sets `tdc_config_error` before starting the transfer.

Runtime qualification is deferred.

[Bosch M_CAN user manual, transmitter delay compensation](https://www.bosch-semiconductors.com/media/ip_modules/pdf_2/m_can/mcan_users_manual_v331.pdf#page=69)

[Microchip CAN FD reference manual, transmitter delay configuration](https://onlinedocs.microchip.com/oxy/GUID-BA964748-63AC-4D4B-AD5F-E96EAA995DF8-en-US-22/GUID-7D07131B-6085-413D-A85F-35899E920955.html)
