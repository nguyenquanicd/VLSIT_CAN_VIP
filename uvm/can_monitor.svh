// SPDX-License-Identifier: Apache-2.0
// New object per observation. No dependency on the driver or sequence item.
class can_transfer extends uvm_sequence_item;
  time started,finished;
  bit aborted_by_reset,malformed;
  longint unsigned start_cycle;
  logic [31:0] words[$];
  logic [28:0] identifier;
  logic [3:0] dlc;
  logic extended_id;
  logic remote_frame;
  logic fd;
  bit non_iso_fd;
  bit protocol_exception;
  logic brs;
  logic esi;
  logic acknowledged;
  logic [20:0] crc;
  int unsigned stuff_count;
  longint unsigned late_ticks,early_ticks;
  logic [3:0] stuff_code;
  string reason;
  `uvm_object_utils(can_transfer)
  virtual function void do_copy(uvm_object rhs);
    can_transfer source;
    if(!$cast(source,rhs) || source==null) begin
      `uvm_fatal("COPY","Unexpected transaction type")
      return;
    end
    super.do_copy(rhs);
    started=source.started;
    finished=source.finished;
    aborted_by_reset=source.aborted_by_reset;
    malformed=source.malformed;
    start_cycle=source.start_cycle;
    late_ticks=source.late_ticks; early_ticks=source.early_ticks;
    words=source.words;
    identifier=source.identifier;
    dlc=source.dlc;
    extended_id=source.extended_id;
    remote_frame=source.remote_frame;
    fd=source.fd; non_iso_fd=source.non_iso_fd;
    protocol_exception=source.protocol_exception;
    brs=source.brs;
    esi=source.esi;
    acknowledged=source.acknowledged;
    crc=source.crc;
    stuff_count=source.stuff_count;
    stuff_code=source.stuff_code;
    reason=source.reason;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    can_transfer other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(words!==other.words) return 0;
    if(identifier!==other.identifier) return 0;
    if(dlc!==other.dlc) return 0;
    if(extended_id!==other.extended_id) return 0;
    if(remote_frame!==other.remote_frame) return 0;
    if(fd!==other.fd || non_iso_fd!=other.non_iso_fd) return 0;
    if(protocol_exception!=other.protocol_exception) return 0;
    if(brs!==other.brs) return 0;
    if(esi!==other.esi) return 0;
    if(acknowledged!==other.acknowledged) return 0;
    if(crc!==other.crc) return 0;
    if(stuff_count!==other.stuff_count) return 0;
    if(stuff_code!==other.stuff_code) return 0;
    return 1;
  endfunction
  virtual function string convert2string();
    string text; text="can_transfer";
    text={text,$sformatf(" started=%0h",started)};
    text={text,$sformatf(" finished=%0h",finished)};
    text={text,$sformatf(" aborted_by_reset=%0h",aborted_by_reset)};
    text={text,$sformatf(" malformed=%0h",malformed)};
    text={text,$sformatf(" start_cycle=%0h",start_cycle)};
    foreach(words[i]) text={text,$sformatf(" words[%0d]=%0h",i,words[i])};
    text={text,$sformatf(" identifier=%0h",identifier)};
    text={text,$sformatf(" dlc=%0h",dlc)};
    text={text,$sformatf(" extended_id=%0h",extended_id)};
    text={text,$sformatf(" remote_frame=%0h",remote_frame)};
    text={text,$sformatf(" fd=%0h",fd)};
    text={text,$sformatf(" protocol_exception=%0b",protocol_exception)};
    text={text,$sformatf(" brs=%0h",brs)};
    text={text,$sformatf(" esi=%0h",esi)};
    text={text,$sformatf(" acknowledged=%0h",acknowledged)};
    text={text,$sformatf(" crc=%0h",crc)};
    text={text,$sformatf(" stuff_count=%0h non_iso_fd=%0b",stuff_count,non_iso_fd)};
    text={text,$sformatf(" stuff_code=%0h",stuff_code)};
    text={text," ",reason};
    return text;
  endfunction
  virtual function void do_record(uvm_recorder recorder);
    super.do_record(recorder);
    recorder.record_field("started",started,$bits(started),UVM_HEX);
    recorder.record_field("finished",finished,$bits(finished),UVM_HEX);
    recorder.record_field("aborted_by_reset",aborted_by_reset,$bits(aborted_by_reset),UVM_HEX);
    recorder.record_field("malformed",malformed,$bits(malformed),UVM_HEX);
    recorder.record_field("start_cycle",start_cycle,$bits(start_cycle),UVM_HEX);
    foreach(words[i]) recorder.record_field($sformatf("words[%0d]",i),words[i],$bits(words[i]),UVM_HEX);
    recorder.record_field("identifier",identifier,$bits(identifier),UVM_HEX);
    recorder.record_field("dlc",dlc,$bits(dlc),UVM_HEX);
    recorder.record_field("extended_id",extended_id,$bits(extended_id),UVM_HEX);
    recorder.record_field("remote_frame",remote_frame,$bits(remote_frame),UVM_HEX);
    recorder.record_field("fd",fd,$bits(fd),UVM_HEX);
    recorder.record_field("brs",brs,$bits(brs),UVM_HEX);
    recorder.record_field("esi",esi,$bits(esi),UVM_HEX);
    recorder.record_field("acknowledged",acknowledged,$bits(acknowledged),UVM_HEX);
    recorder.record_field("crc",crc,$bits(crc),UVM_HEX);
    recorder.record_field("stuff_count",stuff_count,$bits(stuff_count),UVM_HEX);
    recorder.record_field("non_iso_fd",non_iso_fd,1,UVM_BIN);
    recorder.record_field("protocol_exception",protocol_exception,1,UVM_BIN);
    recorder.record_field("stuff_code",stuff_code,$bits(stuff_code),UVM_HEX);
    recorder.record_field("late_ticks",late_ticks,64,UVM_DEC);
    recorder.record_field("early_ticks",early_ticks,64,UVM_DEC);
    recorder.record_string("reason",reason);
  endfunction
  function new(string name="can_transfer");
    super.new(name); started=$time;
  endfunction
