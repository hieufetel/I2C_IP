"""Tiny schematic library: draw.io XML in the I2C_FIFO_7 / I2C_FILTER_1 style,
plus a Pillow preview rendered from the same geometry."""
import html
import re
from xml.sax.saxutils import quoteattr
from PIL import Image, ImageDraw, ImageFont

CW = 0.6                      # Courier New advance per px of font size
STUB = 16                     # pin stub length outside a block
FONT = r"C:\Windows\Fonts\cour.ttf"
FONTB = r"C:\Windows\Fonts\courbd.ttf"

TXT = ("text;html=1;whiteSpace=nowrap;align={a};verticalAlign=middle;spacing=0;spacingTop=0;"
       "spacingBottom=0;spacingLeft=0;spacingRight=0;fontFamily=Courier New;fontSize={s};"
       "fontStyle={b};fontColor={c};strokeColor=none;fillColor=none;")
PORT = ("shape=offPageConnector;whiteSpace=wrap;html=1;direction=east;fillColor=#ffffff;"
        "strokeColor=#000000;strokeWidth=1.5;fontFamily=Courier New;fontSize=11;fontStyle=1;fontColor=#000000;")
WIRE = "edgeStyle=none;html=1;rounded=0;endArrow=none;startArrow=none;strokeColor=#000000;strokeWidth={w};{d}"
RECT = "rounded=0;whiteSpace=wrap;html=1;fillColor={f};strokeColor={s};strokeWidth={w};{d}"
DELAY = "shape=delay;whiteSpace=wrap;html=1;fillColor=#ffffff;strokeColor=#000000;strokeWidth=1.5;"
ORS = "shape=or;whiteSpace=wrap;html=1;fillColor=#ffffff;strokeColor=#000000;strokeWidth=1.5;"
MUX = ("shape=trapezoid;perimeter=trapezoidPerimeter;whiteSpace=wrap;html=1;fixedSize=1;size={k};"
       "direction=south;fillColor=#ffffff;strokeColor=#000000;strokeWidth=1.5;")
TRI = "triangle;whiteSpace=wrap;html=1;fillColor=none;strokeColor=#000000;strokeWidth=1;"
BUB = "ellipse;whiteSpace=wrap;html=1;aspect=fixed;fillColor=#ffffff;strokeColor=#000000;strokeWidth=1;"
DOT = "ellipse;whiteSpace=wrap;html=1;aspect=fixed;fillColor=#000000;strokeColor=#000000;"
INVS = "triangle;whiteSpace=wrap;html=1;fillColor=#ffffff;strokeColor=#000000;strokeWidth=1.5;"
STATE = ("ellipse;whiteSpace=wrap;html=1;fillColor=#ffffff;strokeColor=#000000;strokeWidth={sw};"
         "fontFamily=Courier New;fontSize=11;fontStyle=1;fontColor=#000000;")
ARROW = ("edgeStyle=none;html=1;rounded=0;endArrow=block;endFill=1;endSize=7;startArrow=none;"
         "strokeColor=#000000;strokeWidth=1.2;")
NOTE = ("text;html=1;whiteSpace=wrap;align=left;verticalAlign=top;spacing=6;fontFamily=Courier New;"
        "fontSize=10;fontStyle=0;fontColor=#000000;strokeColor=#000000;fillColor=#ffffff;dashed=1;")


def _keep_spaces(s):
    """html=1 labels collapse runs of spaces; keep column alignment with &nbsp;.
    Lines never rely on word wrap here, so every space can be non-breaking."""
    return s.replace(" ", "&nbsp;")

def tw(s, size=10):
    return len(s) * size * CW


