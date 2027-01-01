// SPDX-License-Identifier: Apache-2.0
package can_wake_types;
  timeunit 1ns; timeprecision 1ps;
  typedef enum {BASIC, STANDARD, EXTENDED} wake_pattern_t;
  typedef enum {SENT, INVALID_REQUEST, BUS_BUSY, WIRE_MISMATCH, RESET_ABORT} wake_result_t;
endpackage

module can_wake_monitor #(
    parameter int unsigned DOMINANT_TICKS=2,
    parameter int unsigned RECESSIVE_TICKS=2,
    parameter int unsigned WINDOW_TICKS=0,
    parameter int unsigned RX_FILTER_TICKS=2,
    parameter bit SINGLE_DOMINANT_WAKE=0,
    parameter bit EXTENDED_WAKE=0,
    parameter bit LATCH_WAKE_RXD=EXTENDED_WAKE
) (
    input  logic clk, rst_n, arm, bus_rx,
    output logic wake_detected, wake_pulse, standby_rxd
);
  timeunit 1ns; timeprecision 1ps;
  typedef enum {FIRST_DOMINANT, BETWEEN_DOMINANTS, SECOND_DOMINANT, FINAL_RECESSIVE} phase_t;
  phase_t phase;
  logic run_level;
  longint unsigned sample_index, run_start, pattern_start, run_ticks;

  initial begin
    if(DOMINANT_TICKS==0 || RECESSIVE_TICKS==0 || RX_FILTER_TICKS==0)
      $fatal(1,"CAN wake filter thresholds must be positive");
    if(SINGLE_DOMINANT_WAKE && EXTENDED_WAKE)
      $fatal(1,"Select one CAN wake pattern");
  end

  always @(posedge clk or negedge rst_n) begin
    bit qualified;
    qualified=0;
    wake_pulse<=0;
    if(rst_n!==1'b1 || arm!==1'b1) begin
      phase=FIRST_DOMINANT;
      run_level=1'bx;
      sample_index=0;
      run_start=0;
      pattern_start=0;
      run_ticks=0;
      wake_detected<=0;
      standby_rxd<=1;
    end else begin
      sample_index++;
      if($isunknown(bus_rx)) begin
        phase=FIRST_DOMINANT;
        run_level=1'bx;
        run_ticks=0;
      end else begin
        if(run_level!==bus_rx) begin
          run_level=bus_rx;
          run_start=sample_index;
          run_ticks=0;
        end
        run_ticks++;

        if(wake_detected) begin
          if(!LATCH_WAKE_RXD && run_ticks>=RX_FILTER_TICKS) standby_rxd<=run_level;
        end else begin
          if(phase!=FIRST_DOMINANT && WINDOW_TICKS &&
             sample_index-pattern_start>=WINDOW_TICKS) phase=FIRST_DOMINANT;

          if(run_level==0 && run_ticks==DOMINANT_TICKS) begin
            if(SINGLE_DOMINANT_WAKE) qualified=1;
            else if(phase==SECOND_DOMINANT) begin
              if(EXTENDED_WAKE) phase=FINAL_RECESSIVE;
              else qualified=1;
            end else if(phase==FIRST_DOMINANT &&
                        (!WINDOW_TICKS || run_ticks<=WINDOW_TICKS)) begin
              pattern_start=run_start;
              phase=BETWEEN_DOMINANTS;
            end
          end else if(run_level==1 && run_ticks==RECESSIVE_TICKS) begin
            if(phase==BETWEEN_DOMINANTS) phase=SECOND_DOMINANT;
            else if(phase==FINAL_RECESSIVE) qualified=1;
          end
          if(qualified) begin
            wake_detected<=1;
            wake_pulse<=1;
            standby_rxd<=0;
            phase=FIRST_DOMINANT;
          end
        end
      end
    end
  end
endmodule

