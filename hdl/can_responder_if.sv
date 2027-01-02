// SPDX-License-Identifier: Apache-2.0
package can_responder_pkg;
  timeunit 1ns; timeprecision 1ps;
  // Dominant arbitration bits compare before recessive bits.
  function automatic bit [31:0] arbitration_key(input bit [28:0] identifier,
      input bit ide,rtr);
    if(ide) return {identifier[28:18],2'b11,identifier[17:0],rtr};
    return {identifier[10:0],rtr,1'b0,19'b0};
  endfunction

  typedef enum {TDC_DISABLED,TDC_MANUAL,TDC_AUTOMATIC} tdc_mode_t;
  localparam int unsigned CAN_FD_PROTOCOL_EXCEPTION=18;

  typedef struct packed {
    int unsigned no_ack,lost_arbitration,bit_error;
  } retry_budget_t;

  function automatic bit admit_retry(input int unsigned cause,input retry_budget_t budget,
      ref retry_budget_t used);
    case(cause)
      2: if(used.no_ack<budget.no_ack) begin used.no_ack++; return 1; end
      3: if(used.lost_arbitration<budget.lost_arbitration) begin used.lost_arbitration++; return 1; end
      6: if(used.bit_error<budget.bit_error) begin used.bit_error++; return 1; end
      default: ;
    endcase
    return 0;
  endfunction

  class packet;
    longint unsigned ticket;
    int unsigned epoch;
    bit needs_reply;
    bit [63:0] address;
    bit [31:0] id,meta,code;
    bit write,local_ack_intent;
    int unsigned delay_cycles,count;
    logic [31:0] data[$],mask[$],side[$];
    function logic [31:0] word(int unsigned i);
      return i<data.size()?data[i]:0;
    endfunction
    function logic [31:0] strobe(int unsigned i);
      return i<mask.size()?mask[i]:'1;
    endfunction
    function logic [31:0] aux(int unsigned i);
      return i<side.size()?side[i]:0;
    endfunction
  endclass
  // Acceptance controls delivery counts only. The decoder and ACK policy
  // still see every frame, including unmatched and invalid traffic.
  typedef struct packed {
    bit [28:0] id_value,id_mask;
    bit [4:0] meta_value,meta_mask;
    bit [3:0] dlc_value,dlc_mask;
    bit deliver;
  } rx_rule_t;

  class rx_filter;
    rx_rule_t rules[$];
    function int match_index(packet f);
      if(f==null || f.code!=0) return -1;
      foreach(rules[i]) begin
        if(((f.id^rules[i].id_value)&rules[i].id_mask)==0 &&
           ((f.meta^rules[i].meta_value)&rules[i].meta_mask)==0 &&
           ((f.count^rules[i].dlc_value)&rules[i].dlc_mask)==0) return i;
      end
      return -1;
    endfunction
    bit [28:0] id_value,id_mask;
    bit [4:0] meta_value,meta_mask;
    bit [3:0] dlc_value,dlc_mask;
    function bit accepts(packet f);
      if(rules.size()) begin
        int index;
        index=match_index(f);
        return index>=0 && rules[index].deliver;
      end
      if(f==null || f.code!=0) return 0;
      return ((f.id^id_value)&id_mask)==0 &&
             ((f.meta^meta_value)&meta_mask)==0 &&
             ((f.count^dlc_value)&dlc_mask)==0;
    endfunction
  endclass
endpackage

interface can_responder_if  (
  input logic clk,rst_n,
  input logic rx,output wire tx
);
  timeunit 1ns; timeprecision 1ps;
  import can_responder_pkg::*;
  mailbox #(packet) requests=new();
  mailbox #(packet) replies=new();
  bit blocking_reply=0;
  bit running=0;
  bit flush_on_reset=0;
  int unsigned reset_epoch=0;
  bit ticket_mode=0;
  event answer_available;
  packet issued[longint unsigned],answers[longint unsigned];
  task automatic next_reply(output packet p);
    if(blocking_reply) replies.get(p);
    else if(!replies.try_get(p)) p=new();
  endtask

  can_if link(clk,rst_n);
  assign link.rx=rx;
  bit bus_monitoring;
  assign tx=bus_monitoring?1'b1:link.tx;
  int unsigned filter_mask=0,filter_id=0,retry_limit=3,tx_errors,rx_errors;
  retry_budget_t timed_retry_budget='1,timed_retry_admissions;

  typedef enum {ERROR_ACTIVE,ERROR_PASSIVE,BUS_OFF} node_state_e;
  int unsigned sjw=1,sample_percent=75;
  int unsigned data_sample_percent=0;
  // All ones inherits the nominal tick adjustment. Zero disables correction.
  int unsigned data_sjw_ticks='1;
  function automatic int unsigned sample_tick(input int unsigned ticks,input bit fast);
    int unsigned pct;
    pct=(fast && data_sample_percent)?data_sample_percent:sample_percent;
    if(!pct || pct>=100 || !ticks) $fatal(1,"Invalid CAN tick sample point");
    return 64'(ticks)*pct/100;
  endfunction
  bit auto_error_flags=0;
  bit restricted_operation,restricted_resync;
  // Bosch predecessor FD format. Configure while the bus is idle.
  bit non_iso_fd;
  bit fd_tolerant_classical;
  bit protocol_exception_enable=1;
  bit protocol_exception_integrating;
  int unsigned protocol_exception_events=0,protocol_exception_idle_bits=0;
  longint unsigned protocol_exception_dominant_epoch=0;
  always @(rx) if(rx!==1) protocol_exception_dominant_epoch++;
  always @(negedge rst_n) begin
    protocol_exception_integrating=fd_tolerant_classical;
    protocol_exception_events=0;
    protocol_exception_idle_bits=0;
  end
  bit overload_enabled,gap_idle,gap_sof,gap_resync;
  int unsigned overload_requested,overload_sent,overload_reactive,overload_timeouts;
  int unsigned overload_budget=128;
  bit transmit_pause_enable,transmit_pause_pending,transmit_pause_at_gap;
  realtime transmit_pause_boundary;
  longint unsigned transmit_pause_tick=0,transmit_pause_start_tick,transmit_pause_epoch;
  always @(negedge clk) if(transmit_pause_pending) transmit_pause_tick<=transmit_pause_tick+1;
  always @(negedge rst_n) transmit_pause_pending=0;

  function automatic void set_restricted_operation(input bit enable);
    if(enable && !restricted_operation) begin
      restricted_resync=1;
      overload_requested=0;
    end else if(!enable) restricted_resync=0;
    restricted_operation=enable;
    transmit_pause_pending=0;
    gap_idle=0; gap_sof=0; gap_resync=0;
  endfunction

  function automatic void set_bus_monitoring(input bit enable);
    if(enable==bus_monitoring) return;
    link.tx=1;
    transmit_pause_pending=0;
    gap_idle=0; gap_sof=0; gap_resync=1; retry_boundary=0;
    if(enable) begin
      overload_requested=0;
      rtr_cancelled+=rtr_pending.size()+rtr_waiting.num();
      rtr_pending.delete(); rtr_waiting.delete(); rtr_external_ready=0;
      issued.delete(); answers.delete();
    end
    bus_monitoring=enable;
  endfunction

  function automatic bit request_overload(input int unsigned count=1);
    if(!overload_enabled || restricted_operation || bus_monitoring || $isunknown(count) ||
       !count || count>2-overload_requested) return 0;
    overload_requested+=count;
    return 1;
  endfunction
  function automatic node_state_e node_state();
    if(tx_errors>=256) return BUS_OFF;
    if(tx_errors>=128 || rx_errors>=128) return ERROR_PASSIVE;
    return ERROR_ACTIVE;
  endfunction
  bit sampling_fast;
  real nominal_sample=0.8,data_sample=0.7;
  bit fault_active,fault_tx,fault_ack;
  int unsigned active_flags,passive_flags,flag_errors,long_dominant_events;
  int unsigned recovery_groups,recovery_run;
  longint unsigned recovery_samples;
  function automatic void record_event(input bit transmitter,success,arbitration_lost,ack_only);
    if(bus_monitoring) begin
      if(transmitter) return;
      if(!success) gap_resync=1;
    end
    if(restricted_operation) begin
      if(!transmitter && !success) restricted_resync=1;
      return;
    end
    // A fault that crosses the passive threshold still uses an active flag.
    if(!success && !arbitration_lost) begin
      fault_active=node_state()==ERROR_ACTIVE;
      fault_tx=transmitter; fault_ack=ack_only;
    end
    if(node_state()==BUS_OFF || arbitration_lost) return;
    if(transmitter) begin
      if(success) begin if(tx_errors) tx_errors--; end
      else if(!(ack_only && node_state()==ERROR_PASSIVE)) tx_errors+=8;
    end else if(success) begin
      if(rx_errors>127) rx_errors=127;
      else if(rx_errors) rx_errors--;
    end else rx_errors++;
  endfunction
  realtime nominal_ns=0,data_ns=0,nominal_sjw_ns=0,data_sjw_ns=0;
  realtime previous_fall=-1;
  tdc_mode_t tdc_mode=TDC_DISABLED;
  realtime tdc_offset_ns,tdc_manual_delay_ns,tdc_filter_ns;
  realtime tdc_delay_ns,tdc_ssp_ns,tdc_started;
  bit tdc_measuring,tdc_valid,tdc_config_error;
  int unsigned tdc_comparisons;

  always @(negedge rx or negedge rst_n) begin
    if(rst_n!==1) begin
      previous_fall=-1;
      tdc_measuring=0;
    end else begin
      previous_fall=$realtime;
      if(tdc_measuring && rx===0 && $realtime-tdc_started+tdc_offset_ns>=tdc_filter_ns) begin
        tdc_delay_ns=$realtime-tdc_started;
        tdc_measuring=0;
      end
    end
  end

  function automatic bit configure_tx_tdc(input tdc_mode_t mode,input realtime offset_ns=0,
      input realtime manual_delay_ns=0,filter_ns=0);
    if(!(mode inside {TDC_DISABLED,TDC_MANUAL,TDC_AUTOMATIC}) ||
       offset_ns<0 || manual_delay_ns<0 || filter_ns<0) return 0;
    if(mode!=TDC_DISABLED && offset_ns<0.001) return 0;
    tdc_mode=mode; tdc_offset_ns=offset_ns;
    tdc_manual_delay_ns=manual_delay_ns; tdc_filter_ns=filter_ns;
    return 1;
  endfunction

  function automatic void clear_tdc_observations();
    tdc_measuring=0; tdc_valid=0; tdc_config_error=0;
    tdc_comparisons=0; tdc_delay_ns=0; tdc_ssp_ns=0;
  endfunction

  function automatic bit tdc_timing_valid();
    return nominal_ns*nominal_sample>=0.001 && nominal_ns*(1.0-nominal_sample)>=0.001 &&
           data_ns*data_sample>=0.001 && data_ns*(1.0-data_sample)>=0.001 &&
           tdc_offset_ns>=0.001 && tdc_offset_ns<data_ns &&
           (tdc_mode!=TDC_MANUAL || tdc_manual_delay_ns+tdc_offset_ns<6.0*data_ns);
  endfunction

  typedef struct {
    realtime due;
    bit expected;
    int unsigned position;
  } tdc_sample_t;
  typedef tdc_sample_t tdc_queue_t[$];

  function automatic realtime tdc_quantize(input realtime ns);
    return $floor(ns*1000.0+0.5)/1000.0;
  endfunction

  // Drain all comparisons due in this interval while leaving the TX bit
  // period intact, even when a comparison belongs to an earlier bit.
  task automatic tdc_wait(input realtime duration,ref tdc_queue_t pending,
      output bit mismatch,output int unsigned failed_position);
    realtime deadline,delay_ns;
    tdc_sample_t entry;
    mismatch=0; failed_position=0;
    deadline=tdc_quantize($realtime+duration);
    while(pending.size() && pending[0].due<=deadline) begin
      entry=pending.pop_front();
      delay_ns=tdc_quantize(entry.due-$realtime);
      if(delay_ns>0.0) #(delay_ns);
      tdc_comparisons++;
      if(!mismatch && rx!==entry.expected) begin
        mismatch=1; failed_position=entry.position;
      end
    end
    delay_ns=tdc_quantize(deadline-$realtime);
    if(delay_ns>0.0) #(delay_ns);
  endtask

  task automatic tdc_bit(input bit expected,input int unsigned position,
      ref tdc_queue_t pending,ref bit late_error,ref int unsigned late_position,
      output bit mismatch,output int unsigned failed_position);
    tdc_sample_t entry;
    realtime point;
    point=tdc_quantize(data_ns*data_sample);
    link.tx=expected;
    entry='{tdc_quantize($realtime+tdc_ssp_ns),expected,position};
    pending.push_back(entry);
    tdc_wait(point,pending,mismatch,failed_position);
    if(late_error || mismatch) begin
      if(late_error) failed_position=late_position;
      mismatch=1;
      #(nominal_ns*(1.0-nominal_sample));
    end else
      tdc_wait(tdc_quantize(data_ns)-point,pending,late_error,late_position);
  endtask
  task automatic bit_wait(input int count,ticks,input bit fast);
    if(nominal_ns>0 && data_ns>0) #(count*(fast?data_ns:nominal_ns));
    else repeat(count*ticks) link.tick();
  endtask
  // Resolve the bus at the nominal sample point, not at a drive edge.
  task automatic nominal_bit(input int unsigned ticks,output logic observed);
    int unsigned point;
    if(nominal_ns>0 && data_ns>0) begin
      #(nominal_ns*nominal_sample); observed=rx;
      #(nominal_ns*(1.0-nominal_sample));
    end else begin
      if(!ticks || !sample_percent || sample_percent>=100) $fatal(1,"CAN nominal timing");
      point=longint'(ticks)*sample_percent/100;
      if(point) repeat(point) link.tick();
      else #1ps;
      observed=rx;
      repeat(ticks-point) link.tick();
    end
  endtask

  task automatic sample_protocol_integration(input int unsigned nominal_ticks);
    longint unsigned epoch;
    logic level;
    bit recessive_at_boundary;
    epoch=protocol_exception_dominant_epoch;
    recessive_at_boundary=rx===1;
    nominal_bit(nominal_ticks,level);
    if(rst_n!==1) return;
    if(recessive_at_boundary && level===1 && rx===1 &&
       protocol_exception_dominant_epoch==epoch) protocol_exception_idle_bits++;
    else protocol_exception_idle_bits=0;
    if(protocol_exception_idle_bits==11) begin
      protocol_exception_integrating=0;
      restricted_resync=0;
      gap_resync=0;
    end
  endtask

  task automatic recover_window(input int unsigned nominal_ticks,
      input longint unsigned budget,output bit recovered);
    logic observed;
    recovered=0; recovery_groups=0; recovery_run=0; recovery_samples=0;
    if(node_state()!=BUS_OFF || !nominal_ticks || rst_n!==1) return;
    link.tx=1; sampling_fast=0;
    while(recovery_groups<128 && (!budget || recovery_samples<budget)) begin
      nominal_bit(nominal_ticks,observed);
      if(rst_n!==1) return;
      recovery_samples++;
      recovery_run=observed===1?recovery_run+1:0;
      if(recovery_run==11) begin recovery_groups++; recovery_run=0; end
    end
    if(recovery_groups==128) begin
      tx_errors=0; rx_errors=0; recovered=1;
    end
  endtask
  task automatic recover(input int unsigned nominal_ticks);
    bit recovered;
    recover_window(nominal_ticks,0,recovered);
  endtask

  function automatic void flag_penalty(input bit transmitter);
    if(node_state()==BUS_OFF || bus_monitoring) return;
    if(transmitter) tx_errors+=8;
    else rx_errors+=8;
  endfunction

  // The third intermission bit may already be the next frame's SOF.
  task automatic finish_spacing(input int unsigned ticks,input bit transmitter,
      input bit reactive=0,input bit sampling_after_frame=1);
    logic level;
    int unsigned sent,delimiter,dominant,elapsed;
    bit trigger,flag_fault,locally_requested;
    gap_idle=0; gap_sof=0; gap_resync=0; sampling_fast=0; link.tx=1;
    if(!ticks || rst_n!==1 || node_state()==BUS_OFF) return;
    trigger=reactive; sent=0; elapsed=0;
    forever begin
      locally_requested=overload_enabled && sampling_after_frame &&
                        !restricted_operation && !bus_monitoring && !transmitter && overload_requested!=0;
      if(!trigger && !locally_requested) begin
        for(int i=0;i<3;i++) begin
          nominal_bit(ticks,level);
          if(rst_n!==1 || $isunknown(level)) begin gap_resync=1; return; end
          if(level===0) begin
            if(i==2) begin gap_sof=1; return; end
            trigger=1;
            break;
          end
        end
        if(!trigger) begin gap_idle=1; return; end
      end
      if(restricted_operation) begin restricted_resync=1; return; end
      if(bus_monitoring) begin gap_resync=1; return; end
      if(!overload_enabled || sent==2) begin gap_resync=1; return; end
      if(overload_budget<14 || elapsed+14>overload_budget) begin
        overload_timeouts++; gap_resync=1; return;
      end
      if(trigger) overload_reactive++;
      else overload_requested--;
      overload_sent++; sent++;
      link.tx=0; flag_fault=0; dominant=trigger?1:0;
      repeat(6) begin
        nominal_bit(ticks,level);
        if(rst_n!==1) begin link.tx=1; return; end
        if(level===0) dominant++;
        else begin dominant=0; flag_fault=1; end
      end
      link.tx=1; elapsed+=6;
      if(flag_fault) begin flag_errors++; flag_penalty(transmitter); end
      delimiter=0; trigger=0;
      while(delimiter<8 && node_state()!=BUS_OFF) begin
        if(elapsed>=overload_budget) begin overload_timeouts++; gap_resync=1; return; end
        nominal_bit(ticks,level); elapsed++;
        if(rst_n!==1 || $isunknown(level)) begin gap_resync=1; return; end
        if(level===1) begin
          dominant=0; delimiter++;
        end else if(delimiter==7) begin
          trigger=1;
          break;
        end else begin
          delimiter=0; dominant++;
          if(dominant>=14 && (dominant-14)%8==0) begin
            long_dominant_events++; flag_penalty(transmitter);
          end
        end
      end
      if(node_state()==BUS_OFF) return;
    end
  endtask

  bit interrupted_gap;
  task automatic send_error_flag(input int unsigned nominal_ticks,
      input bit active_flag,transmitter,ack_miss);
    logic observed;
    bit overwritten,flag_fault;
    logic prior;
    int consecutive;
    int run,delimiter;
    bit first_after;
    interrupted_gap=0;
    if(node_state()==BUS_OFF || rst_n!==1 || restricted_operation || bus_monitoring) return;
    sampling_fast=0;
    if(active_flag) active_flags++; else passive_flags++;
    link.tx=!active_flag;
    consecutive=0;
    while(consecutive<6) begin
      nominal_bit(nominal_ticks,observed);
      if(rst_n!==1) begin link.tx=1; return; end
      if(active_flag) consecutive++;
      else if($isunknown(observed)) consecutive=0;
      else consecutive=(prior===observed)?consecutive+1:1;
      prior=observed;
      if(observed===0) overwritten=1;
      if(active_flag && observed!==0) flag_fault=1;
    end
    link.tx=1;
    if(flag_fault) begin flag_errors++; flag_penalty(transmitter); end
    // Only a passive ACK miss with no dominant overwrite is exempt.
    if(!active_flag && transmitter && ack_miss && overwritten) flag_penalty(1);
    run=0; delimiter=0; first_after=1;
    while(delimiter<8 && node_state()!=BUS_OFF) begin
      nominal_bit(nominal_ticks,observed);
      if(rst_n!==1) return;
      if(observed===0) begin
        if(overload_enabled && delimiter==7) begin
          finish_spacing(nominal_ticks,transmitter,1,0);
          interrupted_gap=!gap_idle || node_state()==ERROR_PASSIVE;
          return;
        end
        if(first_after && !transmitter) flag_penalty(0);
        run++; delimiter=0;
        if(run%8==0) begin
          long_dominant_events++; flag_penalty(transmitter);
        end
      end else begin
        run=0;
        delimiter=observed===1?delimiter+1:0;
      end
      first_after=0;
    end
    if(node_state()==BUS_OFF) return;
    if(overload_enabled) begin
      finish_spacing(nominal_ticks,transmitter,0,0);
      interrupted_gap=!gap_idle || node_state()==ERROR_PASSIVE;
      return;
    end
    // A receiver must remain available to sample the next SOF.
    if(transmitter) begin
      repeat(node_state()==ERROR_PASSIVE?11:3) begin
        nominal_bit(nominal_ticks,observed);
        if(observed!==1 || rst_n!==1) begin interrupted_gap=1; return; end
      end
    end
  endtask

  task automatic error_flag(input int unsigned nominal_ticks);
    send_error_flag(nominal_ticks,node_state()==ERROR_ACTIVE,1,0);
  endtask
  bit retry_boundary;
  realtime flag_finished;
  task automatic report_fault(input int unsigned nominal_ticks);
    send_error_flag(nominal_ticks,fault_active,fault_tx,fault_ack);
    retry_boundary=!restricted_operation && !bus_monitoring && fault_tx && !interrupted_gap && rst_n===1 && node_state()!=BUS_OFF;
    flag_finished=$realtime;
  endtask

  function automatic bit reportable_rx_fault(input packet frame);
    return frame!=null && frame.code!=0 && frame.code!=CAN_FD_PROTOCOL_EXCEPTION;
  endfunction

  // Enter on a bit boundary and return at the next boundary.



  // BRS uses nominal timing up to its sample point and data timing
  // thereafter. The CRC delimiter makes the opposite transition.
  task automatic sample_fd(input int ticks,output logic v,
      input bit brs_slot=0,input int next_ticks=0);
    int sp,lim,phase;
    int unsigned jump;
    logic last;
    bit adjusted;
    if(nominal_ns>0 && data_ns>0) begin
      realtime duration,point,start_at,limit,adjust;
      duration=sampling_fast?data_ns:nominal_ns;
      point=duration*(sampling_fast?data_sample:nominal_sample);
      if(point<0.001 || duration-point<0.001) $fatal(1,"Invalid CAN sample");
      start_at=$realtime; limit=sampling_fast?data_sjw_ns:nominal_sjw_ns;
      if(limit<0 || limit>=duration-point || limit>=point) $fatal(1,"CAN SJW");
      #(point);
      adjust=previous_fall-start_at;
      if(adjust>0 && limit>0) begin
        if(adjust>limit) adjust=limit;
        #(adjust); v=rx;
        if(next_ticks && (!brs_slot || v===1))
          #(brs_slot?data_ns*(1.0-data_sample):nominal_ns*(1.0-nominal_sample));
        else #(duration-point);
      end else begin
        v=rx;
        if(next_ticks && (!brs_slot || v===1)) begin
          #(brs_slot?data_ns*(1.0-data_sample):nominal_ns*(1.0-nominal_sample));
        end else if(limit>0) begin
          fork begin
            fork
              #(duration-point);
              begin
                @(negedge rx);
                if($realtime<start_at+duration-limit) #(start_at+duration-limit-$realtime);
              end
            join_any
            disable fork;
          end join
        end else #(duration-point);
      end
      return;
    end
    lim=ticks; sp=sample_tick(ticks,sampling_fast);
    jump=(sampling_fast && data_sjw_ticks!='1)?data_sjw_ticks:sjw;
    if(sp>=ticks) sp=ticks-1;
    adjusted=0; last=rx;
    for(int i=0;i<lim;i++) begin
      if(!adjusted && last===1 && rx===0 && ticks>2) begin
        if(i<=sp) begin
          phase=i<jump?i:jump; lim+=phase; sp+=phase;
        end else begin
          phase=lim-i<jump?lim-i:jump; lim-=phase;
          if(lim<=i) break;
        end
        adjusted=1;
      end
      if(i==sp) begin
        if(!sp) #1ps;
        v=rx;
        if(next_ticks && (!brs_slot || v===1)) begin
          lim=i+next_ticks-sample_tick(next_ticks,brs_slot);
          adjusted=1;
        end
      end
      last=rx; link.tick();
    end
  endtask
  function automatic int fd_length(input bit [3:0] dlc);
    case(dlc)
      9:return 12; 10:return 16; 11:return 20; 12:return 24;
      13:return 32; 14:return 48; 15:return 64; default:return dlc;
    endcase
  endfunction
  bit arbitration_lost,tx_bit_error;
  bit follow_winner=0,ack_winner=1,fd_source_running=0;
  packet last_winner;
  // A prefix ends exactly at the arbitration loss sample. Its bits have
  // already consumed bus time, including dynamic stuff bits.
  typedef bit wire_prefix_t[$];
  int unsigned lost_at;
  function automatic bit valid_frame(input packet frame,input bit ide,brs,classical,rtr);
    if(frame==null || frame.count>15 || frame.id>(ide?'h1fffffff:'h7ff)) return 0;
    if(classical) return !brs && frame.data.size()==(rtr?0:(frame.count>8?8:frame.count));
    return !fd_tolerant_classical && !rtr && frame.data.size()==fd_length(frame.count);
  endfunction
  task automatic fd_send(input packet frame,input bit ide,brs,esi,
                         input int unsigned nominal_ticks,data_ticks,output bit ack,
                         input bit classical=0,rtr=0,input int unsigned pause_search_limit=256);
    bit raw[$],coded[$],prev,feedback;
    bit [3:0] dlc,sbc;
    bit [20:0] crc,poly;
    int width,stuff_width,stuffs,streak,rate_index,rate_index_coded,res_index_coded,base_tail;
    int unsigned failed_position,late_position;
    bit use_tdc,mismatch,late_error;
    tdc_queue_t pending;
    bit arbitration_slot[int],arbitration_stuff[int];
    int last_arbitration_bit;
    wire_prefix_t sampled;
    last_winner=null;
    ack=0; arbitration_lost=0; tx_bit_error=0; lost_at=0;
    clear_tdc_observations();
    if(restricted_operation || bus_monitoring || protocol_exception_integrating ||
       tx_errors>=256 || !valid_frame(frame,ide,brs,classical,rtr) || !nominal_ticks || !data_ticks) return;
    if(transmit_pause_enable && transmit_pause_pending) begin
      int unsigned admission;
      seek_bus(nominal_ticks,data_ticks,pause_search_limit,0,1,ack_idle,0,0,0,admission);
      if(admission || restricted_operation || bus_monitoring) return;
    end
    dlc=frame.count;
    stuff_width=non_iso_fd?0:4;
    late_error=0; late_position=0;
    use_tdc=!classical && brs && tdc_mode!=TDC_DISABLED;
    if(use_tdc && !tdc_timing_valid()) begin
      tdc_config_error=1;
      return;
    end
    if(use_tdc && tdc_mode==TDC_MANUAL) begin
      tdc_delay_ns=tdc_manual_delay_ns;
      tdc_ssp_ns=tdc_quantize(tdc_delay_ns+tdc_offset_ns);
      tdc_valid=1;
    end
    raw.push_back(0);
    for(int j=10;j>=0;j--) raw.push_back(frame.id[j+(ide?18:0)]);
    raw.push_back(ide || rtr); raw.push_back(ide);
    if(ide) begin
      for(int j=17;j>=0;j--) raw.push_back(frame.id[j]);
      raw.push_back(rtr);
    end
    if(classical) begin
      if(ide) raw.push_back(0); // r1
      raw.push_back(0); // r0
      rate_index=-1;
      rate_index_coded=-1;
    end else begin
      raw.push_back(1); raw.push_back(0); raw.push_back(brs);
      rate_index=raw.size()-1; raw.push_back(esi);
    end
    for(int j=3;j>=0;j--) raw.push_back(dlc[j]);
    foreach(frame.data[i]) for(int j=7;j>=0;j--) raw.push_back(frame.data[i][j]);
    if(classical) begin
      bit [14:0] residue;
      residue=0;
      foreach(raw[i]) begin
        feedback=residue[14]^raw[i];
        residue<<=1;
        if(feedback) residue^=15'h4599;
      end
      for(int j=14;j>=0;j--) raw.push_back(residue[j]);
    end
    streak=0; stuffs=0;
    foreach(raw[i]) begin
      if(streak==5) begin
        prev=!prev;
        if(i<=(ide?32:12) && prev) arbitration_stuff[coded.size()]=1;
        coded.push_back(prev); stuffs++; streak=1;
      end
      // A dominant level replacing a recessive stuff bit is a bit error.
      if(i>=1 && i<=(ide?32:12)) begin
        arbitration_slot[coded.size()]=1;
        last_arbitration_bit=coded.size();
      end
      if(i==rate_index) rate_index_coded=coded.size();
      if(!classical && i==rate_index-1) res_index_coded=coded.size();
      coded.push_back(raw[i]); streak=raw[i]==prev?streak+1:1; prev=raw[i];
    end
    if(classical) begin
      if(streak==5) coded.push_back(!prev);
      width=0;
    end else begin
      sbc[3:1]=stuffs[2:0]^(stuffs[2:0]>>1); sbc[0]=^sbc[3:1];
      width=frame.data.size()<=16?17:21;
      poly=width==17?21'h1685b:21'h102899;
      crc=non_iso_fd?'0:21'd1<<(width-1);
      for(int i=0;i<coded.size()+stuff_width;i++) begin
        feedback=crc[width-1]^(i<coded.size()?coded[i]:sbc[3-i+coded.size()]);
        crc<<=1; if(feedback) crc^=poly;
      end
    end
    foreach(coded[i]) begin
      logic observed;
      bit fast;
      fast=brs && i>rate_index_coded;
      if(use_tdc && fast) begin
        tdc_bit(coded[i],i,pending,late_error,late_position,mismatch,failed_position);
        if(mismatch) begin fail_tx(failed_position,nominal_ticks); return; end
        continue;
      end
      if(use_tdc && tdc_mode==TDC_AUTOMATIC && i==res_index_coded) begin
        tdc_started=$realtime; tdc_measuring=1;
      end
      link.tx=coded[i];
      if(nominal_ns>0 && data_ns>0) begin
        realtime duration,point,filter_wait;
        duration=fast?data_ns:nominal_ns; point=duration*(fast?data_sample:nominal_sample);
        filter_wait=tdc_filter_ns-tdc_offset_ns;
        if(tdc_measuring && filter_wait>0.0 && filter_wait<point) begin
          #(filter_wait);
          if(tdc_measuring && rx===0) begin
            tdc_delay_ns=$realtime-tdc_started; tdc_measuring=0;
          end
          #(point-filter_wait);
        end else #(point);
        observed=rx;
        if(use_tdc && tdc_mode==TDC_AUTOMATIC && i==res_index_coded) begin
          tdc_ssp_ns=tdc_quantize(tdc_delay_ns+tdc_offset_ns);
          tdc_valid=!tdc_measuring && tdc_ssp_ns<6.0*data_ns;
          tdc_measuring=0;
        end
        if(brs && i==rate_index_coded) #(data_ns*(1.0-data_sample));
        else #(duration-point);
      end else begin
        int ticks,point;
        ticks=fast?data_ticks:nominal_ticks; point=sample_tick(ticks,fast);
        if(!point) #1ps;
        repeat(point) link.tick(); observed=rx;
        if(brs && i==rate_index_coded) repeat(data_ticks-sample_tick(data_ticks,1)) link.tick();
        else repeat(ticks-point) link.tick();
      end
      if(use_tdc && i==res_index_coded && !tdc_valid) begin
        fail_tx(i,nominal_ticks); return;
      end
      if((follow_winner || fd_tolerant_classical) && i<=last_arbitration_bit)
        sampled.push_back(observed);
      if(observed!==coded[i]) begin
        link.tx=1; lost_at=i;
        arbitration_lost=arbitration_slot.exists(i) && coded[i] && observed===0;
        tx_bit_error=!arbitration_lost;
        if(arbitration_stuff.exists(i) && observed===0) begin
          fault_active=node_state()==ERROR_ACTIVE; fault_tx=1; fault_ack=0;
        end else record_event(1,0,arbitration_lost,0);
        if(arbitration_lost && (follow_winner || fd_tolerant_classical)) begin
          packet winner;
          decode_wire(nominal_ticks,data_ticks,ack_winner,winner,sampled);
          sampling_fast=0;
          if(!fd_source_running) notify_request(winner);
          last_winner=winner;
          if(reportable_rx_fault(winner) && auto_error_flags) report_fault(nominal_ticks);
        end else if(tx_bit_error && auto_error_flags) report_fault(nominal_ticks);
        return;
      end
    end
    begin
      logic observed;
      bit expected;
      int ticks;
      ticks=brs?data_ticks:nominal_ticks;
      sampling_fast=brs;
      if(!classical) for(int i=0;i<width+stuff_width;i++) begin
        if(i%4==0) begin
          expected=!link.tx;
          if(use_tdc) begin
            tdc_bit(expected,coded.size()+i+i/4,pending,late_error,late_position,mismatch,failed_position);
            if(mismatch) begin fail_tx(failed_position,nominal_ticks); return; end
          end else begin
            link.tx=expected; sample_fd(ticks,observed);
            if(observed!==expected) begin
              fail_tx(coded.size()+i+i/4,nominal_ticks); return;
            end
          end
        end
        expected=i<stuff_width?sbc[3-i]:crc[width+stuff_width-1-i];
        if(use_tdc) begin
          tdc_bit(expected,coded.size()+i+i/4+1,pending,late_error,late_position,mismatch,failed_position);
          if(mismatch) begin fail_tx(failed_position,nominal_ticks); return; end
        end else begin
          link.tx=expected; sample_fd(ticks,observed);
          if(observed!==expected) begin
            fail_tx(coded.size()+i+i/4+1,nominal_ticks); return;
          end
        end
      end
      // Number of transmitted bits before the CRC delimiter.
      base_tail=coded.size()+(classical?0:width+stuff_width+(width+stuff_width+3)/4);
      link.tx=1;
      if(use_tdc) begin
        tdc_wait(data_ns*data_sample,pending,mismatch,failed_position);
        pending.delete();
        #(nominal_ns*(1.0-nominal_sample));
        if(late_error || mismatch) begin
          fail_tx(late_error?late_position:failed_position,nominal_ticks); return;
        end
      end else begin
        sample_fd(ticks,observed,0,brs?nominal_ticks:0);
        if(observed!==1) begin fail_tx(base_tail,nominal_ticks); return; end
      end
      sampling_fast=0;
      sample_fd(nominal_ticks,observed);
      // FD accepts one additional recessive CRC delimiter before ACK.
      if(!classical && observed===1) begin
        base_tail++;
        sample_fd(nominal_ticks,observed);
      end
      if($isunknown(observed)) begin fail_tx(base_tail+1,nominal_ticks); return; end
      if(observed!==0) begin
        record_event(1,0,0,1);
        if(auto_error_flags) report_fault(nominal_ticks);
        else bit_wait(11,nominal_ticks,0);
        return;
      end
      // The ACK delimiter and seven EOF bits must be recessive.
      for(int i=0;i<8;i++) begin
        sample_fd(nominal_ticks,observed);
        if(observed!==1) begin fail_tx(base_tail+2+i,nominal_ticks); return; end
      end
      ack=1; record_event(1,1,0,0);
      transmit_pause_pending=transmit_pause_enable && rst_n===1;
      transmit_pause_at_gap=0;
      if(overload_enabled || transmit_pause_pending) finish_spacing(nominal_ticks,1);
      else bit_wait(3,nominal_ticks,0);
      if(transmit_pause_pending) begin
        transmit_pause_at_gap=gap_idle;
        transmit_pause_boundary=$realtime;
        transmit_pause_start_tick=transmit_pause_tick;
        transmit_pause_epoch=protocol_exception_dominant_epoch;
      end
    end
  endtask

  task automatic fail_tx(input int unsigned position,nominal_ticks);
    sampling_fast=0; link.tx=1;
    lost_at=position; tx_bit_error=1;
    record_event(1,0,0,0);
    if(auto_error_flags) report_fault(nominal_ticks);
  endtask

  // Exact RTR filters for the continuously listening mixed-rate node.
  // An entry is persistent. Snapshot payload and ticket at successful decode.
  typedef bit [33:0] rtr_key_t;
  packet rtr_rules[rtr_key_t],rtr_pending[$],rtr_waiting[longint unsigned];
  int unsigned rtr_capacity=0,rtr_search_limit=256;
  bit rtr_priority_order=0,rtr_external_ready;
  longint unsigned rtr_matches,rtr_overflow,rtr_sent,rtr_failed,rtr_cancelled;
  longint unsigned last_rtr_ticket;
  int unsigned last_rtr_status;
  event rtr_finished;

  bit listen_idle,ack_idle=1,known_idle;
  int unsigned defer_bits,idle_samples;
  packet idle_frames[$];

  task automatic idle();
    link.idle(); link.ack_enabled=1; tx_errors=0; rx_errors=0;
    recovery_samples=0; recovery_groups=0; recovery_run=0;
    retry_boundary=0; gap_idle=0; gap_sof=0; gap_resync=0;
    transmit_pause_pending=0;
    restricted_resync=restricted_operation;
    gap_resync=bus_monitoring;
    protocol_exception_integrating=fd_tolerant_classical;
    protocol_exception_events=0; protocol_exception_idle_bits=0;
    overload_requested=0; overload_sent=0; overload_reactive=0; overload_timeouts=0;
    rtr_cancelled+=rtr_pending.size(); rtr_pending.delete();
    rtr_cancelled+=rtr_waiting.num(); rtr_waiting.delete();
    rtr_external_ready=0;
    active_flags=0; passive_flags=0; flag_errors=0; long_dominant_events=0;
    sampling_fast=0;
  endtask

  task automatic respond();
    packet q,r;
    logic [31:0] data[$], info[$], empty[$];
    int unsigned rc;
    if(node_state()==BUS_OFF) begin recover(1); return; end
    if(fd_tolerant_classical || restricted_operation || bus_monitoring || overload_enabled) begin
      fd_receive(rx_nominal_ticks,rx_data_ticks,1,q);
      if(q!=null) begin
        notify_request(q);
        if(auto_error_flags && reportable_rx_fault(q)) report_fault(rx_nominal_ticks);
      end
      return;
    end
    link.capture_frame(data,info,rc);
    if(rc!=0) begin record_event(0,0,0,0); if(auto_error_flags) report_fault(1); return; end
    record_event(0,1,0,0);
    if(info.size()<2) return;
    q=new(); q.id=info[0][28:0]; q.meta=info[0]; q.count=info[1]; q.data=data;
    if(!(info[0][29] && ((q.id & filter_mask)==(filter_id & filter_mask)))) begin
      notify_request(q); return;
    end
    begin
      request_reply(q,r);
      if(restricted_operation || bus_monitoring || r.data.size()!=q.count || tx_errors>=256) return;
      repeat(r.delay_cycles) link.tick();
      for(int i=0;i<=retry_limit;i++) begin
        link.transfer_block(q.id,q.meta[30],0,q.count,r.data,empty,info,rc);
        if(!rc) begin record_event(1,1,0,0); break; end
        record_event(1,0,rc==3,0);
        if(tx_errors>=256) break;
      end
    end
  endtask


  task automatic release_tx();
    link.idle();
  endtask
  always @(negedge rst_n) if(fd_source_running) idle();
  bit mixed_fd_rx=0;
  function automatic bit mixed_receive_enabled();
    return mixed_fd_rx || fd_tolerant_classical;
  endfunction

  int unsigned rx_nominal_ticks=1,rx_data_ticks=1;
  task automatic serve();
    if(running || fd_source_running) $fatal(1,"CAN node already active");
    if(rtr_capacity) begin
      if(!mixed_receive_enabled() || !rtr_search_limit)
        $fatal(1,"RTR table requires mixed receive and a search budget");
      listen_idle=1; ack_idle=1; follow_winner=1; ack_winner=1;
    end
    running=1;
    idle();
    forever begin
      wait(rst_n===1);
      fork
        begin
          forever begin
            bit monitoring_at_entry;
            monitoring_at_entry=bus_monitoring;
            fork
              begin
                if(mixed_receive_enabled() || restricted_operation || monitoring_at_entry || overload_enabled) begin
                  if(!rx_nominal_ticks || !rx_data_ticks) $fatal(1,"Invalid CAN sample periods");
                  fd_run(rx_nominal_ticks,rx_data_ticks);
                end else forever respond();
              end
              wait(bus_monitoring!=monitoring_at_entry);
            join_any
            disable fork;
            link.tx=1;
          end
        end
        wait(rst_n!==1);
      join_any
      disable fork;
      idle();
      reset_epoch++;
      issued.delete(); answers.delete();
      if(flush_on_reset) discard_queued();
    end
  endtask
task automatic fd_receive(input int unsigned nominal_ticks,data_ticks,input bit acknowledge,
      output packet frame);
    wire_prefix_t empty_prefix;
    decode_wire(nominal_ticks,data_ticks,acknowledge,frame,empty_prefix);
  endtask

  task automatic receive_eof(input int unsigned nominal_ticks,input packet frame);
    logic level;
    bit eof_trigger;
    for(int i=0;i<8;i++) begin
      sample_fd(nominal_ticks,level);
      if(i==7 && level===0 && frame.code==0 && (overload_enabled || restricted_operation ||
                                                bus_monitoring || transmit_pause_enable))
        eof_trigger=1;
      else if(level!==1) frame.code=4;
      if(auto_error_flags && frame.code) break;
    end
    if(frame.code==0) transmit_pause_pending=0;
    record_event(0,frame.code==0,0,0);
    if(frame.code==0 && (overload_enabled || restricted_operation || bus_monitoring || transmit_pause_enable))
      finish_spacing(nominal_ticks,0,eof_trigger);
  endtask

  task automatic decode_wire(input int unsigned nominal_ticks,data_ticks,input bit acknowledge,
      output packet frame,input wire_prefix_t prefix,input bit wake_on_reply=0);
    int cursor;
    bit raw[$],coded[$],prior,ide,fast,fb;
    logic v;
    bit [3:0] sbc;
    bit [20:0] crc,poly;
    int width,stuff_width,header,streak,stuffs,n,period,dlc,base;
    wire_prefix_t input_bits;
    input_bits=prefix;
    frame=new(); link.tx=1;
    if(!nominal_ticks || !data_ticks || node_state()==BUS_OFF) begin frame.code=1; return; end
    sampling_fast=0;
    cursor=0;
    if(protocol_exception_integrating) begin
      gap_sof=0; gap_idle=0; input_bits.delete();
      while(protocol_exception_integrating && rst_n===1) sample_protocol_integration(nominal_ticks);
      if(rst_n!==1) begin frame=null; return; end
    end
    if(restricted_resync || gap_resync) begin
      int unsigned recessive;
      recessive=0; gap_sof=0; gap_idle=0; input_bits.delete();
      while(recessive<11) begin
        nominal_bit(nominal_ticks,v);
        if(rst_n!==1) begin frame=null; return; end
        recessive=v===1?recessive+1:0;
      end
      restricted_resync=0; gap_resync=0;
    end
    if(!input_bits.size() && gap_sof) input_bits.push_back(0);
    gap_sof=0; gap_idle=0;
    if(!input_bits.size()) begin
      if(nominal_ns>0 && data_ns>0) wait(rx===1 || (wake_on_reply && rtr_external_ready));
      else while(rx!==1 && !(wake_on_reply && rtr_external_ready)) link.tick();
      if(wake_on_reply && rtr_external_ready) begin frame=null; return; end
      if(nominal_ns>0 && data_ns>0) wait(rx===0 || (wake_on_reply && rtr_external_ready));
      else while(rx!==0 && !(wake_on_reply && rtr_external_ready)) link.tick();
      if(rx!==0) begin frame=null; return; end
    end
    period=nominal_ticks; streak=0; stuffs=0; n=0; header=0;
    forever begin
      if(cursor<input_bits.size()) begin
        v=input_bits[cursor]; cursor++;
      end else if(header && raw.size()==header-6 && streak!=5) sample_fd(period,v,1,data_ticks);
      else sample_fd(period,v);
      if($isunknown(v)) begin frame.code=2; record_event(0,0,0,0); return; end
      coded.push_back(v);
      if(streak==5) begin
        if(v==prior) begin frame.code=3; record_event(0,0,0,0); return; end
        prior=v; streak=1; stuffs++; continue;
      end
      streak=prior==v?streak+1:1; prior=v; raw.push_back(v);
      if(raw.size()==14) begin ide=raw[13]; header=ide?41:22; end
      if(header && raw.size()==header-7 && !v) begin
          // Classical FDF position is dominant. Retain the running destuffer.
          bit remote_frame;
          bit [14:0] residue;
          remote_frame=raw[ide?32:12]; header=ide?39:19;
          while(!n || raw.size()<n+15 || streak==5) begin
            sample_fd(period,v);
            if($isunknown(v) || (streak==5 && v==prior)) begin
              frame.code=3; record_event(0,0,0,0); return;
            end
            if(streak==5) begin prior=v; streak=1; continue; end
            streak=prior==v?streak+1:1; prior=v; raw.push_back(v);
            if(raw.size()==header) begin
              dlc=0;
              for(int i=header-4;i<header;i++) dlc=2*dlc+raw[i];
              n=header+(remote_frame?0:8*(dlc>8?8:dlc));
            end
          end
          frame.count=dlc; frame.meta={remote_frame,ide,2'b00};
          for(int i=1;i<=11;i++) frame.id=(frame.id<<1)|raw[i];
          if(ide) for(int i=14;i<=31;i++) frame.id=(frame.id<<1)|raw[i];
          residue=0;
          foreach(raw[i]) begin
            fb=residue[14]^raw[i]; residue<<=1; if(fb) residue^=15'h4599;
          end
          if(residue) frame.code=6;
          for(int i=header;i<n;i+=8) begin
            frame.data.push_back(0); base=frame.data.size()-1;
            for(int j=0;j<8;j++) frame.data[base][7-j]=raw[i+j];
          end
          sample_fd(period,v); if(v!==1) begin
            frame.code=4;
            if(auto_error_flags) begin record_event(0,0,0,0); return; end
          end
          frame.local_ack_intent=acknowledge && frame.code==0;
          if(frame.local_ack_intent && !bus_monitoring) link.tx=0;
          sample_fd(period,v); frame.side.push_back(v); link.tx=1;
          receive_eof(nominal_ticks,frame);
          return;
        end
      if(header && raw.size()==header-(fd_tolerant_classical?7:6) && v) begin
        bit iso_exception;
        iso_exception=fd_tolerant_classical || !non_iso_fd;
        frame.meta={!iso_exception,1'b1,1'b0,ide,2'b00};
        for(int i=1;i<=11;i++) frame.id=(frame.id<<1)|raw[i];
        if(ide) for(int i=14;i<=31;i++) frame.id=(frame.id<<1)|raw[i];
        if(iso_exception) protocol_exception_events++;
        if(iso_exception && protocol_exception_enable) begin
          frame.code=CAN_FD_PROTOCOL_EXCEPTION;
          protocol_exception_integrating=1;
          protocol_exception_idle_bits=0;
          retry_boundary=0;
        end else begin
          frame.code=4;
          record_event(0,0,0,0);
        end
        return;
      end
      if(header && raw.size()==header-5) begin
        fast=v; sampling_fast=fast; if(fast) period=data_ticks;
      end
      if(header && raw.size()==header) begin
        dlc=0;
        for(int i=header-4;i<header;i++) dlc=2*dlc+raw[i];
        n=header+8*fd_length(dlc);
        frame.count=dlc; frame.meta={non_iso_fd,1'b1,1'b0,ide,fast,raw[header-5]};
        for(int i=1;i<=11;i++) frame.id=(frame.id<<1)|raw[i];
        if(ide) for(int i=14;i<=31;i++) frame.id=(frame.id<<1)|raw[i];
      end
      if(n && raw.size()==n) break;
    end
    for(int i=header;i<n;i+=8) begin
      frame.data.push_back(0); base=frame.data.size()-1;
      for(int j=0;j<8;j++) frame.data[base][7-j]=raw[i+j];
    end
    width=fd_length(dlc)<=16?17:21;
    poly=width==17?21'h1685b:21'h102899;
    stuff_width=non_iso_fd?0:4;
    crc=non_iso_fd?'0:21'd1<<(width-1);
    foreach(coded[i]) begin
      fb=crc[width-1]^coded[i]; crc<<=1; if(fb) crc^=poly;
    end
    sbc[3:1]=stuffs[2:0]^(stuffs[2:0]>>1); sbc[0]=^sbc[3:1];
    for(int i=0;i<width+stuff_width;i++) begin
      if(i%4==0) begin
        sample_fd(period,v);
        if(v!==!prior) begin
          frame.code=3;
          if(auto_error_flags) begin
            sampling_fast=0; record_event(0,0,0,0); return;
          end
        end
      end
      sample_fd(period,v); prior=v;
      if(i<stuff_width) begin
        if(v!==sbc[3-i]) frame.code=5;
        fb=crc[width-1]^v; crc<<=1; if(fb) crc^=poly;
      end else if(v!==crc[width+stuff_width-1-i]) frame.code=6;
    end
    if(sampling_fast) sample_fd(data_ticks,v,0,nominal_ticks);
    else sample_fd(nominal_ticks,v);
    sampling_fast=0;
    if(v!==1) begin
      frame.code=4;
      if(auto_error_flags) begin record_event(0,0,0,0); return; end
    end
    frame.local_ack_intent=acknowledge && frame.code==0;
    if(frame.local_ack_intent && !bus_monitoring) link.tx=0;
    sample_fd(nominal_ticks,v); frame.side.push_back(v); link.tx=1;
    receive_eof(nominal_ticks,frame);
  endtask
// Integrations can report error exceptions that a pin sample alone cannot classify.
  typedef enum {GOOD_TX,GOOD_RX,RX_ERROR,TX_ERROR,PASSIVE_ACK_MISS,ARB_LOSS,
                RX_FLAG_BIT_ERROR,TX_FLAG_BIT_ERROR,RX_LONG_DOMINANT,TX_LONG_DOMINANT,
                RX_DOMINANT_AFTER_FLAG} confinement_event_e;
  function automatic void confinement_event(input confinement_event_e kind);
    if(node_state()==BUS_OFF || restricted_operation || (bus_monitoring &&
       kind inside {GOOD_TX,TX_ERROR,PASSIVE_ACK_MISS,TX_FLAG_BIT_ERROR,TX_LONG_DOMINANT})) return;
    case(kind)
      GOOD_TX: record_event(1,1,0,0);
      GOOD_RX: record_event(0,1,0,0);
      RX_ERROR: record_event(0,0,0,0);
      TX_ERROR,TX_FLAG_BIT_ERROR,TX_LONG_DOMINANT:record_event(1,0,0,0);
      PASSIVE_ACK_MISS:record_event(1,0,0,1);
      ARB_LOSS:record_event(1,0,1,0);
      RX_FLAG_BIT_ERROR,RX_LONG_DOMINANT,RX_DOMINANT_AFTER_FLAG:rx_errors+=8;
    endcase
  endfunction
  function automatic bit set_rtr_reply(input int unsigned identifier,input bit ide,
      input int unsigned dlc,input logic [7:0] payload[$]);
    packet response;
    if(identifier>(ide?29'h1fffffff:11'h7ff) || dlc>15 ||
       payload.size()!=(dlc>8?8:dlc)) return 0;
    response=new(); response.id=identifier; response.count=dlc;
    response.meta[2]=ide;
    foreach(payload[i]) begin
      if($isunknown(payload[i])) return 0;
      response.data.push_back(payload[i]);
    end
    rtr_rules[{ide,identifier[28:0],dlc[3:0]}]=response;
    return 1;
  endfunction

  function automatic bit set_rtr_ticket(input int unsigned identifier,input bit ide,input int unsigned dlc);
    if(identifier>(ide?29'h1fffffff:11'h7ff) || dlc>15) return 0;
    rtr_rules[{ide,identifier[28:0],dlc[3:0]}]=null;
    return 1;
  endfunction

  function automatic bit remove_rtr_reply(input int unsigned identifier,input bit ide,
      input int unsigned dlc);
    rtr_key_t key;
    if(identifier>(ide?29'h1fffffff:11'h7ff) || dlc>15) return 0;
    key={ide,identifier[28:0],dlc[3:0]};
    if(!rtr_rules.exists(key)) return 0;
    rtr_rules.delete(key); return 1;
  endfunction

  function automatic bit enqueue_rtr(input packet f);
    rtr_key_t key;
    packet response;
    if(restricted_operation || bus_monitoring || !running || !mixed_receive_enabled() ||
       !rtr_capacity || f.code || f.meta[4:3]!=2'b01)
      return 0;
    key={f.meta[2],f.id[28:0],f.count[3:0]};
    if(!rtr_rules.exists(key) || (rtr_rules[key]==null && !ticket_mode)) return 0;
    rtr_matches++;
    if(rtr_pending.size()+rtr_waiting.num()>=rtr_capacity) begin rtr_overflow++; return 0; end
    if(rtr_rules[key]==null) return 1;
    response=new rtr_rules[key];
    response.ticket=f.ticket; response.epoch=f.epoch;
    rtr_pending.push_back(response);
    return 0;
  endfunction

  task automatic drain_rtr(input int unsigned nominal_ticks,data_ticks);
    packet reply;
    bit after_frame,at_idle;
    int unsigned result;
    after_frame=1; at_idle=0;
    rtr_external_ready=0;
    while(rtr_pending.size()) begin
      int selected;
      selected=0;
      if(node_state()==BUS_OFF || restricted_operation || bus_monitoring) begin
        rtr_cancelled+=rtr_pending.size(); rtr_pending.delete(); return;
      end
      if(rtr_priority_order) begin
        bit [31:0] best,key;
        best=arbitration_key(rtr_pending[0].id[28:0],rtr_pending[0].meta[2],0);
        for(int i=1;i<rtr_pending.size();i++) begin
          key=arbitration_key(rtr_pending[i].id[28:0],rtr_pending[i].meta[2],0);
          if(key<best) begin best=key; selected=i; end
        end
      end
      reply=rtr_pending[selected];
      // fd_send includes the final intermission on success. A freshly
      // decoded request or arbitration winner still needs its intermission.
      known_idle=at_idle;
      fd_retry(reply,reply.meta[2],0,nominal_ticks,data_ticks,
               rtr_search_limit,result,after_frame,1,0);
      if(bus_monitoring) return;
      rtr_pending.delete(selected);
      last_rtr_status=result; last_rtr_ticket=reply.ticket;
      if(result) rtr_failed++; else rtr_sent++;
      at_idle=result==0;
      after_frame=result==3 && last_winner!=null && last_winner.code==0;
      ->rtr_finished;
    end
    rtr_external_ready=0;
  endtask

  task automatic fd_run(input int unsigned nominal_ticks,data_ticks);
    packet f;
    wire_prefix_t empty_prefix;
    forever begin
      if(node_state()==BUS_OFF) begin
        rtr_cancelled+=rtr_pending.size()+rtr_waiting.num();
        rtr_pending.delete(); rtr_waiting.delete(); issued.delete(); rtr_external_ready=0;
        recover(nominal_ticks);
      end
      decode_wire(nominal_ticks,data_ticks,1,f,empty_prefix,ticket_mode && rtr_capacity!=0);
      if(f!=null) begin
        notify_request(f);
        if(auto_error_flags && reportable_rx_fault(f)) report_fault(nominal_ticks);
      end
      if(rtr_pending.size()) drain_rtr(nominal_ticks,data_ticks);
    end
  endtask
  // Optional reception during the nominal idle search. The standalone
  // interface publishes directly. A UVM owner drains the per-call log.
  task automatic search_bit(input int unsigned ticks,input bit eligible,output logic level);
    bit falling;
    // Synchronize to SOF even when the request began between bit boundaries.
    if(!eligible || rx!==1) begin
      longint unsigned epoch;
      bit initially_recessive;
      epoch=protocol_exception_dominant_epoch;
      initially_recessive=rx===1;
      nominal_bit(ticks,level);
      if(fd_tolerant_classical &&
         (!initially_recessive || epoch!=protocol_exception_dominant_epoch)) level=0;
      return;
    end
    fork begin
      fork
        begin wait(rx===0); falling=1; end
        nominal_bit(ticks,level);
      join_any
      disable fork;
    end join
    if(falling) nominal_bit(ticks,level);
  endtask

  task automatic seek_bus(input int unsigned nominal_ticks,data_ticks,budget,
      input bit after_frame,listen,acknowledge,initial_idle,
      input int unsigned guard_bits,wanted,output int unsigned result,
    input rx_filter accept_rule=null,input bit at_boundary=0);
    longint unsigned run,required;
    int unsigned threshold,received;
    bit established,pause_boundary;
    result=1; link.tx=1; sampling_fast=0;
    if(!budget || !nominal_ticks || !data_ticks) return;
    if(node_state()==BUS_OFF) begin result=4; return; end
    if(!transmit_pause_enable) transmit_pause_pending=0;
    if(transmit_pause_pending && $realtime!=transmit_pause_boundary) begin
      // A caller may have released ownership between source operations.
      if(gap_sof || (transmit_pause_at_gap && transmit_pause_epoch!=protocol_exception_dominant_epoch)) begin
        gap_idle=0; gap_sof=0; gap_resync=1;
        transmit_pause_at_gap=0;
      end
    end
    established=at_boundary || (initial_idle && rx===1 && !fd_tolerant_classical);
    threshold=after_frame?2:10;
    required=after_frame?3:(node_state()==ERROR_PASSIVE?19:11);
    if(gap_idle) begin
      established=1;
      if(node_state()!=ERROR_PASSIVE || (transmit_pause_enable && !transmit_pause_pending)) required=0;
    end
    gap_idle=0;
    if(restricted_resync || gap_resync || gap_sof || protocol_exception_integrating) begin
      established=0; threshold=10;
      required=node_state()==ERROR_PASSIVE?19:11;
    end
    if(!restricted_resync && !gap_resync && !gap_sof && !protocol_exception_integrating &&
       retry_boundary && flag_finished==$realtime && rx===1) begin
      required=0; established=1;
    end
    retry_boundary=0;
    pause_boundary=transmit_pause_pending && transmit_pause_at_gap && !gap_resync &&
                   !restricted_resync && !protocol_exception_integrating;
    if(pause_boundary) begin
      longint unsigned elapsed,holdoff;
      // The nominal pause and error-passive suspend both start at the end of intermission.
      holdoff=node_state()==ERROR_PASSIVE?8:2;
      if(nominal_ns>0 && data_ns>0)
        elapsed=longint'($floor(($realtime-transmit_pause_boundary)/nominal_ns));
      else elapsed=(transmit_pause_tick-transmit_pause_start_tick)/nominal_ticks;
      established=1;
      required=elapsed>=holdoff?0:holdoff-elapsed;
    end else if(transmit_pause_pending) required+=2;
    required+=guard_bits;
    run=0; received=0;
    if(!wanted && !required && (!transmit_pause_pending || rx===1)) begin
      transmit_pause_pending=0; result=0; return;
    end
    repeat(budget) begin
      logic level;
      bit eligible;
      longint unsigned dominant_epoch;
      if(protocol_exception_integrating) begin
        sample_protocol_integration(nominal_ticks);
        if(rst_n!==1) begin result=7; return; end
        idle_samples++;
        if(!protocol_exception_integrating) begin
          run=protocol_exception_idle_bits;
          established=1;
          if(!wanted && run>=required) begin transmit_pause_pending=0; result=0; return; end
        end
        continue;
      end
      eligible=(listen || fd_tolerant_classical || transmit_pause_pending) && !restricted_resync && !gap_resync &&
               (gap_sof || established || run>=threshold);
      dominant_epoch=protocol_exception_dominant_epoch;
      if(gap_sof) begin level=0; gap_sof=0; end
      else search_bit(nominal_ticks,eligible,level);
      if(rst_n!==1) begin result=7; return; end
      idle_samples++;
      if(transmit_pause_pending && level===1 && dominant_epoch!=protocol_exception_dominant_epoch)
        level=1'bx;
      if(level===1) begin
        run++;
        if((restricted_resync || gap_resync) && run>=11) begin
          restricted_resync=0; gap_resync=0; established=1;
        end
        if(!wanted && run>=required) begin transmit_pause_pending=0; result=0; return; end
      end else if(eligible && level===0) begin
        packet f;
        wire_prefix_t prefix;
        // SOF has already consumed a nominal bit.
        prefix.push_back(0);
        decode_wire(nominal_ticks,data_ticks,acknowledge,f,prefix);
        link.tx=1; sampling_fast=0;
        if(f==null) begin result=7; return; end
        if(fd_source_running) idle_frames.push_back(f);
        else notify_request(f);
        if(accept_rule==null) received++;
        else if(accept_rule.accepts(f)) received++;
        if(reportable_rx_fault(f) && acknowledge && auto_error_flags) report_fault(nominal_ticks);
        if(wanted && received>=wanted) begin result=0; return; end
        run=0; established=gap_idle;
        threshold=f.code?10:2;
        required=(f.code?64'd11:64'd3)+guard_bits;
        if(gap_idle && !f.code && (node_state()!=ERROR_PASSIVE || transmit_pause_enable)) required=guard_bits;
        if(transmit_pause_pending) required+=2;
        gap_idle=0;
        if(!wanted && !required && !gap_sof && !restricted_resync && !gap_resync) begin result=0; return; end
      end else begin
        established=0; run=0; threshold=10;
        required=(node_state()==ERROR_PASSIVE?64'd19:64'd11)+guard_bits;
        if(transmit_pause_pending) required+=2;
      end
    end
    result=5;
  endtask

  task automatic listen_window(input int unsigned nominal_ticks,data_ticks,budget,count,
      input bit acknowledge,initial_idle,output int unsigned result);
    idle_frames.delete(); idle_samples=0;
    if(!count) begin result=1; return; end
    seek_bus(nominal_ticks,data_ticks,budget,0,1,acknowledge,initial_idle,0,count,result);
  endtask

  task automatic fd_retry(input packet frame,input bit ide,brs,
      input int unsigned nominal_ticks,data_ticks,idle_limit,output int unsigned result,
      input bit after_winner=0,classical=0,rtr=0);
    bit ack;
    retry_budget_t budget;
    idle_frames.delete(); idle_samples=0;
    timed_retry_admissions='0; budget=timed_retry_budget;
    clear_tdc_observations();
    result=1;
    if(bus_monitoring) begin result=17; return; end
    if(restricted_operation) begin result=16; return; end
    if(!idle_limit || !nominal_ticks || !data_ticks || !valid_frame(frame,ide,brs,classical,rtr)) return;
    if(brs && tdc_mode!=TDC_DISABLED && !tdc_timing_valid()) begin
      tdc_config_error=1; return;
    end
    for(int unsigned i=0;;i++) begin
      seek_bus(nominal_ticks,data_ticks,idle_limit,after_winner,listen_idle,ack_idle,
               known_idle && !i && !after_winner,defer_bits,0,result);
      if(result) return;
      if(bus_monitoring) begin result=17; return; end
      fd_send(frame,ide,brs,node_state()==ERROR_PASSIVE,nominal_ticks,data_ticks,ack,classical,rtr);
      if(ack) begin result=0; return; end
      if(tdc_config_error) begin result=1; return; end
      after_winner=arbitration_lost && last_winner!=null && last_winner.code==0;
      result=arbitration_lost?3:tx_bit_error?6:2;
      if(i>=retry_limit || !admit_retry(result,budget,timed_retry_admissions)) return;
    end
  endtask

  longint unsigned last_ticket=0;
  task automatic notify_request(input packet q,input bit reactive=0);
    packet snapshot;
    last_ticket++;
    q.ticket=last_ticket; q.epoch=reset_epoch;
    q.needs_reply=enqueue_rtr(q) || reactive;
    snapshot=new q;
    if(q.needs_reply) begin
      issued[q.ticket]=snapshot;
      if(running && mixed_receive_enabled()) begin
        packet saved;
        saved=new q;
        rtr_waiting[q.ticket]=saved;
      end
    end
    requests.put(snapshot);
  endtask
  function automatic void discard_queued();
    packet old;
    while(requests.try_get(old)) begin end
    while(replies.try_get(old)) begin end

  endfunction

  // Accept only the actual published handle from this interface and epoch.
  function automatic bit reply_to(input packet request,response);
    packet snapshot;
    longint unsigned key;
    if(request==null || response==null || rst_n!==1 || !ticket_mode || bus_monitoring) return 0;
    key=request.ticket;
    if(!request.needs_reply || request.epoch!=reset_epoch || !issued.exists(key) ||
       issued[key]!=request || answers.exists(key)) return 0;
    if(running && mixed_receive_enabled()) begin
      packet remote_request;
      if(restricted_operation || !rtr_waiting.exists(key)) return 0;
      remote_request=rtr_waiting[key];
      if(!response.code) begin
        if(node_state()==BUS_OFF || response.delay_cycles ||
           response.data.size()!=(remote_request.count>8?8:remote_request.count)) return 0;
        foreach(response.data[i])
          if($isunknown(response.data[i]) || response.data[i]>255) return 0;
        snapshot=new();
        snapshot.id=remote_request.id;
        snapshot.meta[2]=remote_request.meta[2];
        snapshot.count=remote_request.count;
        snapshot.ticket=key;
        snapshot.epoch=reset_epoch;
        snapshot.data=response.data;
        rtr_pending.push_back(snapshot);
        rtr_external_ready=1;
      end else rtr_cancelled++;
      rtr_waiting.delete(key); issued.delete(key);
      return 1;
    end
    snapshot=new response;
    answers[key]=snapshot;
    issued.delete(key);
    ->answer_available;

    return 1;
  endfunction

  task automatic request_reply(input packet q,output packet r);
    notify_request(q,ticket_mode);
    if(!ticket_mode) begin next_reply(r); return; end
    while(!answers.exists(q.ticket)) @answer_available;
    r=answers[q.ticket];
    answers.delete(q.ticket);
  endtask
endinterface
