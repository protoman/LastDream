#!/usr/bin/env python3
"""Battle art for game/: sprites (8 x 10 art lines, drawn twice as tall, one colour per art line) and the 3x5 font as
blocks of two characters (5 bytes: one byte per scanline, bottom row first), the way temple_of_fate does text.
Writes gen/art.inc (data for the art ROM bank) and gen/art_ids.inc (equates for the code).
   python3 tools/mkart.py gen"""
import sys
from pathlib import Path

FONT = {
    " ": "... ... ... ... ...", "A": ".X. X.X XXX X.X X.X", "B": "XX. X.X XX. X.X XX.",
    "C": ".XX X.. X.. X.. .XX", "D": "XX. X.X X.X X.X XX.", "E": "XXX X.. XX. X.. XXX",
    "F": "XXX X.. XX. X.. X..", "G": ".XX X.. X.X X.X .XX", "H": "X.X X.X XXX X.X X.X",
    "I": "XXX .X. .X. .X. XXX", "J": "..X ..X ..X X.X .X.", "K": "X.X X.X XX. X.X X.X",
    "L": "X.. X.. X.. X.. XXX", "M": "X.X XXX XXX X.X X.X", "N": "XX. X.X X.X X.X X.X",
    "O": ".X. X.X X.X X.X .X.", "P": "XX. X.X XX. X.. X..", "Q": ".X. X.X X.X XXX .XX",
    "R": "XX. X.X XX. X.X X.X", "S": ".XX X.. .X. ..X XX.", "T": "XXX .X. .X. .X. .X.",
    "U": "X.X X.X X.X X.X XXX", "V": "X.X X.X X.X X.X .X.", "W": "X.X X.X XXX XXX X.X",
    "X": "X.X X.X .X. X.X X.X", "Y": "X.X X.X .X. .X. .X.", "Z": "XXX ..X .X. X.. XXX",
    "0": "XXX X.X X.X X.X XXX", "1": ".X. XX. .X. .X. XXX", "2": "XX. ..X .X. X.. XXX",
    "3": "XX. ..X .X. ..X XX.", "4": "X.X X.X XXX ..X ..X", "5": "XXX X.. XX. ..X XX.",
    "6": ".XX X.. XXX X.X XXX", "7": "XXX ..X .X. .X. .X.", "8": "XXX X.X XXX X.X XXX",
    "9": "XXX X.X XXX ..X XX.", "-": "... ... XXX ... ...", "?": "XX. ..X .X. ... .X.",
    "!": ".X. .X. .X. ... .X.", ".": "... ... ... ... .X.", ":": "... .X. ... .X. ...",
}


def pair_block(a, b):
    """5 bytes, bottom row first (the kernel reads index 4 first = top row)."""
    rows = []
    for y in range(5):
        v = 0
        for i, ch in enumerate((a, b)):
            for x, p in enumerate(FONT[ch].split()[y]):
                if p == "X":
                    v |= 1 << (7 - (i * 4 + x))
        rows.append(v)
    return rows[::-1]


