// T01: every register reads its reset value (spec table 4.1).
class reg_reset_test extends i2c_base_test;
    `uvm_component_utils(reg_reset_test)

    function new(string name = "reg_reset_test", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual task run_base_test();
        bit [31:0] rdata;
        bit        err;
        reg_check(regmodel.ENABLE,   0);
        reg_check(regmodel.TAR,      0);
        reg_check(regmodel.SCLH,     499);
        reg_check(regmodel.SCLL,     499);
        reg_check(regmodel.SDAH,     30);
        reg_check(regmodel.SPKLEN,   5);
        reg_check(regmodel.FTL,      0);
        reg_check(regmodel.FLR,      0);
        reg_check(regmodel.STATUS,   ST_TFNF | ST_TFE);
        reg_check(regmodel.IMR,      0);
        reg_check(regmodel.ISR,      0);
        reg_check(regmodel.RISR,     0);
        reg_check(regmodel.ABRT_SRC, 0);
        apb_read(ICR_OFS, rdata, err);   // write-only: reads return 0
        if (err || rdata != 0)
            `uvm_error(get_type_name(), $sformatf("ICR read 0x%08h err=%b, expected 0", rdata, err))
        if (apb_vif.intr !== 1'b0)
            `uvm_error(get_type_name(), "intr_o is not low after reset")

        // DATA_CMD on the empty RX FIFO returns 0 and raises RXU (spec 4.14).
        check_rx(8'h00);
        reg_check(regmodel.RISR, IRQ_RXU);
        clear_irq(IRQ_RXU);
        reg_check(regmodel.RISR, 0);
    endtask
endclass
