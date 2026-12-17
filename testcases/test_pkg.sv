package test_pkg;
    import uvm_pkg::*;
    import apb_pkg::*;
    import i2c_pkg::*;
    import i2c_register_pkg::*;
    import i2c_regmodel_pkg::*;
    import env_pkg::*;
    import seq_pkg::*;
    `include "uvm_macros.svh"

    `include "i2c_base_test.sv"
    // sec1: registers
    `include "sec1/reg_reset_test.sv"
    `include "sec1/reg_access_test.sv"
    `include "sec1/cfg_lock_test.sv"
    // sec2: transfers
    `include "sec2/write_test.sv"
    `include "sec2/read_test.sv"
    `include "sec2/combined_test.sv"
    `include "sec2/dir_change_test.sv"
    // sec3: bus timing
    `include "sec3/speed_base_test.sv"
    `include "sec3/speed_mode_tests.sv"
    `include "sec3/clock_stretch_test.sv"
    // sec4: HOLD and FIFO errors
    `include "sec4/hold_write_test.sv"
    `include "sec4/hold_read_test.sv"
    `include "sec4/fifo_error_test.sv"
    // sec5: aborts
    `include "sec5/addr_nack_test.sv"
    `include "sec5/data_nack_test.sv"
    `include "sec5/user_abort_test.sv"
    `include "sec5/arbitration_test.sv"
    `include "sec5/disable_test.sv"
    // sec6: bus sharing and interrupts
    `include "sec6/bus_busy_test.sv"
    `include "sec6/irq_test.sv"
endpackage
