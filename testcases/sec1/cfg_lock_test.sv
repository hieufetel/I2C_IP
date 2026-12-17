// T04: timing registers are locked while EN = 1, TAR while a transfer is
// active (spec 3.15). Locked writes are ignored without PSLVERR.
class cfg_lock_test extends i2c_base_test;
    `uvm_component_utils(cfg_lock_test)

    function new(string name = "cfg_lock_test", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual task run_base_test();
        configure_i2c();
        enable_i2c();
        reg_write(regmodel.SCLH,   100);
        reg_write(regmodel.SCLL,   100);
        reg_write(regmodel.SDAH,   20);
        reg_write(regmodel.SPKLEN, 9);
        reg_check(regmodel.SCLH,   HCNT);
        reg_check(regmodel.SCLL,   LCNT);
        reg_check(regmodel.SDAH,   HOLD);
        reg_check(regmodel.SPKLEN, SPKLEN);

        // A write without STOP leaves the transfer active (HOLD).
        start_target(1, {}, {});
        push_cmd(8'hA5);
        wait_reg(regmodel.STATUS, ST_HOLD, ST_HOLD);
        reg_write(regmodel.TAR, 7'h22);
        reg_check(regmodel.TAR, TAR);
        push_cmd(.data(8'h5A), .stop(1));
        wait_stop();
        wait_target_done();
        clear_irq(IRQ_STOP);

        wait_reg(regmodel.STATUS, 0, ST_ACTIVITY);
        reg_write(regmodel.TAR, 7'h22);
        reg_check(regmodel.TAR, 7'h22);
        disable_i2c();
        reg_write(regmodel.SCLH, 100);
        reg_check(regmodel.SCLH, 100);
    endtask
endclass
