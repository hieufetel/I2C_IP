// Base of every test. Derived tests override run_base_test() and, if needed,
// set_i2c_vip_cfg(). Defaults: fast-plus timing at 100 MHz, target 0x50.
class i2c_base_test extends uvm_test;
    `uvm_component_utils(i2c_base_test)

    uvm_report_server  svr;
    i2c_environment    env;
    i2c_reg_block      regmodel;
    i2c_configuration  i2c_cfg;
    apb_configuration  apb_cfg;
    virtual apb_if     apb_vif;
    virtual i2c_if     i2c_vif;
    int unsigned       fifo_depth;

    localparam int unsigned HCNT   = 39;
    localparam int unsigned LCNT   = 59;
    localparam int unsigned HOLD   = 12;
    localparam int unsigned SPKLEN = 5;
    localparam bit [6:0]    TAR    = 7'h50;

    function new(string name = "i2c_base_test", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual function void set_i2c_vip_cfg();
        i2c_cfg.is_active         = UVM_ACTIVE;
        i2c_cfg.slave_addr        = TAR;
        i2c_cfg.protocol_check_en = 1;
        i2c_cfg.timing_check_en   = 1;
        i2c_cfg.coverage_en       = 1;
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual apb_if)::get(this, "", "apb_vif", apb_vif))
            `uvm_fatal(get_type_name(), "Failed to get apb_vif from uvm_config_db")
        if (!uvm_config_db#(virtual i2c_if)::get(this, "", "i2c_vif", i2c_vif))
            `uvm_fatal(get_type_name(), "Failed to get i2c_vif from uvm_config_db")
        if (!uvm_config_db#(int unsigned)::get(this, "", "fifo_depth", fifo_depth))
            `uvm_fatal(get_type_name(), "Failed to get fifo_depth from uvm_config_db")

        apb_cfg = apb_configuration::type_id::create("apb_cfg");
        i2c_cfg = i2c_configuration::type_id::create("i2c_cfg");
        set_i2c_vip_cfg();
        uvm_config_db#(apb_configuration)::set(this, "env.apb_agent_n", "apb_cfg", apb_cfg);
        uvm_config_db#(i2c_configuration)::set(this, "env.i2c_agent_n", "i2c_cfg", i2c_cfg);

        env = i2c_environment::type_id::create("env", this);
        uvm_config_db#(virtual apb_if)::set(this, "env", "apb_vif", apb_vif);
        uvm_config_db#(virtual i2c_if)::set(this, "env", "i2c_vif", i2c_vif);
        uvm_config_db#(int unsigned)::set(this, "env", "fifo_depth", fifo_depth);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        regmodel = env.regmodel;
    endfunction

    virtual function void end_of_elaboration_phase(uvm_phase phase);
        super.end_of_elaboration_phase(phase);
        uvm_top.print_topology();
    endfunction

    virtual task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        wait (apb_vif.presetn === 1'b1);
        wait_cycles(10);
        `uvm_info(get_type_name(), "Reset complete. Test starts.", UVM_LOW)
        run_base_test();
        wait_cycles(100);
        phase.drop_objection(this);
    endtask

    // The scenario. The base test only checks that reset completes.
    virtual task run_base_test();
    endtask

    virtual function void final_phase(uvm_phase phase);
        super.final_phase(phase);
        svr = uvm_report_server::get_server();
        `uvm_info(get_type_name(), "---------------------------------------", UVM_NONE)
        if (svr.get_severity_count(UVM_FATAL) + svr.get_severity_count(UVM_ERROR))
            `uvm_info(get_type_name(), "----           TEST FAILED         ----", UVM_NONE)
        else
            `uvm_info(get_type_name(), "----           TEST PASSED         ----", UVM_NONE)
        `uvm_info(get_type_name(), "---------------------------------------", UVM_NONE)
    endfunction

    //--------------------------------------------------------------------
    // Time
    //--------------------------------------------------------------------
    virtual task wait_cycles(int unsigned n);
        repeat (n) @(posedge apb_vif.pclk);
    endtask

    //--------------------------------------------------------------------
    // Registers (frontdoor through the register model)
    //--------------------------------------------------------------------
    virtual task reg_write(uvm_reg rg, uvm_reg_data_t value);
        uvm_status_e status;
        rg.write(status, value, UVM_FRONTDOOR);
        if (status != UVM_IS_OK)
            `uvm_error(get_type_name(), $sformatf("Write to %s failed", rg.get_name()))
    endtask

    virtual task reg_read(uvm_reg rg, output uvm_reg_data_t value);
        uvm_status_e status;
        rg.read(status, value, UVM_FRONTDOOR);
        if (status != UVM_IS_OK)
            `uvm_error(get_type_name(), $sformatf("Read of %s failed", rg.get_name()))
    endtask

    virtual task reg_check(uvm_reg rg, uvm_reg_data_t expected, uvm_reg_data_t mask = '1);
        uvm_reg_data_t value;
        reg_read(rg, value);
        if ((value & mask) !== (expected & mask))
            `uvm_error(get_type_name(), $sformatf("%s = 0x%08h, expected 0x%08h (mask 0x%08h)",
                                                  rg.get_name(), value, expected, mask))
    endtask

    //--------------------------------------------------------------------
    // Raw APB (unmapped offsets, reserved bits, write-only registers)
    //--------------------------------------------------------------------
    virtual task apb_write(bit [7:0] addr, bit [31:0] data, output bit slverr);
        apb_write_seq seq = apb_write_seq::type_id::create("seq");
        seq.addr = addr;
        seq.data = data;
        seq.start(env.apb_agent_n.sequencer);
        slverr = seq.slverr;
    endtask

    virtual task apb_read(bit [7:0] addr, output bit [31:0] rdata, output bit slverr);
        apb_read_seq seq = apb_read_seq::type_id::create("seq");
        seq.addr = addr;
        seq.start(env.apb_agent_n.sequencer);
        rdata  = seq.rdata;
        slverr = seq.slverr;
    endtask

    //--------------------------------------------------------------------
    // Controller set-up (spec 5.1)
    //--------------------------------------------------------------------
    virtual task configure_i2c(int unsigned hcnt = HCNT, int unsigned lcnt = LCNT,
                               int unsigned hold = HOLD, int unsigned spklen = SPKLEN,
                               bit [6:0] tar = TAR);
        i2c_cfg_seq seq = i2c_cfg_seq::type_id::create("seq");
        seq.regmodel = regmodel;
        seq.hcnt     = hcnt;
        seq.lcnt     = lcnt;
        seq.hold     = hold;
        seq.spklen   = spklen;
        seq.tar      = tar;
        seq.start(env.apb_agent_n.sequencer);
    endtask

    virtual task enable_i2c();
        reg_write(regmodel.ENABLE, ENABLE_EN);
    endtask

    virtual task disable_i2c();
        reg_write(regmodel.ENABLE, 0);
    endtask

    virtual task abort_i2c();
        reg_write(regmodel.ENABLE, ENABLE_EN | ENABLE_ABORT);
    endtask

    virtual task clear_irq(bit [31:0] bits);
        reg_write(regmodel.ICR, bits);
    endtask

    //--------------------------------------------------------------------
    // Commands and RX data (spec 3.8, 5.2, 5.3)
    //--------------------------------------------------------------------
    virtual task push_cmd(bit [7:0] data = 0, bit read = 0, bit stop = 0, bit restart = 0);
        i2c_cmd_seq seq = i2c_cmd_seq::type_id::create("seq");
        seq.regmodel = regmodel;
        seq.data     = data;
        seq.read     = read;
        seq.stop     = stop;
        seq.restart  = restart;
        seq.start(env.apb_agent_n.sequencer);
    endtask

    // One write command per byte; the last one carries STOP if stop = 1.
    virtual task send_bytes(bit [7:0] bytes[$], bit stop = 1);
        foreach (bytes[i])
            push_cmd(.data(bytes[i]), .stop(stop && i == bytes.size() - 1));
    endtask

    // n read commands; RESTART on the first if requested, STOP on the last.
    virtual task recv_cmds(int unsigned n, bit restart_first = 0, bit stop = 1);
        for (int unsigned i = 0; i < n; i++)
            push_cmd(.read(1), .stop(stop && i == n - 1), .restart(restart_first && i == 0));
    endtask

    virtual task pop_rx(output bit [7:0] data);
        i2c_rx_read_seq seq = i2c_rx_read_seq::type_id::create("seq");
        seq.regmodel = regmodel;
        seq.start(env.apb_agent_n.sequencer);
        data = seq.data;
    endtask

    virtual task check_rx(bit [7:0] expected);
        bit [7:0] data;
        pop_rx(data);
        if (data !== expected)
            `uvm_error(get_type_name(), $sformatf("RX byte 0x%02h, expected 0x%02h", data, expected))
    endtask

    //--------------------------------------------------------------------
    // VIP target and second master
    //--------------------------------------------------------------------
    // Arm the target for one transfer and return; it finishes at STOP.
    virtual task start_target(bit address_ack, bit data_ack[$], bit [7:0] read_data[$],
                              int unsigned stretch_cycles = 0, int arb_bit = -1);
        i2c_target_seq seq = i2c_target_seq::type_id::create("seq");
        seq.address_ack    = address_ack;
        seq.data_ack       = data_ack;
        seq.read_data      = read_data;
        seq.stretch_cycles = stretch_cycles;
        seq.arb_bit        = arb_bit;
        fork
            seq.start(env.i2c_agent_n.sequencer);
        join_none
        wait (env.i2c_agent_n.driver.busy);
    endtask

    virtual task wait_target_done(int unsigned timeout_cycles = 500_000);
        fork : wait_done
            wait (!env.i2c_agent_n.driver.busy);
            begin
                wait_cycles(timeout_cycles);
                `uvm_error(get_type_name(), "Timeout waiting for the VIP target to see STOP")
            end
        join_any
        disable wait_done;
    endtask

    virtual task run_bus_master(int unsigned bits, int unsigned half_period_cycles);
        i2c_bus_master_seq seq = i2c_bus_master_seq::type_id::create("seq");
        seq.bits               = bits;
        seq.half_period_cycles = half_period_cycles;
        seq.start(env.i2c_agent_n.sequencer);
    endtask

    //--------------------------------------------------------------------
    // Polling
    //--------------------------------------------------------------------
    // Poll rg until (value & mask) == expected, every 20 cycles.
    virtual task wait_reg(uvm_reg rg, uvm_reg_data_t expected, uvm_reg_data_t mask,
                          int unsigned timeout_polls = 25_000);
        uvm_reg_data_t value;
        repeat (timeout_polls) begin
            reg_read(rg, value);
            if ((value & mask) == (expected & mask)) return;
            wait_cycles(20);
        end
        `uvm_error(get_type_name(), $sformatf("Timeout: %s = 0x%08h, waiting for 0x%08h mask 0x%08h",
                                              rg.get_name(), value, expected, mask))
    endtask

    virtual task wait_stop();
        wait_reg(regmodel.RISR, IRQ_STOP, IRQ_STOP);
    endtask
endclass
