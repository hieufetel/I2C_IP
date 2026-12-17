"""Tiny VCD -> PNG waveform renderer for the I2C demo (overview + zoom panels)."""
import sys
from PIL import Image, ImageDraw, ImageFont

VCD, OUT = sys.argv[1], sys.argv[2]
F = ImageFont.truetype(r"C:\Windows\Fonts\cour.ttf", 12)
FB = ImageFont.truetype(r"C:\Windows\Fonts\courbd.ttf", 12)
FS = ImageFont.truetype(r"C:\Windows\Fonts\cour.ttf", 10)
STATES = ["IDLE", "START_EDGE", "START_HOLD", "LOW_EDGE", "LOW_TIME", "HIGH_EDGE", "HIGH_TIME",
          "NEXT_CMD", "STOP_EDGE", "BUS_FREE"]
SLOTS = ["ADDRESS", "WRITE_DATA", "READ_DATA", "ADDRESS_ACK", "WRITE_ACK", "READ_ACK", "RESTART", "STOP"]


# ------------------------------------------------------------------ VCD parse
def parse(path):
    ids, sig, t, scope = {}, {}, 0, []
    with open(path) as fh:
        tokens = fh.read().split()
    i = 0
    while i < len(tokens):
        tok = tokens[i]
        if tok == "$scope":
            scope.append(tokens[i + 2]); i += 4; continue
        if tok == "$upscope":
            scope.pop(); i += 2; continue
        if tok == "$var":
            code, name = tokens[i + 3], tokens[i + 4]
            full = ".".join(scope[1:] + [name])
            ids.setdefault(code, []).append(full)
            sig[full] = []
            j = i
            while tokens[j] != "$end": j += 1
            i = j + 1; continue
        if tok.startswith("$"):
            j = i
            while tokens[j] != "$end": j += 1
            i = j + 1; continue
        if tok.startswith("#"):
            t = int(tok[1:]); i += 1; continue
        if tok[0] in "bB":
            val, code = tok[1:], tokens[i + 1]; i += 2
        else:
            val, code = tok[0], tok[1:]; i += 1
        for n in ids.get(code, []):
            v = int(val, 2) if all(c in "01" for c in val) else None
            if sig[n] and sig[n][-1][1] == v:
                continue
            sig[n].append((t, v))
    return sig


S = parse(VCD)
PS = 1000  # VCD timescale is 1ps; work in ns


def find(name):
    for k in S:
        if k.endswith(name):
            return S[k]
    raise KeyError(name)


def segs(name, t0, t1):
    """[(start_ns, end_ns, value)] clipped to the window."""
    ch = [(t / PS, v) for t, v in find(name)]
    out = []
    for k, (t, v) in enumerate(ch):
        tn = ch[k + 1][0] if k + 1 < len(ch) else t1
        a, b = max(t, t0), min(tn, t1)
        if a < b:
            out.append((a, b, v))
    return out


# ------------------------------------------------------------------ drawing
LW, RW = 150, 20          # label column, right margin
ROW = 30


def panel(d, top, W, t0, t1, rows, title, marks=()):
    x = lambda t: LW + (t - t0) / (t1 - t0) * (W - LW - RW)
    d.text((10, top), title, font=FB, fill="black")
    y = top + 26
    # time axis
    step = nice_step((t1 - t0) / 10)
    tt = (int(t0 / step) + 1) * step
    while tt < t1:
        d.line([(x(tt), y), (x(tt), y + ROW * len(rows) + 4)], fill="#e6e6e6")
        d.text((x(tt), y + ROW * len(rows) + 6), f"{tt/1000:g} us", font=FS, fill="#555", anchor="mt")
        tt += step
    for (t, label) in marks:
        if t0 <= t <= t1:
            d.line([(x(t), y - 6), (x(t), y + ROW * len(rows))], fill="#9ab", width=1)
            d.text((x(t) + 3, y - 8), label, font=FS, fill="#357", anchor="lm")
    for label, name, kind in rows:
        d.text((10, y + ROW / 2), label, font=F, fill="black", anchor="lm")
        hi, lo = y + 6, y + ROW - 6
        if kind == "notes":
            for tn, txt in name:
                if t0 <= tn <= t1:
                    d.line([(x(tn), hi), (x(tn), lo)], fill="#357", width=2)
                if txt.startswith("<-"):
                    d.text((x(tn) - 4, (hi + lo) / 2), txt[3:] + " ->", font=FS, fill="#235", anchor="rm")
                else:
                    d.text((x(tn) + 4, (hi + lo) / 2), txt, font=FS, fill="#235", anchor="lm")
            y += ROW
            continue
        if kind == "decode":
            for a, b, txt in name:
                if b < t0 or a > t1: continue
                xa, xb = x(max(a, t0)), x(min(b, t1))
                if txt in ("S", "Sr", "P"):
                    d.rectangle([xa - 1, hi, xa + 1, lo], fill="black")
                    d.text((xa, hi - 1), txt, font=FB, fill="black", anchor="mb")
                    continue
                e = min(3, (xb - xa) / 2)
                d.polygon([(xa, (hi + lo) / 2), (xa + e, hi), (xb - e, hi), (xb, (hi + lo) / 2),
                           (xb - e, lo), (xa + e, lo)], outline="black", fill="#e8f0ff")
                if d.textlength(txt, font=FS) + 4 < xb - xa:
                    d.text(((xa + xb) / 2, (hi + lo) / 2), txt, font=FS, fill="black", anchor="mm")
            y += ROW
            continue
        if kind == "ramp":
            ss = segs(name, t0, t1)
            vmax = max((v or 0) for _, _, v in ss) or 1
            pts = []
            for a, b, v in ss:
                yy = lo - (v or 0) / vmax * (lo - hi)
                pts += [(x(a), yy), (x(b), yy)]
            d.line(pts, fill="#a33", width=1)
            y += ROW
            continue
        if kind == "bit":
            pts = []
            for a, b, v in segs(name, t0, t1):
                yy = hi if v == 1 else lo
                pts += [(x(a), yy), (x(b), yy)]
            d.line(pts, fill="black", width=2)
        else:
            for a, b, v in segs(name, t0, t1):
                xa, xb = x(a), x(b)
                if kind == "bus0" and v == 0:
                    d.line([(xa, (hi + lo) / 2), (xb, (hi + lo) / 2)], fill="#888", width=1)
                    continue
                e = min(3, (xb - xa) / 2)
                d.polygon([(xa, (hi + lo) / 2), (xa + e, hi), (xb - e, hi), (xb, (hi + lo) / 2),
                           (xb - e, lo), (xa + e, lo)], outline="black", fill="#f3f3f3")
                txt = fmt(kind, v)
                if d.textlength(txt, font=FS) + 4 >= xb - xa and kind == "state":
                    txt = SHORT.get(txt, txt)
                if d.textlength(txt, font=FS) + 4 < xb - xa:
                    d.text(((xa + xb) / 2, (hi + lo) / 2), txt, font=FS, fill="black", anchor="mm")
        y += ROW
    return y + 24


