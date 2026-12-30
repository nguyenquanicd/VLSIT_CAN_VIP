// SPDX-License-Identifier: Apache-2.0
// Commands execute in the active driver under its reset and timeout policy.
virtual class can_service_item extends can_item;
  function new(string name="can_service_item");
    super.new(name);
    extended_mode=1;
  endfunction
  pure virtual task execute(virtual can_if bus);
endclass

class can_service_seq #(type CMD=can_item) extends uvm_sequence #(can_item);
  typedef can_service_seq #(CMD) self_t;
  `uvm_object_param_utils(self_t)
  CMD command;
  function new(string name="can_service_seq");
    super.new(name);
    command=CMD::type_id::create("command");
  endfunction
  virtual task body();
    if(command==null) `uvm_fatal("SERVICE","Missing command")
    start_item(command);
    finish_item(command);
  endtask
endclass

class can_retry_frame_cmd extends can_service_item;
  `uvm_object_utils(can_retry_frame_cmd)
  int unsigned p_identifier; // input
  bit p_extended_id; // input
  bit p_remote_frame; // input
  int unsigned p_dlc; // input
  logic [31:0] p_payload[$]; // input
  int unsigned p_retry_limit; // input
  int unsigned p_backoff_ticks; // input
  bit p_retry_errors; // input
  int unsigned p_attempts; // output
  int unsigned p_status; // output
  logic [31:0] p_history[$]; // output
  function new(string name="can_retry_frame_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    can_retry_frame_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_identifier=src.p_identifier;
    p_extended_id=src.p_extended_id;
    p_remote_frame=src.p_remote_frame;
    p_dlc=src.p_dlc;
    p_payload=src.p_payload;
    p_retry_limit=src.p_retry_limit;
    p_backoff_ticks=src.p_backoff_ticks;
    p_retry_errors=src.p_retry_errors;
    p_attempts=src.p_attempts;
    p_status=src.p_status;
    p_history=src.p_history;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    can_retry_frame_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_identifier!==other.p_identifier) return 0;
    if(p_extended_id!==other.p_extended_id) return 0;
    if(p_remote_frame!==other.p_remote_frame) return 0;
    if(p_dlc!==other.p_dlc) return 0;
    if(p_payload!==other.p_payload) return 0;
    if(p_retry_limit!==other.p_retry_limit) return 0;
    if(p_backoff_ticks!==other.p_backoff_ticks) return 0;
    if(p_retry_errors!==other.p_retry_errors) return 0;
    if(p_attempts!==other.p_attempts) return 0;
    if(p_status!==other.p_status) return 0;
    if(p_history!==other.p_history) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual can_if bus);
    bus.retry_frame(p_identifier,
      p_extended_id,
      p_remote_frame,
      p_dlc,
      p_payload,
      p_retry_limit,
      p_backoff_ticks,
      p_retry_errors,
      p_attempts,
      p_status,
      p_history);
    status=p_status;
  endtask
endclass
typedef can_service_seq #(can_retry_frame_cmd) can_retry_frame_seq;

// Keep a dependent series on one sequencer. Results are independent copies.
class can_chain_seq extends uvm_sequence #(can_item);
  `uvm_object_utils(can_chain_seq)
  can_item requests[$],results[$];
  bit stop_on_error=1;
  int first_error;
  function new(string name="can_chain_seq");
    super.new(name);
  endfunction
  virtual function void prepare_step(int unsigned index_in_chain,can_item q);
  endfunction
  virtual task body();
    can_item q;
    first_error=-1;
    results.delete();
    foreach(requests[i]) if(requests[i]==null) `uvm_fatal("CHAIN","Null request")
    if(!requests.size()) return;
    lock();
    foreach(requests[i]) begin
      if(!$cast(q,requests[i].clone()) || q==null)
        `uvm_fatal("CHAIN","Clone failed")
      prepare_step(i,q);
      start_item(q);
      finish_item(q);
      results.push_back(q);
      if(q.completion!=can_item::OK) begin
        if(first_error<0) first_error=i;
        if(stop_on_error || q.aborted) break;
      end
    end
    unlock();
  endtask
endclass
