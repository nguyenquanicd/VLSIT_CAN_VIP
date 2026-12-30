class can_st_test_base;
  static function void check_defaults();
    can_item item=new();
    if (!can_counterpart::matches(item)) $fatal(1,"Default request changed");
  endfunction
endclass
