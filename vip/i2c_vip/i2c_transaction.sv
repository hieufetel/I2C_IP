// One decoded bus event, published by the monitor.
class i2c_transaction extends uvm_sequence_item;
    i2c_event_e  kind;
    logic [7:0]  data;        // raw byte, including R/W for EV_ADDRESS
    logic        rw;          // direction of the current segment
    int unsigned byte_index;  // data byte number within the segment
    time         timestamp;

    `uvm_object_utils_begin(i2c_transaction)
        `uvm_field_enum(i2c_event_e, kind, UVM_DEFAULT)
        `uvm_field_int(data, UVM_DEFAULT | UVM_HEX)
        `uvm_field_int(rw, UVM_DEFAULT)
        `uvm_field_int(byte_index, UVM_DEFAULT | UVM_DEC)
        `uvm_field_int(timestamp, UVM_DEFAULT | UVM_TIME)
    `uvm_object_utils_end

    function new(string name = "i2c_transaction");
        super.new(name);
    endfunction

    virtual function string convert2string();
        return $sformatf("%s data=%02h rw=%b index=%0d @%0t",
                         kind.name(), data, rw, byte_index, timestamp);
    endfunction
endclass
