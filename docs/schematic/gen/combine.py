"""Merge every page into one draw.io file: top, regs, fifo, filter, master."""
import sys
import xml.etree.ElementTree as ET

out_file, *srcs = sys.argv[1:]
root = ET.Element("mxfile", host="app.diagrams.net", version="24.0.0")
seen = set()
for src in srcs:
    for dg in ET.parse(src).getroot().iter("diagram"):
        assert dg.get("id") not in seen, dg.get("id")
        seen.add(dg.get("id"))
        root.append(dg)
ET.indent(root, space="  ")
ET.ElementTree(root).write(out_file, encoding="utf-8", xml_declaration=False)
print(out_file, "pages:", len(seen))
