# CAN block API

Classical CAN base and extended identifiers, data and remote frames, DLC 0–8, CRC-15, stuffing, arbitration loss and ACK, Classical CAN receive with de-stuffing, CRC and delimiter checks. Reference profile — Bosch CAN 2.0 Part B.

Create a can_seq and assign transaction = can_item::type_id::create("request") on that sequence. Set transaction.extended_mode to 1. Fill transaction.words and optional masks using push_back before starting on the active sequencer. Each entry is a 32-bit four-state value. Set the scalar options explicitly as needed. These options are independent of the original single-request fields.

One byte per entry. DLC must equal queue length except for remote frames, which require an empty queue. Set extended_id for 29-bit arbitration. RX must sense the resolved bus. The first response is the ACK slot.

| Transaction field | Initial value |
|---|---|
| opt_identifier | 0 |
| opt_extended_id | 0 |
| opt_remote_frame | 0 |
| opt_dlc | 1 |

Status 0 indicates task completion, 1 rejects an invalid option or length, 2 reports a bus or frame error, 3 reports busy or arbitration loss, and 4 reports reset or watchdog expiry. Inspect responses and words after the sequence finishes. A partial result following reset is invalid. Increase cfg.max_cycles for long transfers.

The initial single-role scope is extended below. This is an unqualified source extension. Pin samples are available through monitor.samples. They do not constitute a protocol decoder or compliance evidence.


## Frame capture

Set transaction.capture to 1. It takes priority over extended_mode. Start before SOF with a recessive bus. The receiver stays recessive and never acknowledges. Words hold bytes. Responses contain IDE at bit 30, RTR at bit 29 and identifier in bits 28:0, followed by DLC and the observed ACK slot.


## Updated scope

Active Classical CAN ACK, retries, remote replies and FD frame transmitter. Run fd_send on a separate idle bus with nominal_ticks and data_ticks sized in reference clocks per bit. The Classical CAN responder uses one reference tick per bit.

Use positive tick counts for fallback. Select timing according to the configured transceiver and simulator precision. See [responder usage](responder.md).


## Extended profile

[CAN FD reception, bit timing, fault states and bus-off recovery](extensions.md). The extended profile documents optional modes beyond the baseline above. Verification is deferred.


## Mixed Classical and FD receive service with timed dominant pulses

See the [profile API and configuration](profiles.md). Runtime qualification is deferred.


## Real-time Classical and FD sampling

See the [advanced mode API and configuration](modes.md). Runtime qualification is deferred.


## CAN FD real-time transmit, SJW, error flags and recovery

See the [combined mode API](combinations.md). Runtime qualification is deferred.


## CAN FD arbitration loss, bit-error reporting and retry

See the [peer and monitor API](peer_modes.md). Runtime qualification is deferred.
