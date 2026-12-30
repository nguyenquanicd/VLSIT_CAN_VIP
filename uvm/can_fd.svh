// SPDX-License-Identifier: Apache-2.0
// Operates on the timing-aware node. Do not also run serve on this node.
class can_arbitration_rx extends uvm_object;
  int unsigned attempt,loss_index,identifier,meta,dlc,decode_status;
  logic ack_level;
  byte unsigned payload[];
  `uvm_object_utils_begin(can_arbitration_rx)
    `uvm_field_int(attempt,UVM_DEFAULT)
    `uvm_field_int(loss_index,UVM_DEFAULT)
    `uvm_field_int(identifier,UVM_DEFAULT)
    `uvm_field_int(meta,UVM_DEFAULT)
    `uvm_field_int(dlc,UVM_DEFAULT)
    `uvm_field_int(decode_status,UVM_DEFAULT)
    `uvm_field_int(ack_level,UVM_DEFAULT)
    `uvm_field_array_int(payload,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="can_arbitration_rx");
    super.new(name);
  endfunction
endclass

class can_fd_item extends uvm_sequence_item;
  typedef enum int {ACKED,INVALID,NO_ACK,LOST_ARBITRATION,OFFLINE,
                    BUS_BUSY,BIT_ERROR,RESET_ABORT,WATCHDOG} result_e;
  rand bit [28:0] identifier;
  rand bit ide,brs;
  rand bit [3:0] dlc;
  rand byte unsigned payload[];
  int unsigned idle_limit=512,retries=0;
  int unsigned attempts,lost_at,tx_errors;
  result_e outcome;
  bit follow_winner,ack_winner=1;
  can_arbitration_rx winners[$];
  time started,finished;

  constraint id_width { !ide -> identifier<=2047; }
  constraint dlc_bytes {
    if(dlc<=8) payload.size()==dlc;
    if(dlc==9) payload.size()==12;
    if(dlc==10) payload.size()==16;
    if(dlc==11) payload.size()==20;
    if(dlc==12) payload.size()==24;
    if(dlc==13) payload.size()==32;
    if(dlc==14) payload.size()==48;
    if(dlc==15) payload.size()==64;
  }
  `uvm_object_utils_begin(can_fd_item)
    `uvm_field_int(identifier,UVM_DEFAULT)
    `uvm_field_int(ide,UVM_DEFAULT)
    `uvm_field_int(brs,UVM_DEFAULT)
    `uvm_field_int(dlc,UVM_DEFAULT)
    `uvm_field_array_int(payload,UVM_DEFAULT)
    `uvm_field_int(idle_limit,UVM_DEFAULT)
    `uvm_field_int(retries,UVM_DEFAULT)
    `uvm_field_int(follow_winner,UVM_DEFAULT)
    `uvm_field_int(ack_winner,UVM_DEFAULT)
    `uvm_field_queue_object(winners,UVM_DEFAULT)
    `uvm_field_int(attempts,UVM_DEFAULT)
    `uvm_field_int(lost_at,UVM_DEFAULT)
    `uvm_field_int(tx_errors,UVM_DEFAULT)
    `uvm_field_enum(result_e,outcome,UVM_DEFAULT)
    `uvm_field_int(started,UVM_DEFAULT | UVM_NOCOMPARE)
    `uvm_field_int(finished,UVM_DEFAULT | UVM_NOCOMPARE)
  `uvm_object_utils_end
  function new(string name="can_fd_item");
    super.new(name);
    outcome=INVALID;
  endfunction
endclass

class can_fd_seq extends uvm_sequence #(can_fd_item);
  `uvm_object_utils(can_fd_seq)
  can_fd_item command;
  function new(string name="can_fd_seq");
    super.new(name);
    command=can_fd_item::type_id::create("command");
  endfunction
  virtual task body();
    if(command==null) `uvm_fatal("CAN_FD","Missing frame")
    start_item(command);
    finish_item(command);
  endtask
endclass

class can_fd_driver extends uvm_driver #(can_fd_item);
  `uvm_component_utils(can_fd_driver)
  virtual can_responder_if vif;
  int unsigned watchdog=200000;
  function new(string name,uvm_component parent);
    super.new(name,parent);
  endfunction
  task transmit(can_fd_item q);
    can_responder_pkg::packet p;
    int unsigned code;
    bit after_winner;
    vif.follow_winner=q.follow_winner; vif.ack_winner=q.ack_winner;
    p=new(); p.id=q.identifier; p.count=q.dlc;
    foreach(q.payload[i]) p.data.push_back(q.payload[i]);
    if(!q.idle_limit || p.data.size()!=vif.fd_length(q.dlc) || (!q.ide && q.identifier>2047))
      return;
    forever begin
      vif.fd_retry(p,q.ide,q.brs,vif.rx_nominal_ticks,vif.rx_data_ticks,q.idle_limit,code,after_winner);
      q.outcome=can_fd_item::result_e'(code);
      if(code inside {1,4,5}) return;
      q.attempts++;
      after_winner=0;
      if(code==6) q.lost_at=vif.lost_at;
      if(code==3) begin
        q.lost_at=vif.lost_at;
        if(vif.last_winner!=null) begin
          can_responder_pkg::packet f=vif.last_winner;
          can_arbitration_rx w=new();
          w.attempt=q.attempts; w.loss_index=q.lost_at;
          w.identifier=f.id; w.meta=f.meta; w.dlc=f.count; w.decode_status=f.code;
          w.ack_level=f.side.size()?f.side[0][0]:1'bx;
          w.payload=new[f.data.size()];
          foreach(f.data[i]) w.payload[i]=f.data[i][7:0];
          q.winners.push_back(w);
          after_winner=f.code==0;
        end
      end
      if(code==0 || q.attempts>q.retries) return;
    end
  endtask
  task run_phase(uvm_phase phase);
    int unsigned saved_retries;
    bit saved_follow,saved_ack;
    if(vif.running || vif.fd_source_running) `uvm_fatal("CAN_FD","Node already owned")
    vif.fd_source_running=1;
    vif.idle();
    forever begin
      bit done,reset_seen;
      seq_item_port.get_next_item(req);
      req.started=$time; req.attempts=0; req.lost_at=0; req.outcome=can_fd_item::INVALID;
      req.winners.delete();
      saved_follow=vif.follow_winner; saved_ack=vif.ack_winner;
      saved_retries=vif.retry_limit; vif.retry_limit=0;
      done=0; reset_seen=0;
      fork
        begin
          wait(vif.rst_n===1);
          fork
            begin transmit(req); done=1; end
            begin wait(vif.rst_n!==1); reset_seen=1; end
          join_any
          disable fork;
        end
        repeat(watchdog) @(posedge vif.clk);
      join_any
      disable fork;
      vif.retry_limit=saved_retries;
      vif.follow_winner=saved_follow; vif.ack_winner=saved_ack;
      vif.sampling_fast=0;
      if(!done) begin
        req.outcome=reset_seen?can_fd_item::RESET_ABORT:can_fd_item::WATCHDOG;
        if(reset_seen) vif.idle();
        else vif.release_tx();
      end
      req.tx_errors=vif.tx_errors; req.finished=$time;
      seq_item_port.item_done();
    end
  endtask
endclass

class can_fd_source extends uvm_agent;
  `uvm_component_utils(can_fd_source)
  uvm_sequencer #(can_fd_item) sequencer;
  can_fd_driver driver;
  function new(string name,uvm_component parent);
    super.new(name,parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if(get_is_active()!=UVM_ACTIVE) return;
    driver=can_fd_driver::type_id::create("driver",this);
    sequencer=uvm_sequencer #(can_fd_item)::type_id::create("sequencer",this);
    if(!uvm_config_db #(virtual can_responder_if)::get(this,"","vif",driver.vif) ||
       driver.vif==null) `uvm_fatal("CAN_FD","Missing can_responder_if")
    void'(uvm_config_db #(int unsigned)::get(this,"","watchdog",driver.watchdog));
    if((driver.vif.nominal_ns>0)!=(driver.vif.data_ns>0) ||
       driver.vif.nominal_ns<0 || driver.vif.data_ns<0 ||
       (driver.vif.nominal_ns>0 &&
        (driver.vif.nominal_sample<=0 || driver.vif.nominal_sample>=1 ||
         driver.vif.data_sample<=0 || driver.vif.data_sample>=1)))
      `uvm_fatal("CAN_FD","Invalid real-time sampling configuration")
    if(!driver.watchdog || !driver.vif.rx_nominal_ticks || !driver.vif.rx_data_ticks ||
       driver.vif.sample_percent==0 || driver.vif.sample_percent>=100)
      `uvm_fatal("CAN_FD","Invalid tick timing or watchdog")
  endfunction
  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    if(driver!=null) driver.seq_item_port.connect(sequencer.seq_item_export);
  endfunction
endclass
