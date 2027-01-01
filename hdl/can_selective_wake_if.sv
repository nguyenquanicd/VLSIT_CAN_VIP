// SPDX-License-Identifier: Apache-2.0
interface can_selective_wake_if(input logic standby);
  timeunit 1ns; timeprecision 1ps;

  bit configured, armed, wake_detected, wake_by_error, last_classical_valid;
  int unsigned frame_errors, recessive_ticks;
  bit extended_id, match_data, tolerate_fd;
  logic [28:0] identifier, ignore_mask;
  logic [3:0] dlc;
  logic [63:0] data_mask;
  int unsigned silence_ticks;

  // A single passive can_monitor owns all sample and frame callbacks.
  function automatic bit configure(input bit ide,input logic [28:0] id,mask,
      input bit data_filter=0,input logic [3:0] expected_dlc=0,
      input logic [63:0] byte_mask='1,input bit fd_tolerant=1,
      input int unsigned silence=0);
    if(standby!==1'b0 || $isunknown({id,mask,expected_dlc,byte_mask}) ||
       (!ide && id[28:11]!=0) || (data_filter && expected_dlc>8)) return 0;
    extended_id=ide;
    identifier=id;
    ignore_mask=mask | (ide?29'b0:29'h1ffff800);
    match_data=data_filter;
    dlc=expected_dlc;
    data_mask=byte_mask;
    tolerate_fd=fd_tolerant;
    silence_ticks=silence;
    configured=1;
    return 1;
  endfunction

  function automatic void sample(input logic rst_n,bus_rx);
    armed=rst_n===1'b1 && standby===1'b1 && configured;
    if(!armed) begin
      frame_errors=0;
      recessive_ticks=0;
      wake_detected=0;
      wake_by_error=0;
      last_classical_valid=0;
    end else if(bus_rx!==1'b1) begin
      recessive_ticks=0;
    end else if(silence_ticks && recessive_ticks<silence_ticks) begin
      recessive_ticks++;
      if(recessive_ticks==silence_ticks) frame_errors=0;
    end
  endfunction

  function automatic void frame_error();
    last_classical_valid=0;
    if(frame_errors<32) frame_errors++;
    if(frame_errors==32 && !wake_detected) begin
      wake_detected=1;
      wake_by_error=1;
    end
  endfunction

  function automatic void fd_frame();
    if(!tolerate_fd) frame_error();
  endfunction

  function automatic void classical_frame(input logic ide,rtr,input logic [28:0] id,
      input logic [3:0] wire_dlc,input logic [31:0] bytes[$]);
    bit group_match;
    last_classical_valid=1;
    if(frame_errors) frame_errors--;
    if(wake_detected || ide!==extended_id || ((id^identifier)&~ignore_mask)!==29'b0) return;
    if(match_data) begin
      if(rtr!==1'b0 || wire_dlc!==dlc || bytes.size()!=int'(dlc)) return;
      group_match=(dlc==0);
      // Mask byte 7 always corresponds to the last byte on the bus.
      foreach(bytes[i])
        if((bytes[i][7:0]&data_mask[(8-int'(dlc)+i)*8+:8])!=0) group_match=1;
      if(!group_match) return;
    end
    wake_detected=1;
  endfunction
endinterface
