// 0x20 STATUS. Hardware-updated, reset 0x06 (TFNF, TFE).
class i2c_STATUS_reg extends uvm_reg;
    `uvm_object_utils(i2c_STATUS_reg)

    uvm_reg_field ACTIVITY;
    uvm_reg_field TFNF;
    uvm_reg_field TFE;
    uvm_reg_field RFNE;
    uvm_reg_field RFF;
    uvm_reg_field HOLD;

    function new(string name = "i2c_STATUS_reg");
        super.new(name, 32, UVM_NO_COVERAGE);
    endfunction

    local function uvm_reg_field add_flag(string name, int unsigned lsb, bit reset);
        uvm_reg_field f = uvm_reg_field::type_id::create(name);
        f.configure(this, 1, lsb, "RO", 1, reset, 1, 0, 0);
        f.set_compare(UVM_NO_CHECK);
        return f;
    endfunction

    virtual function void build();
        ACTIVITY = add_flag("ACTIVITY", 0, 0);
        TFNF     = add_flag("TFNF",     1, 1);
        TFE      = add_flag("TFE",      2, 1);
        RFNE     = add_flag("RFNE",     3, 0);
        RFF      = add_flag("RFF",      4, 0);
        HOLD     = add_flag("HOLD",     5, 0);
    endfunction
endclass
