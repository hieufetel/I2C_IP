"""i2c_master: four pages.
  1/4 combinational control (every continuous assign / always_comb output)
  2/4 sequencer: kill, FSM next-state block, state/slot registers, timer datapath
  3/4 datapath registers and flags
  4/4 FSM state diagram and slot sequencing
"""
from schem import Page

NOTE_C = "#333333"


def note(P, x, y, lines, size=9, align="left", step=14):
    for k, s in enumerate(lines):
        P.text(x, y + step * k, s, size=size, italic=True, align=align, color=NOTE_C)


# =====================================================================================
# Page 1: combinational control
# =====================================================================================
A = Page("master_comb", "i2c_master   page 1/4 : combinational control (all assign / always_comb logic)",
         2000, 1320)

# ---- F1: state / slot decode -------------------------------------------------------
A.frame(20, 44, 440, 826, "state and slot decode")
st_pins = [("4'd0 IDLE", 60), ("4'd3 LOW_EDGE", 90), ("4'd4 LOW_TIME", 120), ("4'd6 HIGH_TIME", 150),
           ("4'd7 NEXT_CMD", 180), ("4'd8 STOP_EDGE", 210), ("4'd9 BUS_FREE", 240)]
SD = A.block(160, 80, 170, 270, "state ==", sub="one-hot decode",
             left=[("state[3:0]", 60, True)], right=st_pins)
A.lin(SD["state[3:0]"], "state[3:0]", L=110)
for (pn, _), nm in zip(st_pins, ["st_idle", "st_low_edge", "st_low_time", "st_high_time", "st_next_cmd",
                                  "st_stop_edge", "st_bus_free"]):
    A.lout(SD[pn], nm, L=90)

ac = A.op(160, 380, "!= IDLE", w=90, n=1, size=10)
A.lin(ac["i"][0], "state[3:0]", L=110)
A.pout(ac["o"], "activity_o", L=20)

sl_pins = [("3'd0 ADDRESS", 60), ("3'd1 WRITE_DATA", 90), ("3'd3 ADDRESS_ACK", 120), ("3'd4 WRITE_ACK", 150),
           ("3'd5 READ_ACK", 180), ("3'd7 STOP_SETUP", 210)]
LD = A.block(160, 470, 170, 240, "slot ==", sub="one-hot decode",
             left=[("slot[2:0]", 60, True)], right=sl_pins)
A.lin(LD["slot[2:0]"], "slot[2:0]", L=110)
for (pn, _), nm in zip(sl_pins, ["sl_address", "sl_write_data", "sl_address_ack", "sl_write_ack",
                                  "sl_read_ack", "sl_stop_setup"]):
    A.lout(LD[pn], nm, L=90)
note(A, 36, 740, ["state, slot: registers on page 2.",
                  "Only the codes used by the",
                  "combinational logic are decoded",
                  "here; the FSM block decodes",
                  "the rest (page 2)."])

# ---- F2: line status and bit events -------------------------------------------------
A.frame(480, 44, 500, 826, "bus line status and bit events")
GX = 630
A.cone(GX, 80, ["lines_valid_i", "scl_i", "sda_i"], "free_lines")
A.cone(GX, 160, ["free_lines", "bus_busy", "free_seen", "tmr_eq_lcnt"], "idle_ready", inv=(1,))
A.cone(GX, 258, ["en_i", "disable_i"], "run", inv=(1,))
A.cone(GX, 324, ["run", "st_bus_free", "free_lines", "tmr_eq_lcnt"], "stop_evt_o", port=True)
A.cone(GX, 422, ["st_high_time", "tmr_eq_half"], "sample_now")
A.cone(GX, 488, ["sl_address", "sl_write_data"], "data_slot", kind="or")
A.cone(GX, 554, ["sl_address_ack", "sl_write_ack"], "ack_slot", kind="or")
cb = A.op(GX, 620, "[i]", n=2)
A.lin(cb["i"][0], "shift[7:0]", L=120)
A.lin(cb["i"][1], "bit_index[2:0]", L=120)
A.lout(cb["o"], "cur_bit", L=94)
A.text(GX + 28, 676, "shift[bit_index]", size=9, italic=True, align="center", color=NOTE_C)
A.cone(GX, 700, ["sample_now", "data_slot", "cur_bit", "sda_i"], "arb_loss", inv=(3,))
A.cone(GX, 798, ["sample_now", "ack_slot", "sda_i"], "nack")
note(A, 870, 720, ["we send 1,", "bus reads 0"], size=8, step=11)
note(A, 870, 816, ["ACK slot", "reads 1"], size=8, step=11)
note(A, 870, 430, ["SDA sample", "point: hcnt/2"], size=8, step=11)

# ---- F3: abort control --------------------------------------------------------------
A.frame(1000, 44, 600, 826, "abort control   (priority: arb_loss > nack > user abort)")
BX = 1150
A.cone(BX, 80, ["st_stop_edge", "st_bus_free", "sl_stop_setup"], "stopping", kind="or")
A.cone(BX, 160, ["run", "abort_req_i", "activity_o", "stopping", "cleaning", "abort_locked_i"],
       "accept_user", inv=(3, 4, 5))
A.cone(BX, 294, ["user_pending", "accept_user"], "aborting", kind="or")

