// 0x1C FLR. Levels 0..FIFO_DEPTH, FAW+1 bits each. Hardware-updated.
class i2c_FLR_reg extends uvm_reg;
    `uvm_object_utils(i2c_FLR_reg)

    int unsigned faw = 3;   // set by the block before build()
    uvm_reg_field TXFL;
    uvm_reg_field RXFL;

    function new(string name = "i2c_FLR_reg");
        super.new(name, 32, UVM_NO_COVERAGE);
    endfunction

    virtual function void build();
        TXFL = uvm_reg_field::type_id::create("TXFL");
        RXFL = uvm_reg_field::type_id::create("RXFL");
        TXFL.configure(this, faw + 1, 0,  "RO", 1, 0, 1, 0, 0);
        RXFL.configure(this, faw + 1, 16, "RO", 1, 0, 1, 0, 0);
        TXFL.set_compare(UVM_NO_CHECK);
        RXFL.set_compare(UVM_NO_CHECK);
    endfunction
endclass