def fmt(kind, v):
    if v is None: return "x"
    if kind == "state": return STATES[v] if v < len(STATES) else str(v)
    if kind == "slot": return SLOTS[v] if v < len(SLOTS) else str(v)
    if kind in ("hex", "bus0"): return f"{v:X}"
    return str(v)


def nice_step(raw):
    for s in [1, 2, 5, 10, 20, 50, 100, 200, 500, 1000, 2000, 5000, 10000, 20000]:
        if s >= raw: return s
    return 50000


SHORT = {"START_EDGE": "S_EDG", "START_HOLD": "S_HOLD", "HIGH_TIME": "HIGH", "LOW_TIME": "LOW",
         "BUS_FREE": "FREE", "STOP_EDGE": "P_EDG", "NEXT_CMD": "NEXT"}


def decode():
    """START / Sr / STOP and bytes, decoded from the SCL/SDA waveforms themselves."""
    scl = [(t / PS, v) for t, v in find("scl_i")]
    sda = [(t / PS, v) for t, v in find("sda_i")]
    ev = sorted([(t, "scl", v) for t, v in scl] + [(t, "sda", v) for t, v in sda])
    out, s_c, s_d, in_x, bits, t_bit7, first = [], 1, 1, False, [], 0, False
    for t, w, v in ev:
        if w == "sda":
            if s_c == 1 and s_d == 1 and v == 0:
                out.append((t, t, "Sr" if in_x else "S")); in_x, bits, first = True, [], True
            elif s_c == 1 and s_d == 0 and v == 1 and in_x:
                out.append((t, t, "P")); in_x = False
            s_d = v
        else:
            if v == 1 and in_x:
                if not bits: t_bit7 = t
                bits.append(s_d)
                if len(bits) == 9:
                    b = int("".join(map(str, bits[:8])), 2)
                    ack = "NACK" if bits[8] else "ACK"
                    txt = (f"{b:02X} = 0x{b >> 1:02X} {'R' if b & 1 else 'W'}  {ack}" if first
                           else f"data {b:02X}  {ack}")
                    out.append((t_bit7 - 300, t + 500, txt)); bits, first = [], False
            s_c = v
    return out


DEC = decode()
FW = [(280, "FW: push 010, 0A5, 23C  (ptr, A5, 3C+STOP)"),
      (42390, "IRQ: clear, push 010, 500, 300  (ptr, RESTART+RD, RD+STOP)"),
      (95380, "<- IRQ, FW reads A5 3C")]

rows_over = [("firmware", FW, "notes"), ("I2C decoded", DEC, "decode"),
             ("SCL", "scl_i", "bit"), ("SDA", "sda_i", "bit"),
             ("  master pulls SDA", "sda_oe_o", "bit"), ("  target pulls SDA", "tgt_sda_low", "bit"),
             ("slot", "u_master.slot", "slot"),
             ("TX FIFO level", "tx_level", "dec"), ("RX FIFO level", "rx_level", "dec"),
             ("intr_o", "intr_o", "bit")]
rows_zoom = [("I2C decoded", DEC, "decode"), ("SCL", "scl_i", "bit"), ("SDA", "sda_i", "bit"),
             ("  master pulls SDA", "sda_oe_o", "bit"), ("  target pulls SDA", "tgt_sda_low", "bit"),
             ("master state", "u_master.state", "state"), ("slot", "u_master.slot", "slot"),
             ("bit_index", "u_master.bit_index", "dec"), ("timer (ramp)", "u_master.timer", "ramp"),
             ("tx_pop", "tx_pop", "bit")]

W, H = 1800, 1100
img = Image.new("RGB", (W, H), "white")
d = ImageDraw.Draw(img)
y = panel(d, 10, W, 0, 96000, rows_over,
          "Overview 0-96 us:  write transaction (S A0 10 A5 3C P), then read transaction (S A0 10 Sr A1 [A5] [3C] P)")
y = panel(d, y, W, 500, 11200, rows_zoom,
          "Zoom 0.5-11.2 us:  START, address byte 0xA0 = 0x50 + W sent MSB first, then the target's ACK on clock 9")
img = img.crop((0, 0, W, y))
img.save(OUT)
print("saved", OUT, img.size)