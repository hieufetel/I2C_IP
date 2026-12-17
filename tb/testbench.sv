`timescale 1ns/1ps
module testbench;
    `include "uvm_macros.svh"
    import uvm_pkg::*;
    import test_pkg::*;

    localparam int FIFO_DEPTH = 8;

    logic pclk;
    logic presetn;

    apb_if apb_vif(.pclk(pclk), .presetn(presetn));
    i2c_if i2c_vif(.pclk(pclk), .presetn(presetn));

    i2c_top #(.FIFO_DEPTH(FIFO_DEPTH)) dut (
        .pclk     (pclk),
        .presetn  (presetn),
        .psel     (apb_vif.psel),
        .penable  (apb_vif.penable),
        .pwrite   (apb_vif.pwrite),
        .paddr    (apb_vif.paddr),
        .pwdata   (apb_vif.pwdata),
        .prdata   (apb_vif.prdata),
        .pready   (apb_vif.pready),
        .pslverr  (apb_vif.pslverr),
        .scl_i    (i2c_vif.scl),
        .sda_i    (i2c_vif.sda),
        .scl_oe_o (i2c_vif.dut_scl_oe),
        .sda_oe_o (i2c_vif.dut_sda_oe),
        .intr_o   (apb_vif.intr)
    );

    initial pclk = 1'b0;
    always #5ns pclk = ~pclk;   // 100 MHz

    // Asserted asynchronously, released synchronously to pclk (spec 2.2).
    initial begin
        presetn = 1'b0;
        #100ns;
        @(negedge pclk);
        presetn = 1'b1;
    end

    initial begin
        uvm_config_db#(virtual apb_if)::set(uvm_root::get(), "uvm_test_top", "apb_vif", apb_vif);
        uvm_config_db#(virtual i2c_if)::set(uvm_root::get(), "uvm_test_top", "i2c_vif", i2c_vif);
        uvm_config_db#(int unsigned)::set(uvm_root::get(), "uvm_test_top", "fifo_depth", FIFO_DEPTH);
        if ($test$plusargs("dump_vcd")) begin
            $dumpfile("i2c.vcd");
            $dumpvars(0, testbench);
        end
        run_test();
    end

    initial begin
        #50ms;
        `uvm_fatal("TIMEOUT", "Test hang")
    end
endmodule
