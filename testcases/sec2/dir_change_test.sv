// T07: a read after a write without RESTART still gets a repeated START,
// because the direction changes (spec 3.8). The scoreboard checks the Sr.
class dir_change_test extends i2c_base_test;
    `uvm_component_utils(dir_change_test)

    function new(string name = "dir_change_test", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual task run_base_test();
        configure_i2c();
        start_target(1, {}, {8'h69});
        push_cmd(.data(8'h17));
        push_cmd(.read(1), .stop(1));
        enable_i2c();
        wait_stop();
        wait_target_done();
        reg_check(regmodel.ABRT_SRC, 0);
        check_rx(8'h69);
        clear_irq(IRQ_STOP);
    endtask
endclass
