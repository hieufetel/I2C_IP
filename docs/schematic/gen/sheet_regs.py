"""i2c_regs: gate/register-level schematic on two pages."""
from schem import Page

PITCH = 18


def andc(P, x, y, ins, out, inv=(), L=110, Lo=96, port=False, kind="and"):
    """Logic cone: one gate, labelled inputs, labelled output or output port."""
    g = P.gate(kind, x, y, len(ins), inv=inv, pitch=PITCH)
    for k, (pt, name) in enumerate(zip(g["i"], ins)):
        P.lin(pt, name, L=L - (x - pt[0]))
    (P.pout if port else P.lout)(g["o"], out, **({} if port else {"L": Lo}))
    return g


def in_port(P, px, y, name, x_end):
    _, tip = P.port(px, y, name)
    P.wire([tip, (x_end, y)], bus="[" in name)


def frame(P, x, y, w, h, label):
    P.frame(x, y, w, h, label)


# =====================================================================================
# Page 1: APB decode, address decode, write strobes, configuration registers
# =====================================================================================
A = Page("regs_cfg", "i2c_regs  (FIFO_DEPTH = 8)   page 1/2 : APB decode and configuration registers",
         1960, 1150)

# ---- APB access decode
frame(A, 20, 44, 620, 500, "APB access decode")
g = A.gate("and", 200, 85, 2, pitch=30)
in_port(A, 40, g["i"][0][1], "psel", 200)
in_port(A, 40, g["i"][1][1], "penable", 200)
A.lout(g["o"], "access_phase", L=100)
andc(A, 480, 80, ["access_phase", "pwrite"], "rd_access", inv=(1,), L=110, Lo=90)
andc(A, 480, 140, ["access_phase", "pwrite"], "wr_access", L=110, Lo=90)

in_port(A, 40, 275, "paddr[7:0]", 180)
sl = A.op(180, 255, "[7:2]", n=1, h=40, size=10)
cmp = A.op(326, 231, ">", n=2, h=66)              # inputs at 253 (6'h0E) and 275 (word_addr)
A.wire([sl["o"], cmp["i"][1]], bus=True)
A.dot(280, 275)
A.wire([(280, 275), (280, 315), (420, 315)], bus=True)
A.net(290, 315, "word_addr[5:0]")
A.wire([(296, cmp["i"][0][1]), cmp["i"][0]], bus=True)
A.text(294, cmp["i"][0][1], "6'h0E", size=9, bold=True, align="right")
A.text(330, 215, "word_addr > 6'h0E", size=9, italic=True, align="center", color="#333333")
ge = A.gate("and", 480, 240, 2, pitch=PITCH)
A.lin(ge["i"][0], "access_phase", L=78)
A.wire([cmp["o"], (450, cmp["o"][1]), (450, ge["i"][1][1]), ge["i"][1]])
A.pout(ge["o"], "pslverr", L=20)

A.text(476, 360, "1'b1", size=10, bold=True, align="right")
A.wire([(480, 360), (550, 360)])
A.port(550, 360, "pready")
A.text(515, 384, "zero wait states", size=9, italic=True, align="center", color="#333333")

for yy, nm in [(410, "pwrite"), (440, "pwdata[31:0]"), (470, "activity_i"), (500, "pclk"), (530, "presetn")]:
    in_port(A, 40, yy, nm, 190)
    A.net(150, yy, nm)
A.text(240, 440, "input ports used through", size=9, italic=True, color="#333333")
A.text(240, 454, "net labels on this sheet", size=9, italic=True, color="#333333")
A.text(240, 515, "every flop: CLK = pclk, R = presetn", size=9, italic=True, color="#333333")

# ---- Address decoder
frame(A, 20, 560, 620, 500, "address decode   (sel_X = word_addr == offset/4)")
dec_pins = [("6'h00 ENABLE", 60), ("6'h01 TAR", 96), ("6'h02 SCLH", 132), ("6'h03 SCLL", 168),
            ("6'h04 SDAH", 204), ("6'h05 SPKLEN", 240), ("6'h06 FTL", 276), ("6'h09 IMR", 312),
            ("6'h0C ICR", 348), ("6'h0E DATA_CMD", 384)]
D = A.block(260, 600, 200, 430, "decoder", sub="6 -> one-hot",
            left=[("word_addr[5:0]", 60, True)], right=dec_pins)