e3 = A.cone(BX, 380, ["accept_user", "arb_loss", "nack"], inv=(1, 2))
e2 = A.cone(BX, 460, ["run", "arb_loss"])
nk = A.cone(BX, 530, ["run", "arb_loss", "nack"], inv=(1,))
e1 = A.cone(1300, 500, ["sl_write_ack", ("@", nk["o"], 1265)], L=90)
e0 = A.cone(1300, 575, [("@", nk["o"], 1265), "sl_write_ack"], inv=(1,), L=90)
A.dot(1265, nk["o"][1])
cc = A.concat(1400, 440, ["e3", "e2", "e1", "e0"])
for (src, jx), dst in zip([(e3["o"], 1380), (e2["o"], 1360), (e1["o"], 1365), (e0["o"], 1375)], cc["i"]):
    A.wire([src, (jx, src[1]), (jx, dst[1]), dst])
for k, b in enumerate(["[3]", "[2]", "[1]", "[0]"]):
    A.text(1396, cc["i"][k][1] - 6, b, size=8, align="right")
A.pout(cc["o"], "abort_evt_o[3:0]", L=20)
note(A, 1210, 650, ["[3] USER   accepted user abort", "[2] ARB    arbitration lost",
                    "[1] DNACK  data byte NACKed", "[0] ANACK  address NACKed",
                    "all gated by run = en_i & !disable_i"])
A.lin((1300, 760), "user_pending", L=120)
A.pout((1300, 760), "user_abort_o", L=20)
A.lin((1300, 800), "cleaning", L=120)
A.pout((1300, 800), "abort_busy_o", L=20)

# ---- F6: notes top-right ------------------------------------------------------------
A.note(1620, 44, 360, [
    "How to read page 1",
    "",
    "Every gate here is one assign",
    "or always_comb term in",
    "rtl/i2c_master.sv, drawn exactly.",
    "",
    "Inputs come in by net label:",
    " state, slot, timer compares,",
    " flags  -> pages 2 and 3",
    " *_i    -> module ports",
    "",
    "run = en_i & !disable_i is an",
    "internal name for this sheet.",
    "e0..e3 are the four",
    "abort_evt_o bits.",
    "",
    "Bubble on a gate input = NOT.",
])

# ---- F4: dispatch and SCL hold (bottom left) ----------------------------------------
A.frame(20, 890, 980, 410, "command dispatch (tx_pop_o) and clock-stretch hold (hold_o)")
cd = A.cone(170, 930, ["run", "tx_empty_i", "abort_locked_i", "aborting"], inv=(1, 2, 3))
A.text(195, 1012, "can_dispatch", size=9, italic=True, align="center", color=NOTE_C)
ig = A.cone(170, 1030, ["st_idle", "idle_ready"])
nl = A.cone(170, 1100, ["sl_read_ack", "stop_cmd", "aborting", "discard_read", "tx_empty_i"], inv=(1, 2, 3))
A.cone(170, 1220, ["tx_data_i[8]", "tx_data_i[10]"], "next_is_read", inv=(1,))
ps = A.cone(330, 1010, ["st_next_cmd", ("@", ig["o"], 300)], kind="or", L=100)
tp = A.cone(440, 976, [("@", cd["o"], 400), ("@", ps["o"], 420)])
A.pout(tp["o"], "tx_pop_o", L=20)
note(A, 345, 1196, ["pop when idle and the", "bus has been free for", "tLOW, or between bytes"])
h1 = A.cone(620, 930, ["st_next_cmd", "tx_empty_i", "aborting"], inv=(2,), L=110)
h2 = A.cone(620, 1010, ["st_low_edge", "st_low_time"], kind="or", L=110)
h3 = A.cone(720, 1030, [("@", h2["o"], 690), ("@", nl["o"], 700)])
A.net(nl["o"][0] + 6, nl["o"][1], "need_lookahead", size=8)
ho = A.cone(820, 985, [("@", h1["o"], 790), ("@", h3["o"], 800)], kind="or")
A.pout(ho["o"], "hold_o", L=16)
note(A, 600, 1196, ["hold_o = 1: SCL is held low because the TX FIFO",
                    "is empty and the next byte is needed now",
                    "(between bytes, or to decide the READ_ACK level)."])

# ---- F5: want_low -------------------------------------------------------------------
A.frame(1020, 890, 580, 410, "want_low: SDA level the master drives in this slot (1 = pull low)")
ra = A.cone(1170, 1000, ["aborting", "discard_read", "stop_cmd", "tx_empty_i", "next_is_read"],
            inv=(0, 1, 2, 3), L=120)
A.text(1196, 1102, "rd_ack_low", size=9, italic=True, align="center", color=NOTE_C)
nv = A.inverter(1240, 954)
A.lin(nv["i"], "cur_bit", L=110)
wm = A.mux(1400, 920, list(range(8)), pitch=24, w=44)
A.wire([nv["o"], (1360, 954)])
A.dot(1360, 954)
A.wire([(1360, wm["i"][0][1]), (1360, wm["i"][1][1])])
A.wire([(1360, wm["i"][0][1]), wm["i"][0]])
A.wire([(1360, wm["i"][1][1]), wm["i"][1]])
A.wire([ra["o"], (1340, ra["o"][1]), (1340, wm["i"][5][1]), wm["i"][5]])
for k, c in [(2, "1'b0"), (3, "1'b0"), (4, "1'b0"), (6, "1'b0"), (7, "1'b1")]:
    A.wire([(1380, wm["i"][k][1]), wm["i"][k]])
    A.text(1378, wm["i"][k][1], c, size=9, bold=True, align="right")
