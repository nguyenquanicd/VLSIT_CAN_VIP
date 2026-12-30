// SPDX-License-Identifier: Apache-2.0


task automatic transfer_block(
  input int unsigned identifier, extended_id, remote_frame, dlc,
  inout logic [31:0] words[$],
  input logic [31:0] masks[$],
  output logic [31:0] responses[$],
  output int unsigned status
);
  status=0; responses.delete();
  begin : execute_block
  bit frame[$];
  bit [14:0] crc;
  bit prev,fb;
  int streak,arb_end;
  if(dlc>8 || identifier>(extended_id?29'h1fffffff:11'h7ff) ||
     words.size()!=(remote_frame?0:dlc)) begin status=1; return; end
  frame.push_back(0);
  for(int j=10;j>=0;j--) frame.push_back(identifier[j+(extended_id?18:0)]);
  if(extended_id) begin
    frame.push_back(1); frame.push_back(1);
    for(int j=17;j>=0;j--) frame.push_back(identifier[j]);
  end
  frame.push_back(remote_frame[0]); frame.push_back(0); frame.push_back(0);
  arb_end=frame.size()-2;
  for(int j=3;j>=0;j--) frame.push_back(dlc[j]);
  foreach(words[i]) for(int j=7;j>=0;j--) frame.push_back(words[i][j]);
  crc=0;
  foreach(frame[i]) begin
    fb=frame[i]^crc[14]; crc=crc<<1;
    if(fb) crc^=15'h4599;
  end
  for(int i=14;i>=0;i--) frame.push_back(crc[i]);
  streak=0; tx=1;
  repeat(11) begin tick(); if(rx!==1) begin status=3; return; end end
  foreach(frame[i]) begin
    tx=frame[i]; tick();
    if(tx!==rx) begin
      status=(i<arb_end && tx && rx===0)?3:2;
      tx=1; return;
    end
    streak=prev==tx?streak+1:1; prev=tx;
    if(streak==5) begin
      prev=!prev; tx=prev; tick(); streak=1;
      if(rx!==tx) begin status=2; tx=1; return; end
    end
  end
  tx=1; tick(); tick(); responses.push_back(rx);
  if(rx!==0) status=2;
  repeat(11) tick();
  end
endtask

// Capture from resolved bus inputs. The UVM driver supplies the watchdog.
bit ack_enabled=0;
task automatic capture_frame(
    output logic [31:0] words[$],
    output logic [31:0] responses[$],
    output int unsigned status);

  logic frame_bits[$];
  logic prior,v,ide,rtr,fb;
  logic [14:0] crc;
  logic [28:0] ident;
  int n,streak,header,dlc;
  status=0; words.delete(); responses.delete(); tx=1;
  while(rx!==1) tick();
  while(rx!==0) tick();
  streak=0; header=0; n=0; crc=0;
  forever begin
    v=rx;
    if($isunknown(v)) begin status=2; return; end
    if(streak==5) begin
      if(v==prior) begin status=2; return; end
      prior=v; streak=1; tick(); continue;
    end
    streak=(v==prior)?streak+1:1; prior=v;
    frame_bits.push_back(v);
    if(frame_bits.size()==14) begin
      ide=frame_bits[13]; header=ide?39:19;
    end
    if(header && frame_bits.size()==header) begin
      rtr=frame_bits[ide?32:12];
      dlc=0;
      for(int j=header-4;j<header;j++) dlc=2*dlc+frame_bits[j];
      if(dlc>8) begin status=2; return; end
      n=header+(rtr?0:8*dlc)+15;
    end
    fb=v^crc[14]; crc=crc<<1; if(fb) crc^=15'h4599;
    tick();
    if(n && frame_bits.size()==n) break;
  end
  if(streak==5) begin if(rx!==!prior) status=2; tick(); end
  if(crc!==0 || rx!==1) status=2;
  ident=0;
  for(int j=1;j<=11;j++) ident=(ident<<1)|frame_bits[j];
  if(ide) for(int j=14;j<=31;j++) ident=(ident<<1)|frame_bits[j];
  responses.push_back({1'b0,ide,rtr,ident});
  responses.push_back(dlc);
  if(!rtr) for(int j=0;j<dlc;j++) begin
    words.push_back(0);
    for(int k=0;k<8;k++) words[j][7-k]=frame_bits[header+8*j+k];
  end
  tick();
  if(ack_enabled && !status) tx=0;
  tick(); responses.push_back(rx); tx=1;
  repeat(7) begin tick(); if(rx!==1) status=2; end

endtask


task automatic retry_frame(input int unsigned identifier,input bit extended_id,remote_frame,
    input int unsigned dlc,input logic [31:0] payload[$],
    input int unsigned retry_limit,backoff_ticks,input bit retry_errors,
    output int unsigned attempts,status,output logic [31:0] history[$]);
  logic [31:0] data[$],masks[$],acks[$];
  history.delete(); attempts=0; data=payload;
  forever begin
    transfer_block(identifier,extended_id,remote_frame,dlc,data,masks,acks,status);
    history.push_back(status); attempts++;
    if(attempts>retry_limit || !(status==3 || (retry_errors && status==2))) break;
    repeat(backoff_ticks) tick();
  end
endtask
