// Open-drain I2C bus with pull-ups. Each side can only pull a line low.
// Signals only: the VIP driver and monitor own all behavior.
interface i2c_if(input logic pclk, input logic presetn);
    tri1  scl;
    tri1  sda;
    logic dut_scl_oe;           // from the DUT pad controls
    logic dut_sda_oe;
    logic vip_scl_oe = 1'b0;    // from the VIP driver (target or second master)
    logic vip_sda_oe = 1'b0;

    assign scl = dut_scl_oe ? 1'b0 : 1'bz;
    assign scl = vip_scl_oe ? 1'b0 : 1'bz;
    assign sda = dut_sda_oe ? 1'b0 : 1'bz;
    assign sda = vip_sda_oe ? 1'b0 : 1'bz;
endinterface
