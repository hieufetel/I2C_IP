// T17: another master drives 0 on the first address bit while the controller
// sends 1. ABRT_SRC.ARB, both lines released at once, no STOP from the
// controller and no STOP interrupt (spec 3.6).
class arbitration_test extends i2c_base_test;
    `uvm_component_utils(arbitration_test)

    function new(string name = "arbitration_test", uvm_component parent);
        super.new(name, parent);
    endfunction

    // The VIP owns SDA during an address bit on purpose.
    virtual function void set_i2c_vip_cfg();
        super.set_i2c_vip_cfg();
        i2c_cfg.protocol_check_en = 0;
    endfunction

    virtual task run_base_test();
        env.scb.set_bus_check(0);
        configure_i2c();
        start_target(1, {}, {}, .arb_bit(7));
        push_cmd(.data(8'h00), .stop(1));
        enable_i2c();
        wait_reg(regmodel.RISR, IRQ_ABRT, IRQ_ABRT);
        reg_check(regmodel.ABRT_SRC, ABRT_ARB);
        reg_check(regmodel.STATUS, 0, ST_ACTIVITY);
        if (i2c_vif.dut_scl_oe !== 1'b0 || i2c_vif.dut_sda_oe !== 1'b0)
            `uvm_error(get_type_name(), "Controller still drives the bus after losing arbitration")

        wait_target_done();          // the winning master finishes with its own STOP
        wait_cycles(LCNT + 20);
        reg_check(regmodel.RISR, IRQ_ABRT, IRQ_ABRT | IRQ_STOP);
        clear_irq(IRQ_ABRT | IRQ_STOP);
    endtask
endclass
