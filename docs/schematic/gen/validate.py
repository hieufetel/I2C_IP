"""Check generated draw.io files: XML parses, ids unique, geometry inside the page,
no label overlaps another label, and every RTL port of the module appears on its sheets."""
import html
import re
import sys
import xml.etree.ElementTree as ET

OUT = sys.argv[1]
RTL = sys.argv[2]
FILES = {"I2C_TOP.xml": "i2c_top.sv", "I2C_REGS.xml": "i2c_regs.sv", "I2C_MASTER.xml": "i2c_master.sv"}


def ports(sv):
    src = open(sv, encoding="utf-8").read()
    head = src[src.index("("):src.index(");")]
    names = []
    for line in head.splitlines():
        line = re.sub(r"//.*", "", line)
        m = re.match(r"\s*(input|output)\s+(logic\s*)?(\[[^\]]+\]\s*)?(.*)", line)
        if m:
            names += [n.strip() for n in m.group(4).split(",") if n.strip()]
    return names


def plain(v):
    return html.unescape(html.unescape(v or "")).replace("\xa0", " ")


bad = 0
for fn, sv in FILES.items():
    root = ET.parse(f"{OUT}/{fn}").getroot()
    words = set()
    for dg in root.iter("diagram"):
        model = dg.find("mxGraphModel")
        W, H = float(model.get("pageWidth")), float(model.get("pageHeight"))
        cells = list(model.iter("mxCell"))
        ids = [c.get("id") for c in cells]
        dup = len(ids) - len(set(ids))
        out_of_page, texts = 0, []
        nv = ne = 0
        for c in cells:
            g = c.find("mxGeometry")
            if c.get("vertex") == "1":
                nv += 1
                x, y, w, h = (float(g.get(k)) for k in ("x", "y", "width", "height"))
                if x < 0 or y < 0 or x + w > W + 1 or y + h > H + 1:
                    out_of_page += 1
                    print(f"  out of page: {dg.get('name')} {plain(c.get('value'))[:40]!r} {x},{y},{w},{h}")
                v = plain(c.get("value"))
                words.update(re.findall(r"[A-Za-z_][A-Za-z0-9_]*", v))
                if "text;" in c.get("style", "") and v.strip():
                    texts.append((x, y + 2, x + w - 4, y + h - 2, v))
            elif c.get("edge") == "1":
                ne += 1
                pts = [g.find("mxPoint[@as='sourcePoint']"), g.find("mxPoint[@as='targetPoint']")]
                arr = g.find("Array")
                if arr is not None:
                    pts += list(arr)
                for p in pts:
                    if p is None:
                        print("  edge without endpoints", c.get("id"))
                        bad += 1
                        continue
                    px, py = float(p.get("x")), float(p.get("y"))
                    if not (0 <= px <= W and 0 <= py <= H):
                        out_of_page += 1
        overlaps = []
        for i in range(len(texts)):
            for j in range(i + 1, len(texts)):
                a, b = texts[i], texts[j]
                if a[0] < b[2] and b[0] < a[2] and a[1] < b[3] and b[1] < a[3]:
                    overlaps.append((a[4], b[4]))
        print(f"{fn:15s} {dg.get('name'):12s} page {W:.0f}x{H:.0f}  vertices {nv:4d}  edges {ne:4d}  "
              f"dup ids {dup}  outside {out_of_page}  label overlaps {len(overlaps)}")
        for a, b in overlaps:
            print(f"    overlap: {a[:40]!r} <> {b[:40]!r}")
        bad += dup + out_of_page + len(overlaps)
    missing = [p for p in ports(f"{RTL}/{sv}") if p not in words]
    print(f"{fn:15s} RTL ports {len(ports(f'{RTL}/{sv}'))}, missing on sheet: {missing or 'none'}")
    bad += len(missing)
print("RESULT:", "clean" if bad == 0 else f"{bad} problem(s)")