sx, sy = wm["s"]
A.wire([(sx, sy), (sx, sy + 26), (sx + 90, sy + 26)], bus=True)
A.net(sx + 6, sy + 26, "slot[2:0]")
A.lout(wm["o"], "want_low", L=96)
note(A, 1040, 1190, ["slot: 0 ADDRESS 1 WRITE_DATA 2 READ_DATA 3 ADDRESS_ACK",
                     "      4 WRITE_ACK 5 READ_ACK 6 RESTART_SETUP 7 STOP_SETUP",
                     "READ_ACK drives ACK (0) only when the next queued",
                     "command is another read in the same direction."])

A.note(1620, 890, 360, [
    "Outputs on this page",
    "activity_o   state != IDLE",
    "stop_evt_o   STOP + tBUF done",
    "abort_evt_o  one-hot abort cause",
    "user_abort_o = user_pending",
    "abort_busy_o = cleaning",
    "tx_pop_o     take next command",
    "hold_o       stretching SCL low",
    "",
    "scl_oe_o, sda_oe_o, rx_push_o,",
    "rx_data_o are flops: page 3.",
])

# =====================================================================================
# Page 2: sequencer
# =====================================================================================
B = Page("master_seq", "i2c_master   page 2/4 : sequencer (kill, FSM block, state/slot, timer)", 2000, 1240)

# ---- kill ---------------------------------------------------------------------------
B.frame(20, 44, 440, 250, "synchronous kill (first branch of the always_ff)")
kg = B.cone(170, 90, ["en_i", "disable_i", "arb_loss"], kind="or", inv=(0,))
kx, ky = kg["o"]
B.wire([(kx, ky), (kx + 110, ky)])
B.net(kx + 50, ky, "kill")
B.dot(kx + 30, ky)
B.wire([(kx + 30, ky), (kx + 30, ky + 70), (kx + 50, ky + 70)])
iv = B.inverter(kx + 50, ky + 70)
B.lout(iv["o"], "live", L=60)
note(B, 36, 230, ["kill = 1: state->IDLE, slot->ADDRESS, timer->0, OE, rx_push,",
                  "cleaning, user_pending, free_seen -> 0. Other flops hold.",
                  "live = !kill enables the flops kill does not touch."])

# ---- FSM next-state block -----------------------------------------------------------
B.frame(480, 44, 640, 1180, "FSM next-state and control logic  (the case (state) statement)")
f_in = ["state[3:0]", "slot[2:0]", "tx_pop_o", "tx_data_i[10:8]", "read_cmd", "stop_cmd", "discard_read",
        "aborting", "committed_ack", "sampled_nack", "sample_now", "bit_last", "want_low", "sda_oe_o",
        "need_lookahead", "scl_i", "sda_i", "free_lines", "bus_busy", "free_seen", "tmr_eq_lcnt",
        "tmr_eq_hcnt", "tmr_zero", "tmr_at_hold", "tmr_late", "hold_le1"]
f_out = ["state_nxt[3:0]", "slot_nxt[2:0]", "tmr_op[1:0]", "shift_op[2:0]", "bit_op[1:0]", "discard_nxt",
         "scl_oe_nxt", "sda_oe_nxt", "rx_load", "scl_release"]
FT = 90
F = B.block(680, FT, 260, 40 * len(f_in) + 40, "u_fsm", sub="combinational, see page 4",
            left=[(n, 60 + 40 * k, ":" in n) for k, n in enumerate(f_in)],
            right=[(n, 60 + 40 * k, ":" in n) for k, n in enumerate(f_out)])
for n in f_in:
    B.lin(F[n], n, L=150)
for n in f_out:
    B.lout(F[n], n, L=150)
note(B, 960, 520, ["tmr_op  0 keep", "        1 clear", "        2 +1", "        3 load hold_pt", "",
                   "shift_op 0 keep", "  1 {tar_i, read_cmd}", "  2 command_data", "  3 tx_data_i[7:0]",
                   "  4 shift[bit_index]=sda_i", "", "bit_op  0 keep", "        1 3'd7",
                   "        2 bit_index-1"])
note(B, 960, 760, ["rx_load: last READ_DATA bit", "done (and not discarding).",
                   "scl_release: LOW_TIME frees", "SCL (timer==lcnt, SCL seen", "low, SDA settled)."])
note(B, 700, 1180, ["Pure combinational. Every _nxt / _op value is what",
                    "the non-kill branch of the always_ff assigns."])

# ---- state and slot registers -------------------------------------------------------
B.frame(1140, 44, 840, 300, "state and slot registers")
m1 = B.mux(1300, 90, [0, 1])
B.lin(m1["i"][0], "state_nxt[3:0]", L=130)
B.wire([(1276, m1["i"][1][1]), m1["i"][1]], bus=True)
B.text(1274, m1["i"][1][1], "IDLE", size=9, bold=True, align="right")
B.wire([m1["s"], (m1["s"][0], m1["s"][1] + 22), (m1["s"][0] - 60, m1["s"][1] + 22)])
B.net(m1["s"][0] - 60, m1["s"][1] + 22, "kill")
fs1 = B.dff(1420, m1["o"][1] - 16, "state[3:0]", rval="rst IDLE")
B.wire([m1["o"], fs1["d"]], bus=True)
B.clkrst(fs1)
B.lout(fs1["q"], "state[3:0]", L=120)

