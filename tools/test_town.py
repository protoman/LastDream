#!/usr/bin/env python3
"""Headless test of the town: enter from the world map, walk, talk to an NPC, read the pages, leave.
   make shots-game && ../temple_of_fate/.venv/bin/python tools/test_town.py"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from emu3f import Emu3F  # noqa: E402

ROM = Path(__file__).resolve().parents[1] / "bin/shot_3f_tbl.bin"
MAPBANK, TOWNBANK = 3, 9
fails = []


def check(name, got, want):
    ok = got == want
    print(("ok   " if ok else "FAIL ") + name + ("" if ok else f"  got {got!r} want {want!r}"))
    if not ok:
        fails.append(name)


def walk(e, direction, steps):
    want = {"up": ("py", -1), "down": ("py", 1), "left": ("px", -1), "right": ("px", 1)}[direction]
    for _ in range(steps):
        before = e[want[0]]
        for _ in range(14):
            e.frame(direction)
            if e[want[0]] != before or e["mapbk"] != MAPBANK and want[0] == "py":
                break
        e.run(8)


def press(e, frames=3):
    """Let the button go, press it for a few frames, let it go again."""
    lines = set(e.run(3))
    for _ in range(frames):
        lines.add(e.frame("fire"))
    lines |= set(e.run(3))
    return lines


e = Emu3F(ROM)
e.run(6)
check("starts in the world map", (e["mapbk"], e["px"], e["py"]), (MAPBANK, 15, 16))
walk(e, "up", 1)
check("one step north is still the world", (e["mapbk"], e["px"], e["py"]), (MAPBANK, 15, 15))
walk(e, "up", 1)                       # (15,14) is the city
check("the city leads into the town", (e["mapbk"], e["px"], e["py"]), (TOWNBANK, 15, 27))
check("entered from the south: just inside the south gate, facing up", (e["px"], e["py"], e["face"]), (15, 27, 1))
check("town frames are 262 lines", set(e.run(10)), {262})
# the first NPC stands 2 tiles north of the start, in view at once: stand at (15,26) facing up
walk(e, "up", 1)
check("at the NPC", (e["px"], e["py"]), (15, 26))
walk(e, "up", 1)
check("the NPC blocks", (e["px"], e["py"], e["face"]), (15, 26, 1))
# ---- talk
lines = press(e)
check("fire starts the talk screen", e["mode"] == 0, False)
check("talking to NPC 0", e["npc"], 0)
lines = set(e.run(20))
check("talk frames are 262 lines", lines, {262})
check("page 1", e["bmsg"], 0)
press(e)
check("page 2", e["bmsg"], 4)
press(e)
check("the last page closes the talk", e["mode"], 0)
check("back in the town", (e["mapbk"], e["px"], e["py"]), (TOWNBANK, 15, 26))
check("map frames after the talk are 262 lines", set(e.run(10)), {262})
press(e)                               # facing the NPC again: a second talk works
check("a second talk starts", e["mode"] != 0 or e["bmsg"] != 0, True)
for _ in range(2):
    press(e)
check("and ends", e["mode"], 0)
# ---- leave
walk(e, "down", 1)
check("at the gate", (e["mapbk"], e["px"], e["py"]), (TOWNBANK, 15, 27))
walk(e, "down", 1)
check("back in the world map", (e["mapbk"], e["px"], e["py"]), (MAPBANK, 15, 15))
check("world frames are 262 lines", set(e.run(10)), {262})
print("all passed" if not fails else f"{len(fails)} failed")
sys.exit(1 if fails else 0)
