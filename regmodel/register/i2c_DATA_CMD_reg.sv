// 0x38 DATA_CMD. A write pushes a command, a read pops the RX FIFO.
// The scoreboard owns these FIFO side effects, so every field is volatile.
class i2c_DATA_CMD_reg extends uvm_reg;
    `uvm_object_utils(i2c_DATA_CMD_reg)

    uvm_reg_field DAT;
    uvm_reg_field CMD;
    uvm_reg_field STOP;
    uvm_reg_field RESTART;

    function new(string name = "i2c_DATA_CMD_reg");
        super.new(name, 32, UVM_NO_COVERAGE);
    endfunction

    virtual function void build();
        DAT     = uvm_reg_field::type_id::create("DAT");
        CMD     = uvm_reg_field::type_id::create("CMD");
        STOP    = uvm_reg_field::type_id::create("STOP");
        RESTART = uvm_reg_field::type_id::create("RESTART");
        DAT.configure    (this, 8, 0,  "RW", 1, 0, 1, 0, 0);
        CMD.configure    (this, 1, 8,  "WO", 1, 0, 1, 0, 0);
        STOP.configure   (this, 1, 9,  "WO", 1, 0, 1, 0, 0);
        RESTART.configure(this, 1, 10, "WO", 1, 0, 1, 0, 0);
        DAT.set_compare(UVM_NO_CHECK);
    endfunction
endclass