m2 = B.mux(1300, 210, [0, 1])
B.lin(m2["i"][0], "slot_nxt[2:0]", L=130)
B.wire([(1276, m2["i"][1][1]), m2["i"][1]], bus=True)
B.text(1274, m2["i"][1][1], "ADDRESS", size=9, bold=True, align="right")
B.wire([m2["s"], (m2["s"][0], m2["s"][1] + 22), (m2["s"][0] - 60, m2["s"][1] + 22)])
B.net(m2["s"][0] - 60, m2["s"][1] + 22, "kill")
fs2 = B.dff(1420, m2["o"][1] - 16, "slot[2:0]", rval="rst ADDRESS")
B.wire([m2["o"], fs2["d"]], bus=True)
B.clkrst(fs2)
B.lout(fs2["q"], "slot[2:0]", L=120)
note(B, 1660, 110, ["state: IDLE START_EDGE", "START_HOLD LOW_EDGE", "LOW_TIME HIGH_EDGE",
                    "HIGH_TIME NEXT_CMD", "STOP_EDGE BUS_FREE (0..9)", "",
                    "slot: what the current", "SCL bit carries"])

# ---- timer datapath -----------------------------------------------------------------
B.frame(1140, 364, 840, 300, "SCL phase timer  timer[15:0]")
tm = B.mux(1420, 400, [0, 1, 2, 3], pitch=30)            # inputs 425 455 485 515, out 470
B.lin(tm["i"][0], "timer[15:0]", L=150)
B.wire([(1390, tm["i"][1][1]), tm["i"][1]], bus=True)
B.text(1388, tm["i"][1][1], "16'd0", size=9, bold=True, align="right")
inc = B.op(1250, 468, "+1", n=1, w=46, h=34)
B.lin(inc["i"][0], "timer[15:0]", L=90)
B.wire([inc["o"], tm["i"][2]], bus=True)
B.lin(tm["i"][3], "hold_pt[15:0]", L=150)
sx, sy = tm["s"]
B.wire([(sx, sy), (sx, 580), (sx - 90, 580)], bus=True)
B.net(sx - 90, 580, "tmr_op[1:0]")
tk = B.mux(1530, tm["o"][1] - 23, [0, 1])                 # inputs 470 496, out 483
B.wire([tm["o"], tk["i"][0]], bus=True)
B.wire([(1500, tk["i"][1][1]), tk["i"][1]], bus=True)
B.text(1498, tk["i"][1][1] + 10, "16'd0", size=9, bold=True, align="right")
kx2, ky2 = tk["s"]
B.wire([(kx2, ky2), (kx2, 580), (kx2 + 60, 580)])
B.net(kx2 + 6, 580, "kill")
ft = B.dff(1640, tk["o"][1] - 16, "timer[15:0]", rval="rst 0")
B.wire([tk["o"], ft["d"]], bus=True)
B.clkrst(ft)
B.lout(ft["q"], "timer[15:0]", L=120)
note(B, 1160, 630, ["one counter reused for every phase: tBUF, tHD;STA, tLOW, tHD;DAT, tHIGH"])

B.note(1140, 690, 840, [
    "What the timer measures in each state",
    "  IDLE        bus free time before a START (counts to lcnt, needs free_seen)",
    "  START_HOLD  tHD;STA: SDA low, SCL still high (counts to hcnt)",
    "  LOW_EDGE /  tLOW (counts to lcnt). SDA moves at hold_pt = tHD;DAT,",
    "  LOW_TIME    then the rest of tLOW is the data setup time",
    "  HIGH_TIME   tHIGH (counts to hcnt). SDA is sampled at hcnt/2",
    "  NEXT_CMD    keeps counting tLOW while waiting for the next command",
    "  BUS_FREE    tBUF after our STOP (counts to lcnt), then stop_evt_o",
    "",
    "Counting starts again from 0 at every SCL edge the master makes or sees,",
    "so a target that stretches SCL just delays HIGH_EDGE.",
])

# ---- hold point (left column) -------------------------------------------------------
B.frame(20, 314, 440, 230, "SDA hold point  hold_pt[15:0]")
sh = B.op(170, 395, ">>1", n=1, w=46, h=34, size=10)        # out y 412
B.lin(sh["i"][0], "lcnt_i[15:0]", L=130)
hm = B.mux(300, 400, [0, 1])                                # inputs 423 449, out 436, sel x 320
B.wire([sh["o"], (270, sh["o"][1]), (270, hm["i"][0][1]), hm["i"][0]], bus=True)
B.lin(hm["i"][1], "sda_hold_i[15:0]", L=100)
hc = B.op(170, 480, "<", n=2)                               # out y 502
B.lin(hc["i"][0], "sda_hold_i[15:0]", L=130)
B.lin(hc["i"][1], "lcnt_i[15:0]", L=130)
B.wire([hc["o"], (hm["s"][0], hc["o"][1]), hm["s"]])
B.lout(hm["o"], "hold_pt[15:0]", L=100)
note(B, 36, 346, ["HOLD >= LCNT is illegal; clamp to LCNT/2 so", "the low phase still ends."])

# ---- compares (left column) ---------------------------------------------------------
B.frame(20, 564, 440, 660, "timer and counter compares")
cmps = [("==", "timer[15:0]", "lcnt_i[15:0]", "tmr_eq_lcnt"),
        ("==", "timer[15:0]", "hcnt_i[15:0]", "tmr_eq_hcnt"),
        ("==", "timer[15:0]", "hcnt_i >> 1", "tmr_eq_half"),
        ("== 0", "timer[15:0]", None, "tmr_zero"),
        ("<= 1", "hold_pt[15:0]", None, "hold_le1"),
        ("== 0", "bit_index[2:0]", None, "bit_last")]
