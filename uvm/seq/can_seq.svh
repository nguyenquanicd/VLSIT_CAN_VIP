class can_seq extends uvm_sequence #(can_item);
  `uvm_object_utils(can_seq)
  can_item transaction;
  function new(string name="can_seq"); super.new(name); endfunction
  task body();
    if(transaction==null) transaction=can_item::type_id::create("transaction");
    start_item(transaction); finish_item(transaction);
  endtask
endclass
