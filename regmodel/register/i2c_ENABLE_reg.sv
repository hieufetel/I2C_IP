// 0x00 ENABLE. ABORT self-clears when the abort completes, so it is volatile.
class i2c_ENABLE_reg extends uvm_reg;
    `uvm_object_utils(i2c_ENABLE_reg)

    rand uvm_reg_field EN;
         uvm_reg_field ABORT;

    function new(string name = "i2c_ENABLE_reg");
        super.new(name, 32, UVM_NO_COVERAGE);
    endfunction

    virtual function void build();
        EN    = uvm_reg_field::type_id::create("EN");
        ABORT = uvm_reg_field::type_id::create("ABORT");
        //               parent size lsb access volatile reset has_reset rand indiv
        EN.configure   (this, 1,   0,  "RW",  0,       0,    1,        1,   0);
        ABORT.configure(this, 1,   1,  "RW",  1,       0,    1,        0,   0);
        ABORT.set_compare(UVM_NO_CHECK);
    endfunction
endclass
