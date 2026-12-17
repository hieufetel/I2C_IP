// T18: a target stretches SCL far too long. ABORT cannot finish while SCL is
// held; EN = 0 releases both lines at once and flushes the FIFOs. A new
// enable does not START until the bus has been free for tBUF (spec 3.14, 3.15).
class disable_test extends i2c_base_test;
    `uvm_component_utils(disable_test)

    function new(string name = "disable_test", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual task run_base_test();
        env.scb.set_bus_check(0);
        configure_i2c();
        start_target(1, {}, {8'hFF}, .stretch_cycles(3000));
        push_cmd(.read(1), .stop(1));
        enable_i2c();
        wait (i2c_vif.vip_scl_oe === 1'b1);

        abort_i2c();
        wait_cycles(150);
        reg_check(regmodel.ENABLE, ENABLE_EN | ENABLE_ABORT);   // still aborting
        reg_check(regmodel.RISR, IRQ_ABRT, IRQ_ABRT | IRQ_STOP);

        disable_i2c();
        if (i2c_vif.dut_scl_oe !== 1'b0 || i2c_vif.dut_sda_oe !== 1'b0)
            `uvm_error(get_type_name(), "EN = 0 did not release the bus")
        reg_check(regmodel.ENABLE, 0);
        reg_check(regmodel.RISR, IRQ_ABRT, IRQ_ABRT | IRQ_STOP);
        reg_check(regmodel.FLR, 0);

        // Re-enable while the target still holds SCL: no START allowed.
        clear_irq(IRQ_ABRT | IRQ_STOP);
        push_cmd(.data(8'h00), .stop(1));
        enable_i2c();
        repeat (150) begin
            wait_cycles(1);
            if (i2c_vif.dut_sda_oe !== 1'b0 || i2c_vif.dut_scl_oe !== 1'b0)
                `uvm_error(get_type_name(), "START while SCL is held low by another device")
        end
        if (i2c_vif.vip_scl_oe !== 1'b1)
            `uvm_error(get_type_name(), "Stretch ended before the no-START check finished")

        // After the stretch ends the queued write runs normally.
        wait_stop();
        wait_target_done();
        reg_check(regmodel.ABRT_SRC, 0);
        clear_irq(IRQ_STOP);
    endtask
endclass
