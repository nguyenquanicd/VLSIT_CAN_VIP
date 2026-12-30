class can_item extends uvm_sequence_item;
  `uvm_object_utils(can_item)
  rand bit [10:0] identifier;
  rand bit [7:0] data;
  logic [31:0] result;
  bit aborted;
  bit extended_mode;
  bit capture;
  logic [31:0] words[$], masks[$], responses[$];
  int unsigned status;
  int unsigned opt_identifier = 0;
  int unsigned opt_extended_id = 0;
  int unsigned opt_remote_frame = 0;
  int unsigned opt_dlc = 1;
  function new(string name="can_item");
    super.new(name);
    identifier=42; data=85;
  endfunction
endclass

class can_sample extends uvm_sequence_item;
  `uvm_object_utils(can_sample)
  logic tx;
  logic rx;
  time stamp;
  function new(string name="can_sample"); super.new(name); endfunction
endclass
