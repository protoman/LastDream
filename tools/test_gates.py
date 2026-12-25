#!/usr/bin/env python3
"""Headless test of the four gates of the town: entering the city from a side puts the hero just inside the gate of that
   side, and holding the stick the same way keeps it going into the town (no loop); walking out of any gate leads to the
   world tile outside the city on that side, and holding the stick on keeps the hero walking away from the city.
   make shots-game && ../temple_of_fate/.venv/bin/python tools/test_gates.py"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from emu3f import Emu3F  # noqa: E402

ROM = Path(__file__).resolve().parents[1] / "bin/shot_3f_tbl.bin"
MAPBANK, TOWNBANK = 3, 9
CITY = (15, 13)                      # top-left of the 2x2 city
fails = []


def check(name, got, want):
    ok = got == want
    print(("ok   " if ok else "FAIL ") + name + ("" if ok else f"  got {got!r} want {want!r}"))
    if not ok:
        fails.append(name)


def hold(e, direction, frames):
    for _ in range(frames):
        e.frame(direction)


def start_at(x, y):
    e = Emu3F(ROM)
    e.run(6)
    e["px"], e["py"] = x, y
    e["mvd"] = 0
    e.run(4)
    return e


# (name, start tile, direction held, arrival inside the town, the gate to walk back out of, world tile after leaving)
CASES = [
    ("from the south", (15, 16), "up", (15, 27, 1), "down", (15, 15)),
    ("from the north", (15, 11), "down", (15, 4, 0), "up", (15, 12)),
    ("from the east", (18, 13), "left", (26, 15, 2), "right", (17, 13)),
    ("from the west", (13, 13), "right", (5, 15, 3), "left", (14, 13)),
]
for name, start, d, arrive, back, outside in CASES:
    e = start_at(*start)
    check(f"{name}: starts in the world", (e["mapbk"], e["px"], e["py"]), (MAPBANK, *start))
    # hold the stick until the hero is in the town
    for _ in range(80):
        e.frame(d)
        if e["mapbk"] == TOWNBANK:
            break
    check(f"{name}: in the town, at the gate of that side", (e["px"], e["py"], e["face"]), arrive)
    # keep holding: the hero walks on into the town, it does not walk out again
    hold(e, d, 60)
    check(f"{name}: holding on keeps it in the town", e["mapbk"], TOWNBANK)
    moved = (e["px"], e["py"]) != arrive[:2]
    check(f"{name}: and it moved away from the gate", moved, True)
    # walk back out through the same side's gate (hold the opposite way)
    for _ in range(400):
        e.frame(back)
        if e["mapbk"] == MAPBANK:
            break
    check(f"{name}: out of the gate", e["mapbk"], MAPBANK)
    check(f"{name}: outside the city on that side", (e["px"], e["py"]), outside)
    # keep holding: it walks away from the city (no loop)
    hold(e, back, 60)
    check(f"{name}: holding on keeps it out", e["mapbk"], MAPBANK)
print("gates test:", "all passed" if not fails else f"{len(fails)} FAILED")
sys.exit(1 if fails else 0)
