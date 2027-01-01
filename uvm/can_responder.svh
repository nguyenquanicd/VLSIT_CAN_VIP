// SPDX-License-Identifier: Apache-2.0
class can_responder extends uvm_component;
  `uvm_component_utils(can_responder)
  virtual can_responder_if vif;
  uvm_analysis_port #(can_responder_pkg::packet) observed;
  function new(string name,uvm_component parent);
    super.new(name,parent);
    observed=new("observed",this);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if(!uvm_config_db #(virtual can_responder_if)::get(this,"","vif",vif))
      `uvm_fatal("VIF","Missing can_responder_if")
  endfunction
  task post(can_responder_pkg::packet response);
    can_responder_pkg::packet snapshot;
    if(response==null) `uvm_fatal("REPLY","Null policy packet")
    snapshot=new response;
    vif.replies.put(snapshot);
  endtask
  function bit reply_to(can_responder_pkg::packet request,response);
    return vif.reply_to(request,response);
  endfunction
  function bit set_rtr_reply(int unsigned identifier,bit ide,int unsigned dlc,
                             logic [7:0] payload[$]);
    return vif.set_rtr_reply(identifier,ide,dlc,payload);
  endfunction
  function bit set_rtr_ticket(int unsigned identifier,bit ide,int unsigned dlc);
    return vif.set_rtr_ticket(identifier,ide,dlc);
  endfunction
  function bit remove_rtr_reply(int unsigned identifier,bit ide,int unsigned dlc);
    return vif.remove_rtr_reply(identifier,ide,dlc);
  endfunction
  task run_phase(uvm_phase phase);
    can_responder_pkg::packet p;
    fork
      vif.serve();
      forever begin
        vif.requests.get(p);
        observed.write(p);
      end
    join
  endtask
endclass