A.lin(D["word_addr[5:0]"], "word_addr[5:0]", L=150)
for (pn, _), sel in zip(dec_pins, ["sel_enable", "sel_tar", "sel_sclh", "sel_scll", "sel_sdah", "sel_spklen",
                                    "sel_ftl", "sel_imr", "sel_icr", "sel_data_cmd"]):
    A.lout(D[pn], sel, L=110)
for k, line in enumerate(["read-only offsets:", "07 FLR  08 STATUS", "0A ISR  0B RISR", "0D ABRT_SRC", "",
                          "no write select,", "writes are ignored"]):
    A.text(40, 760 + 14 * k, line, size=9, italic=True, color="#333333")

# ---- Write strobes to configuration registers
frame(A, 660, 44, 380, 986, "register write strobes")
y = 80
for ins, out, inv in [(["wr_access", "sel_enable"], "enable_write", ()),
                      (["wr_access", "sel_tar", "activity_i"], "we_tar", (2,)),
                      (["wr_access", "sel_sclh", "en_o"], "we_sclh", (2,)),
                      (["wr_access", "sel_scll", "en_o"], "we_scll", (2,)),
                      (["wr_access", "sel_sdah", "en_o"], "we_sdah", (2,)),
                      (["wr_access", "sel_spklen", "en_o"], "we_spklen", (2,)),
                      (["wr_access", "sel_ftl"], "we_ftl", ()),
                      (["wr_access", "sel_imr"], "we_imr", ()),
                      (["wr_access", "sel_icr"], "icr_write", ())]:
    gg = andc(A, 820, y, ins, out, inv=inv, L=120, Lo=100)
    y += gg["h"] + 34
A.text(850, y + 6, "TAR locked while ACTIVITY = 1", size=9, italic=True, align="center", color="#333333")
A.text(850, y + 20, "SCLH/SCLL/SDAH/SPKLEN locked while EN = 1", size=9, italic=True, align="center",
       color="#333333")

# ---- FIFO and control strobes (module outputs)
frame(A, 1060, 44, 380, 660, "FIFO and control strobes")
y = 80
for ins, out, inv in [(["wr_access", "sel_data_cmd", "abort_locked_o"], "tx_push_o", (2,)),
                      (["rd_access", "sel_data_cmd"], "rx_pop_o", ()),
                      (["enable_write", "pwdata[0]"], "disable_o", (1,)),
                      (["enable_write", "en_o", "pwdata[0]", "pwdata[1]"], "abort_req_o", ())]:
    gg = andc(A, 1210, y, ins, out, inv=inv, L=120, port=True)
    y += gg["h"] + 44
A.lin((1240, y + 10), "pwdata[10:0]", L=150)
A.pout((1240, y + 10), "tx_data_o[10:0]", L=24)
A.text(1250, y + 46, "abort_req_o: EN write with EN=1 and", size=9, italic=True, align="center", color="#333333")
A.text(1250, y + 60, "ABORT=1 (bit 1 is not stored)", size=9, italic=True, align="center", color="#333333")
A.text(1250, y + 80, "tx_push_o is blocked while ABRT is", size=9, italic=True, align="center", color="#333333")
A.text(1250, y + 94, "set or the abort is still cleaning up", size=9, italic=True, align="center", color="#333333")

# ---- Configuration registers
frame(A, 1460, 44, 480, 1076, "configuration registers  (D/EN, async reset)")
y = 90
for name, d, en, rv, out in [("en_o", "pwdata[0]", "enable_write", "rst 0", "port"),
                             ("tar_o[6:0]", "pwdata[6:0]", "we_tar", "rst 0", "port"),
                             ("hcnt_o[15:0]", "pwdata[15:0]", "we_sclh", "rst 499", "port"),
                             ("lcnt_o[15:0]", "pwdata[15:0]", "we_scll", "rst 499", "port"),
                             ("sda_hold_o[15:0]", "pwdata[15:0]", "we_sdah", "rst 30", "port"),
                             ("spklen_o[7:0]", "pwdata[7:0]", "we_spklen", "rst 5", "port"),
                             ("tx_threshold[2:0]", "pwdata[2:0]", "we_ftl", "rst 0", "net"),
                             ("rx_threshold[2:0]", "pwdata[18:16]", "we_ftl", "rst 0", "net"),
                             ("irq_mask[6:0]", "pwdata[6:0]", "we_imr", "rst 0", "net")]:
    f = A.dff(1600, y, name, en=True, rval=rv)
    A.lin(f["d"], d, L=110)
    A.lin(f["en"], en, L=110)
    A.clkrst(f)
    if out == "port":
        A.pout(f["q"], name, L=20)
    else:
        A.lout(f["q"], name, L=130)
    y += 114

