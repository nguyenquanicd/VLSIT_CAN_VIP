module can_item_test;
  timeunit 1ns; timeprecision 1ps;
  import can_vip_pkg::*;
  initial begin
    can_item item;
    item=new();
    if ({item.identifier, item.data} !== 19'd10837)
      $fatal(1,"Default request changed");
  end
endmodule
