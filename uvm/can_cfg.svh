class can_cfg extends uvm_object;
  `uvm_object_utils(can_cfg)
  virtual can_if vif;
  uvm_active_passive_enum mode=UVM_PASSIVE;
  int unsigned max_cycles=200000;
  function new(string name="can_cfg"); super.new(name); endfunction
endclass
