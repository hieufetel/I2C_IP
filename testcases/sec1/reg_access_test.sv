// T03: unmapped offsets give PSLVERR, RO registers ignore writes, reserved
// bits read 0 (spec 3.3, chapter 4). Uses raw APB so every bit is visible.
class reg_access_test extends i2c_base_test;
    `uvm_component_utils(reg_access_test)

    function new(string name = "reg_access_test", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual task run_base_test();
        bit [7:0]  unmapped[$]  = {8'h3C, 8'h40, 8'h80, 8'hFC};
        bit [7:0]  read_only[$] = {FLR_OFS, STATUS_OFS, ISR_OFS, RISR_OFS, ABRT_SRC_OFS};
        bit [31:0] thresholds   = ((fifo_depth - 1) << 16) | (fifo_depth - 1);

        foreach (unmapped[i]) check_unmapped(unmapped[i]);

        foreach (read_only[i]) write_ok(read_only[i], 32'hFFFF_FFFF);
        reg_check(regmodel.FLR,      0);
        reg_check(regmodel.STATUS,   ST_TFNF | ST_TFE);
        reg_check(regmodel.ISR,      0);
        reg_check(regmodel.RISR,     0);
        reg_check(regmodel.ABRT_SRC, 0);

        // All ones in, only the implemented bits back (EN = 0, bus idle).
        write_read(TAR_OFS,    32'h0000_007F);
        write_read(SCLH_OFS,   32'h0000_FFFF);
        write_read(SCLL_OFS,   32'h0000_FFFF);
        write_read(SDAH_OFS,   32'h0000_FFFF);
        write_read(SPKLEN_OFS, 32'h0000_00FF);
        write_read(FTL_OFS,    thresholds);
        write_read(IMR_OFS,    32'h0000_007F);
        write_read(ICR_OFS,    32'h0000_0000);   // write-only
        write_ok(IMR_OFS, 0);
    endtask

    local task check_unmapped(bit [7:0] addr);
        bit [31:0] rdata;
        bit        err;
        apb_write(addr, 32'hFFFF_FFFF, err);
        if (!err) `uvm_error(get_type_name(), $sformatf("Write to 0x%02h: no PSLVERR", addr))
        apb_read(addr, rdata, err);
        if (!err || rdata != 0)
            `uvm_error(get_type_name(), $sformatf("Read of 0x%02h: err=%b data=0x%08h, expected PSLVERR and 0",
                                                  addr, err, rdata))
    endtask

    local task write_ok(bit [7:0] addr, bit [31:0] data);
        bit err;
        apb_write(addr, data, err);
        if (err) `uvm_error(get_type_name(), $sformatf("Write to 0x%02h: unexpected PSLVERR", addr))
    endtask

    local task write_read(bit [7:0] addr, bit [31:0] expected);
        bit [31:0] rdata;
        bit        err;
        write_ok(addr, 32'hFFFF_FFFF);
        apb_read(addr, rdata, err);
        if (err || rdata != expected)
            `uvm_error(get_type_name(), $sformatf("0x%02h after writing all ones: 0x%08h err=%b, expected 0x%08h",
                                                  addr, rdata, err, expected))
    endtask
endclass
