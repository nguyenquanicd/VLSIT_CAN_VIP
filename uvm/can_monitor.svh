class can_monitor extends uvm_monitor;
  `uvm_component_utils(can_monitor)
  can_cfg cfg;
  uvm_analysis_port #(can_sample) samples;
  function new(string name,uvm_component parent);
    super.new(name,parent); samples=new("samples",this);
  endfunction
  task run_phase(uvm_phase phase);
    can_sample pkt;
    forever begin
      @(cfg.vif.mon);
      if(cfg.vif.mon.rst_n!==1) continue;
      pkt=can_sample::type_id::create("pkt");
      pkt.stamp=$time;
      pkt.tx=cfg.vif.mon.tx;
      pkt.rx=cfg.vif.mon.rx;
      samples.write(pkt);
    end
  endtask
endclass
