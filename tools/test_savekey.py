#!/usr/bin/env python3
"""Headless test of the SaveKey logic (game/save.asm) on the 3F build with AUTOSTART.
   make shots-game && ../temple_of_fate/.venv/bin/python tools/test_savekey.py"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from emu3f import Emu3F  # noqa: E402

ROM = Path(__file__).resolve().parents[1] / "bin/shot_3f_tbl.bin"
SK = 0x7C00
fails = []


def check(name, got, want):
    ok = got == want
    print(("ok   " if ok else "FAIL ") + name + ("" if ok else f"  got {got!r} want {want!r}"))
    if not ok:
        fails.append(name)


def boot(key=None, present=True):
    e = Emu3F(ROM, key=key, present=present)
    e.run(6)
    return e


def walk(e, direction, steps):
    """One tile per MOVEDELAY+1 frames; the key access of a step is not in play here."""
    want = {"up": ("py", -1), "down": ("py", 1), "left": ("px", -1), "right": ("px", 1)}[direction]
    for _ in range(steps):
        before = e[want[0]]
        for _ in range(12):
            e.frame(direction)
            if e[want[0]] != before:
                break
        e.run(8)


def tap_fire(e):
    e.frame("fire")
    e.run(3)


def mem(e, off, n):
    return bytes(e.key.mem[SK + off:SK + off + n])


# ---- 1. a blank key: a new game is written, header last
e = boot()
check("blank key -> header written", mem(e, 0, 8), bytes([ord("L"), ord("D"), 1, 1, 0, 15, 16, 0]))
check("blank key -> progress 0, play time 0", mem(e, 8, 4), bytes([0, 0, 0, 0]))
check("blank key -> gold 0", mem(e, 0xC0, 3), bytes([0, 0, 0]))
check("blank key -> chest flags 0", mem(e, 0x100, 1), bytes([0]))
check("start position", (e["px"], e["py"], e["prog"]), (15, 16, 0))
lines = e.run(10)
check("plain frames are 262 lines", set(lines), {262})

# ---- 2. walk to the chest (15,14) and open it
walk(e, "up", 2)
check("walked up to the chest", (e["px"], e["py"]), (15, 14))
tap_fire(e)
check("chest: 10 gold", mem(e, 0xC0, 3), bytes([10, 0, 0]))
check("chest: flag set", mem(e, 0x100, 1), bytes([1]))
check("chest: progress 1 in the key", mem(e, 11, 1), bytes([1]))
check("chest: progress 1 in RAM", e["prog"], 1)
tap_fire(e)
check("second press: no second reward", (mem(e, 0xC0, 3), e["prog"], mem(e, 11, 1)), (bytes([10, 0, 0]), 1, bytes([1])))

# ---- 3. save the position elsewhere
walk(e, "down", 1)
check("walked down", (e["px"], e["py"]), (15, 15))
tap_fire(e)
check("save point: position in the key", mem(e, 5, 2), bytes([15, 15]))
check("play frames after saving are 262 lines", set(e.run(10)), {262})

# ---- 4. power off, power on: the same key
key = bytes(e.key.mem)
e2 = boot(key=key)
check("reload: position", (e2["px"], e2["py"]), (15, 15))
check("reload: progress", e2["prog"], 1)
check("reload: the key was not rewritten as a new game", mem(e2, 5, 2), bytes([15, 15]))
walk(e2, "up", 1)
tap_fire(e2)
check("reload: the opened chest stays open (no new gold)", (mem(e2, 0xC0, 3), e2["prog"]), (bytes([10, 0, 0]), 1))

# ---- 5. a wrong version is a new game
bad = bytearray(key)
bad[SK + 2] = 9
e3 = boot(key=bytes(bad))
check("wrong version -> new game", (e3["px"], e3["py"], e3["prog"]), (15, 16, 0))

# ---- 6. no SaveKey: the red screen, forever
e4 = Emu3F(ROM, present=False)
lines = e4.run(12)
check("no key: red background (COLUBK)", e4.tia[0x09], 0x44)
check("no key: still a 262 line frame", set(lines[3:]), {262})
check("no key: the game never started", e4["px"], 0)

print("\n%d failed" % len(fails) if fails else "\nall passed")
sys.exit(1 if fails else 0)
