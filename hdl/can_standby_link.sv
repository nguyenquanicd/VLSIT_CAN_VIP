// SPDX-License-Identifier: Apache-2.0
module can_wake_monitor #(
    parameter int unsigned DOMINANT_TICKS=2,
    parameter int unsigned RECESSIVE_TICKS=2,
    parameter int unsigned WINDOW_TICKS=0,
    parameter int unsigned RX_FILTER_TICKS=2,
    parameter bit SINGLE_DOMINANT_WAKE=0
) (
    input  logic clk, rst_n, arm, bus_rx,
    output logic wake_detected, wake_pulse, standby_rxd
);
  timeunit 1ns; timeprecision 1ps;
  typedef enum {FIRST_DOMINANT, BETWEEN_DOMINANTS, SECOND_DOMINANT} phase_t;
  phase_t phase;
  logic run_level;
  longint unsigned sample_index, run_start, pattern_start, run_ticks;

  initial begin
    if(DOMINANT_TICKS==0 || RECESSIVE_TICKS==0 || RX_FILTER_TICKS==0)
      $fatal(1,"CAN wake filter thresholds must be positive");
  end

  always @(posedge clk or negedge rst_n) begin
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
          if(run_ticks>=RX_FILTER_TICKS) standby_rxd<=run_level;
        end else begin
          if(phase!=FIRST_DOMINANT && WINDOW_TICKS &&
             sample_index-pattern_start>=WINDOW_TICKS) phase=FIRST_DOMINANT;

          if(run_level==0 && run_ticks==DOMINANT_TICKS) begin
            if(SINGLE_DOMINANT_WAKE || phase==SECOND_DOMINANT) begin
              wake_detected<=1;
              wake_pulse<=1;
              standby_rxd<=0;
              phase=FIRST_DOMINANT;
            end else if(phase==FIRST_DOMINANT &&
                        (!WINDOW_TICKS || run_ticks<=WINDOW_TICKS)) begin
              pattern_start=run_start;
              phase=BETWEEN_DOMINANTS;
            end
          end else if(run_level==1 && run_ticks==RECESSIVE_TICKS &&
                      phase==BETWEEN_DOMINANTS) begin
            phase=SECOND_DOMINANT;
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
    parameter bit PATTERN_WAKE_ENABLE=1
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
    .SINGLE_DOMINANT_WAKE(SINGLE_DOMINANT_WAKE)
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
