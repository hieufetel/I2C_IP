// IMR, ISR, RISR and ICR share one bit layout (spec 4.11, 4.12).
// ICR has no fields for the level interrupts TXE and RXF.
class i2c_irq_reg extends uvm_reg;
    `uvm_object_utils(i2c_irq_reg)

    string access      = "RW";
    bit    hw_updated  = 0;
    bit    has_levels  = 1;
    uvm_reg_field TXE, RXF, TXO, RXO, RXU, ABRT, STOP;

    function new(string name = "i2c_irq_reg");
        super.new(name, 32, UVM_NO_COVERAGE);
    endfunction

    local function uvm_reg_field add_flag(string name, int unsigned lsb);
        uvm_reg_field f = uvm_reg_field::type_id::create(name);
        f.configure(this, 1, lsb, access, hw_updated, 0, 1, access == "RW", 0);
        if (hw_updated) f.set_compare(UVM_NO_CHECK);
        return f;
    endfunction

    virtual function void build();
        if (has_levels) begin
            TXE = add_flag("TXE", 0);
            RXF = add_flag("RXF", 1);
        end
        TXO  = add_flag("TXO",  2);
        RXO  = add_flag("RXO",  3);
        RXU  = add_flag("RXU",  4);
        ABRT = add_flag("ABRT", 5);
        STOP = add_flag("STOP", 6);
    endfunction
endclass

// 0x24 IMR: 1 enables a source.
class i2c_IMR_reg extends i2c_irq_reg;
    `uvm_object_utils(i2c_IMR_reg)
    function new(string name = "i2c_IMR_reg");
        super.new(name);
    endfunction
endclass

// 0x28 ISR = RISR & IMR.
class i2c_ISR_reg extends i2c_irq_reg;
    `uvm_object_utils(i2c_ISR_reg)
    function new(string name = "i2c_ISR_reg");
        super.new(name);
        access     = "RO";
        hw_updated = 1;
    endfunction
endclass

// 0x2C RISR: raw interrupt state.
class i2c_RISR_reg extends i2c_irq_reg;
    `uvm_object_utils(i2c_RISR_reg)
    function new(string name = "i2c_RISR_reg");
        super.new(name);
        access     = "RO";
        hw_updated = 1;
    endfunction
endclass

// 0x30 ICR: write 1 to clear a sticky RISR bit.
class i2c_ICR_reg extends i2c_irq_reg;
    `uvm_object_utils(i2c_ICR_reg)
    function new(string name = "i2c_ICR_reg");
        super.new(name);
        access     = "WO";
        has_levels = 0;
    endfunction
endclass
