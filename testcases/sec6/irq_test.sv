// T20: level interrupts TXE (EN and TX level <= TFT) and RXF (RX level > RFT),
// IMR masking, ISR = RISR & IMR and intr_o (spec 3.13, 4.10 to 4.12).
class irq_test extends i2c_base_test;
    `uvm_component_utils(irq_test)

    function new(string name = "irq_test", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual task run_base_test();
        configure_i2c();
        reg_write(regmodel.FTL, (1 << 16) | 2);            // RFT = 1, TFT = 2
        reg_write(regmodel.IMR, IRQ_TXE | IRQ_RXF);
        reg_check(regmodel.RISR, 0);                       // TXE needs EN = 1
        check_intr(0);

        start_target(1, {}, {8'h11, 8'h22, 8'h33});
        push_cmd(8'hA1);
        recv_cmds(3);
        reg_check(regmodel.FLR, 4);
        enable_i2c();
        reg_check(regmodel.RISR, 0, IRQ_TXE);              // TX level >= 3 > TFT
        wait_stop();
        wait_target_done();

        reg_check(regmodel.ISR, IRQ_TXE | IRQ_RXF);        // TX 0 <= 2, RX 3 > 1
        reg_check(regmodel.RISR, IRQ_TXE | IRQ_RXF | IRQ_STOP);
        check_intr(1);
        check_rx(8'h11);
        reg_check(regmodel.ISR, IRQ_TXE | IRQ_RXF);        // RX 2 > 1
        check_rx(8'h22);
        reg_check(regmodel.ISR, IRQ_TXE);                  // RX 1, not above RFT
        check_rx(8'h33);

        reg_write(regmodel.IMR, 0);
        reg_check(regmodel.ISR, 0);
        check_intr(0);
        disable_i2c();
        clear_irq(IRQ_STOP);
        reg_check(regmodel.RISR, 0);
    endtask

    local task check_intr(bit expected);
        if (apb_vif.intr !== expected)
            `uvm_error(get_type_name(), $sformatf("intr_o = %b, expected %b", apb_vif.intr, expected))
    endtask
endclass