# ---- sprites: 8 wide, 10 art lines, (pattern, colour) per line. Index: 0 blank, 1-3 enemies, 4-7 heroes, 8 grave
ART = {
    "Blank": [("........", 0x00)] * 10,
    "Imp": [("X.X..X.X", 0x46), (".XXXXXX.", 0x46), (".X.XX.X.", 0x1E), (".XXXXXX.", 0x46), ("..XXXX..", 0x46),
            (".XXXXXX.", 0x46), ("X.XXXX.X", 0x46), ("..XXXX..", 0x46), ("..X..X..", 0x44), (".XX..XX.", 0x44)],
    "Wolf": [("XX......", 0x0A), ("XXXX....", 0x0A), ("XXXXX...", 0x0A), ("X.XXXXXX", 0x0C), ("XXXXXXXX", 0x08),
             (".XXXXXXX", 0x08), (".XXXXXX.", 0x08), (".X.XX.X.", 0x06), (".X.XX.X.", 0x06), (".X.XX.X.", 0x06)],
    "Ogre": [("..XXXX..", 0xC6), (".XXXXXX.", 0xC6), (".X.XX.X.", 0x1E), (".XXXXXX.", 0xC6), ("XXXXXXXX", 0xC4),
             ("XXXXXXXX", 0xC4), ("XXXXXXXX", 0x26), ("XXXXXXXX", 0xC4), (".XXXXXX.", 0xC4), (".XX..XX.", 0x24)],
    "Warrior": [("..XXXX..", 0x0A), (".XXXXXX.", 0x0A), (".X.XX.X.", 0x2C), ("..XXXX..", 0x2C), ("XXXXXXXX", 0x46),
                ("X.XXXX.X", 0x46), ("X.XXXX.X", 0x0E), ("..XXXX..", 0x46), ("..X..X..", 0xA6), (".XX..XX.", 0xA6)],
    "Thief": [("..XXXX..", 0xC4), (".XXXXXX.", 0xC4), (".X.XX.X.", 0x2C), ("..XXXX..", 0x2C), (".XXXXXX.", 0xC4),
              ("XXXXXXXX", 0xC4), ("X.XXXX.X", 0xC4), ("..XXXX..", 0xC4), ("..X..X..", 0x24), (".XX..XX.", 0x24)],
    "BlackMage": [("...XX...", 0x82), ("..XXXX..", 0x82), (".XXXXXX.", 0x82), ("..X..X..", 0x1E), (".XXXXXX.", 0x82),
                  ("XXXXXXXX", 0x82), ("XXXXXXXX", 0x84), (".XXXXXX.", 0x84), (".XXXXXX.", 0x84), (".XX..XX.", 0x84)],
    "WhiteMage": [("..XXXX..", 0x0E), (".XXXXXX.", 0x0E), (".X.XX.X.", 0x2C), ("..XXXX..", 0x2C), (".XXXXXX.", 0x0E),
                  ("XXXXXXXX", 0x46), ("XXXXXXXX", 0x0E), ("XXXXXXXX", 0x0E), (".XXXXXX.", 0x0E), (".XX..XX.", 0x0E)],
    "Villager": [("..XXXX..", 0x22), (".XXXXXX.", 0x22), (".X.XX.X.", 0x2C), ("..XXXX..", 0x2C), (".XXXXXX.", 0xC6),
                 ("XXXXXXXX", 0xC6), ("X.XXXX.X", 0xC6), ("..XXXX..", 0xC6), ("..X..X..", 0x22), (".XX..XX.", 0x22)],
    "Guard": [("..XXXX..", 0x08), (".XXXXXX.", 0x08), (".XXXXXX.", 0x08), ("..XXXX..", 0x2C), ("XXXXXXXX", 0x84),
              ("XXXXXXXX", 0x84), ("X.XXXX.X", 0x84), ("..XXXX..", 0x84), ("..X..X..", 0x06), (".XX..XX.", 0x06)],
    "Elder": [("..XXXX..", 0x0E), (".XXXXXX.", 0x0E), (".X.XX.X.", 0x2C), (".XXXXXX.", 0x0E), ("XXXXXXXX", 0x64),
              ("XXXXXXXX", 0x64), ("XXXXXXXX", 0x64), ("XXXXXXXX", 0x64), (".XXXXXX.", 0x64), (".XX..XX.", 0x64)],
    "Girl": [(".XXXXXX.", 0x1E), ("XXXXXXXX", 0x1E), ("XX.XX.XX", 0x2C), (".XXXXXX.", 0x2C), ("..XXXX..", 0x44),
             (".XXXXXX.", 0x44), ("XXXXXXXX", 0x44), ("XXXXXXXX", 0x44), ("XXXXXXXX", 0x44), ("..X..X..", 0x2C)],
    "Grave": [("........", 0x08), ("..XXXX..", 0x08), (".XXXXXX.", 0x08), (".XXXXXX.", 0x08), (".XX..XX.", 0x06),
              (".XXXXXX.", 0x08), (".XXXXXX.", 0x08), (".XXXXXX.", 0x08), ("XXXXXXXX", 0xC4), ("XXXXXXXX", 0xC4)],
}
ORDER = ["Blank", "Imp", "Wolf", "Ogre", "Warrior", "Thief", "BlackMage", "WhiteMage", "Grave"]  # (the talk bank adds NPCs, see TALK_ORDER)


