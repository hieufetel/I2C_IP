class apb_agent extends uvm_agent;
    `uvm_component_utils(apb_agent)

    virtual apb_if vif;
    apb_configuration cfg;
    apb_sequencer sequencer;
    apb_driver driver;
    apb_monitor monitor;
    uvm_analysis_port #(apb_transaction) mon_port;

    function new(string name, uvm_component parent);
        super.new(name, parent);
        mon_port = new("mon_port", this);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual apb_if)::get(this, "", "apb_vif", vif) || vif == null)
            `uvm_fatal("APB_VIF", "Missing apb_vif on APB agent")
        if (!uvm_config_db#(apb_configuration)::get(this, "", "apb_cfg", cfg) || cfg == null)
            cfg = apb_configuration::type_id::create("cfg");
        is_active = cfg.is_active;
        monitor = apb_monitor::type_id::create("monitor", this);
        monitor.vif = vif;
        if (get_is_active() == UVM_ACTIVE) begin
            sequencer = apb_sequencer::type_id::create("sequencer", this);
            driver = apb_driver::type_id::create("driver", this);
            driver.vif = vif;
        end
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        monitor.mon_port.connect(mon_port);
        if (get_is_active() == UVM_ACTIVE)
            driver.seq_item_port.connect(sequencer.seq_item_export);
    endfunction
endclass
