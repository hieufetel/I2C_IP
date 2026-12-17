// 0x34 ABRT_SRC. Valid while RISR.ABRT = 1, cleared with it.
class i2c_ABRT_SRC_reg extends uvm_reg;
    `uvm_object_utils(i2c_ABRT_SRC_reg)

    uvm_reg_field ANACK;
    uvm_reg_field DNACK;
    uvm_reg_field ARB;
    uvm_reg_field USER;

    function new(string name = "i2c_ABRT_SRC_reg");
        super.new(name, 32, UVM_NO_COVERAGE);
    endfunction

    local function uvm_reg_field add_flag(string name, int unsigned lsb);
        uvm_reg_field f = uvm_reg_field::type_id::create(name);
        f.configure(this, 1, lsb, "RO", 1, 0, 1, 0, 0);
        f.set_compare(UVM_NO_CHECK);
        return f;
    endfunction

    virtual function void build();
        ANACK = add_flag("ANACK", 0);
        DNACK = add_flag("DNACK", 1);
        ARB   = add_flag("ARB",   2);
        USER  = add_flag("USER",  3);
    endfunction
endclass
