// T11: the target holds SCL low on the first read bit; the controller waits
// and counts tHIGH only after SCL is really high (spec 3.12).
class clock_stretch_test extends i2c_base_test;
    `uvm_component_utils(clock_stretch_test)

    function new(string name = "clock_stretch_test", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual task run_base_test();
        configure_i2c();
        start_target(1, {}, {8'hC3, 8'h5A}, .stretch_cycles(500));
        recv_cmds(2);
        enable_i2c();
        wait_stop();
        wait_target_done();
        check_rx(8'hC3);
        check_rx(8'h5A);
        clear_irq(IRQ_STOP);
        if (!env.i2c_agent_n.monitor.stretch_observed)
            `uvm_error(get_type_name(), "The target did not stretch SCL")
    endtask
endclass
