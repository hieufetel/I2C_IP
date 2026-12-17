// 0x0C SCLL. Writable only while ENABLE.EN = 0.
class i2c_SCLL_reg extends uvm_reg;
    `uvm_object_utils(i2c_SCLL_reg)

    rand uvm_reg_field LCNT;

    function new(string name = "i2c_SCLL_reg");
        super.new(name, 32, UVM_NO_COVERAGE);
    endfunction

    virtual function void build();
        LCNT = uvm_reg_field::type_id::create("LCNT");
        LCNT.configure(this, 16, 0, "RW", 0, 499, 1, 1, 0);
    endfunction
endclass
