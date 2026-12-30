// SPDX-License-Identifier: Apache-2.0

// Bind as another dominant-only driver on a resolved bus.
interface can_fault_if(input logic bus_rx,output logic dominant);
  timeunit 1ns; timeprecision 1ps;
  initial dominant=0;
  task automatic pulse(input realtime offset_ns,duration_ns);
    if(offset_ns<0 || duration_ns<0.001) return;
    @(negedge bus_rx);
    #(offset_ns); dominant=1; #(duration_ns); dominant=0;
  endtask
endinterface
