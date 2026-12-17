// Raw APB write, bypassing the register model (unmapped and reserved bits).
class apb_write_seq extends uvm_sequence #(apb_transaction);
    `uvm_object_utils(apb_write_seq)

    bit [7:0]  addr;
    bit [31:0] data;
    bit        slverr;   // response

    function new(string name = "apb_write_seq");
        super.new(name);
    endfunction

    virtual task body();
        req = apb_transaction::type_id::create("req");
        start_item(req);
        req.write = 1'b1;
        req.addr  = addr;
        req.data  = data;
        finish_item(req);
        slverr = req.slverr;
        `uvm_info(get_type_name(), req.convert2string(), UVM_HIGH)
    endtask
endclass
