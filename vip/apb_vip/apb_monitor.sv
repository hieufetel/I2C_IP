class apb_monitor extends uvm_monitor;
    `uvm_component_utils(apb_monitor)

    virtual apb_if vif;
    uvm_analysis_port #(apb_transaction) mon_port;

    function new(string name, uvm_component parent);
        super.new(name, parent);
        mon_port = new("mon_port", this);
    endfunction

    virtual task run_phase(uvm_phase phase);
        apb_transaction pending;
        forever begin
            @(posedge vif.pclk or negedge vif.presetn);
            if (vif.presetn !== 1'b1) begin
                pending = null;
                continue;
            end
            if ($isunknown(vif.psel) || (vif.psel && $isunknown(vif.penable)))
                `uvm_error("APB_CTRL", "Unknown PSEL or selected PENABLE")

            if (pending != null && {vif.psel, vif.penable} !== 2'b11) begin
                `uvm_error("APB_PHASE", "Missing access after setup or wait state")
                pending = null;
            end
            if (vif.psel !== 1'b1) continue;

            if (vif.penable === 1'b0) begin
                if ($isunknown({vif.pwrite, vif.paddr}) ||
                    (vif.pwrite && $isunknown(vif.pwdata)))
                    `uvm_error("APB_SETUP", "Unknown address, direction or write data")
                pending = apb_transaction::type_id::create("pending");
                pending.addr  = vif.paddr;
                pending.write = vif.pwrite;
                pending.data  = vif.pwrite ? vif.pwdata : '0;
            end else if (vif.penable === 1'b1) begin
                if (pending == null) begin
                    `uvm_error("APB_PHASE", "Access without setup")
                    continue;
                end
                if (pending.addr !== vif.paddr || pending.write !== vif.pwrite ||
                    (pending.write && pending.data !== vif.pwdata))
                    `uvm_error("APB_STABLE", "Request changed during access")
                if ($isunknown(vif.pready))
                    `uvm_error("APB_READY", "Unknown PREADY in access phase")
                if (vif.pready !== 1'b1) continue;

                pending.slverr = vif.pslverr;
                pending.rdata  = pending.write ? '0 : vif.prdata;
                if ($isunknown(pending.slverr) ||
                    (!pending.slverr && $isunknown(pending.rdata)))
                    `uvm_error("APB_RESP", "Unknown PSLVERR or successful read data")
                `uvm_info("APB_MON", pending.convert2string(), UVM_HIGH)
                mon_port.write(pending);
                pending = null;
            end
        end
    endtask
endclass