A.note(20, 1080, 620, [
    "Gate inputs with a bubble are inverted.  Same name = same net.",
    "Register map: 00 ENABLE 04 TAR 08 SCLH 0C SCLL 10 SDAH 14 SPKLEN",
    "18 FTL 1C FLR 20 STATUS 24 IMR 28 ISR 2C RISR 30 ICR 34 ABRT_SRC 38 DATA_CMD",
])

# =====================================================================================
# Page 2: interrupts, abort source, read-data mux
# =====================================================================================
B = Page("regs_irq", "i2c_regs  (FIFO_DEPTH = 8)   page 2/2 : interrupts, abort source, read-data mux",
         1960, 1260)

# ---- abort and flush
frame(B, 20, 44, 600, 400, "abort event, lock and FIFO flush")
andc(B, 220, 80, ["abort_evt_i[0]", "abort_evt_i[1]", "abort_evt_i[2]", "abort_evt_i[3]"], "abort_event",
     kind="or", L=130, Lo=110)
andc(B, 220, 190, ["sticky_irq[5]", "abort_busy_i"], "abort_locked_o", kind="or", L=130, port=True)
andc(B, 220, 270, ["disable_o", "abort_event"], "tx_flush_o", kind="or", L=130, port=True)
B.lin((270, 370), "disable_o", L=180)
B.pout((270, 370), "rx_flush_o", L=24)
B.text(320, 410, "abort_locked_o gates tx_push_o (page 1)", size=9, italic=True, align="center", color="#333333")

# ---- sticky interrupt bits
frame(B, 20, 470, 900, 400, "sticky interrupt bits  RISR[6:2] = {STOP, ABRT, RXU, RXO, TXO}")
cs = B.concat(220, 500, ["stop_evt_i", "abort_event", "rx_underflow_i", "rx_overflow_i", "tx_overflow_i"])
for pt, nm in zip(cs["i"], ["stop_evt_i", "abort_event", "rx_underflow_i", "rx_overflow_i", "tx_overflow_i"]):
    B.lin(pt, nm, L=130)
B.lout(cs["o"], "irq_set[6:2]", L=100)

cm = B.concat(220, 700, ["1", "abort_busy_i", "111"])
B.wire([(196, cm["i"][0][1]), cm["i"][0]])
B.text(194, cm["i"][0][1], "1'b1", size=9, bold=True, align="right")
B.bubble(cm["i"][1][0] - 4, cm["i"][1][1])
B.lin((cm["i"][1][0] - 8, cm["i"][1][1]), "abort_busy_i", L=122)
B.wire([(196, cm["i"][2][1]), cm["i"][2]])
B.text(194, cm["i"][2][1], "3'b111", size=9, bold=True, align="right")
gc = B.gate("and", 440, cm["o"][1] - 45, 3, pitch=PITCH)    # bottom input lines up with clr_mask
B.lin(gc["i"][0], "{5{icr_write}}", L=130, bus=True)
B.lin(gc["i"][1], "pwdata[6:2]", L=130)
B.wire([cm["o"], gc["i"][2]], bus=True)
B.net(270, cm["o"][1], "clr_mask")
B.lout(gc["o"], "irq_clear[6:2]", L=110)
B.text(440, 800, "ICR.ABRT is ignored while abort_busy_i = 1", size=9, italic=True, align="center",
       color="#333333")

go = B.gate("or", 620, 530, 2, pitch=PITCH)                 # inputs 541 (set), 559 (held)
ga = B.gate("and", 500, 539, 2, inv=(0,), pitch=PITCH)      # inputs 550 (~clear), 568 (Q); out 559
B.lin(ga["i"][0], "irq_clear[6:2]", L=110, bus=True)
B.wire([ga["o"], go["i"][1]], bus=True)
B.wire([(520, 510), (600, 510), (600, go["i"][0][1]), go["i"][0]], bus=True)
B.net(520, 510, "irq_set[6:2]")
fs = B.dff(720, go["o"][1] - 16, "sticky_irq[6:2]", rval="rst 0")
B.wire([go["o"], fs["d"]], bus=True)
B.clkrst(fs)
qx, qy = fs["q"]
B.wire([(qx, qy), (qx + 50, qy)], bus=True)
B.dot(qx + 16, qy)
B.net(qx + 20, qy, "sticky_irq")
B.wire([(qx + 16, qy), (qx + 16, 640), (480, 640), (480, ga["i"][1][1]), ga["i"][1]], bus=True)
B.text(640, 656, "next = (Q & ~irq_clear) | irq_set", size=9, italic=True, align="center", color="#333333")

