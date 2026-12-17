class apb_driver extends uvm_driver #(apb_transaction);
    `uvm_component_utils(apb_driver)

    virtual apb_if vif;

    function new(string name = "apb_driver", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual task run_phase(uvm_phase phase);
        drive_idle();
        forever begin
            seq_item_port.get_next_item(req);
            drive_transfer(req);
            seq_item_port.item_done();
        end
    endtask

    protected function void drive_idle();
        vif.psel    = 1'b0;
        vif.penable = 1'b0;
        vif.pwrite  = 1'b0;
        vif.paddr   = '0;
        vif.pwdata  = '0;
    endfunction

    // Drive on falling edges. PRDATA is sampled on the completing rising edge,
    // before the DUT updates a read-sensitive register such as the RX FIFO head.
    // A transfer cut by reset returns slverr=1 and is not replayed.
    protected task drive_transfer(apb_transaction tr);
        tr.rdata  = '0;
        tr.slverr = 1'b1;
        do @(negedge vif.pclk); while (vif.presetn !== 1'b1);
        vif.psel    = 1'b1;
        vif.penable = 1'b0;
        vif.pwrite  = tr.write;
        vif.paddr   = tr.addr;
        vif.pwdata  = tr.write ? tr.data : '0;
        @(negedge vif.pclk or negedge vif.presetn);
        if (vif.presetn === 1'b1) begin
            vif.penable = 1'b1;
            do @(posedge vif.pclk or negedge vif.presetn);
            while (vif.presetn === 1'b1 && vif.pready !== 1'b1);
            if (vif.presetn === 1'b1) begin
                tr.slverr = vif.pslverr;
                if (!tr.write) tr.rdata = vif.prdata;
                @(negedge vif.pclk or negedge vif.presetn);
            end
        end
        drive_idle();
    endtask
endclass
