package seq_pkg;
    import uvm_pkg::*;
    import apb_pkg::*;
    import i2c_pkg::*;
    import i2c_register_pkg::*;
    import i2c_regmodel_pkg::*;
    `include "uvm_macros.svh"

    `include "apb_write_seq.sv"
    `include "apb_read_seq.sv"
    `include "i2c_cfg_seq.sv"
    `include "i2c_cmd_seq.sv"
    `include "i2c_rx_read_seq.sv"
    `include "i2c_target_seq.sv"
    `include "i2c_bus_master_seq.sv"
endpackage
