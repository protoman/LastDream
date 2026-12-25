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
    "Grave": [("........", 0x08), ("..XXXX..", 0x08), (".XXXXXX.", 0x08), (".XXXXXX.", 0x08), (".XX..XX.", 0x06),
              (".XXXXXX.", 0x08), (".XXXXXX.", 0x08), (".XXXXXX.", 0x08), ("XXXXXXXX", 0xC4), ("XXXXXXXX", 0xC4)],
}
ORDER = ["Blank", "Imp", "Wolf", "Ogre", "Warrior", "Thief", "BlackMage", "WhiteMage", "Grave"]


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


def build(out):
    out = Path(out)
    out.mkdir(exist_ok=True)
    pairs, ids = [], {}

    def pid(a, b):
        if (a, b) not in ids:
            ids[(a, b)] = len(pairs)
            pairs.append((a, b))
        return ids[(a, b)]

    pid(" ", " ")                                     # 0: blank = (blank, 0)
    for d in range(1, 10):
        pid(" ", str(d))                              # BD1..9 right after blank
    db0 = len(pairs)
    for d in range(10):
        pid(str(d), " ")                              # DB0..9
    dd10 = len(pairs)
    for k in range(10, 30):
        pid(str(k // 10), str(k % 10))                # DD10..29
    cls = [pid(c[0], c[1]) for c in CLASSES]
    hp1 = pid(" ", "H")
    hp2 = pid("P", " ")
    ena, enb = [pid(" ", " ")], [pid(" ", " ")]
    for n in ENEMIES:
        n = n.ljust(4)
        ena.append(pid(n[0], n[1]))
        enb.append(pid(n[2], n[3]))
    msgt = []
    for name, s in MSGS:
        s = s.ljust(12)
        row = [pid(s[i], s[i + 1]) for i in range(0, 12, 2)]
        msgt.append(row + [NUMCOL.get(name, 0), 0])
    assert pairs[db0 - 1] == (" ", "9") and len(pairs) < 256

    with open(out / "art_ids.inc", "w") as f:
        f.write("; generated by tools/mkart.py\n")
        f.write("PR_BD0 = 0\nPR_DB0 = %d\nPR_DD10 = %d\nPID_HP1 = %d\nPID_HP2 = %d\n" % (db0, dd10, hp1, hp2))
        for i, (name, _) in enumerate(MSGS):
            f.write("MSG_%s = %d\n" % (name, i))
    with open(out / "art.inc", "w") as f:
        f.write("; generated by tools/mkart.py: data of the art bank\n")
        for name in ORDER:
            rows = ART[name]
            sh, co = [], []
            for pat, col in rows:
                b = int(pat.replace("X", "1").replace(".", "0"), 2)
                sh += [b, b]
                co += [col, col]
            f.write("Shp%s:\t.byte %s\n" % (name, ",".join("$%02X" % v for v in sh[::-1])))   # index 19 = top line
            f.write("Col%s:\t.byte %s\n" % (name, ",".join("$%02X" % v for v in co[::-1])))
        f.write("ColHi:\t.byte %s\n" % ",".join(["$0E"] * 20))
        for tab, suf in (("SHLO", "<Shp"), ("SHHI", ">Shp"), ("CLLO", "<Col"), ("CLHI", ">Col")):
            f.write("%s:\t.byte %s\n" % (tab, ",".join("%s%s" % (suf, n) for n in ORDER)))
        f.write("CLSID:\t.byte %s\nENA:\t.byte %s\nENB:\t.byte %s\n" % tuple(
            ",".join(str(v) for v in x) for x in (cls, ena, enb)))
        f.write("MSGT:\n")
        for row in msgt:
            f.write("\t.byte %s\n" % ",".join(str(v) for v in row))
        for i, (a, b) in enumerate(pairs):
            f.write("Pb%d:\t.byte %s\n" % (i, ",".join("$%02X" % v for v in pair_block(a, b))))
        f.write("PBLO:\t.byte %s\n" % ",".join("<Pb%d" % i for i in range(len(pairs))))
        f.write("PBHI:\t.byte %s\n" % ",".join(">Pb%d" % i for i in range(len(pairs))))
    with open(out / "hero.inc", "w") as f:
        f.write("; generated by tools/mkart.py: the map hero, 6 frames of 21 lines (index 20 = top, blank)\n")
        for i, fr in enumerate(HERO):
            sh, co = [0, 0, 0][:1], [0][:1]      # top blank line
            sh, co = [0], [0]
            for pat, col in fr:
                b = int(pat.replace("X", "1").replace(".", "0"), 2)
                sh += [b, b]
                co += [col, col]
            f.write("HSh%d:\t.byte %s\n" % (i, ",".join("$%02X" % v for v in sh[::-1])))
            f.write("HCo%d:\t.byte %s\n" % (i, ",".join("$%02X" % v for v in co[::-1])))
        for tab, suf in (("FSLO", "<HSh"), ("FSHI", ">HSh"), ("FCLO", "<HCo"), ("FCHI", ">HCo")):
            f.write("%s:\t.byte %s\n" % (tab, ",".join("%s%d" % (suf, i) for i in range(len(HERO)))))
    print("art ok: %d pair blocks, %d sprites" % (len(pairs), len(ORDER)))


if __name__ == "__main__":
    build(sys.argv[1] if len(sys.argv) > 1 else "gen")