# ---- the map hero (8 x 10 art lines, 2 lines each = 20, +1 blank line on top = 21 lines per frame), 6 frames:
# down / up / side (side faces right, REFP1 mirrors it for left), each with two walking frames.
def rows(face, legs, back=False):
    helmet = ("..XXXX..", 0x0A), (".XXXXXX.", 0x0A)
    head = ((".XXXXXX.", 0x0A), ("..XXXX..", 0x0A)) if back else (((".X.XX.X.", 0x2C), ("..XXXX..", 0x2C)) if face == "front" else
                                                                  (("..XXX.X.", 0x2C), ("..XXXX..", 0x2C)))
    body = (("XXXXXXXX", 0x46), ("X.XXXX.X", 0x46), ("X.XXXX.X", 0x0E), ("..XXXX..", 0x46))
    leg = ((("..X..X..", 0xA6), (".XX..XX.", 0xA6)) if legs == 0 else (("..XXXX..", 0xA6), ("..XXXX..", 0xA6)))
    return list(helmet) + list(head) + list(body) + list(leg)


HERO = []
for view in ("front", "back", "side"):
    for legs in (0, 1):
        HERO.append(rows("front" if view == "front" else "side", legs, back=(view == "back")))

# ---- text: (name, 12 character string). "..": dynamic. Two characters per block, so 6 blocks per line.
MSGS = [
    ("NONE", ""), ("FIGHT", "FIGHT!"), ("PROMPT", "FIRE: ATTACK"), ("HIT", "HIT"), ("HURT", "HURT"),
    ("WIN", "VICTORY!"), ("LOSE", "DEFEAT"),
]
NUMCOL = {"HIT": 2, "HURT": 2}       # two blocks of the line are a number
CLASSES = ["FI", "TH", "BM", "WM"]
ENEMIES = ["IMP", "WOLF", "OGRE"]
# ---- town talk: NPC i = tile id 8 + i. Pages of 4 lines of up to 12 characters.
NPCS = [
    ("Villager", [["WELCOME TO", "OUR TOWN.", "TRAVELER!", ""],
                  ["THE SEA IS", "SAFE HERE.", "BUT BEWARE", "THE FOREST."]]),
    ("Guard", [["HALT! I AM", "THE GUARD.", "NO TROUBLE", "IN TOWN!"],
               ["MONSTERS", "ROAM THE", "FIELDS.", "BE READY."]]),
    ("Elder", [["LONG AGO", "FOUR HEROES", "SAVED THE", "WORLD."],
               ["NOW THE", "DARKNESS", "RETURNS...", "HELP US!"]]),
]
# (a fourth NPC, the girl, does not fit: only one NPC may be in view and the town has room for three. Her
# sprite is still in SPRITES for later.)
TALK_ORDER = ["Blank", "Blank", "Blank", "Blank", "Warrior", "Thief", "BlackMage", "WhiteMage", "Blank",
              "Villager", "Guard", "Elder"]


SLOTS = 16          # sprite slots in the fixed table area of both art banks
MAXPAIRS = 128
TAB_END = 0x268     # where the code (battletx.asm) starts in both art banks: the tables have the same addresses in both


def sprite_bytes(rows):
    sh, co = [], []
    for pat, col in rows:
        b = int(pat.replace("X", "1").replace(".", "0"), 2)
        sh += [b, b]
        co += [col, col]
    return sh[::-1], co[::-1]               # index 19 = top line


class Pairs:
    def __init__(self):
        self.pairs, self.ids = [], {}

    def pid(self, a, b):
        if (a, b) not in self.ids:
            self.ids[(a, b)] = len(self.pairs)
            self.pairs.append((a, b))
        return self.ids[(a, b)]

    def line(self, s):
        s = s.ljust(12)
        return [self.pid(s[i], s[i + 1]) for i in range(0, 12, 2)]


