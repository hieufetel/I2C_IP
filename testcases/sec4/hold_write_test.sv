// T12: an empty command FIFO without STOP holds SCL low (STATUS.HOLD);
// the next command continues the same transfer (spec 3.9).
class hold_write_test extends i2c_base_test;
    `uvm_component_utils(hold_write_test)

    function new(string name = "hold_write_test", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual task run_base_test();
        configure_i2c();
        start_target(1, {}, {});
        push_cmd(8'h7D);
        enable_i2c();
        wait_reg(regmodel.STATUS, ST_HOLD | ST_ACTIVITY, ST_HOLD | ST_ACTIVITY);
        repeat (80) begin
            wait_cycles(1);
            if (i2c_vif.scl !== 1'b0 || i2c_vif.dut_scl_oe !== 1'b1)
                `uvm_error(get_type_name(), "SCL is not held low by the controller during HOLD")
        end
        push_cmd(.data(8'h5A), .stop(1));
        wait_stop();
        wait_target_done();
        reg_check(regmodel.STATUS, 0, ST_HOLD | ST_ACTIVITY);
        clear_irq(IRQ_STOP);
    endtask
endclass
