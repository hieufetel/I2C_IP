// 0x04 TAR. Writable only while STATUS.ACTIVITY = 0.
class i2c_TAR_reg extends uvm_reg;
    `uvm_object_utils(i2c_TAR_reg)

    rand uvm_reg_field ADDR;

    function new(string name = "i2c_TAR_reg");
        super.new(name, 32, UVM_NO_COVERAGE);
    endfunction

    virtual function void build();
        ADDR = uvm_reg_field::type_id::create("ADDR");
        ADDR.configure(this, 7, 0, "RW", 0, 0, 1, 1, 0);
    endfunction
endclass
