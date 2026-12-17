// T08-T10: one write transfer at a speed mode of spec table 3.2 (100 MHz pclk).
// Checks tLOW = LCNT+1 and tHD;DAT = HOLD exactly, and tHIGH >= HCNT+1.
// Derived tests only set hcnt/lcnt/hold in new(), as the UART baud tests do.
class speed_base_test extends i2c_base_test;
    `uvm_component_utils(speed_base_test)

    int unsigned hcnt = HCNT;
    int unsigned lcnt = LCNT;
    int unsigned hold = HOLD;
    int unsigned expected_hold;   // 0 = hold

    function new(string name = "speed_base_test", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual task run_base_test();
        int unsigned want_hold = (expected_hold != 0) ? expected_hold : hold;
        `uvm_info(get_type_name(), $sformatf("HCNT=%0d LCNT=%0d HOLD=%0d", hcnt, lcnt, hold), UVM_LOW)
        configure_i2c(.hcnt(hcnt), .lcnt(lcnt), .hold(hold));
        env.tcheck.reset_stats();
        start_target(1, {}, {});
        send_bytes({8'h3C, 8'hA5, 8'h0F});
        enable_i2c();
        wait_stop();
        wait_target_done();
        clear_irq(IRQ_STOP);

        `uvm_info(get_type_name(), env.tcheck.summary(), UVM_LOW)
        if (env.tcheck.n_low == 0 || env.tcheck.min_low != lcnt + 1 || env.tcheck.max_low != lcnt + 1)
            `uvm_error(get_type_name(), $sformatf("tLOW %0d..%0d cycles, expected exactly %0d",
                                                  env.tcheck.min_low, env.tcheck.max_low, lcnt + 1))
        if (env.tcheck.min_high < hcnt + 1)
            `uvm_error(get_type_name(), $sformatf("tHIGH %0d cycles < %0d", env.tcheck.min_high, hcnt + 1))
        if (env.tcheck.n_hold == 0 || env.tcheck.min_hold != want_hold || env.tcheck.max_hold != want_hold)
            `uvm_error(get_type_name(), $sformatf("tHD;DAT %0d..%0d cycles, expected exactly %0d",
                                                  env.tcheck.min_hold, env.tcheck.max_hold, want_hold))
    endtask
endclass