class Page:
    def __init__(self, name, title, w, h):
        self.name, self.w, self.h = name, w, h
        self.items = []
        self.n = 0
        self.text(w / 2, 18, title, size=14, bold=True, align="center")

    # ------------------------------------------------------------ raw cells
    def _v(self, kind, style, x, y, w, h, value="", **kw):
        self.n += 1
        self.items.append(dict(t="v", id=f"c{self.n}", kind=kind, style=style,
                               x=x, y=y, w=w, h=h, value=value, **kw))

    def wire(self, pts, bus=False, dashed=False):
        """Orthogonal polyline through pts. bus=True draws a thick multi-bit net."""
        pts = [(float(a), float(b)) for a, b in pts]
        self.n += 1
        self.items.append(dict(t="e", id=f"c{self.n}", pts=pts, bus=bus, dashed=dashed,
                               style=WIRE.format(w=2 if bus else 1, d="dashed=1;" if dashed else "")))

    # ------------------------------------------------------------ annotations
    def text(self, x, y, s, size=10, bold=False, align="left", italic=False, color="#000000"):
        """(x, y): left/center/right anchor at the vertical middle of the text."""
        w = tw(s, size) + 4
        h = size + 4
        x0 = {"left": x, "center": x - w / 2, "right": x - w}[align]
        style = TXT.format(a=align, s=size, b=(1 if bold else 0) | (2 if italic else 0), c=color)
        self._v("text", style, x0, y - h / 2, w, h, s, size=size, bold=bold, align=align, color=color)

    def net(self, x, y, s, align="left", size=9):
        """Net label sitting just above a horizontal wire at height y."""
        self.text(x, y - 7, s, size=size, align=align)

    def note(self, x, y, w, lines):
        h = 14 * len(lines) + 12
        self._v("note", NOTE, x, y, w, h, "<br>".join(html.escape(l) for l in lines), lines=lines)

    def frame(self, x, y, w, h, label=None):
        """Dashed grouping box with an italic caption, as in I2C_FILTER_1."""
        self._v("rect", RECT.format(f="none", s="#666666", w=1, d="dashed=1;"), x, y, w, h, dashed=True)
        if label:
            self.text(x + 6, y + 9, label, size=9, italic=True, color="#333333")

    def dot(self, x, y):
        self._v("dot", DOT, x - 3, y - 3, 6, 6)

    def bubble(self, x, y):
        """8 px inversion bubble centred at (x, y)."""
        self._v("bubble", BUB, x - 4, y - 4, 8, 8)

    # ------------------------------------------------------------ ports
    def port(self, x, y, label, w=None):
        """Off-page connector, left edge x, centred on y. Returns (left, right) wire points."""
        w = w or max(70, tw(label, 11) + 26)
        self._v("port", PORT, x, y - 12, w, 24, label)
        return (x, y), (x + w, y)

    # ------------------------------------------------------------ logic
    def gate(self, kind, x, y, n, inv=(), out_inv=False, w=50, pitch=20, h=None):
        """AND ('and') or OR ('or') gate, top-left (x, y). inv: input indexes with bubbles.
        Returns dict(i=[input points], o=output point)."""
        h = h or max(40, pitch * n)
        w = max(w, h / 2 + 16)                      # keep the D shape for tall gates
        if kind == "and":
            self._v("and", DELAY, x, y, w, h)
            self.text(x + 16, y + h / 2, "&", size=11, bold=True, align="center")
        else:
            self._v("or", ORS, x, y, w, h)
        ins = []
        for k in range(n):
            yy = y + h / 2 + (k - (n - 1) / 2) * pitch
            u = (yy - y) / h
            xin = x + (0.5 * w * u * (1 - u) if kind == "or" else 0)
            if k in inv:
                self.bubble(xin - 4, yy)
                ins.append((xin - 8, yy))
            else:
                ins.append((xin, yy))
        if kind == "or" and not inv:
            pass
        # extend OR inputs from the bounding box edge into the curved back
        if kind == "or":
            fixed = []
            for k, (px, py) in enumerate(ins):
                if k in inv:
                    fixed.append((px, py))
                else:
                    if px > x:
                        self.wire([(x, py), (px, py)])
                    fixed.append((x, py))
            ins = fixed
        o = (x + w, y + h / 2)
        if out_inv:
            self.bubble(x + w + 4, y + h / 2)
            o = (x + w + 8, y + h / 2)
        return dict(i=ins, o=o, x=x, y=y, w=w, h=h)

    def mux(self, x, y, labels, w=40, pitch=26, k=10, sel_label=None):
        """Trapezoid mux, inputs on the left. Returns dict(i, o, s)."""
        n = len(labels)
        h = pitch * n + 2 * k
        self._v("mux", MUX.format(k=k), x, y, w, h, k=k)
        ins = []
        for idx, lab in enumerate(labels):
            yy = y + k + pitch * (idx + 0.5)
            ins.append((x, yy))
            self.text(x + 3, yy, str(lab), size=8)
        s = (x + w / 2, y + h - k / 2)
        if sel_label:
            self.text(x + w / 2 + 6, y + h + 2, sel_label, size=8)
        return dict(i=ins, o=(x + w, y + h / 2), s=s, x=x, y=y, w=w, h=h)

    def op(self, x, y, label, w=56, h=44, n=2, size=12):
        """Operator box (comparator, adder, shifter). Inputs left, output right."""
        self._v("rect", RECT.format(f="#ffffff", s="#000000", w=1.5, d=""), x, y, w, h)
        self.text(x + w / 2, y + h / 2, label, size=size, bold=True, align="center")
        ins = [(x, y + h * (k + 1) / (n + 1)) for k in range(n)]
        return dict(i=ins, o=(x + w, y + h / 2), x=x, y=y, w=w, h=h)

    def dff(self, x, y, name, w=90, en=False, rst="R", rval=None, d="D"):
        """D flip-flop with optional enable, async reset (R) or set (S)."""
        h = 70 if en else 56
        self._v("rect", RECT.format(f="#ffffff", s="#000000", w=1.5, d=""), x, y, w, h)
        self.text(x + w / 2, y - 9, name, size=10, bold=True, align="center")
        p = {}
        p["d"] = (x, y + 16)
        self.text(x + 4, y + 16, d, size=10)
        if en:
            p["en"] = (x, y + 34)
            self.text(x + 4, y + 34, "EN", size=10)
        p["q"] = (x + w, y + 16)
        self.text(x + w - 4, y + 16, "Q", size=10, align="right")
        cy = y + h - 12
        self._v("tri", TRI, x, cy - 6, 9, 12)
        p["clk"] = (x, cy)
        if rst:
            self.text(x + w / 2, y + h - 8, rst, size=9, align="center")
            self.bubble(x + w / 2, y + h + 4)
            p["r"] = (x + w / 2, y + h + 8)
        if rval is not None:
            self.text(x + w - 4, y + (40 if en else 34), rval, size=8, align="right", color="#333333")
        p.update(x=x, y=y, w=w, h=h)
        return p

    def clkrst(self, f, clk="pclk", rst="presetn", stub=22):
        """Clock and reset stubs with net labels, as in the reference sheets."""
        cx, cy = f["clk"]
        self.wire([(cx - stub, cy), (cx, cy)])
        self.text(cx - stub - 2, cy, clk, size=9, align="right")
        if "r" in f and rst:
            rx, ry = f["r"]
            self.wire([(rx, ry), (rx, ry + 10)])
            self.text(rx, ry + 17, rst, size=9, align="center")

    def block(self, x, y, w, h, title, left=(), right=(), top=(), bottom=(), sub=None):
        """Module instance. Pin lists hold (name, offset[, bus]) with the offset measured
        from the box top (left/right) or box left (top/bottom). Returns name -> pin end."""
        self._v("rect", RECT.format(f="#ffffff", s="#000000", w=1.5, d=""), x, y, w, h)
        if title:                                   # instance name inside the box, on top
            self.text(x + w / 2, y + 14, title, size=12, bold=True, align="center")
        if sub:
            self.text(x + w / 2, y + 30, sub, size=9, align="center")
        pins = {}

        def bus_of(p):
            return len(p) > 2 and p[2]
        for p in left:
            yy = y + p[1]
            self.wire([(x - STUB, yy), (x, yy)], bus=bus_of(p))
            self._pinname(x + 5, yy, p[0], "left")
            pins[p[0]] = (x - STUB, yy)
        for p in right:
            yy = y + p[1]
            self.wire([(x + w, yy), (x + w + STUB, yy)], bus=bus_of(p))
            self._pinname(x + w - 5, yy, p[0], "right")
            pins[p[0]] = (x + w + STUB, yy)
        for p in top:
            xx = x + p[1]
            self.wire([(xx, y - STUB), (xx, y)], bus=bus_of(p))
            self.text(xx, y + 9, p[0], size=9, align="center")
            pins[p[0]] = (xx, y - STUB)
        for p in bottom:
            xx = x + p[1]
            self.wire([(xx, y + h), (xx, y + h + STUB)], bus=bus_of(p))
            self.text(xx, y + h - 19, p[0], size=9, align="center")
            if p[0] == "pclk":                      # clock marker on the box edge
                self._v("tri", TRI.replace("triangle;", "triangle;direction=north;"),
                        xx - 6, y + h - 9, 12, 9, rot="north")
            pins[p[0]] = (xx, y + h + STUB)
        return pins

    def _pinname(self, x, y, s, align):
        self.text(x, y, s, size=10, align=align)

    def gnd_label(self, pt, s, side="below"):
        """Net-label tail for a block pin: short continuation + name."""
        x, y = pt
        if side == "below":
            self.wire([(x, y), (x, y + 8)])
            self.text(x, y + 15, s, size=9, align="center")

    # ------------------------------------------------------------ extra symbols
    def inverter(self, x, y, w=28, h=24):
        """NOT gate, input at (x, y). Returns dict(i, o)."""
        self._v("inv", INVS, x, y - h / 2, w, h)
        self.bubble(x + w + 4, y)
        return dict(i=(x, y), o=(x + w + 8, y))

    def state(self, cx, cy, name, w=150, h=46, reset=False):
        """FSM state bubble centred on (cx, cy)."""
        style = STATE.format(sw=3 if reset else 1.5)
        self._v("state", style, cx - w / 2, cy - h / 2, w, h, name, reset=reset)
        return dict(l=(cx - w / 2, cy), r=(cx + w / 2, cy), t=(cx, cy - h / 2), b=(cx, cy + h / 2),
                    cx=cx, cy=cy, w=w, h=h)

    def arrow(self, pts, dashed=False):
        """Directed edge for state diagrams (arrowhead at the last point)."""
        pts = [(float(a), float(b)) for a, b in pts]
        self.n += 1
        self.items.append(dict(t="e", id=f"c{self.n}", pts=pts, bus=False, dashed=dashed, arrow=True,
                               style=ARROW + ("dashed=1;" if dashed else "")))

    def cone(self, x, y, ins, out=None, inv=(), kind="and", L=120, Lo=100, port=False, bus_out=False,
             jog=14, pitch=18):
        """One gate plus its input stubs. ins: net name (labelled stub) or ('@', point) to wire
        straight from another gate's output. out: output net label, port name or None."""
        g = self.gate(kind, x, y, len(ins), inv=inv, pitch=pitch)
        for pt, src in zip(g["i"], ins):
            if isinstance(src, tuple):
                sx, sy = src[1]
                jx = src[2] if len(src) > 2 else pt[0] - jog
                self.wire([(sx, sy), (jx, sy), (jx, pt[1]), pt] if sy != pt[1] else [(sx, sy), pt])
            else:
                self.lin(pt, src, L=L - (x - pt[0]))
        if out:
            if port:
                self.pout(g["o"], out, L=16, bus=bus_out)
            else:
                self.lout(g["o"], out, L=Lo, bus=bus_out)
        return g

    # ------------------------------------------------------------ net-label stubs
    def lin(self, pt, name, L=90, bus=None):
        """Input stub: labelled wire ending at pt (a gate/flop/mux input)."""
        x, y = pt
        bus = (":" in name) if bus is None else bus
        self.wire([(x - L, y), (x, y)], bus=bus)
        self.net(x - L, y, name)

    def lout(self, pt, name, L=90, bus=None):
        """Output stub: labelled wire leaving pt."""
        x, y = pt
        bus = (":" in name) if bus is None else bus
        self.wire([(x, y), (x + L, y)], bus=bus)
        self.net(x + 6, y, name)

    def pout(self, pt, name, L=24, bus=None):
        """Wire from pt to an output port."""
        x, y = pt
        bus = (":" in name) if bus is None else bus
        self.wire([(x, y), (x + L, y)], bus=bus)
        self.port(x + L, y, name)

    def pin(self, pt, name, L=24, bus=None):
        """Input port whose tip lands L px left of pt, wired to pt."""
        x, y = pt
        bus = (":" in name) if bus is None else bus
        w = max(70, tw(name, 11) + 26)
        self.port(x - L - w, y, name, w=w)
        self.wire([(x - L, y), (x, y)], bus=bus)

    def concat(self, x, y, names, pitch=20, w=34, label="{ }"):
        """Concatenation block; first name is the MSB (top)."""
        h = pitch * len(names) + 10
        self._v("rect", RECT.format(f="#ffffff", s="#000000", w=1.5, d=""), x, y, w, h)
        self.text(x + w / 2, y + h / 2, label, size=10, bold=True, align="center")
        ins = [(x, y + 5 + pitch * (k + 0.5)) for k in range(len(names))]
        return dict(i=ins, o=(x + w, y + h / 2), x=x, y=y, w=w, h=h)

    # ------------------------------------------------------------ output
    def xml(self):
        out = [f'  <diagram id="{self.name}" name="{self.name}">',
               f'    <mxGraphModel dx="1580" dy="920" grid="1" gridSize="10" guides="1" tooltips="1" '
               f'connect="1" arrows="1" fold="1" page="1" pageScale="1" pageWidth="{int(self.w)}" '
               f'pageHeight="{int(self.h)}" background="#ffffff" math="0" shadow="0">',
               "      <root>", '        <mxCell id="0"/>', '        <mxCell id="1" parent="0"/>']
        for it in self.items:
            if it["t"] == "v":
                if it["kind"] == "note":
                    val = "<br>".join(_keep_spaces(html.escape(l, quote=False)) for l in it["lines"])
                else:
                    val = _keep_spaces(html.escape(it["value"], quote=False))
                style = it["style"]
                out.append(f'        <mxCell id="{it["id"]}" value={quoteattr(val)} style="{style}" '
                           f'vertex="1" parent="1"><mxGeometry x="{it["x"]:g}" y="{it["y"]:g}" '
                           f'width="{it["w"]:g}" height="{it["h"]:g}" as="geometry"/></mxCell>')
            else:
                p = it["pts"]
                mid = "".join(f'<mxPoint x="{a:g}" y="{b:g}"/>' for a, b in p[1:-1])
                arr = f'<Array as="points">{mid}</Array>' if mid else ""
                out.append(f'        <mxCell id="{it["id"]}" style="{it["style"]}" edge="1" parent="1">'
                           f'<mxGeometry relative="1" as="geometry">'
                           f'<mxPoint x="{p[0][0]:g}" y="{p[0][1]:g}" as="sourcePoint"/>'
                           f'<mxPoint x="{p[-1][0]:g}" y="{p[-1][1]:g}" as="targetPoint"/>{arr}'
                           f'</mxGeometry></mxCell>')
        out += ["      </root>", "    </mxGraphModel>", "  </diagram>"]
        return "\n".join(out)

    def png(self, path, scale=1.0):
        S = scale
        img = Image.new("RGB", (int(self.w * S), int(self.h * S)), "white")
        d = ImageDraw.Draw(img)
        fonts = {}

        def font(size, bold):
            key = (size, bold)
            if key not in fonts:
                fonts[key] = ImageFont.truetype(FONTB if bold else FONT, max(6, int(round(size * S))))
            return fonts[key]
        for it in self.items:
            if it["t"] == "e":
                pts = [(a * S, b * S) for a, b in it["pts"]]
                width = max(1, int(round((2 if it["bus"] else 1) * S)))
                if it["dashed"]:
                    for (a, b), (c, e) in zip(pts, pts[1:]):
                        L = max(abs(c - a), abs(e - b))
                        steps = int(L // (6 * S)) or 1
                        for k in range(0, steps, 2):
                            t0, t1 = k / steps, min(1, (k + 1) / steps)
                            d.line([(a + (c - a) * t0, b + (e - b) * t0), (a + (c - a) * t1, b + (e - b) * t1)],
                                   fill="black", width=width)
                else:
                    d.line(pts, fill="black", width=width, joint="curve")
                if it.get("arrow"):
                    (a, b), (c, e) = pts[-2], pts[-1]
                    L = max(1e-6, ((c - a) ** 2 + (e - b) ** 2) ** 0.5)
                    ux, uy = (c - a) / L, (e - b) / L
                    s = 9 * S
                    d.polygon([(c, e), (c - ux * s - uy * s * 0.45, e - uy * s + ux * s * 0.45),
                               (c - ux * s + uy * s * 0.45, e - uy * s - ux * s * 0.45)], fill="black")
                continue
            x, y, w, h = it["x"] * S, it["y"] * S, it["w"] * S, it["h"] * S
            k = it["kind"]
            if k == "text":
                f = font(it["size"], it["bold"])
                ax = {"left": x + 2 * S, "center": x + w / 2, "right": x + w - 2 * S}[it["align"]]
                anchor = {"left": "lm", "center": "mm", "right": "rm"}[it["align"]]
                d.text((ax, y + h / 2), it["value"], font=f, fill=it["color"], anchor=anchor)
            elif k == "note":
                d.rectangle([x, y, x + w, y + h], outline="black", width=1)
                for i, line in enumerate(it["lines"]):
                    d.text((x + 6 * S, y + 6 * S + i * 14 * S), line, font=font(10, False), fill="black")
            elif k == "port":
                s = h / 2
                d.polygon([(x, y), (x + w - s, y), (x + w, y + h / 2), (x + w - s, y + h), (x, y + h)],
                          outline="black", fill="white", width=max(1, int(1.5 * S)))
                d.text((x + (w - s) / 2 + 2 * S, y + h / 2), it["value"], font=font(11, True),
                       fill="black", anchor="mm")
            elif k == "rect":
                if it.get("dashed"):
                    for (a, b, c, e) in [(x, y, x + w, y), (x + w, y, x + w, y + h), (x, y + h, x + w, y + h),
                                         (x, y, x, y + h)]:
                        L = max(abs(c - a), abs(e - b))
                        steps = int(L // (5 * S)) or 1
                        for j in range(0, steps, 2):
                            t0, t1 = j / steps, min(1, (j + 1) / steps)
                            d.line([(a + (c - a) * t0, b + (e - b) * t0), (a + (c - a) * t1, b + (e - b) * t1)],
                                   fill="#666666", width=1)
                else:
                    d.rectangle([x, y, x + w, y + h], outline="black", fill="white", width=max(1, int(1.5 * S)))
            elif k == "and":
                r = h / 2
                d.rectangle([x, y, x + w - r, y + h], fill="white")
                d.pieslice([x + w - 2 * r, y, x + w, y + h], -90, 90, fill="white")
                lw = max(1, int(1.5 * S))
                d.line([(x + w - r, y), (x, y), (x, y + h), (x + w - r, y + h)], fill="black", width=lw)
                d.arc([x + w - 2 * r, y, x + w, y + h], -90, 90, fill="black", width=lw)
            elif k == "or":
                lw = max(1, int(1.5 * S))
                pts = []
                N = 24
                for i in range(N + 1):       # (0,0) -> (w, h/2) via ctrl (w, 0)
                    t = i / N
                    pts.append((2 * (1 - t) * t * w + t * t * w, 2 * (1 - t) * t * 0 + t * t * h / 2))
                for i in range(1, N + 1):    # (w, h/2) -> (0, h) via ctrl (w, h)
                    t = i / N
                    pts.append(((1 - t) ** 2 * w + 2 * (1 - t) * t * w, (1 - t) ** 2 * h / 2 + 2 * (1 - t) * t * h + t * t * h))
                for i in range(1, N + 1):    # (0, h) -> (0, 0) via ctrl (w/4, h/2)
                    t = i / N
                    pts.append((2 * (1 - t) * t * w / 4, (1 - t) ** 2 * h + 2 * (1 - t) * t * h / 2))
                poly = [(x + a, y + b) for a, b in pts]
                d.polygon(poly, fill="white")
                d.line(poly + [poly[0]], fill="black", width=lw)
            elif k == "mux":
                kk = it["k"] * S
                d.polygon([(x, y), (x + w, y + kk), (x + w, y + h - kk), (x, y + h)], outline="black",
                          fill="white", width=max(1, int(1.5 * S)))
            elif k == "tri":
                if it.get("rot") == "north":
                    d.polygon([(x, y + h), (x + w / 2, y), (x + w, y + h)], outline="black")
                else:
                    d.polygon([(x, y), (x + w, y + h / 2), (x, y + h)], outline="black")
            elif k == "inv":
                d.polygon([(x, y), (x + w, y + h / 2), (x, y + h)], outline="black", fill="white",
                          width=max(1, int(1.5 * S)))
            elif k == "state":
                d.ellipse([x, y, x + w, y + h], outline="black", fill="white",
                          width=max(1, int((3 if it["reset"] else 1.5) * S)))
                d.text((x + w / 2, y + h / 2), it["value"], font=font(11, True), fill="black", anchor="mm")
            elif k == "bubble":
                d.ellipse([x, y, x + w, y + h], outline="black", fill="white", width=1)
            elif k == "dot":
                d.ellipse([x, y, x + w, y + h], fill="black")
        img.save(path)


def write_drawio(path, pages):
    body = "\n".join(p.xml() for p in pages)
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write('<mxfile host="app.diagrams.net" version="24.0.0">\n' + body + "\n</mxfile>\n")
