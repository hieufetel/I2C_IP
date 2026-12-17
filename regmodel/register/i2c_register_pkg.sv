// Register map of spec table 4.1: offsets, bit masks and one class per register.
package i2c_register_pkg;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    localparam bit [7:0] ENABLE_OFS   = 8'h00;
    localparam bit [7:0] TAR_OFS      = 8'h04;
    localparam bit [7:0] SCLH_OFS     = 8'h08;
    localparam bit [7:0] SCLL_OFS     = 8'h0C;
    localparam bit [7:0] SDAH_OFS     = 8'h10;
    localparam bit [7:0] SPKLEN_OFS   = 8'h14;
    localparam bit [7:0] FTL_OFS      = 8'h18;
    localparam bit [7:0] FLR_OFS      = 8'h1C;
    localparam bit [7:0] STATUS_OFS   = 8'h20;
    localparam bit [7:0] IMR_OFS      = 8'h24;
    localparam bit [7:0] ISR_OFS      = 8'h28;
    localparam bit [7:0] RISR_OFS     = 8'h2C;
    localparam bit [7:0] ICR_OFS      = 8'h30;
    localparam bit [7:0] ABRT_SRC_OFS = 8'h34;
    localparam bit [7:0] DATA_CMD_OFS = 8'h38;

    // ENABLE
    localparam bit [31:0] ENABLE_EN    = 32'h1;
    localparam bit [31:0] ENABLE_ABORT = 32'h2;
    // STATUS
    localparam bit [31:0] ST_ACTIVITY = 32'h01;
    localparam bit [31:0] ST_TFNF     = 32'h02;
    localparam bit [31:0] ST_TFE      = 32'h04;
    localparam bit [31:0] ST_RFNE     = 32'h08;
    localparam bit [31:0] ST_RFF      = 32'h10;
    localparam bit [31:0] ST_HOLD     = 32'h20;
    // IMR / ISR / RISR / ICR
    localparam bit [31:0] IRQ_TXE  = 32'h01;
    localparam bit [31:0] IRQ_RXF  = 32'h02;
    localparam bit [31:0] IRQ_TXO  = 32'h04;
    localparam bit [31:0] IRQ_RXO  = 32'h08;
    localparam bit [31:0] IRQ_RXU  = 32'h10;
    localparam bit [31:0] IRQ_ABRT = 32'h20;
    localparam bit [31:0] IRQ_STOP = 32'h40;
    localparam bit [31:0] IRQ_STICKY = 32'h7C;
    // ABRT_SRC
    localparam bit [31:0] ABRT_ANACK = 32'h1;
    localparam bit [31:0] ABRT_DNACK = 32'h2;
    localparam bit [31:0] ABRT_ARB   = 32'h4;
    localparam bit [31:0] ABRT_USER  = 32'h8;
    // DATA_CMD
    localparam bit [31:0] CMD_READ    = 32'h100;
    localparam bit [31:0] CMD_STOP    = 32'h200;
    localparam bit [31:0] CMD_RESTART = 32'h400;

    `include "i2c_ENABLE_reg.sv"
    `include "i2c_TAR_reg.sv"
    `include "i2c_SCLH_reg.sv"
    `include "i2c_SCLL_reg.sv"
    `include "i2c_SDAH_reg.sv"
    `include "i2c_SPKLEN_reg.sv"
    `include "i2c_FTL_reg.sv"
    `include "i2c_FLR_reg.sv"
    `include "i2c_STATUS_reg.sv"
    `include "i2c_irq_reg.sv"
    `include "i2c_ABRT_SRC_reg.sv"
    `include "i2c_DATA_CMD_reg.sv"
endpackage
