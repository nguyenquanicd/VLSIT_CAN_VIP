// SPDX-License-Identifier: Apache-2.0
class can_block_seq extends uvm_sequence #(can_item);
  `uvm_object_utils(can_block_seq)
  can_cfg cfg;
  can_item last_item;
  rand int unsigned count;
  rand bit [31:0] payload[];
  constraint shape { payload.size()==count; }
  bit prepared;

  rand bit [28:0] identifier;
  rand bit ide,remote;
  rand int unsigned dlc;
  constraint legal {
    dlc<=8; count==(remote?0:dlc); !ide -> identifier<=2047;
  }

  function new(string name="can_block_seq");
    super.new(name);
  endfunction
  function void post_randomize();
    prepared=1;
  endfunction
  virtual function void configure_item(can_item q);
    q.opt_identifier=identifier; q.opt_extended_id=ide;
    q.opt_remote_frame=remote; q.opt_dlc=dlc;
  endfunction
  virtual task body();
    can_item q;
    if(!uvm_config_db #(can_cfg)::get(get_sequencer(),"","cfg",cfg))
      `uvm_fatal("CAN_SEQ","Missing sequencer configuration")
    if(!prepared) begin
      if(!this.randomize()) `uvm_fatal("CAN_SEQ","Inconsistent constraints")
    end
    prepared=0;
    q=can_item::type_id::create("block");
    start_item(q);
    q.extended_mode=1;
    foreach(payload[k]) q.words.push_back(payload[k] & 32'hff);
    configure_item(q);
    finish_item(q);
    last_item=q;
  endtask
endclass

class can_base_frame_seq extends can_block_seq;
  `uvm_object_utils(can_base_frame_seq)
  constraint variant { ide==0; }
  function new(string name="can_base_frame_seq");
    super.new(name);
  endfunction
endclass

class can_extended_seq extends can_block_seq;
  `uvm_object_utils(can_extended_seq)
  constraint variant { ide==1; }
  function new(string name="can_extended_seq");
    super.new(name);
  endfunction
endclass

class can_remote_seq extends can_block_seq;
  `uvm_object_utils(can_remote_seq)
  constraint variant { remote==1; }
  function new(string name="can_remote_seq");
    super.new(name);
  endfunction
endclass

class can_data_seq extends can_block_seq;
  `uvm_object_utils(can_data_seq)
  constraint variant { remote==0; }
  function new(string name="can_data_seq");
    super.new(name);
  endfunction
endclass

class can_empty_seq extends can_block_seq;
  `uvm_object_utils(can_empty_seq)
  constraint variant { remote==0; dlc==0; }
  function new(string name="can_empty_seq");
    super.new(name);
  endfunction
endclass

class can_capture_seq extends uvm_sequence #(can_item);
  `uvm_object_utils(can_capture_seq)
  can_item last_item;
  function new(string name="can_capture_seq");
    super.new(name);
  endfunction
  virtual task body();
    last_item=can_item::type_id::create("capture");
    start_item(last_item);
    last_item.capture=1;
    finish_item(last_item);
  endtask
endclass

class can_error_seq extends uvm_sequence #(can_item);
  `uvm_object_utils(can_error_seq)
  can_item last_item;
  function new(string name="can_error_seq");
    super.new(name);
  endfunction
  virtual task body();
    last_item=can_item::type_id::create("fault");
    start_item(last_item);
    last_item.inj=can_item::UNKNOWN_TX;
    last_item.exp_chk_id=can_chk_pkg::CHECK_ID;
    finish_item(last_item);
  endtask
endclass
