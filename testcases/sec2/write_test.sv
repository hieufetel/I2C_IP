// T05: write 2 x FIFO_DEPTH bytes, refilling the command FIFO while TFNF = 1
// (spec 5.2), then check the STOP interrupt and its W1C clear.
class write_test extends i2c_base_test;
    `uvm_component_utils(write_test)

    function new(string name = "write_test", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual task run_base_test();
        bit [7:0]    bytes[$];
        int unsigned n = 2 * fifo_depth;
        repeat (n) bytes.push_back($urandom);

        configure_i2c();
        reg_write(regmodel.IMR, IRQ_STOP);
        start_target(1, {}, {});
        for (int unsigned i = 0; i < fifo_depth; i++)
            push_cmd(bytes[i]);
        enable_i2c();
        for (int unsigned i = fifo_depth; i < n; i++) begin
            wait_reg(regmodel.STATUS, ST_TFNF, ST_TFNF);
            push_cmd(.data(bytes[i]), .stop(i == n - 1));
        end
        wait_stop();
        wait_target_done();

        if (apb_vif.intr !== 1'b1) `uvm_error(get_type_name(), "STOP interrupt not asserted")
        reg_check(regmodel.ISR,      IRQ_STOP);
        reg_check(regmodel.ABRT_SRC, 0);
        reg_check(regmodel.STATUS,   ST_TFNF | ST_TFE);
        clear_irq(IRQ_STOP);
        if (apb_vif.intr !== 1'b0) `uvm_error(get_type_name(), "STOP interrupt not cleared by ICR")
    endtask
endclass