module can_standby_link #(
    parameter int unsigned DOMINANT_TICKS=2,
    parameter int unsigned RECESSIVE_TICKS=2,
    parameter int unsigned WINDOW_TICKS=0,
    parameter int unsigned RX_FILTER_TICKS=2,
    parameter bit SINGLE_DOMINANT_WAKE=0,
    parameter int unsigned NORMAL_START_TICKS=0,
    parameter int unsigned TXD_DOMINANT_LIMIT=0,
    parameter bit PATTERN_WAKE_ENABLE=1,
    parameter bit EXTENDED_WAKE=0,
    parameter bit LATCH_WAKE_RXD=EXTENDED_WAKE
) (
    input  logic clk, rst_n, standby, txd, bus_rx,
    output wire rxd, drive_dominant, normal_ready,
    output wire wake_detected, wake_pulse,
    output logic txd_timed_out
);
  timeunit 1ns; timeprecision 1ps;
  int unsigned normal_ticks, dominant_ticks;
  wire standby_rxd;

  can_wake_monitor #(
    .DOMINANT_TICKS(DOMINANT_TICKS), .RECESSIVE_TICKS(RECESSIVE_TICKS),
    .WINDOW_TICKS(WINDOW_TICKS), .RX_FILTER_TICKS(RX_FILTER_TICKS),
    .SINGLE_DOMINANT_WAKE(SINGLE_DOMINANT_WAKE), .EXTENDED_WAKE(EXTENDED_WAKE),
    .LATCH_WAKE_RXD(LATCH_WAKE_RXD)
  ) wake_monitor (
    .clk(clk), .rst_n(rst_n), .arm(standby && PATTERN_WAKE_ENABLE), .bus_rx(bus_rx),
    .wake_detected(wake_detected), .wake_pulse(wake_pulse), .standby_rxd(standby_rxd)
  );

  assign normal_ready=rst_n===1'b1 && standby===1'b0 &&
                      (NORMAL_START_TICKS==0 || normal_ticks>=NORMAL_START_TICKS);
  assign drive_dominant=normal_ready && txd===1'b0 && !(txd_timed_out===1'b1);
  assign rxd=normal_ready ? bus_rx : (rst_n===1'b1 && standby===1'b1 ? standby_rxd : 1'b1);

  always @(posedge clk or negedge rst_n) begin
    if(rst_n!==1'b1 || standby!==1'b0) normal_ticks<=0;
    else if(normal_ticks<NORMAL_START_TICKS) normal_ticks<=normal_ticks+1;

    if(!normal_ready || txd===1'b1) begin
      dominant_ticks<=0;
      txd_timed_out<=0;
    end else if(txd!==1'b0) begin
      dominant_ticks<=0;
    end else if(TXD_DOMINANT_LIMIT && !txd_timed_out) begin
      dominant_ticks<=dominant_ticks+1;
      if(dominant_ticks==TXD_DOMINANT_LIMIT-1) txd_timed_out<=1;
    end
  end
endmodule

interface can_wake_source_if(input logic clk, rst_n, bus_rx);
  timeunit 1ns; timeprecision 1ps;
  import can_wake_types::*;
  bit enabled_for_phase, sending;
  wire drive_dominant=rst_n===1'b1 && enabled_for_phase;

  // One source owns this driver for a complete pattern.
  task automatic send_wake(input wake_pattern_t pattern,
      input int unsigned first_dominant,recessive,second_dominant,final_recessive,
      input int unsigned idle_ticks,output wake_result_t result);
    logic levels[$];
    int unsigned lengths[$];
    result=INVALID_REQUEST;
    if(sending || !idle_ticks || !first_dominant ||
       !(pattern inside {BASIC,STANDARD,EXTENDED})) return;
    if(pattern!=BASIC && (!recessive || !second_dominant)) return;
    if(pattern==EXTENDED && !final_recessive) return;
    if(rst_n!==1'b1) begin result=RESET_ABORT; return; end

    levels='{0};
    lengths='{first_dominant};
    if(pattern!=BASIC) begin
      levels.push_back(1); lengths.push_back(recessive);
      levels.push_back(0); lengths.push_back(second_dominant);
    end
    if(pattern==EXTENDED) begin
      levels.push_back(1); lengths.push_back(final_recessive);
    end
    sending=1;
    // Keep cancellation local to this call even when a bench forks other work.
    fork
      begin
        fork
          begin : transmit
            repeat(idle_ticks) begin
              @(posedge clk);
              if(bus_rx!==1'b1) begin result=BUS_BUSY; disable transmit; end
            end
            foreach(levels[i]) begin
              @(negedge clk);
              enabled_for_phase=levels[i]===1'b0;
              repeat(lengths[i]) begin
                @(posedge clk);
                if(bus_rx!==levels[i]) begin result=WIRE_MISMATCH; disable transmit; end
              end
            end
            @(negedge clk);
            result=SENT;
          end
          begin
            wait(rst_n!==1'b1);
            result=RESET_ABORT;
          end
        join_any
        disable fork;
      end
    join
    enabled_for_phase=0;
    sending=0;
  endtask
endinterface
