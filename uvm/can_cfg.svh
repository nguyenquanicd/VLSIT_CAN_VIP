class can_cfg extends uvm_object;
  `uvm_object_utils(can_cfg)
  virtual can_if vif;
  virtual can_selective_wake_if selective_wake;
  uvm_active_passive_enum mode=UVM_PASSIVE;
  int unsigned max_cycles=200000;
  int unsigned nominal_ticks=1,data_ticks=1,sample_percent=75;
  int unsigned data_sample_percent=0,nominal_sjw_ticks=0,data_sjw_ticks=0;
  function int unsigned sample_tick(input bit fast);
    int unsigned pct;
    pct=(fast && data_sample_percent)?data_sample_percent:sample_percent;
    return 64'(fast?data_ticks:nominal_ticks)*pct/100;
  endfunction
  int unsigned drain_time_ns=0,decode_limit=200000;
  bit trace_en=0,en_monitor_ap=1,en_cov=1;
  bit monitor_overload,monitor_non_iso_fd;
  bit monitor_protocol_exception_enable=1;
  bit monitor_fd_tolerant_classical;
  bit monitor_error_spacing;
  int unsigned monitor_error_budget=64;
  virtual function void validate();
    if(vif==null || !max_cycles || !(mode inside {UVM_ACTIVE,UVM_PASSIVE})
       || nominal_ticks>32'h3fffffff || data_ticks>32'h3fffffff ||
       data_sample_percent>=100 || (monitor_error_spacing && monitor_error_budget<14) ||
       !nominal_ticks || !data_ticks || sample_percent>=100 || sample_percent==0)
      `uvm_fatal("CAN_VIP_CFG","Invalid interface, mode, watchdog or decoder format")
  endfunction
  function new(string name="can_cfg"); super.new(name); endfunction
endclass
