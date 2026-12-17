// T16: ENABLE.ABORT ends the transfer gracefully: the current byte finishes,
// a read gets NACK, then STOP; ABRT_SRC.USER (spec 3.14).
// The bus is irregular by design, so the scoreboard is off and each case is
// checked through registers.
class user_abort_test extends i2c_base_test;
    `uvm_component_utils(user_abort_test)

    function new(string name = "user_abort_test", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual task run_base_test();
        env.scb.set_bus_check(0);
        env.scb.rx_check_en = 0;
        configure_i2c();
        enable_i2c();
        abort_in_write_hold();
        abort_in_read_hold();
        abort_in_read_address();
    endtask

    // Write HOLD: SCL held low, then ABORT gives STOP.
    local task abort_in_write_hold();
        start_target(1, {}, {});
        push_cmd(8'h7D);
        wait_reg(regmodel.STATUS, ST_HOLD, ST_HOLD);
        abort_i2c();
        finish_abort();
        reg_check(regmodel.FLR, 0);
        clear_irq(IRQ_ABRT | IRQ_STOP);
    endtask

    // Read HOLD: the byte already received stays in the RX FIFO.
    // ICR.ABRT is ignored while the abort's STOP is still in progress.
    local task abort_in_read_hold();
        start_target(1, {}, {8'h44});
        push_cmd(.read(1));
        wait_reg(regmodel.STATUS, ST_HOLD, ST_HOLD);
        abort_i2c();
        reg_check(regmodel.ABRT_SRC, ABRT_USER);
        clear_irq(IRQ_ABRT);
        reg_check(regmodel.ABRT_SRC, ABRT_USER);
        finish_abort();
        check_rx(8'h44);
        clear_irq(IRQ_ABRT | IRQ_STOP);
    endtask

    // ABORT while the read address is on the bus: the address byte finishes,
    // the read byte is discarded with NACK, then STOP.
    local task abort_in_read_address();
        start_target(1, {}, {8'h07});
        push_cmd(.read(1), .stop(1));
        wait (i2c_vif.dut_sda_oe === 1'b1);
        abort_i2c();
        finish_abort();
        reg_check(regmodel.FLR, 0);
        clear_irq(IRQ_ABRT | IRQ_STOP);
    endtask

    local task finish_abort();
        wait_reg(regmodel.RISR, IRQ_ABRT | IRQ_STOP, IRQ_ABRT | IRQ_STOP);
        wait_target_done();
        reg_check(regmodel.ABRT_SRC, ABRT_USER);
        reg_check(regmodel.ENABLE, ENABLE_EN);   // ABORT self-clears, EN stays
    endtask
endclass
