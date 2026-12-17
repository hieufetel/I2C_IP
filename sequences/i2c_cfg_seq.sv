// Spec 5.1 initialization, steps 1 to 3: disable, bus timing, target address.
// Disabling also empties both FIFOs, so run this before queuing commands.
class i2c_cfg_seq extends uvm_sequence;
    `uvm_object_utils(i2c_cfg_seq)

    i2c_reg_block regmodel;
    int unsigned  hcnt   = 39;   // fast-plus at 100 MHz (spec table 3.2)
    int unsigned  lcnt   = 59;
    int unsigned  hold   = 12;
    int unsigned  spklen = 5;
    bit [6:0]     tar    = 7'h50;

    function new(string name = "i2c_cfg_seq");
        super.new(name);
    endfunction

    virtual task body();
        uvm_status_e status;
        if (regmodel == null)
            `uvm_fatal(get_type_name(), "regmodel handle is null. Set it before starting the sequence.")
        `uvm_info(get_type_name(), $sformatf("HCNT=%0d LCNT=%0d HOLD=%0d LEN=%0d TAR=0x%02h",
                                             hcnt, lcnt, hold, spklen, tar), UVM_MEDIUM)
        regmodel.ENABLE.write(status, 0,      UVM_FRONTDOOR, .parent(this));
        regmodel.SCLH.write  (status, hcnt,   UVM_FRONTDOOR, .parent(this));
        regmodel.SCLL.write  (status, lcnt,   UVM_FRONTDOOR, .parent(this));
        regmodel.SDAH.write  (status, hold,   UVM_FRONTDOOR, .parent(this));
        regmodel.SPKLEN.write(status, spklen, UVM_FRONTDOOR, .parent(this));
        regmodel.TAR.write   (status, tar,    UVM_FRONTDOOR, .parent(this));
    endtask
endclass
