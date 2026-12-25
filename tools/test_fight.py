#!/usr/bin/env python3
"""Headless test of the fight (game/fight.asm, game/fightrun.asm) on the 3F build with AUTOSTART.
   make shots-game && ../temple_of_fate/.venv/bin/python tools/test_fight.py"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from emu3f import Emu3F  # noqa: E402

ROM = Path(__file__).resolve().parents[1] / "bin/shot_3f_tbl.bin"
SK = 0x7C00
fails = []

# the same numbers as fight.asm (a second copy on purpose: the test checks the ROM against them)
HP0, HPL = [30, 24, 18, 20], [12, 9, 6, 7]
THR = [20, 60, 120, 200, 300, 420, 560]
EXP_, EGD = [0, 6, 10, 16], [0, 8, 12, 20]
EHP = [0, 12, 20, 30]
EDF = [0, 1, 2, 4]
FORM = [[1, 1, 0, 0], [2, 1, 1, 0], [3, 2, 2, 0]]
MAXL1 = [HP0[i] + HPL[i] for i in range(4)]


def check(name, got, want):
    ok = got == want
    print(("ok   " if ok else "FAIL ") + name + ("" if ok else f"  got {got!r} want {want!r}"))
    if not ok:
        fails.append(name)


def mem(e, off, n):
    return list(e.key.mem[SK + off:SK + off + n])


def arr(e, name, n=4):
    a = e.sym[name] - 0x80
    return list(e.ram[a:a + n])


def put(e, name, vals):
    a = e.sym[name] - 0x80
    for i, v in enumerate(vals):
        e.ram[a + i] = v


def boot(key=None, present=True):
    e = Emu3F(ROM, key=key, present=present)
    e.run(6)
    return e


def start_fight(e, direction="left"):
    """Make the next step an encounter and take it."""
    e["nenc"] = 1
    e["steps"] = 0
    for _ in range(14):
        e.frame(direction)
        if e["mode"] == 1:
            break
    e.run(4)          # the I2C reads of the start are inside these frames
    return e["mode"] == 1


def level_of(xp):
    return 1 + sum(1 for t in THR if xp >= t)


def press(e, n=1):
    for _ in range(n):
        e.frame("fire")
        e.run(2)


# ---- 1. a new game writes the 4 party records
e = boot()
check("new game: party HP in the key", [mem(e, 0x40 + 8 * i, 1)[0] for i in range(4)], MAXL1)
check("new game: rest of the records is 0", [mem(e, 0x41 + 8 * i, 7) for i in range(4)], [[0] * 7] * 4)
check("new game: header written last, still valid", mem(e, 0, 3), [ord("L"), ord("D"), 1])
check("no fight before a step", e["mode"], 0)

# ---- 2. the encounter
check("a step triggers the fight", start_fight(e), True)
check("fight: HP of the party read from the key", arr(e, "fhp"), MAXL1)
check("fight: level 1 everywhere", arr(e, "flv"), [1, 1, 1, 1])
form = e["form"]
check("fight: a formation id 0..2", form in (0, 1, 2), True)
check("fight: enemy HP from the formation", arr(e, "ehp"), [EHP[t] for t in FORM[form]])
check("fight: target is the first enemy, party turn", (e["ft"], e["fs"], e["fa"]), (0, 0, 0))
lines = e.run(30)
check("fight frames are 262 lines", set(lines), {262})

check("fight: enemy types of the formation", arr(e, "ety"), FORM[form])
check("fight: starts with the FIGHT! message", e["bmsg"], 1)
e.run(60)
check("fight: then the prompt (FIRE: ATTACK)", e["bmsg"], 2)
check("fight: no frame overran (background is not red)", e.tia[0x09] != 0x44, True)

# ---- 3. the target cursor: up / down move it between living enemies
alive = [i for i, t in enumerate(FORM[form]) if t]
e.frame("down")
e.run(2)
check("down: next living enemy", e["ft"], alive[1])
e.frame("up")
e.run(2)
check("up: back to the first", e["ft"], alive[0])
e.frame("up")
e.run(2)
check("up from the first: wraps to a living enemy", e["ft"], alive[-1])
e.frame("down")
e.run(2)
check("down again", e["ft"], alive[0])

# ---- 4. an attack on the second enemy
e.frame("down")
e.run(2)
tgt = e["ft"]
before = arr(e, "ehp")
press(e)
after = arr(e, "ehp")
ty = FORM[form][tgt]
dmg = before[tgt] - after[tgt]
lo, hi = max(1, 11 - EDF[ty]), 18 - EDF[ty]       # warrior L1: attack 8 + 3, plus 0..7
check("attack: damage in range", lo <= dmg <= hi or after[tgt] == 0, True)
check("attack: others untouched", [after[i] for i in range(4) if i != tgt], [before[i] for i in range(4) if i != tgt])
check("attack: the turn moved on to member 1", e["fa"], 1)
check("attack: message HIT with the damage", (e["bmsg"], e["bnum"]), (3, dmg if after[tgt] else before[tgt]))

# ---- 5. play the fight to the end
hp_end = None
for i in range(900):
    if e["mode"] == 0:
        break
    if e["fend"] == 0:
        hp_end = arr(e, "fhp")
    e.frame("fire") if i % 4 == 0 and e["fs"] < 2 else e.frame()
check("the fight ends and the map is back", e["mode"], 0)
e.run(10)
rxp = sum(EXP_[t] for t in FORM[form])
rgd = sum(EGD[t] for t in FORM[form])
check("won: gold in the key", mem(e, 0xC0, 3), [rgd & 255, rgd >> 8, 0])
recs = [mem(e, 0x40 + 8 * i, 8) for i in range(4)]
live = [h > 0 for h in hp_end]
check("won: HP in the key", [r[0] for r in recs], [h if h else 1 for h in hp_end])
check("won: XP only for the living", [r[3] | r[4] << 8 for r in recs], [rxp if l else 0 for l in live])
check("won: no fight again at once", (e["mode"], e["steps"] < e["nenc"]), (0, True))
check("won: map frames are 262 lines", set(e.run(10)), {262})

# ---- 6. levels come from the XP
key = bytearray(e.key.mem)
for i, xp in enumerate([20, 560, 19, 60]):
    key[SK + 0x40 + 8 * i + 3] = xp & 255
    key[SK + 0x40 + 8 * i + 4] = xp >> 8
    key[SK + 0x40 + 8 * i] = 50
e2 = boot(key=bytes(key))
start_fight(e2, "left")
check("levels from XP (20, 560, 19, 60)", arr(e2, "flv"), [level_of(x) for x in (20, 560, 19, 60)])
check("levels are 2, 8, 1, 3", arr(e2, "flv"), [2, 8, 1, 3])

# ---- 7. a lost fight writes nothing and starts again from the key
e3 = boot()
before_key = bytes(e3.key.mem)
start_fight(e3, "left")
put(e3, "fhp", [1, 1, 1, 1])
put(e3, "ehp", [200, 200, 200, 200])
for i in range(1500):
    if e3["mode"] == 0 and e3["fend"] == 0 and i > 20:
        break
    e3.frame("fire") if i % 4 == 0 and e3["fs"] < 2 else e3.frame()
check("lost: back on the map", e3["mode"], 0)
e3.run(8)
check("lost: the key is exactly as before the fight", bytes(e3.key.mem), before_key)
check("lost: the game restarted from the key", (e3["px"], e3["py"], e3["prog"]), (15, 16, 0))

# ---- 8. a fallen member stands up with 1 HP and gets no XP
e4 = boot()
start_fight(e4, "left")
put(e4, "fhp", [42, 0, 24, 27])
put(e4, "ehp", [1, 1, 1, 0] if FORM[e4["form"]][2] else [1, 1, 0, 0])
for i in range(900):
    if e4["mode"] == 0:
        break
    e4.frame("fire") if i % 4 == 0 and e4["fs"] < 2 else e4.frame()
e4.run(10)
r = [mem(e4, 0x40 + 8 * i, 8) for i in range(4)]
check("fallen member: 1 HP, no XP", (r[1][0], r[1][3], r[1][4]), (1, 0, 0))
check("living members got XP", [(x[3] | x[4] << 8) > 0 for x in (r[0], r[2], r[3])], [True] * 3)

print("\n%d failed" % len(fails) if fails else "\nall passed")
sys.exit(1 if fails else 0)
