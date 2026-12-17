// T07: combined transfer of spec table 3.3 with a stretching target:
//   S A0 ACK 10 ACK Sr A1 ACK 3C ACK 81 NACK P
class combined_test extends i2c_base_test;
    `uvm_component_utils(combined_test)

    function new(string name = "combined_test", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual task run_base_test();
        configure_i2c();
        reg_write(regmodel.IMR, IRQ_STOP);
        start_target(1, {1}, {8'h3C, 8'h81}, .stretch_cycles(100));
        push_cmd(.data(8'h10));                // register index
        push_cmd(.read(1), .restart(1));       // Sr, read byte 1, ACK
        push_cmd(.read(1), .stop(1));          // read byte 2, NACK, STOP
        reg_check(regmodel.FLR, 3);
        if (apb_vif.intr !== 1'b0) `uvm_error(get_type_name(), "Interrupt before the transfer")

        enable_i2c();
        wait_stop();
        wait_target_done();
        reg_check(regmodel.ISR,      IRQ_STOP);
        reg_check(regmodel.RISR,     IRQ_STOP | IRQ_RXF | IRQ_TXE);
        reg_check(regmodel.ABRT_SRC, 0);
        reg_check(regmodel.FLR,      32'h0002_0000);
        check_rx(8'h3C);
        check_rx(8'h81);
        reg_check(regmodel.FLR,      0);

        clear_irq(IRQ_STOP);
        if (apb_vif.intr !== 1'b0) `uvm_error(get_type_name(), "STOP interrupt not cleared by ICR")
        reg_check(regmodel.ISR,    0);
        reg_check(regmodel.RISR,   IRQ_TXE);   // level interrupt stays while EN = 1
        reg_check(regmodel.STATUS, ST_TFNF | ST_TFE);
        if (!env.i2c_agent_n.monitor.stretch_observed)
            `uvm_error(get_type_name(), "The target did not stretch SCL")
    endtask
endclass
