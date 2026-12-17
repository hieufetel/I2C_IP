"""i2c_top: instance-level RTL schematic (every port, instance and net)."""
from schem import Page, tw

P = Page("i2c_top", "i2c_top   (FIFO_DEPTH = 8)   instance-level schematic", 1660, 1900)

# ---------------------------------------------------------------- geometry
RX0, RW = 300, 290            # u_regs
FX0, FW = 720, 230            # FIFOs and filters
MX0, MW = 1110, 270           # u_master
OUTX = 1480                   # output port column
LIN = 40                      # input port column


def bus(name):
    return "[" in name


def side(pins, top):
    return [(n, y - top, bus(n)) for n, y in pins]


# ---------------------------------------------------------------- u_regs
RT, RB = 60, 1450
regs_left = [("pclk", 160), ("presetn", 190), ("psel", 250), ("penable", 280), ("pwrite", 310),
             ("paddr[7:0]", 340), ("pwdata[31:0]", 370)]
regs_right = [("prdata[31:0]", 130), ("pready", 160), ("pslverr", 190), ("intr_o", 220),
              ("tx_empty_i", 300), ("tx_flush_o", 350), ("tx_push_o", 380), ("tx_data_o[10:0]", 410),
              ("tx_full_i", 440), ("tx_level_i[3:0]", 470), ("tx_overflow_i", 500),
              ("rx_flush_o", 630), ("rx_pop_o", 660), ("rx_data_i[7:0]", 690), ("rx_empty_i", 720),
              ("rx_full_i", 750), ("rx_level_i[3:0]", 780), ("rx_overflow_i", 810), ("rx_underflow_i", 840),
              ("en_o", 940), ("disable_o", 970), ("abort_req_o", 1000), ("abort_locked_o", 1030),
              ("tar_o[6:0]", 1060), ("hcnt_o[15:0]", 1090), ("lcnt_o[15:0]", 1120), ("sda_hold_o[15:0]", 1150),
              ("activity_i", 1210), ("hold_i", 1240), ("user_abort_i", 1270), ("abort_busy_i", 1300),
              ("abort_evt_i[3:0]", 1330), ("stop_evt_i", 1360), ("spklen_o[7:0]", 1420)]
R = P.block(RX0, RT, RW, RB - RT, "u_regs", sub="i2c_regs #(.FIFO_DEPTH(8))", left=side(regs_left, RT), right=side(regs_right, RT))
P.text(RX0 + RW / 2, 560, "APB3 slave", size=9, italic=True, align="center", color="#333333")
P.text(RX0 + RW / 2, 574, "register map", size=9, italic=True, align="center", color="#333333")
P.text(RX0 + RW / 2, 588, "status + interrupts", size=9, italic=True, align="center", color="#333333")

# APB input ports straight into u_regs
for name, y in regs_left:
    _, tip = P.port(LIN, y, name)
    P.wire([tip, R[name]], bus=bus(name))

# APB response outputs: nested L-routes up to a channel, then across to the output column
for k, (name, chan) in enumerate([("prdata[31:0]", 40), ("pready", 70), ("pslverr", 100), ("intr_o", 130)]):
    px, py = R[name]
    xt = px + 14 + 15 * k
    P.wire([(px, py), (xt, py), (xt, chan), (OUTX, chan)], bus=bus(name))
    P.port(OUTX, chan, name)

# ---------------------------------------------------------------- u_tx_fifo
TT, TB = 300, 545
T = P.block(FX0, TT, FW, TB - TT, "u_tx_fifo", sub="i2c_fifo #(11, 8)",
            left=side([("flush_i", 350), ("push_i", 380), ("push_data_i[10:0]", 410), ("full_o", 440),
                       ("level_o[3:0]", 470), ("overflow_o", 500)], TT),
            right=side([("pop_i", 380), ("pop_data_o[10:0]", 410), ("underflow_o", 500)], TT),
            top=[("empty_o", 200)],
            bottom=[("pclk", 70), ("presetn", 160)])
for a, b in [("tx_flush_o", "flush_i"), ("tx_push_o", "push_i"), ("tx_data_o[10:0]", "push_data_i[10:0]"),
             ("tx_full_i", "full_o"), ("tx_level_i[3:0]", "level_o[3:0]"), ("tx_overflow_i", "overflow_o")]:
    P.wire([R[a], T[b]], bus=bus(a))
