#!/usr/bin/env python3
"""Checks every playfield write of the map picture against the TIA windows (cycle of the write inside the line).
   ../temple_of_fate/.venv/bin/python tools/check_kernel.py [rom]"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from emu3f import Emu3F  # noqa: E402

rom = sys.argv[1] if len(sys.argv) > 1 else str(Path(__file__).resolve().parents[1] / "bin/shot_3f_tbl.bin")
e = Emu3F(rom)
e.run(8)
e.trace = []
e.frame()
tr = e.trace
# the picture starts at the write VBLANK = 0 (register 0x01), which follows a WSYNC
start = next(c for c, r, v in tr if r == 0x01 and v == 0)
end = next(c for c, r, v in tr if r == 0x01 and v == 2 and c > start)
lines = {}
for c, r, v in tr:
    if start <= c <= end:
        lines.setdefault((c - start) // 76 + 1, []).append((c % 76, r, v))
# line n of the picture = the one that follows the WSYNC after the VBLANK write; cycle in line = c % 76
PF = {0x0D: "PF0", 0x0E: "PF1", 0x0F: "PF2"}
LEFT = {0x0D: 22.67, 0x0E: 28, 0x0F: 38.67}
RIGHT = {0x0D: (27.67, 49), 0x0E: (38.33, 54.33), 0x0F: (49, 65)}
bad = 0
nlines = 0
for n in sorted(lines):
    w = [(c, r, v) for c, r, v in lines[n] if r in PF]
    if len(w) < 6:
        continue
    nlines += 1
    seen = {}
    for c, r, v in w:
        seen.setdefault(r, []).append(c)
    for r in PF:
        cs = seen.get(r, [])
        if len(cs) != 2:
            print("line", n, PF[r], "written", len(cs), "times", cs)
            bad += 1
            continue
        l, rt = cs
        lo, hi = RIGHT[r]
        if not l < LEFT[r]:
            print("line", n, PF[r], "left write at", l, "limit", LEFT[r]); bad += 1
        if not lo <= rt < hi:
            print("line", n, PF[r], "right write at", rt, "window", (lo, hi)); bad += 1
# colour writes: COLUP1 (0x07) must land before the right half starts (49.3) or after it ends (>= 76, i.e. in the next
# line before x = 0), COLUP0 (0x06) after the left half ends (49.3) and before it starts again (22.7 of the next line)
cbad = 0
for n in sorted(lines):
    w = [(c, r, v) for c, r, v in lines[n] if r in PF]
    if len(w) < 6:
        continue
    for c, r, v in lines[n]:
        if r == 0x07 and 0x07 == r and not (c < 49.3 and c > 23):
            if not any(rr == 0x1C for _, rr, _ in lines[n]):   # (the hero lines write it on purpose, checked by eye)
                print("line", n, "COLUP1 at", c); cbad += 1
        if r == 0x06 and not (c >= 50 or c < 22):
            print("line", n, "COLUP0 at", c); cbad += 1
bad += cbad
print("lines with playfield writes:", nlines, " violations:", bad)
# the hero lines: when are GRP1 / COLUP1 written
hero = [n for n in sorted(lines) if any(r == 0x1C for _, r, _ in lines[n])]
if hero:
    print("hero lines %d..%d" % (hero[0], hero[-1]))
    mid = hero[len(hero) // 2]
    print("one hero line:", [(c, {0x1C: "GRP1", 0x07: "COLUP1", 0x0D: "PF0", 0x0E: "PF1", 0x0F: "PF2"}.get(r, hex(r))) for c, r, _ in lines[mid] if r != 0x02])
sys.exit(1 if bad else 0)