# ---- level interrupts, mask, intr_o
frame(B, 20, 890, 900, 330, "level interrupts TXE / RXF, mask, intr_o")
c1 = B.op(240, 930, ">", n=2)
B.lin(c1["i"][0], "rx_level_i[3:0]", L=150)
B.lin(c1["i"][1], "{1'b0, rx_threshold}", L=150, bus=True)
B.lout(c1["o"], "rxf", L=60)
c2 = B.op(240, 1020, "<=", n=2)
B.lin(c2["i"][0], "tx_level_i[3:0]", L=150)
B.lin(c2["i"][1], "{1'b0, tx_threshold}", L=150, bus=True)
gt = B.gate("and", 360, 1018, 2, pitch=PITCH)
B.lin(gt["i"][0], "en_o", L=50)
B.wire([c2["o"], (330, c2["o"][1]), (330, gt["i"][1][1]), gt["i"][1]])
B.lout(gt["o"], "txe", L=60)
cr = B.concat(560, 950, ["sticky_irq[6:2]", "rxf", "txe"])
for pt, nm in zip(cr["i"], ["sticky_irq[6:2]", "rxf", "txe"]):
    B.lin(pt, nm, L=100)
gm = B.gate("and", 700, cr["o"][1] - 11, 2, pitch=PITCH)
B.wire([cr["o"], (650, cr["o"][1]), (650, gm["i"][0][1]), gm["i"][0]], bus=True)
B.net(600, cr["o"][1], "raw_irq[6:0]")
B.lin(gm["i"][1], "irq_mask[6:0]", L=80)
gr = B.gate("or", 830, gm["o"][1] - 20, 1, pitch=PITCH)
B.wire([gm["o"], gr["i"][0]], bus=True)
B.net(754, gm["o"][1], "masked_irq")
B.pout(gr["o"], "intr_o", L=16)
B.text(760, 1080, "ISR = masked_irq, RISR = raw_irq", size=9, italic=True, align="center", color="#333333")
B.text(760, 1094, "intr_o = | masked_irq  (combinational)", size=9, italic=True, align="center", color="#333333")

# ---- abort source register
frame(B, 940, 44, 1000, 300, "abort source  ABRT_SRC[3:0]  (first cause wins until ICR.ABRT)")
enc = B.block(1080, 90, 150, 120, "priority", sub="[2]>[0]>[1]>user",
              left=[("evt[2]", 60), ("evt[0]", 80), ("evt[1]", 100)],
              right=[("code[3:0]", 56, True)])
for pn, nm in [("evt[2]", "abort_evt_i[2]"), ("evt[0]", "abort_evt_i[0]"), ("evt[1]", "abort_evt_i[1]")]:
    B.lin(enc[pn], nm, L=110)
gk = B.gate("and", 1400, 100, 2, inv=(1,), pitch=PITCH)    # inputs 111 (Q), 129 (~clear); out 120
B.lin(gk["i"][1], "{4{irq_clear[5]}}", L=140, bus=True)
mB = B.mux(1500, 97, [0, 1])                               # inputs 120, 146; select at x 1520
B.wire([gk["o"], mB["i"][0]], bus=True)
B.wire([enc["code[3:0]"], mB["i"][1]], bus=True)
fa = B.dff(1600, mB["o"][1] - 16, "abort_source[3:0]", rval="rst 0")
B.wire([mB["o"], fa["d"]], bus=True)
B.clkrst(fa)
qx, qy = fa["q"]
B.wire([(qx, qy), (qx + 120, qy)], bus=True)
B.net(qx + 30, qy, "abort_source")
B.dot(qx + 16, qy)
B.wire([(qx + 16, qy), (qx + 16, 66), (1380, 66), (1380, gk["i"][0][1]), gk["i"][0]], bus=True)
sA = B.gate("and", 1360, 240, 2, inv=(1,), pitch=PITCH)
B.lin(sA["i"][0], "abort_event", L=110)
B.lin(sA["i"][1], "sticky_irq[5]", L=110)
B.wire([sA["o"], (mB["s"][0], sA["o"][1]), mB["s"]])
B.net(1430, sA["o"][1], "load")
B.text(1740, 240, "load: first abort since ABRT", size=9, italic=True, align="center", color="#333333")
B.text(1740, 254, "was cleared stores its cause", size=9, italic=True, align="center", color="#333333")
B.text(1740, 274, "accepted ICR.ABRT -> 4'b0000", size=9, italic=True, align="center", color="#333333")
B.text(1740, 288, "(load has priority)", size=9, italic=True, align="center", color="#333333")