yy = 600
for opn, a, b2, out in cmps:
    c = B.op(200, yy, opn, n=2 if b2 else 1, h=44 if b2 else 34, size=11)
    B.lin(c["i"][0], a, L=150)
    if b2:
        B.lin(c["i"][1], b2, L=150, bus=True)
    B.lout(c["o"], out, L=110)
    yy += 62 if b2 else 52
B.cone(200, yy + 6, ["timer >= hold_pt", "timer+1 == hold_pt"], "tmr_at_hold", kind="or", L=160, Lo=110)
B.cone(200, yy + 70, ["timer > hold_pt+1", "timer == lcnt_i"], "tmr_late", kind="or", L=160, Lo=110)
note(B, 36, yy + 136, ["tmr_at_hold: hold time met, SDA may change.",
                       "tmr_late: SDA changed after the hold point;",
                       "u_fsm reloads timer with hold_pt so the full",
                       "setup time counts from the real SDA edge."])
# =====================================================================================
# Page 3: datapath registers and flags
# =====================================================================================
C = Page("master_dp", "i2c_master   page 3/4 : datapath registers and flags", 2100, 1500)

# ---- bus busy tracker (gate level) --------------------------------------------------
C.frame(20, 44, 1020, 500, "bus busy tracker  (START sets, STOP clears; runs even while disabled)")
q1 = C.dff(170, 90, "scl_q", en=True, rst="S", rval="rst 1")
C.lin(q1["d"], "scl_i", L=110)
C.lin(q1["en"], "lines_valid_i", L=110)
C.clkrst(q1)
C.lout(q1["q"], "scl_q", L=80)
q2 = C.dff(170, 230, "sda_q", en=True, rst="S", rval="rst 1")
C.lin(q2["d"], "sda_i", L=110)
C.lin(q2["en"], "lines_valid_i", L=110)
C.clkrst(q2)
C.lout(q2["q"], "sda_q", L=80)
note(C, 40, 370, ["previous filtered SCL / SDA,", "updated only while the", "filters report valid"])

m1 = C.mux(660, 80, [0, 1])                 # in 103 129, out 116, sel x 680
m2 = C.mux(740, 93, [0, 1])                 # in 116 142, out 129, sel x 760
m3 = C.mux(820, 106, [0, 1])                # in 129 155, out 142, sel x 840
C.wire([m1["o"], m2["i"][0]])
C.wire([m2["o"], m3["i"][0]])
C.wire([(640, m1["i"][1][1]), m1["i"][1]])
C.text(638, m1["i"][1][1], "1'b0", size=9, bold=True, align="right")
C.wire([(726, m2["i"][1][1]), m2["i"][1]])
C.text(724, m2["i"][1][1], "1", size=9, bold=True, align="right")
C.wire([(806, m3["i"][1][1]), m3["i"][1]])
C.text(804, m3["i"][1][1], "0", size=9, bold=True, align="right")
fb = C.dff(910, m3["o"][1] - 16, "bus_busy", rval="rst 0", w=80)
C.wire([m3["o"], fb["d"]])
C.clkrst(fb, stub=14)
qx, qy = fb["q"]
C.wire([(qx, qy), (qx + 14, qy), (qx + 14, 62), (620, 62), (620, m1["i"][0][1]), m1["i"][0]])
C.net(700, 62, "bus_busy  (to u_fsm and page 1)")
st = C.cone(520, 200, ["lines_valid_i", "scl_i", "scl_q", "sda_q", "sda_i"], inv=(3,), L=120)
C.wire([st["o"], (m1["s"][0], st["o"][1]), m1["s"]])
C.text(st["x"] + 26, st["y"] + st["h"] + 10, "STOP seen", size=9, italic=True, align="center", color=NOTE_C)
sa = C.cone(520, 320, ["lines_valid_i", "scl_i", "scl_q", "sda_q", "sda_i"], inv=(4,), L=120)
C.wire([sa["o"], (m2["s"][0], sa["o"][1]), m2["s"]])
C.text(sa["x"] + 26, sa["y"] + sa["h"] + 10, "START seen", size=9, italic=True, align="center", color=NOTE_C)
ok = C.cone(520, 452, ["disable_i", "activity_o"], L=120)
C.wire([ok["o"], (m3["s"][0], ok["o"][1]), m3["s"]])
note(C, 880, 250, ["STOP: SCL high, SDA 0 -> 1", "START: SCL high, SDA 1 -> 0",
                   "START wins over STOP.", "", "EN=0 during our own",
                   "transfer clears it, so", "the master never locks", "itself out."])

# ---- receive byte -------------------------------------------------------------------
C.frame(20, 564, 1020, 300, "receive byte to RX FIFO")
rm = C.mux(300, 640, [0, 1])                # in 663 689, out 676, sel x 320
C.lin(rm["i"][0], "shift[0]", L=110)
C.lin(rm["i"][1], "sda_i", L=110)
C.wire([rm["s"], (rm["s"][0], 740), (rm["s"][0] - 90, 740)])
C.net(rm["s"][0] - 90, 740, "sample_now")
rc = C.concat(440, 610, ["shift[7:1]", "lsb"])   # in 625 645, out 635
C.lin(rc["i"][0], "shift[7:1]", L=120)
C.wire([rm["o"], (410, rm["o"][1]), (410, rc["i"][1][1]), rc["i"][1]])
C.text(436, rc["i"][1][1] - 7, "[0]", size=8, align="right")

