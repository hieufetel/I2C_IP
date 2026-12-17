// Demo: firmware writes 2 bytes to an EEPROM-like target at 0x50, then reads them back.
// Target model, bus monitor and firmware run in parallel; every step is logged.
`timescale 1ns/1ps

module demo_tb;
    // ---------------------------------------------------------------- clock, APB, bus
    logic pclk = 0;
    always #5 pclk = !pclk;                         // 100 MHz
    logic presetn = 0;
    logic psel = 0, penable = 0, pwrite = 0;
    logic [7:0] paddr = 0;
    logic [31:0] pwdata = 0;
    wire [31:0] prdata;
    wire pready, pslverr, intr_o, scl_oe_o, sda_oe_o;
    logic tgt_sda_low = 0;                           // target pulls SDA low
    wire scl_i = !scl_oe_o;                          // open drain + pull-up
    wire sda_i = !(sda_oe_o || tgt_sda_low);

    i2c_top dut (.*);

    // register offsets
    localparam ENABLE = 8'h00, TAR = 8'h04, SCLH = 8'h08, SCLL = 8'h0C, SDAH = 8'h10,
               SPKLEN = 8'h14, FLR = 8'h1C, STATUS = 8'h20, IMR = 8'h24, RISR = 8'h2C,
               ICR = 8'h30, DATA_CMD = 8'h38;
    localparam bit [10:0] RD = 11'h100, STOP = 11'h200, RESTART = 11'h400;

    function automatic real us(); return $realtime / 1000.0; endfunction

    // ---------------------------------------------------------------- APB tasks
    task automatic apb(input bit wr, input logic [7:0] addr, input logic [31:0] data,
                       output logic [31:0] value);
        @(negedge pclk);
        psel = 1; penable = 0; pwrite = wr; paddr = addr; pwdata = data;
        @(negedge pclk);
        penable = 1;
        #1 value = prdata;
        if (pslverr) $fatal(1, "APB error at %h", addr);
        @(negedge pclk);
        psel = 0; penable = 0;
    endtask

    task automatic wr(input logic [7:0] addr, input logic [31:0] data, input string what);
        logic [31:0] unused;
        apb(1, addr, data, unused);
        $display("%8.2f us  FW   write %-8s = 0x%03h   %s", us(), name(addr), data, what);
    endtask

    task automatic rd(input logic [7:0] addr, output logic [31:0] value);
        apb(0, addr, 0, value);
    endtask

    function automatic string name(input logic [7:0] a);
        case (a)
            ENABLE: return "ENABLE";  TAR: return "TAR";       SCLH: return "SCLH";
            SCLL: return "SCLL";      SDAH: return "SDAH";     SPKLEN: return "SPKLEN";
            IMR: return "IMR";        ICR: return "ICR";       DATA_CMD: return "DATA_CMD";
            default: return "?";
        endcase
    endfunction

    task automatic wait_stop_irq;
        logic [31:0] v;
        wait (intr_o === 1);
        rd(RISR, v);
        if (!v[6]) $fatal(1, "interrupt is not STOP_DET: RISR=%h", v);
        $display("%8.2f us  FW   intr_o=1, RISR=0x%02h -> STOP_DET, transfer finished", us(), v);
        wr(ICR, 32'h40, "clear STOP_DET");
    endtask

    // ---------------------------------------------------------------- target model
    // EEPROM-like: first written byte = pointer, then data bytes, reads return mem[ptr++].
    logic [7:0] mem [256];
    logic [7:0] ptr;

    task automatic t_start;
        do @(negedge sda_i); while (scl_i !== 1);
    endtask

    task automatic t_stop;
        do @(posedge sda_i); while (scl_i !== 1);
    endtask

    task automatic t_recv(output logic [7:0] b);       // receive 8 bits, then ACK
        for (int i = 7; i >= 0; i--) begin
            @(posedge scl_i);
            b[i] = sda_i;
        end
        @(negedge scl_i); tgt_sda_low = 1;               // ACK
        @(negedge scl_i); tgt_sda_low = 0;
    endtask

    task automatic t_send(input logic [7:0] b, output bit master_nack);
        for (int i = 7; i >= 0; i--) begin
            tgt_sda_low = !b[i];
            @(negedge scl_i);
        end
        tgt_sda_low = 0;                                 // release for master ACK/NACK
        @(posedge scl_i); master_nack = sda_i;
        @(negedge scl_i);
    endtask

    initial begin : target
        logic [7:0] b;
        bit nack;
        // transaction 1: S A0 10 A5 3C P
        t_start(); t_recv(b); if (b !== 8'hA0) $fatal(1, "TGT addr %h", b);
        t_recv(ptr);
        t_recv(mem[ptr]); ptr++;
        t_recv(mem[ptr]); ptr++;
        t_stop();
        // transaction 2: S A0 10 Sr A1 [A5] [3C] P
        t_start(); t_recv(b); if (b !== 8'hA0) $fatal(1, "TGT addr %h", b);
        t_recv(ptr);
        t_start(); t_recv(b); if (b !== 8'hA1) $fatal(1, "TGT addr %h", b);
        t_send(mem[ptr], nack); ptr++; if (nack) $fatal(1, "master NACKed first read byte");
        t_send(mem[ptr], nack); ptr++; if (!nack) $fatal(1, "master ACKed last read byte");
        t_stop();
    end

    // ---------------------------------------------------------------- passive bus monitor
    int nbit = -1;
    logic [7:0] sh;
    bit in_xfer = 0;
    function automatic string ackn(input logic s); return s ? "NACK" : "ACK "; endfunction
    bit first_byte = 0;
    always @(negedge sda_i) if (scl_i === 1) begin
        if (in_xfer) $display("%8.2f us  BUS  REPEATED START", us());
        else         $display("%8.2f us  BUS  START", us());
        in_xfer = 1; nbit = 0; first_byte = 1;
    end
    always @(posedge sda_i) if (scl_i === 1 && in_xfer) begin
        $display("%8.2f us  BUS  STOP", us());
        in_xfer = 0; nbit = -1;
    end
    always @(posedge scl_i) if (nbit >= 0) begin
        if (nbit < 8) sh[7 - nbit] = sda_i;
        else if (first_byte && sh[0])
            $display("%8.2f us  BUS  byte 0x%02h  %s   = address 0x%02h + READ", us(), sh, ackn(sda_i), sh[7:1]);
        else if (first_byte)
            $display("%8.2f us  BUS  byte 0x%02h  %s   = address 0x%02h + WRITE", us(), sh, ackn(sda_i), sh[7:1]);
        else if (sda_i)
            $display("%8.2f us  BUS  byte 0x%02h  NACK   (master ends the read)", us(), sh);
        else
            $display("%8.2f us  BUS  byte 0x%02h  ACK    data", us(), sh);
        if (nbit == 8) first_byte = 0;
        nbit = (nbit == 8) ? 0 : nbit + 1;
    end

    // ---------------------------------------------------------------- firmware
    initial begin : firmware
        logic [31:0] v, d0, d1;
        $dumpfile("demo.vcd");
        $dumpvars(0, demo_tb.psel, demo_tb.pwrite, demo_tb.paddr, demo_tb.pwdata, demo_tb.prdata,
                  demo_tb.scl_i, demo_tb.sda_i, demo_tb.scl_oe_o, demo_tb.sda_oe_o, demo_tb.tgt_sda_low,
                  demo_tb.intr_o);
        $dumpvars(0, demo_tb.dut.u_master.state, demo_tb.dut.u_master.slot,
                  demo_tb.dut.u_master.bit_index, demo_tb.dut.u_master.timer,
                  demo_tb.dut.tx_level, demo_tb.dut.rx_level, demo_tb.dut.tx_pop, demo_tb.dut.rx_push,
                  demo_tb.dut.hold_bus);
        repeat (4) @(negedge pclk);
        presetn = 1;
        $display("%8.2f us  FW   reset released", us());
        $display("---- configure (ENABLE=0 so timing registers are writable)");
        wr(TAR, 'h50, "target address 0x50");
        wr(SCLH, 39, "SCL high = 40 clk");
        wr(SCLL, 59, "SCL low  = 60 clk  (~1 MHz SCL, short demo)");
        wr(SDAH, 12, "SDA hold = 12 clk after SCL falls");
        wr(SPKLEN, 5, "glitch filter 5 clk");
        wr(IMR, 'h40, "unmask STOP_DET interrupt");
        wr(ENABLE, 1, "enable master");

        $display("---- transaction 1: write 0xA5, 0x3C to memory address 0x10");
        wr(DATA_CMD, 'h010, "write 0x10 (memory pointer)");
        wr(DATA_CMD, 'h0A5, "write 0xA5");
        wr(DATA_CMD, STOP | 'h03C, "write 0x3C + STOP");
        wait_stop_irq();

        $display("---- transaction 2: read 2 bytes back from 0x10");
        wr(DATA_CMD, 'h010, "write 0x10 (memory pointer)");
        wr(DATA_CMD, RESTART | RD, "RESTART + read");
        wr(DATA_CMD, STOP | RD, "read + STOP");
        wait_stop_irq();

        rd(FLR, v);
        $display("%8.2f us  FW   FLR = 0x%05h -> RX FIFO holds %0d bytes", us(), v, v[19:16]);
        rd(DATA_CMD, d0);
        rd(DATA_CMD, d1);
        $display("%8.2f us  FW   read DATA_CMD -> 0x%02h, 0x%02h", us(), d0[7:0], d1[7:0]);
        if (d0[7:0] !== 8'hA5 || d1[7:0] !== 8'h3C) $fatal(1, "readback mismatch");
        rd(STATUS, v);
        if (v[0]) $fatal(1, "master still active");
        $display("=== PASS: data written over I2C came back unchanged (0xA5, 0x3C) ===");
        #200 $finish;
    end

    initial begin
        #500000 $fatal(1, "demo timed out");
    end
endmodule