def emit_bank(out, prefix, order, pr, msgt, cls, ena, enb):
    """prefix 'art' / 'talk': <prefix>_tab.inc = the fixed tables (same addresses in both banks), <prefix>_dat.inc = data."""
    assert len(pr.pairs) <= MAXPAIRS and len(order) <= SLOTS and len(msgt) <= 32
    names = []
    with open(out / (prefix + "_dat.inc"), "w") as f:
        f.write("; generated by tools/mkart.py: data of the %s bank\n" % prefix)
        done = {}
        for k, name in enumerate(order):
            if name in done:
                names.append(done[name])
                continue
            sh, co = sprite_bytes(ART[name])
            lab = "%sS%d" % (prefix, k)
            f.write("%sShp:\t.byte %s\n" % (lab, ",".join("$%02X" % v for v in sh)))
            f.write("%sCol:\t.byte %s\n" % (lab, ",".join("$%02X" % v for v in co)))
            done[name] = lab
            names.append(lab)
        for i, (a, b) in enumerate(pr.pairs):
            f.write("%sPb%d:\t.byte %s\n" % (prefix, i, ",".join("$%02X" % v for v in pair_block(a, b))))
    with open(out / (prefix + "_tab.inc"), "w") as f:
        f.write("; generated by tools/mkart.py: the fixed tables of the %s bank (offsets from the window base)\n" % prefix)
        n = len(pr.pairs)
        pad = lambda tab, count, have: "\t.byte %s\n" % ",".join(["0"] * (count - have)) if count > have else ""
        def table(label, op):          # short lines: dasm crashes on very long ones
            f.write(label + ":\n")
            vals = ["%s%sPb%d" % (op, prefix, i) for i in range(n)] + ["0"] * (MAXPAIRS - n)
            for k in range(0, MAXPAIRS, 16):
                f.write("\t.byte %s\n" % ",".join(vals[k:k + 16]))
        table("PBLO", "<")
        table("PBHI", ">")
        f.write("MSGT:\n")
        for row in msgt:
            f.write("\t.byte %s\n" % ",".join(str(v) for v in row))
        f.write("\tds %d\n" % (32 - len(msgt)) if False else "")
        f.write("\tds %d,0\n" % ((32 - len(msgt)) * 8))
        for tab, suf in (("SHLO", "<%sShp"), ("SHHI", ">%sShp"), ("CLLO", "<%sCol"), ("CLHI", ">%sCol")):
            f.write("%s:\t.byte %s\n" % (tab, ",".join(suf % nm for nm in names) + ("," + ",".join(["0"] * (SLOTS - len(names))) if len(names) < SLOTS else "")))
        f.write("CLSID:\t.byte %s\nENA:\t.byte %s\nENB:\t.byte %s\n" % tuple(
            ",".join(str(v) for v in (x + [0] * (m - len(x)))) for x, m in ((cls, 4), (ena, 8), (enb, 8))))
        f.write("ColHi:\t.byte %s\n" % ",".join(["$0E"] * 20))
        f.write("\tIF * - %s != %d\n\tERR\n\tENDIF\n" % ("PBLO", TAB_END))


