// Raw APB read, bypassing the register model (unmapped and reserved bits).
class apb_read_seq extends uvm_sequence #(apb_transaction);
    `uvm_object_utils(apb_read_seq)

    bit [7:0]  addr;
    bit [31:0] rdata;    // response
    bit        slverr;   // response

    function new(string name = "apb_read_seq");
        super.new(name);
    endfunction

    virtual task body();
        req = apb_transaction::type_id::create("req");
        start_item(req);
        req.write = 1'b0;
        req.addr  = addr;
        req.data  = '0;
        finish_item(req);
        rdata  = req.rdata;
        slverr = req.slverr;
        `uvm_info(get_type_name(), req.convert2string(), UVM_HIGH)
    endtask
endclass
