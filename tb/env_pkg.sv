package env_pkg;
    import uvm_pkg::*;
    import apb_pkg::*;
    import i2c_pkg::*;
    import i2c_register_pkg::*;
    import i2c_regmodel_pkg::*;
    `include "uvm_macros.svh"

    `uvm_analysis_imp_decl(_apb)
    `uvm_analysis_imp_decl(_i2c)
    `uvm_analysis_imp_decl(_plan)

    `include "i2c_scoreboard.sv"
    `include "i2c_timing_checker.sv"
    `include "coverage.sv"
    `include "i2c_environment.sv"
endpackage
