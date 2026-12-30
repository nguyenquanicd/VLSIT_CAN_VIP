// SPDX-License-Identifier: Apache-2.0
package can_responder_pkg;
  timeunit 1ns; timeprecision 1ps;
  class packet;
    bit [63:0] address;
    bit [31:0] id,meta,code;
    bit write;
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
  int unsigned reset_epoch=0;
  task automatic next_reply(output packet p);
    if(blocking_reply) replies.get(p);
    else if(!replies.try_get(p)) p=new();
  endtask

  can_if link(clk,rst_n);
  assign link.rx=rx;
  assign tx=link.tx;
  int unsigned filter_mask=0,filter_id=0,retry_limit=3,tx_errors,rx_errors;
  function automatic int fd_length(input bit [3:0] dlc);
    case(dlc)
      9:return 12; 10:return 16; 11:return 20; 12:return 24;
      13:return 32; 14:return 48; 15:return 64; default:return dlc;
    endcase
  endfunction
  task automatic fd_send(input packet frame,input bit ide,brs,esi,
                         input int unsigned nominal_ticks,data_ticks,output bit ack);
    bit raw[$],coded[$],prev,feedback;
    bit [3:0] dlc,sbc;
    bit [20:0] crc,poly;
    int width,stuffs,streak,rate_index,rate_index_coded;
    ack=0; dlc=frame.count;
    if(frame.count>15 || frame.data.size()!=fd_length(dlc) || !nominal_ticks || !data_ticks) return;
    raw.push_back(0);
    for(int j=10;j>=0;j--) raw.push_back(frame.id[j+(ide?18:0)]);
    raw.push_back(ide); raw.push_back(ide);
    if(ide) begin
      for(int j=17;j>=0;j--) raw.push_back(frame.id[j]);
      raw.push_back(0);
    end
    raw.push_back(1); raw.push_back(0); raw.push_back(brs);
    rate_index=raw.size(); raw.push_back(esi);
    for(int j=3;j>=0;j--) raw.push_back(dlc[j]);
    foreach(frame.data[i]) for(int j=7;j>=0;j--) raw.push_back(frame.data[i][j]);
    streak=0; stuffs=0;
    foreach(raw[i]) begin
      if(streak==5) begin prev=!prev; coded.push_back(prev); stuffs++; streak=1; end
      if(i==rate_index) rate_index_coded=coded.size();
      coded.push_back(raw[i]); streak=raw[i]==prev?streak+1:1; prev=raw[i];
    end
    sbc[3:1]=stuffs[2:0]^(stuffs[2:0]>>1); sbc[0]=^sbc[3:1];
    width=frame.data.size()<=16?17:21;
    poly=width==17?21'h1685b:21'h102899;
    crc=1<<(width-1);
    for(int i=0;i<coded.size()+4;i++) begin
      feedback=crc[width-1]^(i<coded.size()?coded[i]:sbc[3-i+coded.size()]);
      crc<<=1; if(feedback) crc^=poly;
    end
    foreach(coded[i]) begin
      link.tx=coded[i]; repeat((brs && i>=rate_index_coded)?data_ticks:nominal_ticks) link.tick();
    end
    for(int i=0;i<width+4;i++) begin
      if(i%4==0) begin link.tx=!link.tx; repeat(brs?data_ticks:nominal_ticks) link.tick(); end
      link.tx=i<4?sbc[3-i]:crc[width+3-i];
      repeat(brs?data_ticks:nominal_ticks) link.tick();
    end
    link.tx=1; repeat(2*nominal_ticks) link.tick(); ack=rx===0;
    repeat(11*nominal_ticks) link.tick();
  endtask

  task automatic idle();
    link.idle(); link.ack_enabled=1; tx_errors=0; rx_errors=0;
  endtask

  task automatic respond();
    packet q,r;
    logic [31:0] data[$], info[$], empty[$];
    int unsigned rc;
    link.capture_frame(data,info,rc);
    if(rc!=0) begin rx_errors++; return; end
    if(rx_errors) rx_errors--;
    if(info.size()<2) return;
    q=new(); q.id=info[0][28:0]; q.meta=info[0]; q.count=info[1]; q.data=data;
    requests.put(q);
    if(info[0][29] && ((q.id & filter_mask)==(filter_id & filter_mask))) begin
      next_reply(r);
      if(r.data.size()!=q.count || tx_errors>=256) return;
      repeat(r.delay_cycles) link.tick();
      for(int i=0;i<=retry_limit;i++) begin
        link.transfer_block(q.id,q.meta[30],0,q.count,r.data,empty,info,rc);
        if(!rc) begin if(tx_errors) tx_errors--; break; end
        if(rc!=3) tx_errors+=8;
        if(tx_errors>=256) break;
      end
    end
  endtask

  task automatic serve();
    if(running) $fatal(1,"Responder already active");
    running=1;
    idle();
    forever begin
      wait(rst_n===1);
      fork
        begin forever respond(); end
        wait(rst_n!==1);
      join_any
      disable fork;
      idle();
      reset_epoch++;
    end
  endtask
endinterface
