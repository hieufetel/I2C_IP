// Speed modes of spec table 3.2 at 100 MHz.
class speed_standard_test extends speed_base_test;
    `uvm_component_utils(speed_standard_test)
    function new(string name = "speed_standard_test", uvm_component parent);
        super.new(name, parent);
        hcnt = 499;
        lcnt = 499;
        hold = 30;
    endfunction
endclass

class speed_fast_test extends speed_base_test;
    `uvm_component_utils(speed_fast_test)
    function new(string name = "speed_fast_test", uvm_component parent);
        super.new(name, parent);
        hcnt = 99;
        lcnt = 149;
        hold = 30;
    endfunction
endclass

class speed_fast_plus_test extends speed_base_test;
    `uvm_component_utils(speed_fast_plus_test)
    function new(string name = "speed_fast_plus_test", uvm_component parent);
        super.new(name, parent);
        hcnt = 39;
        lcnt = 59;
        hold = 12;
    endfunction
endclass

// HOLD >= LCNT is clamped to LCNT/2 so data still changes inside SCL low.
class sda_hold_clamp_test extends speed_base_test;
    `uvm_component_utils(sda_hold_clamp_test)
    function new(string name = "sda_hold_clamp_test", uvm_component parent);
        super.new(name, parent);
        hcnt          = 39;
        lcnt          = 59;
        hold          = 100;
        expected_hold = 59 / 2;
    endfunction
endclass
