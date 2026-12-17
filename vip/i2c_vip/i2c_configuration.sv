class i2c_configuration extends uvm_object;
    `uvm_object_utils(i2c_configuration)

    uvm_active_passive_enum is_active = UVM_ACTIVE;
    bit [6:0] slave_addr        = 7'h50;
    bit       protocol_check_en = 1;  // monitor: SDA ownership on every SCL rise
    bit       timing_check_en   = 1;  // env timing checker: SCL low/high, STOP IRQ
    bit       coverage_en       = 1;

    function new(string name = "i2c_configuration");
        super.new(name);
    endfunction
endclass
