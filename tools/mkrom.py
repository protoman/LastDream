#!/usr/bin/env python3
"""ROM data for the textured 3F / SuperBank builds (no cart RAM, so everything is pre-rendered).

  mkrom.py gen DIR            -> DIR/banks.bin (32 x 2K windows), DIR/mapinfo.inc, DIR/sprite.inc
  mkrom.py pack 3f|sb ENGINE.bin OUT.bin DIR

Window layout (2K), bank n for n = 0..21 = camera column cx = n:
  8 planes of 256 bytes, indexed by  map_row*8 + bitmap_row (0..255):
  PF0 L, PF1 L, PF2 L, PF0 R, PF1 R, PF2 R, colour of left half, colour of right half
  (what the 3E build keeps in RAM, here for every map row at once; the kernel starts at cy*8)
  index 255 of plane 0 is never shown: it holds the bank marker (bank ^ $5A) used by the test.
Bank 22 : the 32x32 tile ids at window offset $400 (collision), bank 23..: spare.
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mkgfx as g

NCX = 22            # camera columns 0..21
TILEBANK = 22
MAPOFS = 0x400

def nib(t, l): return g.nib(g.TILES[t][l])

def build_banks():
    banks = []
    for cx in range(NCX):
        pl = [bytearray(256) for _ in range(8)]
        for y in range(32):
            t = g.m[y][cx:cx + 10]
            zl = zr = 0
            for i in range(5):
                zl |= g.kind(t[i]); zr |= g.kind(t[5 + i])
            for l in range(8):
                i = y * 8 + l
                pl[0][i] = nib(t[0], l) << 4
                pl[1][i] = (nib(t[1], l) << 4) | nib(t[2], l)
                pl[2][i] = nib(t[3], l) | (nib(t[4], l) << 4)
                pl[3][i] = nib(t[5], l) << 4
                pl[4][i] = (nib(t[6], l) << 4) | nib(t[7], l)
                pl[5][i] = nib(t[8], l) | (nib(t[9], l) << 4)
                pl[6][i] = g.ZONES[zl][l]
                pl[7][i] = g.ZONES[zr][l]
        banks.append(bytearray(b''.join(pl)))
    tm = bytearray(2048)
    for y in range(32):
        for x in range(32): tm[MAPOFS + y * 32 + x] = g.m[y][x]
    banks.append(tm)
    while len(banks) < 32: banks.append(bytearray(2048))
    for n, b in enumerate(banks): b[255] = n ^ 0x5A
    return banks

def gen(d):
    os.makedirs(d, exist_ok=True)
    banks = build_banks()
    open(os.path.join(d, 'banks.bin'), 'wb').write(b''.join(banks))
    chk = sum(banks[0][:1024]) & 0xFF
    open(os.path.join(d, 'mapinfo.inc'), 'w').write("MAP_CHK = $%02X\n" % chk)
    spr = [int(''.join('1' if c == 'X' else '0' for c in r), 2) for r in g.SPRITE]
    open(os.path.join(d, 'sprite.inc'), 'w').write("SPR:\t.byte " + ",".join("$%02X" % v for v in spr) + "\n")
    print("rom data ok, %d camera banks, checksum $%02X" % (NCX, chk))

def pack(kind, engine, out, d):
    banks = open(os.path.join(d, 'banks.bin'), 'rb').read()
    eng = bytearray(open(engine, 'rb').read())
    assert len(eng) <= 2048 - 8, "engine too big: %d" % len(eng)
    eng += bytes(2048 - len(eng))
    if kind == '3f':
        start = 0x1800
        eng[0x7FA:0x800] = bytes([start & 255, start >> 8] * 3)
        rom = banks[:31 * 2048] + bytes(eng)          # banks 0..30 + the fixed last 2K
    else:
        start = 0x1000
        rom = bytearray()
        for n in range(32):
            win = bytearray(banks[n * 2048:(n + 1) * 2048])
            win[0x7FA:0x800] = bytes([start & 255, start >> 8] * 3)
            rom += eng + win                         # engine in the lower 2K of EVERY bank
    open(out, 'wb').write(bytes(rom))
    print("wrote", out, len(rom))

if __name__ == '__main__':
    if sys.argv[1] == 'gen': gen(sys.argv[2])
    else: pack(*sys.argv[2:6])
