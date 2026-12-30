class can_cfg extends uvm_object;
  `uvm_object_utils(can_cfg)
  virtual can_if vif;
  uvm_active_passive_enum mode=UVM_PASSIVE;
  int unsigned max_cycles=200000;
  int unsigned nominal_ticks=1,data_ticks=1,sample_percent=75;
  int unsigned drain_time_ns=0,decode_limit=200000;
  bit trace_en=0,en_monitor_ap=1,en_cov=1;
  virtual function void validate();
    if(vif==null || !max_cycles || !(mode inside {UVM_ACTIVE,UVM_PASSIVE})
       || !nominal_ticks || !data_ticks || sample_percent>=100 || sample_percent==0)
      `uvm_fatal("CAN_VIP_CFG","Invalid interface, mode, watchdog or decoder format")
  endfunction
  function new(string name="can_cfg"); super.new(name); endfunction
endclass