fr = C.dff(640, rc["o"][1] - 16, "rx_data_o[7:0]", en=True, rval="rst 0", w=110)
C.wire([rc["o"], fr["d"]], bus=True)
C.clkrst(fr)
C.pout(fr["q"], "rx_data_o[7:0]", L=20)
rg = C.cone(440, 740, ["rx_load", "kill"], inv=(1,), L=110)
fp = C.dff(640, rg["o"][1] - 16, "rx_push_o", rval="rst 0", w=110)
C.wire([rg["o"], fp["d"]])
C.dot(600, rg["o"][1])
C.wire([(600, rg["o"][1]), (600, fr["en"][1]), fr["en"]])
C.clkrst(fp)
C.pout(fp["q"], "rx_push_o", L=20)
note(C, 40, 820, ["The last bit can be sampled in the same cycle, so the LSB may come straight from sda_i."])

# ---- cleaning / user_pending / free_seen --------------------------------------------
C.frame(20, 884, 1020, 600, "abort and bus-free flags")
oc = C.cone(170, 920, ["cleaning", "abort_evt_o[3]", "abort_evt_o[2]", "abort_evt_o[1]", "abort_evt_o[0]"],
            kind="or", L=130)
ac = C.cone(330, oc["o"][1] - 27, ["kill", ("@", oc["o"]), "stop_evt_o"], inv=(0, 2), L=90)
fcl = C.dff(470, ac["o"][1] - 16, "cleaning", rval="rst 0", w=80)
C.wire([ac["o"], fcl["d"]])
C.clkrst(fcl, stub=16)
C.lout(fcl["q"], "cleaning", L=80)
ou = C.cone(170, 1070, ["user_pending", "abort_evt_o[3]"], kind="or", L=130)
au = C.cone(330, ou["o"][1] - 27, ["kill", ("@", ou["o"]), "stop_evt_o"], inv=(0, 2), L=90)
fup = C.dff(470, au["o"][1] - 16, "user_pending", rval="rst 0", w=90)
C.wire([au["o"], fup["d"]])
C.clkrst(fup, stub=16)
C.lout(fup["q"], "user_pending", L=90)
note(C, 680, 930, ["cleaning (= abort_busy_o):", "an abort is running its STOP.",
                   "user_pending (= user_abort_o):", "that abort came from software.", "",
                   "set by abort_evt_o, cleared", "when the STOP finishes tBUF", "(stop_evt_o) or by kill."])

fa = C.cone(170, 1200, ["free_lines", "bus_busy"], inv=(1,), L=130)
f1 = C.mux(300, fa["o"][1] - 36, [0, 1])      # in0 hold, in1 = free & !busy
C.lin(f1["i"][0], "free_seen", L=70)
C.wire([fa["o"], (270, fa["o"][1]), (270, f1["i"][1][1]), f1["i"][1]])
f2 = C.mux(380, f1["o"][1] - 23, [0, 1])
C.wire([f1["o"], f2["i"][0]])
C.wire([(366, f2["i"][1][1]), f2["i"][1]])
C.text(364, f2["i"][1][1], "1", size=9, bold=True, align="right")
f3 = C.mux(460, f2["o"][1] - 23, [0, 1])
C.wire([f2["o"], f3["i"][0]])
C.wire([(446, f3["i"][1][1]), f3["i"][1]])
C.text(444, f3["i"][1][1], "0", size=9, bold=True, align="right")
for m, yv, nm in [(f1, 1300, "st_idle"), (f2, 1330, "stop_evt_o"), (f3, 1360, "kill")]:
    sx, sy = m["s"]
    C.wire([(sx, sy), (sx, yv), (sx - 90, yv)])
    C.net(sx - 90, yv, nm)
ffs = C.dff(560, f3["o"][1] - 16, "free_seen", rval="rst 0", w=80)
C.wire([f3["o"], ffs["d"]])
C.clkrst(ffs, stub=16)
C.lout(ffs["q"], "free_seen", L=80)
note(C, 760, 1190, ["free_seen: in IDLE, 1 while the", "lines are free and not busy;",
                    "set when our own STOP finished", "tBUF; cleared by kill.",
                    "It gates idle_ready (page 1)."])

# ---- shift register -----------------------------------------------------------------
C.frame(1060, 44, 1020, 320, "shift register  shift[7:0]  (address / write data out, read data in)")
sm = C.mux(1320, 80, [0, 1, 2, 3, 4], pitch=26)
for pt, nm in zip(sm["i"], ["shift[7:0]", "{tar_i, read_cmd}", "command_data[7:0]", "tx_data_i[7:0]",
                            "shift_ins[7:0]"]):
    C.lin(pt, nm, L=180, bus=True)
sx, sy = sm["s"]
C.wire([(sx, sy), (sx, 260), (sx - 90, 260)], bus=True)
C.net(sx - 90, 260, "shift_op[2:0]")
fsr = C.dff(1460, sm["o"][1] - 16, "shift[7:0]", en=True, rval="rst 0")
C.wire([sm["o"], fsr["d"]], bus=True)
C.lin(fsr["en"], "live", L=50)
C.clkrst(fsr)
C.lout(fsr["q"], "shift[7:0]", L=110)
ins = C.op(1740, 230, "ins", n=3, h=60, size=10)
for pt, nm in zip(ins["i"], ["shift[7:0]", "bit_index[2:0]", "sda_i"]):
    C.lin(pt, nm, L=120)
C.lout(ins["o"], "shift_ins[7:0]", L=110)
note(C, 1080, 300, ["shift_op: 0 keep, 1 address byte at START, 2 first write byte after the",
                    "address ACK, 3 next write byte from NEXT_CMD, 4 one read bit sampled",
                    "(shift_ins = shift with bit [bit_index] replaced by sda_i)."])