def build(out):
    out = Path(out)
    out.mkdir(exist_ok=True)
    pr = Pairs()
    pr.pid(" ", " ")                                  # 0: blank = (blank, 0)
    for d in range(1, 10):
        pr.pid(" ", str(d))                           # BD1..9 right after blank
    db0 = len(pr.pairs)
    for d in range(10):
        pr.pid(str(d), " ")                           # DB0..9
    dd10 = len(pr.pairs)
    for k in range(10, 30):
        pr.pid(str(k // 10), str(k % 10))             # DD10..29
    cls = [pr.pid(c[0], c[1]) for c in CLASSES]
    hp1 = pr.pid(" ", "H")
    hp2 = pr.pid("P", " ")
    ena, enb = [pr.pid(" ", " ")], [pr.pid(" ", " ")]
    for n in ENEMIES:
        n = n.ljust(4)
        ena.append(pr.pid(n[0], n[1]))
        enb.append(pr.pid(n[2], n[3]))
    msgt = []
    for name, s in MSGS:
        msgt.append(pr.line(s) + [NUMCOL.get(name, 0), 0])
    assert pr.pairs[db0 - 1] == (" ", "9")

    with open(out / "art_ids.inc", "w") as f:
        f.write("; generated by tools/mkart.py\n")
        f.write("PR_BD0 = 0\nPR_DB0 = %d\nPR_DD10 = %d\nPID_HP1 = %d\nPID_HP2 = %d\n" % (db0, dd10, hp1, hp2))
        for i, (name, _) in enumerate(MSGS):
            f.write("MSG_%s = %d\n" % (name, i))
        f.write("NPC_COUNT = %d\n" % len(NPCS))
    emit_bank(out, "art", ORDER, pr, msgt, cls, ena, enb)

    # ---- the talk bank: its own pairs, the party and the NPCs, the pages as message rows
    tp = Pairs()
    tp.pid(" ", " ")
    rows, first, npages = [], [], []
    for name, pages in NPCS:
        first.append(len(rows))
        npages.append(len(pages))
        for page in pages:
            for line in page:
                rows.append(tp.line(line) + [0, 0])
    emit_bank(out, "talk", TALK_ORDER, tp, rows, [0], [0], [0])
    with open(out / "talk_npcs.inc", "w") as f:
        f.write("; generated by tools/mkart.py: per NPC the sprite slot, the first message row and the page count\n")
        f.write("NPCSPR:\t.byte %s\n" % ",".join(str(TALK_ORDER.index(n)) for n, _ in NPCS))
        f.write("NPCROW:\t.byte %s\n" % ",".join(str(v) for v in first))
        f.write("NPCNP:\t.byte %s\n" % ",".join(str(v) for v in npages))
    with open(out / "npcmap.inc", "w") as f:
        f.write("; generated by tools/mkart.py: the NPCs on the town map (P0 sprites), 21 lines each (index 20 = top, blank)\n")
        for i, (name, _) in enumerate(NPCS):
            sh, co = [0], [0]
            for pat, col in ART[name]:
                b = int(pat.replace("X", "1").replace(".", "0"), 2)
                sh += [b, b]
                co += [col, col]
            f.write("NSh%d:\t.byte %s\n" % (i, ",".join("$%02X" % v for v in sh[::-1])))
            f.write("NCo%d:\t.byte %s\n" % (i, ",".join("$%02X" % v for v in co[::-1])))
    with open(out / "npctab.inc", "w") as f:
        f.write("; generated by tools/mkart.py: pointers to the NPC map art (in the fixed bank)\n")
        for tab, suf in (("NSLO", "<NSh"), ("NSHI", ">NSh"), ("NCLO", "<NCo"), ("NCHI", ">NCo")):
            f.write("%s:\t.byte %s\n" % (tab, ",".join("%s%d" % (suf, i) for i in range(len(NPCS)))))
    with open(out / "hero.inc", "w") as f:
        f.write("; generated by tools/mkart.py: the map hero, 6 frames of 21 lines (index 20 = top, blank)\n")
        colours = []                    # the walking frames of a view have the same colours: stored once
        cidx = []
        for i, fr in enumerate(HERO):
            sh, co = [0], [0]
            for pat, col in fr:
                bt = int(pat.replace("X", "1").replace(".", "0"), 2)
                sh += [bt, bt]
                co += [col, col]
            f.write("HSh%d:\t.byte %s\n" % (i, ",".join("$%02X" % v for v in sh[::-1])))
            if co not in colours:
                colours.append(co)
                f.write("HCo%d:\t.byte %s\n" % (len(colours) - 1, ",".join("$%02X" % v for v in co[::-1])))
            cidx.append(colours.index(co))
        for tab, suf in (("FSLO", "<HSh"), ("FSHI", ">HSh")):
            f.write("%s:\t.byte %s\n" % (tab, ",".join("%s%d" % (suf, i) for i in range(len(HERO)))))
        for tab, suf in (("FCLO", "<HCo"), ("FCHI", ">HCo")):
            f.write("%s:\t.byte %s\n" % (tab, ",".join("%s%d" % (suf, c) for c in cidx)))
    print("art ok: %d battle pairs, %d talk pairs, %d talk rows" % (len(pr.pairs), len(tp.pairs), len(rows)))


if __name__ == "__main__":
    build(sys.argv[1] if len(sys.argv) > 1 else "gen")
