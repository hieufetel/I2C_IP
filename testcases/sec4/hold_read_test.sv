// T12: after a read byte with no next command the controller holds before
// the ACK bit; a late command still gives a correct ACK and a full tSU;DAT
// (spec 3.9, 3.10). The scoreboard checks the ACK, the timing checker tLOW.
class hold_read_test extends i2c_base_test;
    `uvm_component_utils(hold_read_test)

    function new(string name = "hold_read_test", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual task run_base_test();
        configure_i2c();
        start_target(1, {}, {8'hA3, 8'h00});
        push_cmd(.read(1));
        enable_i2c();
        wait_reg(regmodel.STATUS, ST_HOLD, ST_HOLD);
        wait_cycles(100);
        push_cmd(.read(1), .stop(1));
        wait_stop();
        wait_target_done();
        check_rx(8'hA3);
        check_rx(8'h00);
        clear_irq(IRQ_STOP);
    endtask
endclass
