// Reference model of the command stream (spec 3.7 to 3.13).
// Expected bus traffic comes only from completed APB writes to TAR and DATA_CMD
// and from the target plan; bus events are never used to build the expectation.
//   - START/Sr: the next command sets the direction; Sr only where requested
//     (RESTART=1 or a direction change).
//   - Address byte = {TAR, CMD}; write bytes = DAT; read bytes = target plan.
//   - Master ACK/NACK follows the read ACK rule of spec 3.10.
//   - STOP only after a STOP command or an address/data NACK abort.
//   - An abort flushes the queue and discards DATA_CMD writes until ICR.ABRT.
//   - Every DATA_CMD read returns the next byte read on the bus, or 0 if empty.
// Tests that make the bus deliberately irregular (user abort, arbitration,
// another master) clear bus_check_en and/or rx_check_en and check registers.
class i2c_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(i2c_scoreboard)

    uvm_analysis_imp_apb  #(apb_transaction, i2c_scoreboard) apb_export;
    uvm_analysis_imp_i2c  #(i2c_transaction, i2c_scoreboard) i2c_export;
    uvm_analysis_imp_plan #(i2c_seq_item,    i2c_scoreboard) plan_export;

    bit          bus_check_en = 1;
    bit          rx_check_en  = 1;
    int unsigned fifo_depth   = 8;

    int unsigned n_errors, n_events, n_cmds, n_bytes, n_rx_pops;

    typedef struct {
        bit       restart;
        bit       stop;
        bit       read;
        bit [7:0] data;
    } cmd_t;

    typedef enum {
        S_IDLE,      // no transfer
        S_ADDR,      // address byte next
        S_ADDR_ACK,  // target ACK of the address next
        S_DATA,      // data byte, or Sr when the next command asks for it
        S_DATA_ACK,  // ACK/NACK of the current byte next
        S_RESTART,   // after a master NACK without STOP: only Sr is legal
        S_STOP       // only STOP is legal
    } state_e;

    protected bit [6:0] tar;
    protected cmd_t     cmd_q[$];
    protected cmd_t     cur;
    protected bit [7:0] rx_q[$];
    protected bit [7:0] plan_read[$];
    protected bit       locked;
    protected bit       seg_read, seg_first;
    protected state_e   state = S_IDLE;

    function new(string name = "i2c_scoreboard", uvm_component parent);
        super.new(name, parent);
        apb_export  = new("apb_export", this);
        i2c_export  = new("i2c_export", this);
        plan_export = new("plan_export", this);
    endfunction

    // Re-enable or disable bus checking; either way the next event starts fresh.
    function void set_bus_check(bit on);
        bus_check_en = on;
        state        = S_IDLE;
    endfunction

    function void write_plan(i2c_seq_item item);
        if (item.role != I2C_TARGET) return;
        plan_read.delete();
        foreach (item.read_data[i]) plan_read.push_back(item.read_data[i]);
    endfunction

    function void write_apb(apb_transaction tr);
        if (tr.slverr) return;   // errors change nothing in the DUT
        if (tr.write) begin
            case (tr.addr)
                ENABLE_OFS:
                    if (!tr.data[0]) begin   // EN=0 empties both FIFOs
                        cmd_q.delete();
                        rx_q.delete();
                        state = S_IDLE;
                    end
                TAR_OFS:
                    if (state == S_IDLE) tar = tr.data[6:0];
                DATA_CMD_OFS:
                    if (!locked) begin
                        cmd_t c;
                        c.restart = tr.data[10];
                        c.stop    = tr.data[9];
                        c.read    = tr.data[8];
                        c.data    = tr.data[7:0];
                        cmd_q.push_back(c);
                        n_cmds++;
                    end
                ICR_OFS:
                    if (tr.data[5]) locked = 0;
                default: ;
            endcase
        end else if (tr.addr == TAR_OFS) begin
            tar = tr.rdata[6:0];   // a read shows whether a locked write was ignored
        end else if (tr.addr == DATA_CMD_OFS && rx_check_en) begin
            bit [7:0] expected = (rx_q.size() != 0) ? rx_q.pop_front() : 8'h00;
            n_rx_pops++;
            if (tr.rdata !== {24'h0, expected})
                fail($sformatf("DATA_CMD read 0x%08h, expected 0x%02h", tr.rdata, expected));
        end
    endfunction

    function void write_i2c(i2c_transaction tr);
        if (!bus_check_en) return;
        n_events++;
        case (tr.kind)
            EV_START: begin
                if (state != S_IDLE) fail($sformatf("START in state %s", state.name()));
                start_segment(0);
            end
            EV_RESTART: begin
                if (state != S_DATA && state != S_RESTART)
                    fail($sformatf("repeated START in state %s", state.name()));
                start_segment(1);
            end
            EV_ADDRESS: begin
                if (state != S_ADDR)
                    fail($sformatf("address byte in state %s", state.name()));
                else if (tr.data !== {tar, seg_read})
                    fail($sformatf("address byte 0x%02h, expected 0x%02h", tr.data, {tar, seg_read}));
                state = S_ADDR_ACK;
            end
            EV_WRITE, EV_READ:
                data_byte(tr.kind == EV_READ, tr.data);
            EV_ACK, EV_NACK:
                ack_bit(tr.kind == EV_ACK);
            EV_STOP: begin
                if (state != S_STOP)
                    fail($sformatf("STOP in state %s", state.name()));
                state = S_IDLE;
            end
            default: ;
        endcase
    endfunction

    protected function void start_segment(bit is_restart);
        if (cmd_q.size() == 0) begin
            fail("START with no queued command");
            state = S_STOP;
            return;
        end
        if (is_restart && !(cmd_q[0].restart || cmd_q[0].read != seg_read))
            fail("repeated START that the next command did not request");
        seg_read  = cmd_q[0].read;
        seg_first = 1;
        state     = S_ADDR;
    endfunction

    protected function void data_byte(bit is_read, bit [7:0] data);
        if (state != S_DATA) begin
            fail($sformatf("data byte 0x%02h in state %s", data, state.name()));
            return;
        end
        if (cmd_q.size() == 0) begin
            fail($sformatf("data byte 0x%02h with no queued command", data));
            return;
        end
        cur = cmd_q.pop_front();
        if (!seg_first && (cur.restart || cur.read != seg_read))
            fail("missing repeated START before a RESTART or direction change");
        if (cur.read != is_read)
            fail($sformatf("%s byte for a %s command", is_read ? "read" : "write",
                           cur.read ? "read" : "write"));
        seg_first = 0;
        if (is_read) begin
            bit [7:0] expected = (plan_read.size() != 0) ? plan_read.pop_front() : 8'hFF;
            if (data !== expected)
                fail($sformatf("read byte 0x%02h, target sent 0x%02h", data, expected));
            if (rx_q.size() < fifo_depth)   // a full RX FIFO drops the byte (RXO)
                rx_q.push_back(data);
        end else if (data !== cur.data) begin
            fail($sformatf("write byte 0x%02h, expected 0x%02h", data, cur.data));
        end
        n_bytes++;
        state = S_DATA_ACK;
    endfunction

    protected function void ack_bit(bit ack);
        case (state)
            S_ADDR_ACK:
                if (ack) state = S_DATA;
                else     abort_flush();
            S_DATA_ACK:
                if (cur.read) begin
                    // Spec 3.10: NACK on STOP, or when the next command is a write or has RESTART.
                    bit want_nack;
                    if (!cur.stop && cmd_q.size() == 0)
                        fail("master ACK/NACK with no next command queued");
                    want_nack = cur.stop ||
                                (cmd_q.size() != 0 && (cmd_q[0].restart || !cmd_q[0].read));
                    if (ack == want_nack)
                        fail($sformatf("master %s, expected %s", ack ? "ACK" : "NACK",
                                       want_nack ? "NACK" : "ACK"));
                    state = cur.stop ? S_STOP : (ack ? S_DATA : S_RESTART);
                end else if (!ack) begin
                    abort_flush();
                end else begin
                    state = cur.stop ? S_STOP : S_DATA;
                end
            default:
                fail($sformatf("%s in state %s", ack ? "ACK" : "NACK", state.name()));
        endcase
    endfunction

    // Address or data NACK: STOP follows, queue flushed, writes locked out.
    protected function void abort_flush();
        cmd_q.delete();
        locked = 1;
        state  = S_STOP;
    endfunction

    protected function void fail(string msg);
        n_errors++;
        `uvm_error(get_type_name(), msg)
    endfunction

    function string summary();
        return $sformatf("events=%0d commands=%0d bytes=%0d rx_pops=%0d errors=%0d",
                         n_events, n_cmds, n_bytes, n_rx_pops, n_errors);
    endfunction

    virtual function void check_phase(uvm_phase phase);
        super.check_phase(phase);
        if (bus_check_en) begin
            if (state != S_IDLE)
                fail($sformatf("transfer still open at end of test (state %s)", state.name()));
            if (cmd_q.size() != 0)
                fail($sformatf("%0d queued commands never reached the bus", cmd_q.size()));
        end
        if (rx_check_en && rx_q.size() != 0)
            fail($sformatf("%0d received bytes never read from DATA_CMD", rx_q.size()));
        `uvm_info(get_type_name(), summary(), UVM_LOW)
    endfunction
endclass