ux, uy = T["underflow_o"]
P.wire([(ux, uy), (ux + 12, uy)])
P.text(ux + 16, uy, "nc", size=9, italic=True)
for n in ("pclk", "presetn"):
    P.gnd_label(T[n], n)

# ---------------------------------------------------------------- u_rx_fifo
QT, QB = 592, 885
Q = P.block(FX0, QT, FW, QB - QT, "u_rx_fifo", sub="i2c_fifo #(8, 8)",
            left=side([("flush_i", 630), ("pop_i", 660), ("pop_data_o[7:0]", 690), ("empty_o", 720),
                       ("full_o", 750), ("level_o[3:0]", 780), ("overflow_o", 810), ("underflow_o", 840)], QT),
            right=side([("push_i", 660), ("push_data_i[7:0]", 690)], QT),
            bottom=[("pclk", 70), ("presetn", 160)])
for a, b in [("rx_flush_o", "flush_i"), ("rx_pop_o", "pop_i"), ("rx_data_i[7:0]", "pop_data_o[7:0]"),
             ("rx_empty_i", "empty_o"), ("rx_full_i", "full_o"), ("rx_level_i[3:0]", "level_o[3:0]"),
             ("rx_overflow_i", "overflow_o"), ("rx_underflow_i", "underflow_o")]:
    P.wire([R[a], Q[b]], bus=bus(a))
for n in ("pclk", "presetn"):
    P.gnd_label(Q[n], n)

# ---------------------------------------------------------------- u_master
MT, MB = 250, 1760
master_left = [("tx_empty_i", 300), ("tx_pop_o", 380), ("tx_data_i[10:0]", 410),
               ("rx_push_o", 660), ("rx_data_o[7:0]", 690),
               ("en_i", 940), ("disable_i", 970), ("abort_req_i", 1000), ("abort_locked_i", 1030),
               ("tar_i[6:0]", 1060), ("hcnt_i[15:0]", 1090), ("lcnt_i[15:0]", 1120), ("sda_hold_i[15:0]", 1150),
               ("activity_o", 1210), ("hold_o", 1240), ("user_abort_o", 1270), ("abort_busy_o", 1300),
               ("abort_evt_o[3:0]", 1330), ("stop_evt_o", 1360),
               ("scl_i", 1520), ("lines_valid_i", 1615), ("sda_i", 1710)]
M = P.block(MX0, MT, MW, MB - MT, "u_master", sub="i2c_master", left=side(master_left, MT),
            right=side([("scl_oe_o", 900), ("sda_oe_o", 930)], MT),
            bottom=[("pclk", 90), ("presetn", 180)])
P.text(MX0 + MW / 2, 800, "START / bit timing / ACK", size=9, italic=True, align="center", color="#333333")
P.text(MX0 + MW / 2, 814, "repeated START / STOP", size=9, italic=True, align="center", color="#333333")
P.text(MX0 + MW / 2, 828, "NACK, ARB, user abort", size=9, italic=True, align="center", color="#333333")
for n in ("pclk", "presetn"):
    P.gnd_label(M[n], n)

# TX FIFO <-> master, and tx_empty fanned out to both u_regs and u_master
P.wire([T["pop_i"], M["tx_pop_o"]])
P.wire([T["pop_data_o[10:0]"], M["tx_data_i[10:0]"]], bus=True)
ex, ey = T["empty_o"]
P.wire([(ex, ey), (ex, 270)])
P.dot(ex, 270)
P.wire([(ex, 270), (660, 270), (660, 300), R["tx_empty_i"]])
P.wire([(ex, 270), (1070, 270), (1070, 300), M["tx_empty_i"]])
P.net(ex + 8, 270, "tx_empty")
# RX FIFO <- master
P.wire([M["rx_push_o"], Q["push_i"]])
P.wire([M["rx_data_o[7:0]"], Q["push_data_i[7:0]"]], bus=True)
P.net(980, 660, "rx_push")
P.net(980, 690, "rx_push_data")
P.net(980, 380, "tx_pop")
P.net(980, 410, "tx_pop_data")

