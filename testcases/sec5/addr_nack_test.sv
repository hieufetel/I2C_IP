// T14: no target answers the address. ABRT_SRC.ANACK, STOP, command flush,
// DATA_CMD writes ignored until ICR.ABRT (spec 3.11, 4.13).
class addr_nack_test extends i2c_base_test;
    `uvm_component_utils(addr_nack_test)

    function new(string name = "addr_nack_test", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual task run_base_test();
        configure_i2c();
        start_target(0, {}, {});   // the target leaves the address unacknowledged
        push_cmd(.data(8'h00), .stop(1));
        enable_i2c();
        wait_reg(regmodel.RISR, IRQ_ABRT | IRQ_STOP, IRQ_ABRT | IRQ_STOP);
        wait_target_done();
        reg_check(regmodel.ABRT_SRC, ABRT_ANACK);

        push_cmd(.data(8'h00), .stop(1));   // locked out: dropped
        reg_check(regmodel.FLR, 0);
        clear_irq(IRQ_ABRT | IRQ_STOP);
        reg_check(regmodel.ABRT_SRC, 0);
        reg_check(regmodel.RISR, 0, IRQ_STICKY);
    endtask
endclass
