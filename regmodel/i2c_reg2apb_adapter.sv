class i2c_reg2apb_adapter extends uvm_reg_adapter;
    `uvm_object_utils(i2c_reg2apb_adapter)

    function new(string name = "i2c_reg2apb_adapter");
        super.new(name);
        supports_byte_enable = 0;
        provides_responses = 0;
    endfunction

    virtual function uvm_sequence_item reg2bus(const ref uvm_reg_bus_op rw);
        apb_transaction tr;
        tr = apb_transaction::type_id::create("tr");
        tr.write = (rw.kind == UVM_WRITE);
        tr.addr  = rw.addr[7:0];
        tr.data  = tr.write ? rw.data[31:0] : '0;
        return tr;
    endfunction

    virtual function void bus2reg(uvm_sequence_item bus_item, ref uvm_reg_bus_op rw);
        apb_transaction tr;
        if (!$cast(tr, bus_item))
            `uvm_fatal("RAL_APB", "Expected an apb_transaction")
        rw.kind    = tr.write ? UVM_WRITE : UVM_READ;
        rw.addr    = uvm_reg_addr_t'(tr.addr);
        rw.data    = uvm_reg_data_t'(tr.write ? tr.data : tr.rdata);
        rw.n_bits  = 32;
        rw.byte_en = '1;
        rw.status  = (tr.slverr === 1'b0) ? UVM_IS_OK : UVM_NOT_OK;
    endfunction
endclass
