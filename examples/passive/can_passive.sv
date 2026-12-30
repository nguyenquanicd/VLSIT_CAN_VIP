package can_passive_pkg;
  timeunit 1ns; timeprecision 1ps;
  import uvm_pkg::*;
  import can_vip_pkg::*;
  `include "uvm_macros.svh"
  class can_passive extends uvm_env;
    `uvm_component_utils(can_passive)
    can_agent agent;
    function new(string name,uvm_component parent); super.new(name,parent); endfunction
    function void build_phase(uvm_phase phase);
      can_cfg cfg;
      super.build_phase(phase);
      cfg=new();
      if(!uvm_config_db #(virtual can_if)::get(this,"","vif",cfg.vif))
        `uvm_fatal("VIF","Set vif at the environment instance")
      cfg.mode=UVM_PASSIVE;
      uvm_config_db #(can_cfg)::set(this,"agent","cfg",cfg);
      agent=can_agent::type_id::create("agent",this);
    endfunction
    
  endclass
endpackage
