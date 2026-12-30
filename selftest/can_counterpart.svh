// Expected constructor values only. No DUT behavior.
class can_counterpart;
  static function bit matches(input can_item item);
    return {item.identifier, item.data} === 19'd10837;
  endfunction
endclass