# ---- bit counter --------------------------------------------------------------------
C.frame(1060, 384, 500, 380, "bit counter  bit_index[2:0]")
bm = C.mux(1260, 420, [0, 1, 2], pitch=26)    # in 443 469 495, out 469, sel x 1280
C.lin(bm["i"][0], "bit_index[2:0]", L=150)
C.wire([(1236, bm["i"][1][1]), bm["i"][1]], bus=True)
C.text(1234, bm["i"][1][1], "3'd7", size=9, bold=True, align="right")
dc = C.op(1170, 530, "-1", n=1, w=40, h=30)
C.lin(dc["i"][0], "bit_index[2:0]", L=90)
C.wire([dc["o"], (1235, dc["o"][1]), (1235, bm["i"][2][1]), bm["i"][2]], bus=True)
sx, sy = bm["s"]
C.wire([(sx, sy), (sx, 600), (sx + 70, 600)], bus=True)
C.net(sx + 6, 600, "bit_op[1:0]")
fbi = C.dff(1370, bm["o"][1] - 16, "bit_index[2:0]", en=True, rval="rst 0")
C.wire([bm["o"], fbi["d"]], bus=True)
C.lin(fbi["en"], "live", L=50)
C.clkrst(fbi)
C.lout(fbi["q"], "bit_index", L=80, bus=True)
note(C, 1080, 650, ["bit_op: 0 keep, 1 load 7 (new byte),", "2 count down after each bit.",
                    "Bits go MSB first (7 -> 0)."])

# ---- command fields -----------------------------------------------------------------
C.frame(1580, 384, 500, 380, "command fields  (loaded by tx_pop_o)")
for k, (nm, d, w, bus) in enumerate([("command_data[7:0]", "tx_data_i[7:0]", 110, True),
                                     ("read_cmd", "tx_data_i[8]", 90, False),
                                     ("stop_cmd", "tx_data_i[9]", 90, False)]):
    f = C.dff(1760, 420 + 118 * k, nm, en=True, rval="rst 0", w=w)
    C.lin(f["d"], d, L=130)
    C.lin(f["en"], "tx_pop_o", L=130)
    C.clkrst(f)
    C.lout(f["q"], nm.split("[")[0], L=80, bus=bus)

# ---- drivers ------------------------------------------------------------------------
C.frame(1060, 784, 1020, 200, "open-drain line drivers  (oe = 1 pulls the line low)")
for k, (nm, d) in enumerate([("scl_oe_o", "scl_oe_nxt"), ("sda_oe_o", "sda_oe_nxt")]):
    x = 1220 + k * 480
    g = C.cone(x, 840, [d, "kill"], inv=(1,), L=130)
    f = C.dff(x + 110, g["o"][1] - 16, nm, rval="rst 0", w=90)
    C.wire([g["o"], f["d"]])
    C.clkrst(f, stub=16)
    C.pout(f["q"], nm, L=20)

# ---- ACK flags ----------------------------------------------------------------------
C.frame(1060, 1004, 1020, 480, "ACK / read-abort flags  (not touched by kill)")
for k, (ins3, inv3, nm, d) in enumerate([
        (["sample_now", "ack_slot", "kill"], (2,), "sampled_nack", "sda_i"),
        (["scl_release", "sl_read_ack", "kill"], (2,), "committed_ack", "want_low")]):
    y = 1050 + 140 * k
    g = C.cone(1220, y, ins3, inv=inv3, L=130)
    f = C.dff(1400, g["o"][1] - 34, nm, en=True, rval="rst 0", w=110)
    C.wire([g["o"], f["en"]])
    C.lin(f["d"], d, L=100)
    C.clkrst(f, stub=16)
    C.lout(f["q"], nm, L=110)
fdr = C.dff(1400, 1340, "discard_read", en=True, rval="rst 0", w=110)
C.lin(fdr["d"], "discard_nxt", L=150)
C.lin(fdr["en"], "live", L=150)
C.clkrst(fdr, stub=16)
C.lout(fdr["q"], "discard_read", L=110)
note(C, 1700, 1060, ["sampled_nack: SDA level seen", "in the address/data ACK slot."])
note(C, 1700, 1200, ["committed_ack: the ACK level", "we released SCL with in", "READ_ACK. Once set, an abort",
                     "must clock out one more byte."])
note(C, 1700, 1350, ["discard_read: that extra", "byte is thrown away", "(no rx_push)."])
# =====================================================================================
# Page 4: FSM state diagram
# =====================================================================================
D = Page("master_fsm", "i2c_master   page 4/4 : FSM states (state register) and slot sequencing", 1700, 1120)
S = {}
S["IDLE"] = D.state(180, 120, "IDLE", reset=True)
S["START_EDGE"] = D.state(180, 300, "START_EDGE")
S["START_HOLD"] = D.state(180, 480, "START_HOLD")
S["LOW_EDGE"] = D.state(540, 480, "LOW_EDGE")
S["LOW_TIME"] = D.state(900, 480, "LOW_TIME")
S["HIGH_EDGE"] = D.state(900, 720, "HIGH_EDGE")
S["HIGH_TIME"] = D.state(540, 720, "HIGH_TIME")
S["NEXT_CMD"] = D.state(250, 720, "NEXT_CMD")
S["STOP_EDGE"] = D.state(900, 940, "STOP_EDGE")
S["BUS_FREE"] = D.state(1260, 940, "BUS_FREE")


def lab(x, y, lines, align="left"):
    for k, s in enumerate(lines):
        D.text(x, y + 13 * k, s, size=9, align=align, bold=(k == 0))


