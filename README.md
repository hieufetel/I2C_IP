# I2C IP Lite V1 RTL

A single-controller I2C master with an APB3 register interface, 7-bit
target addressing, and separate command and receive FIFOs. The source
is SystemVerilog and uses one `pclk` domain.

## Verification quick start

The testbench is UVM 1.2, laid out like the UART IP testbench. Run from
`sim/` on a Linux host with GNU Make and licensed Synopsys VCS.

```sh
cd sim
make build                      # compile RTL + testbench (log/compile.log)
make run TESTNAME=write_test    # one test (log/write_test_1.log, run.log)
make regress                    # every test in regress.cfg (log/regress.rpt)
make help                       # all targets and options
```

A test passes when its log ends with `TEST PASSED`. Options:
`SEED=random`, `VERBOSITY=UVM_HIGH`, `COV=ON`, `RUNARG=+dump_vcd`.
See [VERIFICATION.md](VERIFICATION.md) for the hierarchy, the checkers and
the test list.

## Quick demo without VCS (Icarus Verilog)

`sim/demo/` runs the real RTL in Icarus Verilog 12+: firmware writes 0xA5,
0x3C to an EEPROM-like target at 0x50 over I2C, then reads them back with a
repeated START. A bus monitor logs every START, byte, ACK/NACK and STOP.

```powershell
cd sim\demo
.\run_demo.ps1        # needs iverilog/vvp on PATH; Python + Pillow for the PNG
```

See [sim/demo/demo.log](sim/demo/demo.log) and the waveform below.

![Demo waveform](sim/demo/demo_wave.png)

## Schematics

[docs/schematic/I2C_IP_ALL.drawio](docs/schematic/I2C_IP_ALL.drawio) holds the
RTL schematics, one draw.io page per block: `i2c_top`, `i2c_regs` (2 pages),
`i2c_fifo`, `i2c_filter` and `i2c_master` (4 pages, including the FSM state
diagram). PNG previews are in `docs/schematic/preview/`, and the generator
scripts are in `docs/schematic/gen/`.

![Top-level schematic](docs/schematic/preview/I2C_TOP.png)

## RTL hierarchy

```text
i2c_top
  u_regs        APB3, register map, status and interrupts
  u_tx_fifo     11-bit command FIFO
  u_rx_fifo      8-bit receive FIFO
  u_scl_filter  SCL synchronizer and spike filter
  u_sda_filter  SDA synchronizer and spike filter
  u_master      I2C sequencer and bit timing
```

The wiring-only top and separate FIFO instances follow the hierarchy
pattern of the [UART IP reference](https://github.com/hieufetel/UART_IP/blob/e9399c90e3571c186260a27b2f77125c5cc1ff67/rtl/uart_top.v).
The I2C top exposes APB3 directly.

## Integration

Compile from this directory using `rtl.f`. For example:

```sh
iverilog -g2012 -s i2c_top -o i2c_top.vvp -f rtl.f
```

- Set `FIFO_DEPTH` to a power of two from 2 through 256. The default is 8.
- Assert `presetn` asynchronously and release it synchronously to `pclk`.
- Connect `scl_oe_o` and `sda_oe_o` to open-drain pad controls. High
  pulls the pin low, low releases the pin. Feed the actual pad levels
  back into `scl_i` and `sda_i` and provide external pull-ups.
- The specification's 100 MHz presets are starting points. Qualify
  timing at the pads with the intended pull-ups and bus load. Input
  qualification and clock stretching add time to the programmed counts.

## V1 behavior

- Each FIFO decides simultaneous requests using its pre-edge occupancy.
  The command FIFO level excludes the active command.
- `RISR.STOP` is set after a qualified STOP and the configured bus-free
  interval. Firmware clears the sticky interrupt through `ICR`.
- `ENABLE=0x3` requests graceful abort while a transaction is active.
  RX bytes already queued remain available. An extra read byte needed
  to terminate the transfer is discarded. Read `ABRT_SRC` and clear
  `ABRT` after cleanup before refilling the command FIFO.
- A stretching target can hold the bus indefinitely. Writing
  `ENABLE.EN=0` releases the outputs, flushes both FIFOs and clears the
  pending request. Sticky interrupts remain available through `RISR`.
- The bus counts as busy from any START until the next STOP, and IDLE
  starts only after that STOP plus `LCNT+1` cycles. Writing `EN=0`
  during the IP's own transfer clears the busy state.
- tLOW (`LCNT+1`) and tHD;DAT (`HOLD`) are counted from the cycle the IP
  pulls SCL low. SCL is not released before the filtered SCL has
  followed it low. `HOLD >= LCNT` is illegal; the IP then uses `LCNT/2`
  instead of hanging.
- `ABRT_SRC.ARB` reports SDA contention detected on a transmitted
  address or write bit. Interoperation with multiple active
  controllers is outside the V1 scope.

