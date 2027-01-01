// SPDX-License-Identifier: Apache-2.0
// Operates on the timing-aware node. Do not also run serve on this node.
class can_arbitration_rx extends uvm_object;
  int unsigned attempt,loss_index,identifier,meta,dlc,decode_status;
  logic ack_level;
  bit local_ack_intent;
  int filter_rule=-1;
  byte unsigned payload[];
  `uvm_object_utils_begin(can_arbitration_rx)
    `uvm_field_int(attempt,UVM_DEFAULT)
    `uvm_field_int(loss_index,UVM_DEFAULT)
    `uvm_field_int(identifier,UVM_DEFAULT)
    `uvm_field_int(meta,UVM_DEFAULT)
    `uvm_field_int(dlc,UVM_DEFAULT)
    `uvm_field_int(decode_status,UVM_DEFAULT)
    `uvm_field_int(ack_level,UVM_DEFAULT)
    `uvm_field_int(local_ack_intent,UVM_DEFAULT)
    `uvm_field_int(filter_rule,UVM_DEFAULT)
    `uvm_field_array_int(payload,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="can_arbitration_rx");
    super.new(name);
  endfunction
endclass

class can_fd_item extends uvm_sequence_item;
  typedef enum int {ACKED,INVALID,NO_ACK,LOST_ARBITRATION,OFFLINE,
                    BUS_BUSY,BIT_ERROR,RESET_ABORT,WATCHDOG,
                    RECOVERED,RECOVERY_TIMEOUT,NOT_BUS_OFF,LISTEN_DONE,LISTEN_TIMEOUT,
                    RTR_RESPONSE,RTR_TIMEOUT,RESTRICTED,BUS_MONITORING} result_e;
  rand bit [28:0] identifier;
  rand bit ide,brs;
  bit classical,rtr;
  rand bit [3:0] dlc;
  rand byte unsigned payload[];
  int unsigned idle_limit=512,retries=0;
  can_responder_pkg::retry_budget_t retry_budget='1,retry_admissions;
  int unsigned attempts,lost_at,tx_errors,rx_errors;
  bit tdc_valid,tdc_config_error;
  int unsigned tdc_comparisons;
  longint unsigned tdc_delay_ps,tdc_ssp_ps;
  int unsigned initial_tec,initial_rec,recovery_groups,recovery_run;
  longint unsigned recovery_budget=4096,recovery_samples;
  bit recovery_only,recover_before_send,recovered,error_passive,bus_off;
  int unsigned active_flags,passive_flags,flag_errors,long_dominant_events;
  result_e outcome;
  bit follow_winner,ack_winner=1;
  can_arbitration_rx winners[$],background[$];
  bit listen_idle,ack_idle=1,known_idle;
  int unsigned defer_bits,listen_count;
  bit filter_enabled,wait_response,request_acked;
  int unsigned response_index='1;
  can_responder_pkg::rx_rule_t filter_rules[$];
  bit [28:0] filter_id,filter_id_mask;
  bit [4:0] filter_meta,filter_meta_mask;
  bit [3:0] filter_dlc,filter_dlc_mask;
  int unsigned response_limit=4096;
  int unsigned accepted_indices[$],accepted_winner_indices[$];
  longint unsigned idle_samples;
  time started,finished;

  constraint id_width { !ide -> identifier<=2047; }
  constraint dlc_bytes {
    if(classical) {
      brs==0;
      if(rtr) payload.size()==0;
      else if(dlc>8) payload.size()==8;
      else payload.size()==dlc;
    } else {
      rtr==0;
      if(dlc<=8) payload.size()==dlc;
      if(dlc==9) payload.size()==12;
      if(dlc==10) payload.size()==16;
      if(dlc==11) payload.size()==20;
      if(dlc==12) payload.size()==24;
      if(dlc==13) payload.size()==32;
      if(dlc==14) payload.size()==48;
      if(dlc==15) payload.size()==64;
    }
  }
  `uvm_object_utils_begin(can_fd_item)
    `uvm_field_int(identifier,UVM_DEFAULT)
    `uvm_field_int(ide,UVM_DEFAULT)
    `uvm_field_int(brs,UVM_DEFAULT)
    `uvm_field_int(classical,UVM_DEFAULT)
    `uvm_field_int(rtr,UVM_DEFAULT)
    `uvm_field_int(dlc,UVM_DEFAULT)
    `uvm_field_array_int(payload,UVM_DEFAULT)
    `uvm_field_int(idle_limit,UVM_DEFAULT)
    `uvm_field_int(retries,UVM_DEFAULT)
    `uvm_field_int(retry_budget,UVM_DEFAULT)
    `uvm_field_int(retry_admissions,UVM_DEFAULT)
    `uvm_field_int(filter_enabled,UVM_DEFAULT)
    `uvm_field_queue_int(filter_rules,UVM_DEFAULT)
    `uvm_field_int(wait_response,UVM_DEFAULT)
    `uvm_field_int(request_acked,UVM_DEFAULT)
    `uvm_field_int(response_index,UVM_DEFAULT)
    `uvm_field_int(filter_id,UVM_DEFAULT)
    `uvm_field_int(filter_id_mask,UVM_DEFAULT)
    `uvm_field_int(filter_meta,UVM_DEFAULT)
    `uvm_field_int(filter_meta_mask,UVM_DEFAULT)
    `uvm_field_int(filter_dlc,UVM_DEFAULT)
    `uvm_field_int(filter_dlc_mask,UVM_DEFAULT)
    `uvm_field_int(response_limit,UVM_DEFAULT)
    `uvm_field_queue_int(accepted_indices,UVM_DEFAULT)
    `uvm_field_queue_int(accepted_winner_indices,UVM_DEFAULT)
    `uvm_field_int(follow_winner,UVM_DEFAULT)
    `uvm_field_int(ack_winner,UVM_DEFAULT)
    `uvm_field_queue_object(winners,UVM_DEFAULT)
    `uvm_field_queue_object(background,UVM_DEFAULT)
    `uvm_field_int(listen_idle,UVM_DEFAULT)
    `uvm_field_int(ack_idle,UVM_DEFAULT)
    `uvm_field_int(known_idle,UVM_DEFAULT)
    `uvm_field_int(defer_bits,UVM_DEFAULT)
    `uvm_field_int(listen_count,UVM_DEFAULT)
    `uvm_field_int(idle_samples,UVM_DEFAULT)
    `uvm_field_int(attempts,UVM_DEFAULT)
    `uvm_field_int(lost_at,UVM_DEFAULT)
    `uvm_field_int(tdc_valid,UVM_DEFAULT)
    `uvm_field_int(tdc_config_error,UVM_DEFAULT)
    `uvm_field_int(tdc_comparisons,UVM_DEFAULT)
    `uvm_field_int(tdc_delay_ps,UVM_DEFAULT)
    `uvm_field_int(tdc_ssp_ps,UVM_DEFAULT)
    `uvm_field_int(tx_errors,UVM_DEFAULT)
    `uvm_field_int(rx_errors,UVM_DEFAULT)
    `uvm_field_int(initial_tec,UVM_DEFAULT)
    `uvm_field_int(initial_rec,UVM_DEFAULT)
    `uvm_field_int(recovery_groups,UVM_DEFAULT)
    `uvm_field_int(recovery_run,UVM_DEFAULT)
    `uvm_field_int(recovery_budget,UVM_DEFAULT)
    `uvm_field_int(recovery_samples,UVM_DEFAULT)
    `uvm_field_int(recovery_only,UVM_DEFAULT)
    `uvm_field_int(recover_before_send,UVM_DEFAULT)
    `uvm_field_int(recovered,UVM_DEFAULT)
    `uvm_field_int(error_passive,UVM_DEFAULT)
    `uvm_field_int(bus_off,UVM_DEFAULT)
    `uvm_field_int(active_flags,UVM_DEFAULT)
    `uvm_field_int(passive_flags,UVM_DEFAULT)
    `uvm_field_int(flag_errors,UVM_DEFAULT)
    `uvm_field_int(long_dominant_events,UVM_DEFAULT)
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

class can_fd_recover_seq extends can_fd_seq;
  `uvm_object_utils(can_fd_recover_seq)
  function new(string name="can_fd_recover_seq");
    super.new(name);
  endfunction
  virtual task body();
    if(command==null) `uvm_fatal("CAN_FD","Missing recovery request")
    command.recovery_only=1;
    super.body();
  endtask
endclass

class can_fd_listen_seq extends can_fd_seq;
  `uvm_object_utils(can_fd_listen_seq)
  function new(string name="can_fd_listen_seq");
    super.new(name);
    command.listen_count=1;
    command.ack_idle=0;
  endfunction
  virtual task body();
    if(command==null || !command.listen_count || command.recovery_only)
      `uvm_fatal("CAN_FD","Expected a positive receive count")
    super.body();
  endtask
endclass

class can_rtr_exchange_seq extends can_fd_seq;
  `uvm_object_utils(can_rtr_exchange_seq)
  function new(string name="can_rtr_exchange_seq");
    super.new(name);
    command.classical=1; command.rtr=1; command.wait_response=1;
    command.brs=0; command.ack_idle=1;
  endfunction