D.arrow([S["IDLE"]["b"], S["START_EDGE"]["t"]])
lab(190, 190, ["tx_pop_o", "sda_oe=1  (START)"])
D.arrow([S["START_EDGE"]["b"], S["START_HOLD"]["t"]])
lab(190, 370, ["scl_i & !sda_i", "timer=0"])
D.arrow([S["START_HOLD"]["r"], (S["LOW_EDGE"]["l"][0], 480)])
lab(262, 432, ["timer==hcnt", "scl_oe=1, slot=ADDRESS", "shift={tar,rw}, bit=7"])
D.arrow([S["LOW_EDGE"]["r"], S["LOW_TIME"]["l"]])
lab(622, 452, ["always (1 clk)", "SDA early if hold_pt<=1"])
D.arrow([S["LOW_TIME"]["b"], S["HIGH_EDGE"]["t"]])
lab(912, 560, ["timer==lcnt & !scl_i", "& SDA settled", "& !need_lookahead", "scl_oe=0 (release)"])
D.arrow([S["HIGH_EDGE"]["l"], S["HIGH_TIME"]["r"]])
lab(625, 690, ["scl_i (stretch", "wait), timer=0"])
D.arrow([S["HIGH_TIME"]["t"], S["LOW_EDGE"]["b"]])
lab(552, 590, ["timer==hcnt", "next bit / ACK", "scl_oe=1, timer=0"])
D.arrow([S["HIGH_TIME"]["l"], S["NEXT_CMD"]["r"]])
lab(334, 690, ["timer==hcnt", "byte done, ACKed"])
D.arrow([S["NEXT_CMD"]["t"], (250, 498), (S["LOW_EDGE"]["l"][0] + 8, 498)])
lab(262, 520, ["aborting | tx_pop_o", "pick next slot"])
D.arrow([(500, S["HIGH_TIME"]["b"][1]), (500, 830), (40, 830), (40, 300), S["START_EDGE"]["l"]])
lab(50, 802, ["timer==hcnt & slot==RESTART_SETUP", "sda_oe=1  (repeated START)"])
D.arrow([(580, S["HIGH_TIME"]["b"][1]), (580, 940), S["STOP_EDGE"]["l"]])
lab(592, 902, ["timer==hcnt & slot==STOP_SETUP", "sda_oe=0  (STOP)"])
D.arrow([S["STOP_EDGE"]["r"], S["BUS_FREE"]["l"]])
lab(990, 912, ["free_lines", "timer=0"])
D.arrow([S["BUS_FREE"]["t"], (1260, 880), (900, 880), S["STOP_EDGE"]["t"]])
lab(1000, 866, ["!free_lines"])
D.arrow([S["BUS_FREE"]["b"], (1260, 1050), (20, 1050), (20, 120), S["IDLE"]["l"]])
lab(560, 1036, ["free_lines & timer==lcnt  (= stop_evt_o: tBUF met; cleaning, user_pending cleared)"])
D.arrow([(330, 60), (240, 60), (240, 97)], dashed=True)
lab(340, 54, ["any state: kill (!en_i | disable_i | arb_loss) -> IDLE"])

D.note(1080, 60, 600, [
    "Slot sequencing (in HIGH_TIME when timer == hcnt)",
    "",
    "ADDRESS / WRITE_DATA / READ_DATA",
    "  bit_index != 0  -> same slot, bit_index - 1",
    "  last bit        -> ADDRESS_ACK / WRITE_ACK / READ_ACK",
    "                     (READ: rx_push unless discard_read)",
    "ADDRESS_ACK / WRITE_ACK",
    "  NACK                      -> STOP_SETUP",
    "  ADDRESS_ACK & read        -> READ_DATA (discard=aborting)",
    "  aborting | WRITE_ACK&stop -> STOP_SETUP",
    "  ADDRESS_ACK (write)       -> WRITE_DATA, shift=command",
    "  WRITE_ACK                 -> state NEXT_CMD",
    "READ_ACK",
    "  aborting & committed_ack  -> READ_DATA (discard byte)",
    "  aborting | stop | discard -> STOP_SETUP",
    "  else                      -> state NEXT_CMD",
    "RESTART_SETUP -> state START_EDGE",
    "STOP_SETUP    -> state STOP_EDGE",
    "",
    "NEXT_CMD",
    "  aborting -> READ_DATA if READ_ACK & committed_ack,",
    "              else STOP_SETUP",
    "  tx_pop_o -> RESTART_SETUP if RESTART bit or the",
    "              direction changes, else READ_DATA,",
    "              or WRITE_DATA with shift = data byte",
])
D.note(1080, 470, 600, [
    "LOW_TIME details",
    "SDA changes at the hold point: when tmr_at_hold and",
    "sda_oe_o != want_low, sda_oe_o <= want_low. If that is",
    "late (tmr_late) the timer restarts at hold_pt so the",
    "setup time is counted from the real SDA edge.",
    "SCL is released only after the filter saw SCL low,",
    "SDA already equals want_low, no FIFO look-ahead is",
    "pending, RESTART_SETUP sees SDA high and STOP_SETUP",
    "sees SDA low.",
])

PAGES = [A, B, C, D]

if __name__ == "__main__":
    import sys
    from schem import write_drawio
    out = sys.argv[1]
    write_drawio(out + "/I2C_MASTER.xml", PAGES)
    for k, p in enumerate(PAGES, 1):
        p.png(out + f"/I2C_MASTER_p{k}.png")
