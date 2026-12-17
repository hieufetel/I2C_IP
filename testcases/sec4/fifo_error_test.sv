// T13: TXO, RXU and RXO (spec 3.13). Overflowing writes and bytes received
// into a full RX FIFO are dropped; reading an empty RX FIFO returns 0.
class fifo_error_test extends i2c_base_test;
    `uvm_component_utils(fifo_error_test)

    function new(string name = "fifo_error_test", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual task run_base_test();
        bit [7:0] data[$];
        configure_i2c();

        // TXO: one command more than the FIFO holds, controller disabled.
        repeat (fifo_depth + 1) push_cmd(8'h11);
        reg_check(regmodel.FLR,  fifo_depth);
        reg_check(regmodel.RISR, IRQ_TXO);
        disable_i2c();                                  // flushes the commands
        reg_check(regmodel.FLR,  0);
        clear_irq(IRQ_TXO);

        // RXU: read the empty RX FIFO.
        check_rx(8'h00);
        reg_check(regmodel.RISR, IRQ_RXU);
        clear_irq(IRQ_RXU);

        // RXO: receive one byte more than the RX FIFO holds without reading.
        for (int unsigned i = 0; i <= fifo_depth; i++) data.push_back(8'h40 + i);
        start_target(1, {}, data);
        recv_cmds(fifo_depth, .stop(0));
        enable_i2c();
        wait_reg(regmodel.STATUS, ST_TFNF, ST_TFNF);
        push_cmd(.read(1), .stop(1));
        wait_stop();
        wait_target_done();
        reg_check(regmodel.FLR,  fifo_depth << 16);
        reg_check(regmodel.RISR, IRQ_RXO, IRQ_RXO);
        for (int unsigned i = 0; i < fifo_depth; i++) check_rx(data[i]);   // the last byte was dropped
        clear_irq(IRQ_RXO | IRQ_STOP);
        reg_check(regmodel.RISR, 0, IRQ_STICKY);
    endtask
endclass
