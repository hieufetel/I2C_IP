# I2C Lite V1 UVM testbench

UVM 1.2 testbench for `i2c_top`, laid out like the UART IP testbench:
one base test with helpers, one class per scenario under `testcases/secN`,
small sequences, a register model with one class per register, and VIPs
whose driver and monitor own all bus behavior. Clock 100 MHz, FIFO depth 8.

## Layout

```text
I2C_IP/
  rtl/                         DUT
  vip/apb_vip/                 apb_if, driver, monitor, agent (APB3 requester)
  vip/i2c_vip/                 i2c_if, driver (target / second master), monitor, agent
  regmodel/register/           i2c_register_pkg: offsets, bit masks, one class per register
  regmodel/                    i2c_reg_block, reg2apb adapter, i2c_regmodel_pkg
  sequences/                   seq_pkg: APB raw, config, command, RX read, target, bus master
  tb/                          testbench top, env, scoreboard, timing checker, coverage
  testcases/                   i2c_base_test, test_pkg, sec1..sec6 tests
  sim/                         Makefile, compile.f = rtl.f + tb.f, regress.cfg
```

## Hierarchy

```text
testbench
  apb_vif : apb_if             APB pins + intr_o
  i2c_vif : i2c_if             open-drain SCL/SDA, DUT and VIP enables
  dut     : i2c_top

uvm_test_top : <test> extends i2c_base_test
  env : i2c_environment
    apb_agent_n                sequencer, driver, monitor
    i2c_agent_n                sequencer, driver, monitor
    apb_predictor              uvm_reg_predictor #(apb_transaction)
    scb                        i2c_scoreboard
    tcheck                     i2c_timing_checker
    cov                        i2c_coverage
  (objects) regmodel : i2c_reg_block, apb_adapter
```

## Checkers

| Checker | What it checks |
|---|---|
| `i2c_scoreboard` | Expected traffic from APB writes (TAR, DATA_CMD) and the target plan: START/Sr placement, address `{TAR, R/W}`, write bytes, read bytes, master ACK/NACK (spec 3.10), STOP, flush and DATA_CMD lock after a NACK abort, every DATA_CMD read. At the end: no open transfer, no leftover command, no unread RX byte. |
| `i2c_monitor` | SDA ownership at every SCL rise (DUT for its own bits, target for ACK and read data, never X). Publishes decoded events. |
| `i2c_timing_checker` | DUT-driven SCL low >= LCNT+1, high >= HCNT+1 cycles; with only STOP unmasked, intr_o not before STOP + LCNT+1. Records tLOW and tHD;DAT for exact checks in the speed tests. |
| `i2c_driver` | Flags a read past the target's planned data. |
| Tests | Register values (ISR, RISR, ABRT_SRC, FLR, STATUS), intr_o and RX data. |

Tests that make the bus irregular on purpose switch parts off and check
registers instead: `user_abort_test`, `arbitration_test` and `disable_test`
turn the scoreboard's bus check off; `arbitration_test` also turns the
ownership check off, since the VIP drives SDA during an address bit.

## Writing a test

```systemverilog
class my_test extends i2c_base_test;
    `uvm_component_utils(my_test)
    function new(string name = "my_test", uvm_component parent);
        super.new(name, parent);
    endfunction
    virtual task run_base_test();
        configure_i2c();                         // EN=0, SCLH, SCLL, SDAH, SPKLEN, TAR
        start_target(1, {}, {8'h3C});            // arm the VIP target, returns at once
        push_cmd(8'h10);                         // write 0x10
        push_cmd(.read(1), .stop(1));            // Sr, read one byte, STOP
        enable_i2c();
        wait_stop();                             // poll RISR.STOP
        wait_target_done();
        check_rx(8'h3C);
        clear_irq(IRQ_STOP);
    endtask
endclass
```

Add the file to `testcases/test_pkg.sv` and the name to `sim/regress.cfg`.
Base test helpers: `reg_write/reg_read/reg_check`, `apb_write/apb_read`
(raw, for PSLVERR and reserved bits), `configure_i2c`, `enable_i2c`,
`disable_i2c`, `abort_i2c`, `push_cmd`, `send_bytes`, `recv_cmds`, `pop_rx`,
`check_rx`, `start_target`, `wait_target_done`, `run_bus_master`,
`wait_reg`, `wait_stop`, `clear_irq`, `wait_cycles`.

## Tests

| Section | Test | Scenario |
|---|---|---|
| sec1 | `reg_reset_test` | Reset values, ICR reads 0, empty DATA_CMD read gives 0 and RXU |
| sec1 | `reg_access_test` | PSLVERR on unmapped offsets, RO writes ignored, reserved bits read 0 |
| sec1 | `cfg_lock_test` | Timing registers locked while EN=1, TAR locked while active |
| sec2 | `write_test` | 2 x depth bytes with refill, STOP interrupt and W1C |
| sec2 | `read_test` | 2 x depth bytes with refill and RX draining |
| sec2 | `combined_test` | `S A0 10 Sr A1 3C 81 P` with clock stretching, ISR/RISR/FLR |
| sec2 | `dir_change_test` | Automatic Sr on a direction change without RESTART |
| sec3 | `speed_standard_test`, `speed_fast_test`, `speed_fast_plus_test` | tLOW = LCNT+1 and tHD;DAT = HOLD exactly, tHIGH >= HCNT+1 |
| sec3 | `sda_hold_clamp_test` | HOLD >= LCNT runs with hold LCNT/2 instead of hanging |
| sec3 | `clock_stretch_test` | Target stretch on a read bit |
| sec4 | `hold_write_test`, `hold_read_test` | STATUS.HOLD with SCL held low, late command, correct ACK |
| sec4 | `fifo_error_test` | TXO, RXU, RXO with the dropped byte |
| sec5 | `addr_nack_test`, `data_nack_test` | ABRT_SRC, STOP, flush, DATA_CMD lock until ICR.ABRT |
| sec5 | `user_abort_test` | ABORT in write HOLD, read HOLD (RX kept), read address |
| sec5 | `arbitration_test` | ABRT_SRC.ARB, lines released, no STOP interrupt |
| sec5 | `disable_test` | EN=0 releases a stuck bus; no START while SCL is held |
| sec6 | `bus_busy_test` | Another master's transfer: no drive before its STOP, START after tBUF |
| sec6 | `irq_test` | TXE/RXF thresholds, IMR masking, ISR and intr_o |

## Status

The testbench compiles with 0 errors in pyslang 12.2 against the Accellera
UVM 1.2 sources (`--top testbench`). It has not been simulated: run
`make regress` on VCS. The scenarios and expected register values come from
the earlier Icarus smoke and spec-fix benches, which passed on the current
RTL; those benches are kept in the project backup, not in this tree.
