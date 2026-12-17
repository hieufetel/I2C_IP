class i2c_agent extends uvm_agent;
    `uvm_component_utils(i2c_agent)

    virtual i2c_if    vif;
    i2c_configuration cfg;
    i2c_sequencer     sequencer;
    i2c_driver        driver;
    i2c_monitor       monitor;
    uvm_analysis_port #(i2c_transaction) mon_port;
    uvm_analysis_port #(i2c_seq_item)    plan_port;

    function new(string name = "i2c_agent", uvm_component parent);
        super.new(name, parent);
        mon_port  = new("mon_port", this);
        plan_port = new("plan_port", this);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual i2c_if)::get(this, "", "i2c_vif", vif))
            `uvm_fatal(get_type_name(), "Failed to get i2c_vif from uvm_config_db")
        if (!uvm_config_db#(i2c_configuration)::get(this, "", "i2c_cfg", cfg))
            `uvm_fatal(get_type_name(), "Failed to get i2c_cfg from uvm_config_db")
        is_active   = cfg.is_active;
        monitor     = i2c_monitor::type_id::create("monitor", this);
        monitor.vif = vif;
        monitor.cfg = cfg;
        if (get_is_active() == UVM_ACTIVE) begin
            sequencer  = i2c_sequencer::type_id::create("sequencer", this);
            driver     = i2c_driver::type_id::create("driver", this);
            driver.vif = vif;
            driver.cfg = cfg;
        end
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        monitor.mon_port.connect(mon_port);
        if (get_is_active() == UVM_ACTIVE) begin
            driver.seq_item_port.connect(sequencer.seq_item_export);
            driver.plan_port.connect(plan_port);
        end
    endfunction
endclass
