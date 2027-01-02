class can_coverage extends uvm_subscriber #(can_sample);
  `uvm_component_utils(can_coverage)
  covergroup pin_cg with function sample(logic drive_bit, logic sense_bit);
    option.per_instance=1;
    drive_cp: coverpoint drive_bit;
    sense_cp: coverpoint sense_bit;
    pair: cross drive_cp,sense_cp;
  endgroup
  function new(string name,uvm_component parent);
    super.new(name,parent); pin_cg=new;
  endfunction
  function void write(can_sample t);
    pin_cg.sample(t.tx,t.rx);
  endfunction
endclass

class can_transfer_coverage extends uvm_subscriber #(can_transfer);
  `uvm_component_utils(can_transfer_coverage)
  typedef can_transfer item_t;
  // COV-CAN-OUTCOME
  covergroup outcomes with function sample(bit aborted,bit malformed);
    option.per_instance=1;
    reset_abort: coverpoint aborted;
    invalid_frame: coverpoint malformed;
  endgroup
  // COV-CAN-MODES
  covergroup modes with function sample(item_t x,int unsigned n);
    option.per_instance=1;
    span: coverpoint n {
      bins zero={0}; bins single={1}; bins short_block={[2:4]};
      bins medium_block={[5:16]}; bins long_block={[17:$]};
    }
    cp_fd: coverpoint x.fd { option.auto_bin_max=16; }
    cp_extended_id: coverpoint x.extended_id { option.auto_bin_max=16; }
    cp_remote_frame: coverpoint x.remote_frame { option.auto_bin_max=16; }
    cp_brs: coverpoint x.brs { option.auto_bin_max=16; }
    cp_dlc: coverpoint x.dlc { option.auto_bin_max=16; }
    cp_acknowledged: coverpoint x.acknowledged { option.auto_bin_max=16; }
    by_length: cross cp_fd,span;
    by_extended_id: cross cp_fd,cp_extended_id;
    by_remote_frame: cross cp_fd,cp_remote_frame;
    by_brs: cross cp_fd,cp_brs;
    by_dlc: cross cp_fd,cp_dlc;
    by_acknowledged: cross cp_fd,cp_acknowledged;
  endgroup
  function new(string name,uvm_component parent);
    super.new(name,parent);
    outcomes=new();
    modes=new();
  endfunction
  virtual function void write(item_t t);
    if(t.protocol_exception && !t.malformed) return;
    outcomes.sample(t.aborted_by_reset,t.malformed);
    if(t.aborted_by_reset || t.malformed) return;
    modes.sample(t,t.words.size());
  endfunction
endclass
