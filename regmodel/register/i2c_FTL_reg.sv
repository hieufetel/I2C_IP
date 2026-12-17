// 0x18 FTL. Only the low FAW = log2(FIFO_DEPTH) bits of each field exist.
class i2c_FTL_reg extends uvm_reg;
    `uvm_object_utils(i2c_FTL_reg)

    int unsigned faw = 3;   // set by the block before build()
    rand uvm_reg_field TFT;
    rand uvm_reg_field RFT;

    function new(string name = "i2c_FTL_reg");
        super.new(name, 32, UVM_NO_COVERAGE);
    endfunction

    virtual function void build();
        TFT = uvm_reg_field::type_id::create("TFT");
        RFT = uvm_reg_field::type_id::create("RFT");
        TFT.configure(this, faw, 0,  "RW", 0, 0, 1, 1, 0);
        RFT.configure(this, faw, 16, "RW", 0, 0, 1, 1, 0);
    endfunction
endclass
