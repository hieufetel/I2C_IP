// 0x08 SCLH. Writable only while ENABLE.EN = 0.
class i2c_SCLH_reg extends uvm_reg;
    `uvm_object_utils(i2c_SCLH_reg)

    rand uvm_reg_field HCNT;

    function new(string name = "i2c_SCLH_reg");
        super.new(name, 32, UVM_NO_COVERAGE);
    endfunction

    virtual function void build();
        HCNT = uvm_reg_field::type_id::create("HCNT");
        HCNT.configure(this, 16, 0, "RW", 0, 499, 1, 1, 0);
    endfunction
endclass
