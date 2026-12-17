// T19: another master owns the bus when the controller is enabled. The
// controller must not drive SCL or SDA before that master's STOP, and must
// then wait tBUF = LCNT+1 cycles before its own START (spec 3.5, 3.6).
// No target is armed, so the controller's own transfer ends in an address NACK.
class bus_busy_test extends i2c_base_test;
    `uvm_component_utils(bus_busy_test)

    function new(string name = "bus_busy_test", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual task run_base_test();
        time t_stop, t_start;
        configure_i2c();
        push_cmd(.data(8'h00), .stop(1));

        // The foreign transfer is not the controller's: no bus or ownership checks.
        env.scb.set_bus_check(0);
        i2c_cfg.protocol_check_en = 0;
        fork
            run_bus_master(.bits(4), .half_period_cycles(500));
            begin
                wait (i2c_vif.sda === 1'b0);                  // foreign START
                enable_i2c();
                @(posedge i2c_vif.sda iff i2c_vif.scl === 1'b1);   // foreign STOP
                t_stop = $time;
                wait_cycles(1);   // let the monitor publish the foreign STOP first
                env.scb.set_bus_check(1);
                i2c_cfg.protocol_check_en = 1;
            end
            begin
                wait (i2c_vif.sda === 1'b0);
                @(posedge i2c_vif.dut_sda_oe or posedge i2c_vif.dut_scl_oe);
                t_start = $time;
            end
        join

        if (t_start <= t_stop)
            `uvm_error(get_type_name(), $sformatf("Controller drove the bus at %0t, before the foreign STOP at %0t",
                                                  t_start, t_stop))
        else if (t_start - t_stop < (LCNT + 1) * 10ns)
            `uvm_error(get_type_name(), $sformatf("START %0t after the foreign STOP, tBUF needs %0t",
                                                  t_start - t_stop, (LCNT + 1) * 10ns))
        else
            `uvm_info(get_type_name(), $sformatf("START %0t after the foreign STOP", t_start - t_stop), UVM_LOW)

        wait_reg(regmodel.RISR, IRQ_ABRT | IRQ_STOP, IRQ_ABRT | IRQ_STOP);
        reg_check(regmodel.ABRT_SRC, ABRT_ANACK);
        clear_irq(IRQ_ABRT | IRQ_STOP);
    endtask
endclass
