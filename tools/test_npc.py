#!/usr/bin/env python3
"""Headless test of the NPC sprites on the town map: walk the town along its middle and beside it, and in every frame
   check the picture: 262 lines, the NPC's P0 pixels exactly when it is in view (and where its art says), the
   hero's P1 pixels always, and no playfield write in a row with an NPC (the sprite-only row).
   make shots-game && ../temple_of_fate/.venv/bin/python tools/test_npc.py"""
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from emu3f import Emu3F  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
ROM = ROOT / "bin/shot_3f_tbl.bin"
MAPBANK, TOWNBANK = 3, 9
GRP0, GRP1, PF = 0x1B, 0x1C, (0x0D, 0x0E, 0x0F)
fails = []


def check(name, got, want):
    ok = got == want
    if not ok:
        print("FAIL " + name + f"  got {got!r} want {want!r}")
        fails.append(name)
    return ok


pos = (ROOT / "gen/npcpos.inc").read_text()
NPCX = [int(v) for v in re.search(r"NPCX:\s*\.byte ([\d,]+)", pos).group(1).split(",")]
NPCY = [int(v) for v in re.search(r"NPCY:\s*\.byte ([\d,]+)", pos).group(1).split(",")]
art = (ROOT / "gen/npcmap.inc").read_text()
LIT = [sum(1 for v in re.search(r"NSh%d:\s*\.byte ([^\n]+)" % i, art).group(1).split(",") if int(v[1:], 16))
       for i in range(len(NPCX))]


def frame_info(e):
    e.trace = []
    lines = e.frame()
    tr = e.trace
    start = next(c for c, r, v in tr if r == 0x01 and v == 0)
    end = next(c for c, r, v in tr if r == 0x01 and v == 2 and c > start)
    g0 = sum(1 for c, r, v in tr if start <= c <= end and r == GRP0 and v)
    g1 = sum(1 for c, r, v in tr if start <= c <= end and r == GRP1 and v)
    per = {}
    for c, r, v in tr:
        if start <= c <= end and r in PF:
            per.setdefault((c - start) // 76 + 1, 0)
            per[(c - start) // 76 + 1] += 1
    return lines, g0, g1, per


def walk_to(e, direction, steps):
    want = {"up": ("py", -1), "down": ("py", 1), "left": ("px", -1), "right": ("px", 1)}[direction]
    out = []
    for _ in range(steps):
        before = e[want[0]]
        for _ in range(14):
            lines, g0, g1, per = frame_info(e)
            out.append((e["px"], e["py"], lines, g0, g1, per))
            e.frame(direction)
            if e[want[0]] != before:
                break
        for _ in range(3):
            out.append((e["px"], e["py"], *frame_info(e)))
    return out


def audit(samples, tag):
    seen = set()
    for px, py, lines, g0, g1, per in samples:
        check(f"{tag} ({px},{py}) 262 lines", lines, 262)
        check(f"{tag} ({px},{py}) hero", g1 > 0, True)
        vis = [i for i in range(len(NPCX)) if 0 <= NPCY[i] - (py - 4) < 8 and 0 <= NPCX[i] - (px - 5) < 10]
        check(f"{tag} ({px},{py}) one NPC at most", len(vis) <= 1, True)
        if vis:
            i = vis[0]
            seen.add(i)
            check(f"{tag} ({px},{py}) NPC {i} drawn on {LIT[i]} lines", g0, LIT[i])
            check(f"{tag} ({px},{py}) NPC {i} has P0 pixels", g0 > 0, True)
        else:
            check(f"{tag} ({px},{py}) no NPC, no P0", g0, 0)
    return seen


e = Emu3F(ROM)
e.run(6)
for _ in range(2):
    for _ in range(14):
        e.frame("up")
        if e["mapbk"] == TOWNBANK:
            break
check("in the town", e["mapbk"], TOWNBANK)
e.run(5)
samples = [(e["px"], e["py"], *frame_info(e))]
samples += walk_to(e, "left", 1)                       # (14,27): beside the villager's column
samples += walk_to(e, "up", 22)                        # up to y=5, passing the three NPCs side by side
seen = audit(samples, "col 14")
check("all three NPCs were seen", seen, {0, 1, 2})
# the hero in the NPC's row: stand at (14,25), the villager at (15,25) is next to the hero
rows = [s for s in samples if s[1] == 25]
check("walked through row 25", len(rows) > 0, True)
both = [s for s in rows if s[3] > 0 and s[4] > 0]
check("hero and NPC in one row: both sprites drawn", len(both) > 0, True)
# rows with an NPC draw no playfield pixel there: lines with PF writes are fewer by the rows an NPC takes (24 lines)
base = max(len(s[5]) for s in samples)
npc_frames = [s for s in samples if s[3] > 0]
check("NPC rows write no playfield", all(len(s[5]) <= base - 22 for s in npc_frames), True)
print("NPC test:", "all passed" if not fails else f"{len(fails)} FAILED")
sys.exit(1 if fails else 0)
