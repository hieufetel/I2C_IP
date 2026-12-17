// 0x14 SPKLEN. Writable only while ENABLE.EN = 0.
class i2c_SPKLEN_reg extends uvm_reg;
    `uvm_object_utils(i2c_SPKLEN_reg)

    rand uvm_reg_field LEN;

    function new(string name = "i2c_SPKLEN_reg");
        super.new(name, 32, UVM_NO_COVERAGE);
    endfunction

    virtual function void build();
        LEN = uvm_reg_field::type_id::create("LEN");
        LEN.configure(this, 8, 0, "RW", 0, 5, 1, 1, 0);
    endfunction
endclass
