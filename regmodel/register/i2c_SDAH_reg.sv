// 0x10 SDAH. Writable only while ENABLE.EN = 0.
class i2c_SDAH_reg extends uvm_reg;
    `uvm_object_utils(i2c_SDAH_reg)

    rand uvm_reg_field HOLD;

    function new(string name = "i2c_SDAH_reg");
        super.new(name, 32, UVM_NO_COVERAGE);
    endfunction

    virtual function void build();
        HOLD = uvm_reg_field::type_id::create("HOLD");
        HOLD.configure(this, 16, 0, "RW", 0, 30, 1, 1, 0);
    endfunction
endclass
