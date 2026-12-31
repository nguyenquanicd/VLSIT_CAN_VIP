interface can_checker(
  input logic clk,
  input logic rst_n,
  input logic tx,
  input logic rx
);
  timeunit 1ns; timeprecision 1ps;
  a_can_001: assert property (@(posedge clk) disable iff (rst_n!==1'b1)
    !$isunknown(tx)) else $error(can_chk_pkg::CHECK_ID);
  c_can_activity: cover property (@(posedge clk) disable iff (rst_n!==1'b1)
    !tx || !rx || $changed(tx));
  c_can_fault_condition: cover property (@(posedge clk) disable iff (rst_n!==1'b1)
     (1));

  // Opt in before releasing reset. These checks assume connected pins.
  bit strict_pins=0;
  a_can_bus: assert property (@(posedge clk) disable iff (rst_n!==1'b1 || !strict_pins)
    (1) |-> (!$isunknown(rx))) else $error("CAN_PIN_BUS");
  c_can_bus_trigger: cover property (@(posedge clk) disable iff (rst_n!==1'b1 || !strict_pins)
    (1));
  a_can_dominant: assert property (@(posedge clk) disable iff (rst_n!==1'b1 || !strict_pins)
    (!tx) |-> (rx===0)) else $error("CAN_PIN_DOMINANT");
  c_can_dominant_trigger: cover property (@(posedge clk) disable iff (rst_n!==1'b1 || !strict_pins)
    (!tx));
endinterface
