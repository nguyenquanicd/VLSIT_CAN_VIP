// SPDX-License-Identifier: Apache-2.0
interface can_if(input logic clk, rst_n);
  timeunit 1ns; timeprecision 1ps;
  // Only the active agent calls idle and transfer. Wire inputs to external pins.
  logic tx;
  wire rx;
  modport peer(input tx, output rx);
  task automatic tick(); @(negedge clk); endtask
  task automatic sample_edge(); @(posedge clk); endtask
  task automatic stuff(input bit v,ref bit prev,ref int streak);
    streak=(streak!=0 && prev==v)?streak+1:1;
    prev=v; tx=v; tick();
    if(streak==5) begin prev=!v; tx=prev; tick(); streak=1; end
  endtask
  task automatic idle();
    tx='0; tx=1;
  endtask
  task automatic transfer(
    input bit [10:0] identifier,
    input bit [7:0] data,
    output logic [31:0] result);
    bit [26:0] payload;
    bit [14:0] crc;
    bit fb,prev;
    int streak;
    result='0;
    payload={1'b0,identifier,3'b000,4'd1,data};
    crc=0; streak=0;
    repeat(11) begin tick(); if(rx!==1) $fatal(1,"CAN bus busy"); end
    for(int i=26;i>=0;i--) begin
      fb=crc[14]^payload[i]; crc=crc<<1; if(fb) crc^=15'h4599;
      stuff(payload[i],prev,streak);
    end
    for(int i=14;i>=0;i--) stuff(crc[i],prev,streak);
    tx=1; tick(); tick(); result[0]=rx;
    if(rx!==0) $error("CAN ACK missing");
    repeat(11) tick();
  endtask
  clocking mon @(posedge clk);
    default input #1step;
    input rst_n, tx, rx;
  endclocking
  can_checker u_checker (.*);
  `include "can_block.svh"
endinterface