# ---- read data mux
frame(B, 940, 364, 1000, 880, "read data  prdata = rd_access ? reg[word_addr] : 32'h0")
rows = [("ENABLE", "{user_abort_i, en_o}"), ("TAR", "tar_o[6:0]"), ("SCLH", "hcnt_o[15:0]"),
        ("SCLL", "lcnt_o[15:0]"), ("SDAH", "sda_hold_o[15:0]"), ("SPKLEN", "spklen_o[7:0]"),
        ("FTL", "rx_thr@[18:16] tx_thr@[2:0]"), ("FLR", "rx_level@[19:16] tx_level@[3:0]"),
        ("STATUS", "rd_status[5:0]"), ("IMR", "irq_mask[6:0]"), ("ISR", "masked_irq[6:0]"),
        ("RISR", "raw_irq[6:0]"), ("ICR", "32'h0 (write-only)"), ("ABRT_SRC", "abort_source[3:0]"),
        ("DATA_CMD", "rd_data_cmd[7:0]"), ("others", "32'h0")]
mm = B.mux(1270, 400, list(range(16)), w=46, pitch=28)
for pt, (reg, expr) in zip(mm["i"], rows):
    B.wire([(pt[0] - 290, pt[1]), pt], bus=True)
    B.text(pt[0] - 286, pt[1] - 7, f"{reg:<9}{expr}", size=9)
B.wire([mm["s"], (mm["s"][0], mm["y"] + mm["h"] + 30)], bus=True)
B.net(mm["s"][0] + 4, mm["y"] + mm["h"] + 30, "word_addr[5:0]")
B.wire([(mm["s"][0], mm["y"] + mm["h"] + 30), (mm["s"][0] + 110, mm["y"] + mm["h"] + 30)], bus=True)
mg = B.mux(1400, mm["o"][1] - 49, [0, 1])
B.wire([mm["o"], mg["i"][1]], bus=True)
B.wire([(1376, mg["i"][0][1]), mg["i"][0]], bus=True)
B.text(1374, mg["i"][0][1], "32'h0", size=9, bold=True, align="right")
B.wire([mg["s"], (mg["s"][0], mg["s"][1] + 40), (mg["s"][0] + 100, mg["s"][1] + 40)])
B.net(mg["s"][0] + 6, mg["s"][1] + 40, "rd_access")
B.pout(mg["o"], "prdata[31:0]", L=24)
B.text(1290, 1000, "@[n] = field placed at bit n, other bits 0", size=9, italic=True, align="center",
       color="#333333")
B.text(1290, 1014, "word_addr > 6'h0E also raises pslverr (page 1)", size=9, italic=True, align="center",
       color="#333333")

st = B.concat(1700, 760, ["hold_i", "rx_full_i", "rx_empty_i", "tx_empty_i", "tx_full_i", "activity_i"])
for k, (pt, nm) in enumerate(zip(st["i"], ["hold_i", "rx_full_i", "rx_empty_i", "tx_empty_i", "tx_full_i",
                                           "activity_i"])):
    if nm in ("rx_empty_i", "tx_full_i"):
        B.bubble(pt[0] - 4, pt[1])
        B.lin((pt[0] - 8, pt[1]), nm, L=102)
    else:
        B.lin(pt, nm, L=110)
B.lout(st["o"], "rd_status", L=90)
B.text(1700, 905, "STATUS = {HOLD, RFF, RFNE, TFE, TFNF, ACTIVITY}", size=9, italic=True, align="center",
       color="#333333")
md = B.mux(1720, 960, [0, 1])
B.lin(md["i"][0], "rx_data_i[7:0]", L=130)
B.wire([(1696, md["i"][1][1]), md["i"][1]], bus=True)
B.text(1694, md["i"][1][1], "8'h00", size=9, bold=True, align="right")
B.wire([md["s"], (md["s"][0], md["s"][1] + 30), (md["s"][0] - 100, md["s"][1] + 30)])
B.net(md["s"][0] - 100, md["s"][1] + 30, "rx_empty_i")
B.lout(md["o"], "rd_data_cmd", L=100)

if __name__ == "__main__":
    import sys
    from schem import write_drawio
    out = sys.argv[1]
    write_drawio(out + "/I2C_REGS.xml", [A, B])
    A.png(out + "/I2C_REGS_p1.png")
    B.png(out + "/I2C_REGS_p2.png")
