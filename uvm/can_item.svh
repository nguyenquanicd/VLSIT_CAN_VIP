class can_item extends uvm_sequence_item;
  `uvm_object_utils(can_item)
  rand bit [10:0] identifier;
  rand bit [7:0] data;
  logic [31:0] result;
  typedef enum {NO_FAULT,UNKNOWN_TX} injection_e;
   injection_e inj=NO_FAULT;
   string exp_chk_id;
   bit aborted;
  bit extended_mode;
  bit capture;
  logic [31:0] words[$], masks[$], responses[$];
  int unsigned status;
  int unsigned opt_identifier = 0;
  int unsigned opt_extended_id = 0;
  int unsigned opt_remote_frame = 0;
  int unsigned opt_dlc = 1;
  typedef enum {OK,ERROR,ABORTED_BY_RESET,TIMEOUT} completion_e;
  completion_e completion;
  time started,finished;
  virtual function void do_copy(uvm_object rhs);
    can_item source;
    if(!$cast(source,rhs) || source==null) begin
      `uvm_fatal("COPY","Unexpected transaction type")
      return;
    end
    super.do_copy(rhs);
    inj=source.inj; exp_chk_id=source.exp_chk_id;
    identifier=source.identifier;
    data=source.data;
    result=source.result;
    aborted=source.aborted;
    extended_mode=source.extended_mode;
    capture=source.capture;
    words=source.words;
    masks=source.masks;
    responses=source.responses;
    status=source.status;
    opt_identifier=source.opt_identifier;
    opt_extended_id=source.opt_extended_id;
    opt_remote_frame=source.opt_remote_frame;
    opt_dlc=source.opt_dlc;
    completion=source.completion;
    started=source.started;
    finished=source.finished;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    can_item other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(extended_mode!=other.extended_mode) return 0;
    if(capture!==other.capture) return 0;
    if(extended_mode || capture) begin
      if(words!==other.words) return 0;
      if(masks!==other.masks) return 0;
      if(responses!==other.responses) return 0;
      if(opt_identifier!==other.opt_identifier) return 0;
      if(opt_extended_id!==other.opt_extended_id) return 0;
      if(opt_remote_frame!==other.opt_remote_frame) return 0;
      if(opt_dlc!==other.opt_dlc) return 0;
    end else begin
      if(identifier!==other.identifier) return 0;
      if(data!==other.data) return 0;
      if(result!==other.result) return 0;
    end
    return 1;
  endfunction
  virtual function string convert2string();
    string text; text="can_item";
    text={text,$sformatf(" identifier=%0h",identifier)};
    text={text,$sformatf(" data=%0h",data)};
    text={text,$sformatf(" result=%0h",result)};
    text={text,$sformatf(" aborted=%0h",aborted)};
    text={text,$sformatf(" extended_mode=%0h",extended_mode)};
    text={text,$sformatf(" capture=%0h",capture)};
    foreach(words[i]) text={text,$sformatf(" words[%0d]=%0h",i,words[i])};
    foreach(masks[i]) text={text,$sformatf(" masks[%0d]=%0h",i,masks[i])};
    foreach(responses[i]) text={text,$sformatf(" responses[%0d]=%0h",i,responses[i])};
    text={text,$sformatf(" status=%0h",status)};
    text={text,$sformatf(" opt_identifier=%0h",opt_identifier)};
    text={text,$sformatf(" opt_extended_id=%0h",opt_extended_id)};
    text={text,$sformatf(" opt_remote_frame=%0h",opt_remote_frame)};
    text={text,$sformatf(" opt_dlc=%0h",opt_dlc)};
    text={text,$sformatf(" completion=%0h",completion)};
    text={text,$sformatf(" started=%0h",started)};
    text={text,$sformatf(" finished=%0h",finished)};
    return text;
  endfunction
  virtual function void do_record(uvm_recorder recorder);
    super.do_record(recorder);
    recorder.record_field("identifier",identifier,$bits(identifier),UVM_HEX);
    recorder.record_field("data",data,$bits(data),UVM_HEX);
    recorder.record_field("result",result,$bits(result),UVM_HEX);
    recorder.record_field("aborted",aborted,$bits(aborted),UVM_HEX);
    recorder.record_field("extended_mode",extended_mode,$bits(extended_mode),UVM_HEX);
    recorder.record_field("capture",capture,$bits(capture),UVM_HEX);
    foreach(words[i]) recorder.record_field($sformatf("words[%0d]",i),words[i],$bits(words[i]),UVM_HEX);
    foreach(masks[i]) recorder.record_field($sformatf("masks[%0d]",i),masks[i],$bits(masks[i]),UVM_HEX);
    foreach(responses[i]) recorder.record_field($sformatf("responses[%0d]",i),responses[i],$bits(responses[i]),UVM_HEX);
    recorder.record_field("status",status,$bits(status),UVM_HEX);
    recorder.record_field("opt_identifier",opt_identifier,$bits(opt_identifier),UVM_HEX);
    recorder.record_field("opt_extended_id",opt_extended_id,$bits(opt_extended_id),UVM_HEX);
    recorder.record_field("opt_remote_frame",opt_remote_frame,$bits(opt_remote_frame),UVM_HEX);
    recorder.record_field("opt_dlc",opt_dlc,$bits(opt_dlc),UVM_HEX);
    recorder.record_field("completion",completion,$bits(completion),UVM_HEX);
    recorder.record_field("started",started,$bits(started),UVM_HEX);
    recorder.record_field("finished",finished,$bits(finished),UVM_HEX);
  endfunction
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
