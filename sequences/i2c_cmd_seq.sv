// Push one command into the command FIFO through DATA_CMD (spec 3.8).
class i2c_cmd_seq extends uvm_sequence;
    `uvm_object_utils(i2c_cmd_seq)

    i2c_reg_block regmodel;
    bit [7:0]     data;      // byte to write, ignored for reads
    bit           read;      // CMD
    bit           stop;      // STOP after this byte
    bit           restart;   // repeated START before this byte

    function new(string name = "i2c_cmd_seq");
        super.new(name);
    endfunction

    virtual task body();
        uvm_status_e   status;
        uvm_reg_data_t value = {restart, stop, read, data};
        if (regmodel == null)
            `uvm_fatal(get_type_name(), "regmodel handle is null. Set it before starting the sequence.")
        regmodel.DATA_CMD.write(status, value, UVM_FRONTDOOR, .parent(this));
        `uvm_info(get_type_name(), $sformatf("DATA_CMD <= 0x%03h", value), UVM_HIGH)
    endtask
endclass