# u_regs <-> u_master control and status
for a, b in [("en_o", "en_i"), ("disable_o", "disable_i"), ("abort_req_o", "abort_req_i"),
             ("abort_locked_o", "abort_locked_i"), ("tar_o[6:0]", "tar_i[6:0]"), ("hcnt_o[15:0]", "hcnt_i[15:0]"),
             ("lcnt_o[15:0]", "lcnt_i[15:0]"), ("sda_hold_o[15:0]", "sda_hold_i[15:0]"),
             ("activity_i", "activity_o"), ("hold_i", "hold_o"), ("user_abort_i", "user_abort_o"),
             ("abort_busy_i", "abort_busy_o"), ("abort_evt_i[3:0]", "abort_evt_o[3:0]"), ("stop_evt_i", "stop_evt_o")]:
    P.wire([R[a], M[b]], bus=bus(a))
for name, y in [("en", 940), ("disable_req", 970), ("abort_req", 1000), ("abort_locked", 1030), ("tar", 1060),
                ("hcnt", 1090), ("lcnt", 1120), ("sda_hold", 1150), ("activity", 1210), ("hold_bus", 1240),
                ("user_abort", 1270), ("abort_busy", 1300), ("abort_evt", 1330), ("stop_evt", 1360)]:
    P.net(640, y, name)

# spklen: net label (a direct route would have to cross scl_i)
sx, sy = R["spklen_o[7:0]"]
P.wire([(sx, sy), (sx + 40, sy)], bus=True)
P.net(sx + 4, sy, "spklen")

# ---------------------------------------------------------------- filters
def filt(top, inst, pins_l, pins_r):
    f = P.block(FX0, top, FW, 120, inst, sub="i2c_filter", left=side(pins_l, top), right=side(pins_r, top),
                bottom=[("pclk", 70), ("presetn", 160)])
    for n in ("pclk", "presetn"):
        P.gnd_label(f[n], n)
    lx, ly = f["len_i[7:0]"]
    P.wire([(lx - 30, ly), (lx, ly)], bus=True)
    P.net(lx - 30, ly, "spklen")
    return f

F1 = filt(1470, "u_scl_filter", [("sig_i", 1520), ("len_i[7:0]", 1550)], [("sig_o", 1520), ("valid_o", 1550)])
F2 = filt(1630, "u_sda_filter", [("len_i[7:0]", 1680), ("sig_i", 1710)], [("valid_o", 1680), ("sig_o", 1710)])
_, tip = P.port(LIN, 1520, "scl_i")
P.wire([tip, F1["sig_i"]])
_, tip = P.port(LIN, 1710, "sda_i")
P.wire([tip, F2["sig_i"]])

P.wire([F1["sig_o"], M["scl_i"]])
P.net(980, 1520, "scl_f")
P.wire([F2["sig_o"], M["sda_i"]])
P.net(980, 1710, "sda_f")
G = P.gate("and", 1030, 1595, 2)
P.wire([F1["valid_o"], (1010, 1550), (1010, G["i"][0][1]), G["i"][0]])
P.wire([F2["valid_o"], (1010, 1680), (1010, G["i"][1][1]), G["i"][1]])
P.net(958, 1550, "scl_valid", size=8)
P.net(958, 1680, "sda_valid", size=8)
P.wire([G["o"], M["lines_valid_i"]])

# ---------------------------------------------------------------- pad outputs
for name, y in [("scl_oe_o", 900), ("sda_oe_o", 930)]:
    P.wire([M[name], (OUTX, y)])
    P.port(OUTX, y, name)

# ---------------------------------------------------------------- legend
P.note(40, 1560, 560, [
    "Reading this sheet",
    "- Left pentagons are top-level inputs, right ones outputs.",
    "- Thick wire = multi-bit bus.  Black dot = connection.",
    "- Wires that cross without a dot are not connected.",
    "- Same name above a wire = same net (net label).",
    "- pclk / presetn reach every instance by net label.",
    "- Each FIFO entry: DATA_CMD[10:0] = {RESTART, STOP, READ, DATA}.",
])

if __name__ == "__main__":
    import sys
    from schem import write_drawio
    out = sys.argv[1]
    write_drawio(out + "/I2C_TOP.xml", [P])
    P.png(out + "/I2C_TOP.png")
