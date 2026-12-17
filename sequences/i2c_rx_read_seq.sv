// Pop one byte from the RX FIFO through DATA_CMD. An empty FIFO returns 0.
class i2c_rx_read_seq extends uvm_sequence;
    `uvm_object_utils(i2c_rx_read_seq)

    i2c_reg_block regmodel;
    bit [7:0]     data;   // response

    function new(string name = "i2c_rx_read_seq");
        super.new(name);
    endfunction

    virtual task body();
        uvm_status_e   status;
        uvm_reg_data_t value;
        if (regmodel == null)
            `uvm_fatal(get_type_name(), "regmodel handle is null. Set it before starting the sequence.")
        regmodel.DATA_CMD.read(status, value, UVM_FRONTDOOR, .parent(this));
        data = value[7:0];
        `uvm_info(get_type_name(), $sformatf("DATA_CMD => 0x%02h", data), UVM_HIGH)
    endtask
endclass
