package i2c_pkg;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    // Bus events decoded by the monitor.
    typedef enum int {
        EV_START, EV_RESTART, EV_ADDRESS, EV_WRITE, EV_READ, EV_ACK, EV_NACK, EV_STOP
    } i2c_event_e;

    // What the VIP driver does with one sequence item.
    typedef enum int {
        I2C_TARGET,      // respond as an addressed target for one START..STOP
        I2C_BUS_MASTER   // run a transfer of its own as a second master
    } i2c_role_e;

    `include "i2c_configuration.sv"
    `include "i2c_seq_item.sv"
    `include "i2c_transaction.sv"
    `include "i2c_sequencer.sv"
    `include "i2c_driver.sv"
    `include "i2c_monitor.sv"
    `include "i2c_agent.sv"
endpackage
