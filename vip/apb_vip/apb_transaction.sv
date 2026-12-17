class apb_transaction extends uvm_sequence_item;
    rand bit          write;
    rand logic [7:0]  addr;
    rand logic [31:0] data;
    logic [31:0] rdata;
    logic        slverr;

    `uvm_object_utils_begin(apb_transaction)
        `uvm_field_int(write,  UVM_DEFAULT | UVM_BIN)
        `uvm_field_int(addr,   UVM_DEFAULT | UVM_HEX)
        `uvm_field_int(data,   UVM_DEFAULT | UVM_HEX)
        `uvm_field_int(rdata,  UVM_DEFAULT | UVM_HEX)
        `uvm_field_int(slverr, UVM_DEFAULT | UVM_BIN)
    `uvm_object_utils_end

    function new(string name = "apb_transaction");
        super.new(name);
    endfunction

    virtual function string convert2string();
        return $sformatf("APB %s addr=0x%02h data=0x%08h slverr=%b",
                         write ? "WR" : "RD", addr, write ? data : rdata, slverr);
    endfunction
endclass