endclass

class can_monitor extends uvm_monitor;
  `uvm_component_utils(can_monitor)
  can_cfg cfg;
  uvm_analysis_port #(can_sample) samples;
  typedef can_transfer transfer_t;
  uvm_analysis_port #(transfer_t) transfers,internal_ap;
  uvm_analysis_port #(int unsigned) outstanding_ap;
  bit in_reset=1;
  int unsigned outstanding;
  longint unsigned cycle_count;
  protected transfer_t active_items[$];
  protected uvm_phase current_phase;
  function transfer_t begin_transfer(string label);
    transfer_t item;
    item=transfer_t::type_id::create(label);
    item.start_cycle=cycle_count;
    if(!outstanding) current_phase.raise_objection(this,"receiving");
    active_items.push_back(item);
    outstanding=active_items.size(); outstanding_ap.write(outstanding);
    return item;
  endfunction
  virtual function void post_observe(transfer_t item);
  endfunction
  function void publish(transfer_t item);
    int index;
    index=-1;
    foreach(active_items[j]) if(active_items[j]==item) begin index=j; break; end
    if(index<0) return;
    active_items.delete(index);
    item.finished=$time; outstanding=active_items.size();
    if(item.aborted_by_reset) item.reason="reset";
    else if(item.malformed && !item.reason.len()) item.reason="framing";
    if(item==frame && wake_frame_pending) begin
      wake_frame_pending=0;
      if(!item.aborted_by_reset && item.malformed) cfg.selective_wake.frame_error();
    end
    internal_ap.write(item);
    post_observe(item);
    if(cfg.trace_en) `uvm_info("OBSERVED",item.convert2string(),UVM_MEDIUM)
    if(cfg.en_monitor_ap) transfers.write(item);
    outstanding_ap.write(outstanding);
    if(!outstanding) current_phase.drop_objection(this,"received");
  endfunction
  function void terminate_partial(bit reset,string reason="framing");
    while(active_items.size()) begin
      transfer_t partial;
      partial=active_items[0]; partial.aborted_by_reset=reset; partial.malformed=!reset; partial.reason=reason;
      publish(partial);
    end
    flush_decoder();
    if(reset) begin
      overload_frames=0; overload_malformed=0;
      error_delimiters=0; error_spacing_malformed=0; overload_after_error_delimiter=0;
      fast_error_reacquisitions=0;
    end
  endfunction
  function new(string name,uvm_component parent);
    super.new(name,parent); transfers=new("transfers",this);
    internal_ap=new("internal_ap",this);
    outstanding_ap=new("outstanding_ap",this); samples=new("samples",this);
  endfunction
  task run_phase(uvm_phase phase);
    can_sample pkt;
    current_phase=phase;
    if(cfg.drain_time_ns) phase.phase_done.set_drain_time(this,cfg.drain_time_ns*1ns);
    flush_decoder();
    forever begin
      @(cfg.vif.mon);
      cycle_count++;
      if(cfg.selective_wake!=null) begin
        cfg.selective_wake.sample(cfg.vif.mon.rst_n,cfg.vif.mon.rx);
        if(!cfg.selective_wake.armed) wake_frame_pending=0;
      end
      if(cfg.vif.mon.rst_n!==1) begin
        if(!in_reset) terminate_partial(1);
        in_reset=1; continue;
      end
      in_reset=0;
      if(cfg.decode_limit && active_items.size() &&
         cycle_count-active_items[0].start_cycle>=cfg.decode_limit)
        terminate_partial(0,"timeout");
      pkt=can_sample::type_id::create("pkt");
      pkt.stamp=$time;
      pkt.tx=cfg.vif.mon.tx;
      pkt.rx=cfg.vif.mon.rx;
      decode_step(pkt);
      samples.write(pkt);
    end
  endtask

  transfer_t frame;
  logic raw[$],previous;
  int sample_in,remaining,period,header,body_end,run,tail,crc_width,crc_bits;
  longint unsigned idle_run;
  bit previous_bit,expect_final_stuff,extra_crc_delimiter,wake_frame_pending;
  typedef enum {GAP_NONE,GAP_INTERMISSION,GAP_FLAG,GAP_DELIMITER,
                GAP_ERROR_SYNC,GAP_ERROR_FLAG,GAP_ERROR_DELIMITER,GAP_PROTOCOL_INTEGRATION} gap_state_t;
  gap_state_t gap_state;
  int unsigned gap_countdown,gap_recessive,gap_dominant,gap_frames;
  int unsigned overload_frames=0,overload_malformed=0;
  int unsigned error_delimiters=0,error_spacing_malformed=0,overload_after_error_delimiter=0;
  int unsigned error_gap_bits,fast_error_reacquisitions=0;
  longint unsigned fast_error_ticks_left;
  function void flush_decoder();

    frame=null; previous=1; idle_run=64'd3*cfg.nominal_ticks;
    wake_frame_pending=0;
    gap_state=GAP_NONE; gap_countdown=0;
    if(cfg.monitor_fd_tolerant_classical) begin
      gap_state=GAP_PROTOCOL_INTEGRATION;
      idle_run=0;
    end
    gap_recessive=0; gap_dominant=0; gap_frames=0; error_gap_bits=0;
    fast_error_ticks_left=0;
  endfunction

  function int bytes_for(logic [3:0] code,bit fd);
    if(!fd) return code>8?8:code;
    case(code)
      9:return 12; 10:return 16; 11:return 20; 12:return 24;
      13:return 32; 14:return 48; 15:return 64; default:return code;
    endcase
  endfunction
  bit sampled_bit,corrected,fast_phase;
  function void begin_bit();
    fast_phase=frame.brs===1 && tail<=1;
    period=fast_phase?cfg.data_ticks:cfg.nominal_ticks;
    sample_in=cfg.sample_tick(fast_phase);
    sampled_bit=0; corrected=0; remaining=period;
  endfunction
  bit wire_body[$];
  function bit [14:0] classical_crc();
    bit [14:0] residue;
    bit feedback;
    residue=0;
    for(int j=0;j<body_end;j++) begin
      feedback=residue[14]^raw[j];
      residue<<=1;
      if(feedback) residue^=15'h4599;
    end
    return residue;
  endfunction

  function void check_wake_delimiter(input logic delimiter);
    if(!wake_frame_pending) return;
    wake_frame_pending=0;
    if(delimiter!==1'b1 || frame.crc!=={6'b0,classical_crc()} ||
       (frame.extended_id && {raw[12],raw[34]}!==2'b10)) begin
      cfg.selective_wake.frame_error();
      return;
    end
    cfg.selective_wake.classical_frame(frame.extended_id,frame.remote_frame,
                                       frame.identifier,frame.dlc,frame.words);
  endfunction

  function void check_integrity();
    bit [20:0] residue,poly;
    bit feedback;
    bit [3:0] sbc;
    int stuff_width;
    if(frame.fd) begin
      poly=crc_width==17?21'h1685b:21'h102899;
      stuff_width=frame.non_iso_fd?0:4;
      residue=frame.non_iso_fd?'0:21'd1<<(crc_width-1);
      sbc[3:1]=frame.stuff_count[2:0]^(frame.stuff_count[2:0]>>1);
      sbc[0]=^sbc[3:1];
      if(stuff_width && sbc!==frame.stuff_code) begin
        frame.malformed=1; frame.reason="stuff count or parity";
      end
      for(int j=0;j<wire_body.size()+stuff_width;j++) begin
        feedback=residue[crc_width-1] ^
          (j<wire_body.size()?wire_body[j]:frame.stuff_code[wire_body.size()+3-j]);
        residue<<=1;
        if(feedback) residue^=poly;
      end
      if(crc_width==17) residue[20:17]=0;
    end else residue={6'b0,classical_crc()};
    if(frame.crc!==residue) begin frame.malformed=1; frame.reason="CRC mismatch"; end
  endfunction
  function void begin_error_spacing(input string reason);
    frame.malformed=1; frame.reason=reason;
    publish(frame); frame=null; idle_run=0;
    gap_state=fast_phase?GAP_ERROR_SYNC:GAP_ERROR_FLAG;
    fast_error_ticks_left=fast_phase ? longint'(cfg.monitor_error_budget)*cfg.nominal_ticks : 0;
    gap_countdown=cfg.nominal_ticks-1;
    gap_frames=0; gap_recessive=0; gap_dominant=0; error_gap_bits=0;
  endfunction

  function void take_bit(logic v);
    int index;
    if($isunknown(v)) begin terminate_partial(0); idle_run=0; return; end
    if(tail) begin
      if(tail==1) check_wake_delimiter(v);
      if(tail==2) begin
        if(frame.fd && v===1 && !extra_crc_delimiter) begin
          extra_crc_delimiter=1;
          return;
        end
        frame.acknowledged=!v;
      end else if(!v && !(cfg.monitor_overload && tail==10)) begin
        if(cfg.monitor_error_spacing && tail!=10) begin
          begin_error_spacing("dominant bit in fixed recessive field");
          return;
        end
        frame.malformed=1;
      end
      if(tail==10) begin
        check_integrity();
        if(cfg.monitor_overload && !frame.malformed) begin
          gap_state=v===0?GAP_FLAG:GAP_INTERMISSION;
          gap_countdown=cfg.nominal_ticks-1;
          gap_frames=0; gap_recessive=0; gap_dominant=0;
        end
        publish(frame); frame=null; idle_run=0;
      end else tail++;
      return;
    end
    if(frame.fd && body_end && raw.size()==body_end) begin
      int stuff_width;
      stuff_width=frame.non_iso_fd?0:4;
      if(crc_bits%5==0) begin
        if(v==previous_bit) begin
          if(cfg.monitor_error_spacing && fast_phase && v===0) begin
            begin_error_spacing("dominant FD CRC fixed stuff violation");
            return;
          end
          frame.malformed=1;
        end
      end else begin
        index=crc_bits-crc_bits/5-1;
        if(index<stuff_width) frame.stuff_code[3-index]=v;
        else frame.crc[crc_width+stuff_width-1-index]=v;
        if(index==crc_width+stuff_width-1) tail=1;
      end
      previous_bit=v; crc_bits++; return;
    end
    wire_body.push_back(v);
    if(run==5) begin
      if(v==previous_bit) begin
        if(cfg.monitor_error_spacing && v===0)
          begin_error_spacing("dominant stuff violation");
        else begin terminate_partial(0); idle_run=0; end
        return;
      end
      previous_bit=v; run=1; frame.stuff_count++;
      if(expect_final_stuff) tail=1;
      return;
    end
    run=run && v==previous_bit?run+1:1; previous_bit=v;
    index=raw.size(); raw.push_back(v);
    if(index>=1 && index<=11) frame.identifier=(frame.identifier<<1)|v;
    if(index==13) frame.extended_id=v;
    if(index>=14 && index<=31 && frame.extended_id)
      frame.identifier=(frame.identifier<<1)|v;
    if(index==(frame.extended_id?33:14)) begin
      frame.fd=v;
      if(v && wake_frame_pending) begin
        wake_frame_pending=0;
        cfg.selective_wake.fd_frame();
      end
      frame.non_iso_fd=v && cfg.monitor_non_iso_fd && !cfg.monitor_fd_tolerant_classical;
      frame.remote_frame=!v && raw[frame.extended_id?32:12];
      header=frame.extended_id?(v?41:39):(v?22:19);
    end
    if(!header) return;
    if(frame.fd && index==header-(cfg.monitor_fd_tolerant_classical?8:7) && v===1) begin
      frame.protocol_exception=!frame.non_iso_fd;
      if(frame.protocol_exception && cfg.monitor_protocol_exception_enable) begin
        frame.reason=cfg.monitor_fd_tolerant_classical?"FD-tolerant node observed FDF":
                                                       "CAN FD protocol exception";
        publish(frame); frame=null; idle_run=0;
        gap_state=GAP_PROTOCOL_INTEGRATION;
      end else begin
        string reason;
        reason=cfg.monitor_fd_tolerant_classical?"recessive FDF in Classical receive mode":
                                                  "recessive CAN FD res bit";
        if(cfg.monitor_error_spacing) begin_error_spacing(reason);
        else terminate_partial(0,reason);
      end
      return;
    end
    if(frame.fd && index==header-6) frame.brs=v;
    if(frame.fd && index==header-5) frame.esi=v;
    if(index==header-1) begin
      frame.dlc={raw[index-3],raw[index-2],raw[index-1],v};
      body_end=header+(frame.remote_frame?0:8*bytes_for(frame.dlc,frame.fd));
      crc_width=frame.fd?(frame.dlc>10?21:17):15;
    end
    if(index<header) return;
    if(index<body_end) begin
      if((index-header)%8==0) frame.words.push_back(0);
      frame.words[$][7-(index-header)%8]=v;
    end else if(!frame.fd) begin
      frame.crc[14-(index-body_end)]=v;
      if(index==body_end+14) begin
        if(run==5) expect_final_stuff=1; else tail=1;
      end
    end
  endfunction
  function void start_frame();
    frame=begin_transfer("can_frame");
    wake_frame_pending=0;
    if(cfg.selective_wake!=null) wake_frame_pending=cfg.selective_wake.armed;
    frame.fd=0; frame.brs=0; frame.esi=0; frame.remote_frame=0; frame.identifier=0; frame.crc=0;
    frame.stuff_code=0; frame.stuff_count=0;
    raw.delete(); wire_body.delete(); run=0;
    header=0; tail=0; crc_bits=0; body_end=0; expect_final_stuff=0; extra_crc_delimiter=0;
    begin_bit();
  endfunction

  function void monitor_interframe(logic level);
    bit fast_recovery;
    if(gap_state==GAP_PROTOCOL_INTEGRATION) begin
      if(level===1) idle_run++;
      else idle_run=0;
      if(idle_run>=64'd11*cfg.nominal_ticks) gap_state=GAP_NONE;
      return;
    end
    fast_recovery=gap_state==GAP_ERROR_SYNC ||
      (gap_state inside {GAP_ERROR_FLAG,GAP_ERROR_DELIMITER} && fast_error_ticks_left!=0);
    if(fast_recovery) begin
      if(fast_error_ticks_left<=1 || $isunknown(level)) begin
        error_spacing_malformed++;
        gap_state=GAP_NONE; idle_run=0; return;
      end
      fast_error_ticks_left--;
      if(gap_state==GAP_ERROR_SYNC) begin
        // Anchor the nominal sample point to the end of the dominant burst.
        if(!(previous===0 && level===1)) return;
        gap_state=GAP_ERROR_FLAG;
        gap_countdown=cfg.sample_tick(0);
      end else if(gap_state==GAP_ERROR_FLAG && level===0) begin
        gap_state=GAP_ERROR_SYNC;
        return;
      end
    end
    if(gap_countdown) begin gap_countdown--; return; end
    gap_countdown=cfg.nominal_ticks-1;
    if(gap_state inside {GAP_ERROR_FLAG,GAP_ERROR_DELIMITER}) begin
      error_gap_bits++;
      if($isunknown(level) || error_gap_bits>cfg.monitor_error_budget) begin
        error_spacing_malformed++;
        gap_state=GAP_NONE; idle_run=0; return;
      end
    end else if($isunknown(level)) begin
      if(gap_state!=GAP_INTERMISSION) overload_malformed++;
      gap_state=GAP_NONE; idle_run=0; return;
    end
    case(gap_state)
      GAP_INTERMISSION: begin
        if(level===1) begin
          gap_recessive++;
          if(gap_recessive==3) begin
            gap_state=GAP_NONE;
            idle_run=64'd3*cfg.nominal_ticks;
          end
        end else if(gap_recessive==2) begin
          gap_state=GAP_NONE;
          start_frame();
          take_bit(0);
          sampled_bit=1;
          remaining=period-sample_in-1;
          if(!remaining) begin_bit();
        end else if(cfg.monitor_overload) begin
          gap_state=GAP_FLAG; gap_dominant=1;
        end else begin
          gap_state=GAP_NONE; idle_run=0;
        end
      end
      GAP_ERROR_FLAG: if(level===1) begin
        gap_state=GAP_ERROR_DELIMITER; gap_recessive=1;
      end
      GAP_ERROR_DELIMITER: begin
        if(level===1) begin
          gap_recessive++;
          if(gap_recessive==8) begin
            error_delimiters++;
            if(fast_recovery) fast_error_reacquisitions++;
            gap_state=GAP_INTERMISSION; gap_recessive=0;
          end
        end else if(gap_recessive==7) begin
          if(cfg.monitor_overload) begin
            overload_after_error_delimiter++;
            gap_state=GAP_FLAG; gap_dominant=0;
          end else begin
            gap_state=GAP_NONE; idle_run=0;
          end
        end else begin
          error_spacing_malformed++;
          gap_state=fast_recovery?GAP_ERROR_SYNC:GAP_ERROR_FLAG; gap_recessive=0;
        end
      end
      GAP_FLAG: begin
        if(level===0) gap_dominant++;
        else begin
          gap_frames++;
          if(gap_dominant<6 || gap_dominant>=14 || gap_frames>2) overload_malformed++;
          else overload_frames++;
          gap_state=GAP_DELIMITER; gap_recessive=1;
        end
      end
      GAP_DELIMITER: begin
        if(level===1) begin
          gap_recessive++;
          if(gap_recessive==8) begin gap_state=GAP_INTERMISSION; gap_recessive=0; end
        end else begin
          if(gap_recessive!=7) overload_malformed++;
          gap_state=GAP_FLAG; gap_dominant=0;
        end
      end
      default: ;
    endcase
  endfunction

  function void decode_step(can_sample p);

    logic level;
    level=p.rx;
    if(frame==null) begin
      if(gap_state!=GAP_NONE) begin
        monitor_interframe(level);
        previous=level;
        return;
      end
      if(level===1 && idle_run<64'd3*cfg.nominal_ticks) idle_run++;
      if(level!==0 || previous!==1 || idle_run<64'd3*cfg.nominal_ticks) begin
        previous=level; if(level!==1) idle_run=0;
        return;
      end
      start_frame();
    end else if(!corrected && previous===1 && level===0 && remaining<period && period>2) begin
      int unsigned jump,adjust;
      jump=fast_phase?cfg.data_sjw_ticks:cfg.nominal_sjw_ticks;
      if(!sampled_bit) begin
        // A late transition extends the pre-sample segment.
        adjust=period-remaining;
        if(adjust>jump) adjust=jump;
        period+=adjust; remaining+=adjust; sample_in+=adjust;
        frame.late_ticks+=adjust;
      end else begin
        // The current tick belongs to the next bit if adjustment consumes
        // all remaining ticks. Keep this sample for that new bit.
        adjust=remaining;
        if(adjust>jump) adjust=jump;
        remaining-=adjust; frame.early_ticks+=adjust;
        if(!remaining) begin_bit();
      end
      corrected=1;
    end
    previous=level;
    if(!sampled_bit && period-remaining==sample_in) begin
      bit was_fast;
      sampled_bit=1; was_fast=frame.brs;
      take_bit(level);
      if(frame!=null) begin
        if(!was_fast && frame.brs)
          begin
            remaining=cfg.data_ticks-cfg.sample_tick(1);
            corrected=1;
          end
        else if(was_fast && tail==2)
          begin
            remaining=cfg.nominal_ticks-cfg.sample_tick(0);
            corrected=1;
          end
      end
    end
    remaining--;
    if(remaining<=0 && frame!=null) begin
      begin_bit();
    end
  endfunction
endclass
