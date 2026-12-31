# CAN FD tick timing

Configure the mixed-rate node and the passive monitor independently before starting traffic. Connect both to the same resolved bus and use the same reference frequency for the example. These settings control integer tick timing. For physical delays on the node see [real-time sampling](serial_timing.md).

* sample_percent sets the nominal point. data_sample_percent accepts 1 through 99 or zero to inherit the nominal percentage. The tick offset is the integer part of period times percentage divided by 100. The timing-aware transmitter uses the data point for switched payload bits. Classical frames, remote requests and FD without BRS stay nominal.
* The BRS decision is sampled at the nominal point. A recessive BRS switches the remaining interval to the data phase. The CRC delimiter starts at the data rate and uses nominal timing after its sample. These two transitions each use a single sample.
* On the node sjw bounds nominal receive correction. data_sjw_ticks defaults to all ones to inherit sjw. Set zero to disable data phase correction. On can_cfg nominal_sjw_ticks and data_sjw_ticks default to zero for fixed passive timing. Set both explicitly to track small shifts. Choose corrections that fit both segments of the configured bit.
* For periods above two ticks a recessive-to-dominant edge can extend the interval before sampling or shorten the remaining interval after sampling. The passive decoder reports accumulated corrections in late_ticks and early_ticks on each can_transfer. It requires three nominal bit periods of recessive samples between completed frames and a new SOF. The initial decoder state assumes an idle bus.

The example selects nominal tick 16 of 20 and data tick 6 of 8, counting from tick zero. The two maximum corrections are two ticks and one tick respectively.

~~~systemverilog
  import can_vip_pkg::*;
  function automatic void configure_timing(can_cfg cfg,virtual can_responder_if node);
    cfg.nominal_ticks=20; cfg.data_ticks=8;
    cfg.sample_percent=80; cfg.data_sample_percent=75;
    cfg.nominal_sjw_ticks=2; cfg.data_sjw_ticks=1;
    node.rx_nominal_ticks=20; node.rx_data_ticks=8;
    node.sample_percent=80; node.data_sample_percent=75;
    node.sjw=2; node.data_sjw_ticks=1;
    node.nominal_ns=0; node.data_ns=0;
  endfunction
~~~


Runtime qualification remains NOT_RUN.
