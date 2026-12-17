// The VIP runs a transfer of its own as another master: START, '1' bits, STOP.
class i2c_bus_master_seq extends uvm_sequence #(i2c_seq_item);
    `uvm_object_utils(i2c_bus_master_seq)

    int unsigned bits = 4;
    int unsigned half_period_cycles = 500;   // 5 us at 100 MHz: a 100 kHz master

    function new(string name = "i2c_bus_master_seq");
        super.new(name);
    endfunction

    virtual task body();
        req = i2c_seq_item::type_id::create("req");
        start_item(req);
        req.role               = I2C_BUS_MASTER;
        req.master_bits        = bits;
        req.half_period_cycles = half_period_cycles;
        finish_item(req);
    endtask
endclass