endclass

// Local pending requests compete only within a contiguous transmit group.
// Reception and bus-off recovery are explicit ordering barriers.
class can_mailbox_seq extends uvm_sequence #(can_fd_item);
  `uvm_object_utils(can_mailbox_seq)
  can_fd_item pending[$],completed[$];
  int unsigned order[$],failed[$],unissued[$];
  bit priority_order=1,stop_on_error=1,exclusive=1;
  function new(string name="can_mailbox_seq");
    super.new(name);
  endfunction

  static function bit barrier(can_fd_item q);
    return q.recovery_only || q.listen_count!=0;
  endfunction

  // Standard RTR ties SRR, then dominant IDE wins. Equal arbitration
  // fields retain submission order, including Classical versus FD data.
  static function bit [31:0] arbitration_key(can_fd_item q);
    return can_responder_pkg::arbitration_key(q.identifier,q.ide,q.rtr);
  endfunction

  virtual task body();
    can_fd_item batch[$];
    bit hold_lock;
    int unsigned first;
    completed.delete(); order.delete(); failed.delete(); unissued.delete();
    hold_lock=exclusive;
    foreach(pending[i]) begin
      can_fd_item snapshot;
      if(pending[i]==null) begin
        `uvm_fatal("CAN_MAILBOX","Null request")
        return;
      end
      if(!$cast(snapshot,pending[i].clone())) begin
        `uvm_fatal("CAN_MAILBOX","Cannot snapshot request")
        return;
      end
      batch.push_back(snapshot);
      unissued.push_back(i);
    end
    if(!batch.size()) return;
    if(priority_order) begin
      first=0;
      foreach(batch[i]) begin
        int j;
        if(barrier(batch[i])) begin first=i+1; continue; end
        j=i;
        while(j>first) begin
          if(arbitration_key(batch[unissued[j-1]])<=arbitration_key(batch[i])) break;
          unissued[j]=unissued[j-1];
          j--;
        end
        unissued[j]=i;
      end
    end
    if(hold_lock) lock();
    while(unissued.size()) begin
      int unsigned index;
      can_fd_item q;
      index=unissued.pop_front();
      q=batch[index];
      start_item(q);
      finish_item(q);
      completed.push_back(q); order.push_back(index);
      if(!(q.outcome inside {can_fd_item::ACKED,can_fd_item::RTR_RESPONSE,
                             can_fd_item::LISTEN_DONE,can_fd_item::RECOVERED})) begin
        failed.push_back(index);
        if(stop_on_error || q.outcome inside {can_fd_item::RESET_ABORT,can_fd_item::WATCHDOG})
          break;
      end
    end
    if(hold_lock) unlock();
  endtask
endclass

class can_fd_driver extends uvm_driver #(can_fd_item);
  `uvm_component_utils(can_fd_driver)
  virtual can_responder_if vif;
  int unsigned watchdog=200000;
  function new(string name,uvm_component parent);
    super.new(name,parent);
  endfunction
  can_responder_pkg::rx_filter active_filter;
  bit receiving_reply;
  function can_arbitration_rx capture_record(can_responder_pkg::packet frame,
      int unsigned attempt,loss_index);
    can_arbitration_rx record=new();
    record.attempt=attempt; record.loss_index=loss_index;
    record.identifier=frame.id; record.meta=frame.meta;
    record.dlc=frame.count; record.decode_status=frame.code;
    record.ack_level=frame.side.size()?frame.side[0][0]:1'bx;
    record.local_ack_intent=frame.local_ack_intent;
    record.payload=new[frame.data.size()];
    foreach(frame.data[i]) record.payload[i]=frame.data[i][7:0];
    if(active_filter!=null) record.filter_rule=active_filter.match_index(frame);
    return record;
  endfunction

  function void drain_background(can_fd_item q);
    q.idle_samples+=vif.idle_samples;
    vif.idle_samples=0;
    while(vif.idle_frames.size()) begin
      can_responder_pkg::packet f=vif.idle_frames.pop_front();
      if(active_filter!=null && active_filter.accepts(f))
        q.accepted_indices.push_back(q.background.size());
      q.background.push_back(capture_record(f,q.listen_count?0:
                              (receiving_reply?q.attempts:q.attempts+1),'1));
    end
  endfunction
  task transmit(can_fd_item q);
    can_responder_pkg::packet p;
    int unsigned code;
    bit after_winner;
    q.initial_tec=vif.tx_errors; q.initial_rec=vif.rx_errors;
    if(vif.bus_monitoring && !q.listen_count && !q.recovery_only) begin
      q.outcome=can_fd_item::BUS_MONITORING;
      return;
    end
    if(q.wait_response && (!q.classical || !q.rtr || q.listen_count ||
       q.recovery_only || !q.response_limit)) return;
    if((q.filter_enabled || q.filter_rules.size()) &&
       (q.recovery_only || !(q.listen_count || q.listen_idle || q.follow_winner || q.wait_response))) return;
    if(q.recovery_only || (q.recover_before_send && vif.tx_errors>=256)) begin
      if(vif.tx_errors<256) begin q.outcome=can_fd_item::NOT_BUS_OFF; return; end
      if(!q.recovery_budget) return;
      vif.recover_window(vif.rx_nominal_ticks,q.recovery_budget,q.recovered);
      q.recovery_groups=vif.recovery_groups; q.recovery_run=vif.recovery_run;
      q.recovery_samples=vif.recovery_samples;
      if(!q.recovered) begin q.outcome=can_fd_item::RECOVERY_TIMEOUT; return; end
      if(q.recovery_only) begin q.outcome=can_fd_item::RECOVERED; return; end
    end
    if(q.filter_enabled || q.filter_rules.size()) begin
      active_filter=new();
      active_filter.rules=q.filter_rules;
      active_filter.id_value=q.filter_id; active_filter.id_mask=q.filter_id_mask;
      active_filter.meta_value=q.filter_meta; active_filter.meta_mask=q.filter_meta_mask;
      active_filter.dlc_value=q.filter_dlc; active_filter.dlc_mask=q.filter_dlc_mask;
    end
    if(q.listen_count) begin
      vif.seek_bus(vif.rx_nominal_ticks,vif.rx_data_ticks,q.idle_limit,0,1,
                   q.ack_idle,q.known_idle,0,q.listen_count,code,active_filter);
      drain_background(q);
      case(code)
        0:q.outcome=can_fd_item::LISTEN_DONE;
        5:q.outcome=can_fd_item::LISTEN_TIMEOUT;
        default:q.outcome=can_fd_item::result_e'(code);
      endcase
      return;
    end
    vif.follow_winner=q.follow_winner; vif.ack_winner=q.ack_winner;
    vif.listen_idle=q.listen_idle; vif.ack_idle=q.ack_idle; vif.defer_bits=q.defer_bits;
    p=new(); p.id=q.identifier; p.count=q.dlc;
    foreach(q.payload[i]) p.data.push_back(q.payload[i]);
    if(!q.idle_limit || !vif.valid_frame(p,q.ide,q.brs,q.classical,q.rtr))
      return;
    forever begin
      vif.known_idle=q.known_idle && !q.attempts;
      vif.fd_retry(p,q.ide,q.brs,vif.rx_nominal_ticks,vif.rx_data_ticks,q.idle_limit,code,after_winner,q.classical,q.rtr);
      drain_background(q);
      q.tdc_valid=vif.tdc_valid; q.tdc_config_error=vif.tdc_config_error;
      q.tdc_comparisons=vif.tdc_comparisons;
      q.tdc_delay_ps=longint'(vif.tdc_delay_ns*1000.0);
      q.tdc_ssp_ps=longint'(vif.tdc_ssp_ns*1000.0);
      q.outcome=can_fd_item::result_e'(code);
      if(code inside {1,4,5,7,16,17}) return;
      q.attempts++;
      after_winner=0;
      if(code==6) q.lost_at=vif.lost_at;
      if(code==3) begin
        q.lost_at=vif.lost_at;
        if(vif.last_winner!=null) begin
          can_responder_pkg::packet f=vif.last_winner;
          if(active_filter!=null && active_filter.accepts(f))
            q.accepted_winner_indices.push_back(q.winners.size());
          q.winners.push_back(capture_record(f,q.attempts,q.lost_at));
          after_winner=f.code==0;
        end
      end
      if(code==0 && q.wait_response) begin
        can_responder_pkg::rx_filter reply_filter;
        // fd_send already consumed EOF and the three intermission bits.
        // SOF may be dominant at this exact boundary.
        q.request_acked=1; receiving_reply=1;
        reply_filter=new();
        reply_filter.id_value=q.identifier; reply_filter.id_mask='1;
        reply_filter.meta_value={2'b00,q.ide,2'b00};
        reply_filter.meta_mask=5'b11100;
        reply_filter.dlc_value=q.dlc; reply_filter.dlc_mask='1;
        if(active_filter==null) active_filter=reply_filter;
        vif.seek_bus(vif.rx_nominal_ticks,vif.rx_data_ticks,q.response_limit,0,1,
                     q.ack_idle,0,0,1,code,reply_filter,1);
        drain_background(q);
        case(code)
          0:begin
            q.response_index=q.background.size()-1;
            q.outcome=can_fd_item::RTR_RESPONSE;
          end
          5:q.outcome=can_fd_item::RTR_TIMEOUT;
          default:q.outcome=can_fd_item::result_e'(code);
        endcase
        return;
      end
      if(code==0 || q.attempts>q.retries ||
         !can_responder_pkg::admit_retry(code,q.retry_budget,q.retry_admissions)) return;
    end
  endtask
  task run_phase(uvm_phase phase);
    int unsigned saved_retries;
    bit saved_follow,saved_ack,saved_listen,saved_ack_idle,saved_known;
    int unsigned saved_defer;
    if(vif.running || vif.fd_source_running) `uvm_fatal("CAN_FD","Node already owned")
    vif.fd_source_running=1;
    vif.idle();
    forever begin
      bit done,reset_seen;
      seq_item_port.get_next_item(req);
      req.started=$time; req.attempts=0; req.lost_at=0; req.outcome=can_fd_item::INVALID;
      req.winners.delete(); req.background.delete(); req.idle_samples=0;
      req.accepted_indices.delete(); req.accepted_winner_indices.delete(); req.request_acked=0;
      req.response_index='1; req.retry_admissions='0;
      active_filter=null; receiving_reply=0;
      vif.idle_frames.delete(); vif.idle_samples=0;
      saved_listen=vif.listen_idle; saved_ack_idle=vif.ack_idle;
      saved_known=vif.known_idle; saved_defer=vif.defer_bits;
      req.recovered=0; req.recovery_samples=0; req.recovery_groups=0; req.recovery_run=0;
      req.initial_tec=0; req.initial_rec=0;
      req.tdc_valid=0; req.tdc_config_error=0; req.tdc_comparisons=0;
      req.tdc_delay_ps=0; req.tdc_ssp_ps=0;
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
      drain_background(req);
      vif.listen_idle=saved_listen; vif.ack_idle=saved_ack_idle;
      vif.known_idle=saved_known; vif.defer_bits=saved_defer;
      vif.retry_limit=saved_retries;
      vif.follow_winner=saved_follow; vif.ack_winner=saved_ack;
      vif.sampling_fast=0;
      if(!done) begin
        vif.clear_tdc_observations();
        req.outcome=reset_seen?can_fd_item::RESET_ABORT:can_fd_item::WATCHDOG;
        if(reset_seen) vif.idle();
        else vif.release_tx();
      end
      req.tx_errors=vif.tx_errors; req.rx_errors=vif.rx_errors;
      req.bus_off=req.tx_errors>=256;
      req.error_passive=!req.bus_off && (req.tx_errors>=128 || req.rx_errors>=128);
      req.active_flags=vif.active_flags; req.passive_flags=vif.passive_flags;
      req.flag_errors=vif.flag_errors; req.long_dominant_events=vif.long_dominant_events;
      req.finished=$time;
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
    if(driver.vif.tdc_mode!=can_responder_pkg::TDC_DISABLED && !driver.vif.tdc_timing_valid())
      `uvm_fatal("CAN_FD","Invalid transmitter delay compensation timing")
    if(!driver.watchdog || !driver.vif.rx_nominal_ticks || !driver.vif.rx_data_ticks ||
       driver.vif.sample_percent==0 || driver.vif.sample_percent>=100 || driver.vif.data_sample_percent>=100)
      `uvm_fatal("CAN_FD","Invalid tick timing or watchdog")
  endfunction
  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    if(driver!=null) driver.seq_item_port.connect(sequencer.seq_item_export);
  endfunction
endclass
