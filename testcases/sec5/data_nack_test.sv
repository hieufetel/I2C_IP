// T15: the target NACKs a written byte. ABRT_SRC.DNACK, STOP, and the
// pending command is flushed (spec 3.11).
class data_nack_test extends i2c_base_test;
    `uvm_component_utils(data_nack_test)

    function new(string name = "data_nack_test", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual task run_base_test();
        configure_i2c();
        start_target(1, {0}, {});
        push_cmd(8'hA6);
        push_cmd(.data(8'h5A), .stop(1));
        enable_i2c();
        wait_reg(regmodel.RISR, IRQ_ABRT | IRQ_STOP, IRQ_ABRT | IRQ_STOP);
        wait_target_done();
        reg_check(regmodel.ABRT_SRC, ABRT_DNACK);
        reg_check(regmodel.FLR, 0);
        clear_irq(IRQ_ABRT | IRQ_STOP);
        reg_check(regmodel.ABRT_SRC, 0);
    endtask
endclass
