// Functional coverage from spec 6.3: commands, bus events and abort reasons.
class i2c_coverage extends uvm_component;
    `uvm_component_utils(i2c_coverage)

    uvm_analysis_imp_apb #(apb_transaction, i2c_coverage) apb_export;
    uvm_analysis_imp_i2c #(i2c_transaction, i2c_coverage) i2c_export;

    // Argument names avoid uvm_component members such as stop().
    covergroup cg_command with function sample(bit cmd_restart, bit cmd_stop, bit cmd_read);
        option.per_instance = 1;
        cp_restart: coverpoint cmd_restart;
        cp_stop:    coverpoint cmd_stop;
        cp_read:    coverpoint cmd_read;
        x_command:  cross cp_restart, cp_stop, cp_read;
    endgroup

    covergroup cg_bus with function sample(i2c_event_e kind);
        option.per_instance = 1;
        cp_event: coverpoint kind;
    endgroup

    covergroup cg_abort with function sample(bit [3:0] src);
        option.per_instance = 1;
        cp_reason: coverpoint src {
            bins anack = {4'b0001};
            bins dnack = {4'b0010};
            bins arb   = {4'b0100};
            bins user  = {4'b1000};
        }
    endgroup

    function new(string name = "i2c_coverage", uvm_component parent);
        super.new(name, parent);
        apb_export = new("apb_export", this);
        i2c_export = new("i2c_export", this);
        cg_command = new();
        cg_bus     = new();
        cg_abort   = new();
    endfunction

    function void write_apb(apb_transaction tr);
        if (tr.slverr) return;
        if (tr.write && tr.addr == DATA_CMD_OFS)
            cg_command.sample(tr.data[10], tr.data[9], tr.data[8]);
        else if (!tr.write && tr.addr == ABRT_SRC_OFS && tr.rdata[3:0] != 0)
            cg_abort.sample(tr.rdata[3:0]);
    endfunction

    function void write_i2c(i2c_transaction tr);
        cg_bus.sample(tr.kind);
    endfunction
endclass
