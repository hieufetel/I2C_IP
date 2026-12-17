class i2c_environment extends uvm_env;
    `uvm_component_utils(i2c_environment)

    virtual apb_if apb_vif;
    virtual i2c_if i2c_vif;
    int unsigned   fifo_depth = 8;

    apb_agent          apb_agent_n;
    i2c_agent          i2c_agent_n;
    i2c_scoreboard     scb;
    i2c_timing_checker tcheck;
    i2c_coverage       cov;

    i2c_reg_block       regmodel;
    i2c_reg2apb_adapter apb_adapter;
    uvm_reg_predictor #(apb_transaction) apb_predictor;

    function new(string name = "i2c_environment", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual apb_if)::get(this, "", "apb_vif", apb_vif))
            `uvm_fatal(get_type_name(), "Failed to get apb_vif from uvm_config_db")
        if (!uvm_config_db#(virtual i2c_if)::get(this, "", "i2c_vif", i2c_vif))
            `uvm_fatal(get_type_name(), "Failed to get i2c_vif from uvm_config_db")
        if (!uvm_config_db#(int unsigned)::get(this, "", "fifo_depth", fifo_depth))
            `uvm_fatal(get_type_name(), "Failed to get fifo_depth from uvm_config_db")

        apb_agent_n = apb_agent::type_id::create("apb_agent_n", this);
        i2c_agent_n = i2c_agent::type_id::create("i2c_agent_n", this);
        scb         = i2c_scoreboard::type_id::create("scb", this);
        tcheck      = i2c_timing_checker::type_id::create("tcheck", this);
        cov         = i2c_coverage::type_id::create("cov", this);
        scb.fifo_depth = fifo_depth;

        regmodel = i2c_reg_block::type_id::create("regmodel");
        regmodel.fifo_depth = fifo_depth;
        regmodel.build();
        apb_adapter   = i2c_reg2apb_adapter::type_id::create("apb_adapter");
        apb_predictor = uvm_reg_predictor#(apb_transaction)::type_id::create("apb_predictor", this);

        uvm_config_db#(virtual apb_if)::set(this, "apb_agent_n", "apb_vif", apb_vif);
        uvm_config_db#(virtual i2c_if)::set(this, "i2c_agent_n", "i2c_vif", i2c_vif);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        regmodel.apb_map.set_sequencer(apb_agent_n.sequencer, apb_adapter);
        apb_predictor.map     = regmodel.apb_map;
        apb_predictor.adapter = apb_adapter;

        apb_agent_n.mon_port.connect(apb_predictor.bus_in);
        apb_agent_n.mon_port.connect(scb.apb_export);
        apb_agent_n.mon_port.connect(tcheck.apb_export);
        i2c_agent_n.mon_port.connect(scb.i2c_export);
        i2c_agent_n.plan_port.connect(scb.plan_export);

        tcheck.i2c_vif = i2c_vif;
        tcheck.apb_vif = apb_vif;
        tcheck.enable  = i2c_agent_n.cfg.timing_check_en;

        if (i2c_agent_n.cfg.coverage_en) begin
            apb_agent_n.mon_port.connect(cov.apb_export);
            i2c_agent_n.mon_port.connect(cov.i2c_export);
        end
    endfunction
endclass
