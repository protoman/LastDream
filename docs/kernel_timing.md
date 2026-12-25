# Table kernel timing (game/engine.asm, Kernel)

76 cycles per scanline. Left PF writes must land before PF0 22.67 / PF1 28 / PF2 38.67; the right half
needs PF0 in [27.67,49), PF1 in [38.33,54.33), PF2 in [49,65). The ball starts at 50.7, COLUP1 only
matters from 49.3, COLUP0 only before 22.67 (score mode). `sta WSYNC` must start at cycle <= 73.
Cycle numbers are "write happens at".

| line | enters at | left PF0/1/2 | right PF0 / PF1 / PF2 | other | WSYNC at |
|---|---|---|---|---|---|
| first (1) | 5 (beq not taken + jmp) | 11 / 18 / 25 | 39 / 46 / 53 | COLUP1 32; lc, rw | 67 |
| plain (22) | 3 (bne taken) | 9 / 16 / 23 | 37 / 44 / 51 | ENABL 30 | 57 |
| setup (1) | 2 (bne not taken) | 8 / 15 / 22 | 32 / 46 / 53 | loads the next row, COLUP0 at 67 | 68 |

Tightest margins: first line right PF1 (46, limit 54.33) is fine; plain line right PF2 (51, lower limit 49)
is 2 cycles from its window; setup line right PF0 (32) and left PF2 (22) are 5 and 16 away.
The kernel ends because the sentinel row byte $80 has colour 0 (CTX) and the flags of that load drive `beq`.
Verified in Stella 7: the picture is pixel-identical to the block ROM (`src/`), standing and walking.
Not verified: real hardware, and the frame's total line count was not read from the debugger (the picture
lines are the same 192, vblank and overscan code is unchanged).

## Frame length (measured, headless)
`tools/emu3f.py` (py65, 3F banking, RIOT timer, SaveKey model; run with `../temple_of_fate/.venv/bin/python`) counts
cycles between VSYNCs: the block ROM, the kernel-only table ROM, and the SaveKey build all give 262 lines.
It found a 263 line frame when `Action` ran after the overscan wait (the final WSYNC slipped a line); `Action` now runs
right after the kernel and the overscan timer is 35 ticks instead of 36. The model is not Stella: pictures and
anything delicate still need a Stella look.

## The hero's row (draft 7: the map hero is a sprite, P1)
The kernel lives in the tables bank now (`game/kernel.asm`, TABBANK selected while it runs; `HeroPrep` runs in vblank
after the rows are built). The ball is gone. A row whose right pattern has bit 7 (the player's row, set by BuildRows) takes
another path after its first line (`cpy #$80` / `bcs .hero`, +2 cycles for the other rows' first plain line, still in its window):

| line | what | writes (cycle of the write) |
|---|---|---|
| 1 first line | standard | as before |
| 2 | playfield only, from RAM (6 bytes made by HeroPrep) | PF0 8 / PF1 14 / PF2 20; right 30 / 40 / 50 |
| 3..23 (21 lines, Y = 20..0) | hero line | PF0 8, PF1 14, PF2 20, **GRP1 28, COLUP1 36 (the hero's colour for the line)**, right PF0 42, PF1 48, **COLUP1 53 (tile colour back)**, PF2 59 |
| 24 | last line: like a setup line, from RAM, clears GRP1, loads the next row | as the setup line |

* Score mode shares COLUP1 between the hero and the right half's tiles. The hero's pixels are x = 84..91 (clock 152..159);
  the restore at cycle 53 takes effect after x = 91 and before x = 96, where the next tile starts. One cycle later (54) gave a
  one pixel fringe of the hero's colour on a forest tile (seen in Stella); 53 is clean.
* `tools/check_kernel.py` runs the headless emulator with a trace of every TIA write and checks each of the 192 lines
  against the windows above: 0 violations. It also found that `bit $00` (a padding instruction) reads a range the 3F cart
  claims: use a RAM address.
* The hero is 8 x 10 art lines (2 lines each, +1 blank on top), 3 views (front / back / side, the side view is mirrored by
  REFP1 for "left") x 2 walking frames, colour per art line. Art in `tools/mkart.py` (`HERO`), frames in bank 4.
* Cost: bank 4 holds the kernel (~330 bytes) and the 6 frames; ENT (the ball table) is gone. RAM: `face`, `anim` (2 bytes);
  the 11 bytes of HeroPrep share the fight's RAM.

## Two-tone bands (draft 8)
Every tile row is 24 lines in bands of 3: A A A | B B B | A A A | ... | B B B, where tone B = tone A `eor BANDX` ($04: two steps
of luminance). Per line the right half's colour is written into the gap between the halves (`lda cR / eor bm / sta COLUP1`,
9 cycles, was the 7 of the ball), the left half's colour for the NEXT line at the end of the line (`lda cL / eor bm / sta COLUP0`,
the left half is done at x = 80). RAM: `cL`, `cR`, `bm` (3 bytes). A row is: first line (also stores `cR`), second line (stores `cL`, `bm = 0`,
no colour writes), line 3 (band end, toggles `bm`), 6 x (3 band lines, the third toggles `bm`), 2 plain lines of the last band, the
setup line (entered by a taken `beq` at cycle 3). Bands count with `lc` (7). The right colour table CTY is gone (CTX serves both halves;
the only difference was the sentinel at $80, and a right byte of $80 is a row with no pixels).
The hero's row is NOT banded (flat tone A): its lines have no spare cycles for a per-line colour.
`tools/check_kernel.py` also checks COLUP0/COLUP1 write cycles. Bank 4 has ~140 bytes left.

## Hero row in bands, solid forest, water swap (draft 9)
* The hero row now has the same bands: after hero line 3 (Y = 20, the end of the first band) the lines come in bands of three
  (`.hb1`, line 2, `.hb3`) with Y counting down; the right colour of the next band waits in `HRB` (loaded into X by the third line),
  the left one in `HLB` (written to COLUP0 at the end of the third line); the first and second line of a band flip them for the
  next band (8 cycles each). The restore `stx COLUP1` stays at cycle 53, the hero line tails end at cycle ~71.
* The forest is solid (no vertical stripes).
* The water: a second copy of the tables bank (TABBANK2 = 7) assembled with the sea tone A swapped with tone B; MainLoop
  picks the bank from bit 5 of `wcnt` (32 frames each), so every sea band changes tone: a ripple. HeroPrep and the kernel run in
  whichever copy is selected, the hero's frames are identical in both. Cost: 1 byte of RAM, 17 bytes in the fixed bank, one more bank.

## NPC sprites on the town map (draft 10)

An NPC is a P0 sprite (the hero is P1). Only one NPC may be in view at a time, and the row an NPC stands on has no lit
tile within 9 tiles, so that row is drawn without the playfield ("sprite-only row"). `tools/mkmap.py` checks both rules
(and writes `gen/npcpos.inc`); the town has three NPCs on x = 15, at y = 25, 17 and 9 (8 rows apart: the view is 8 rows).

- `NpcFind` (fight bank, `FCALL` from `SetCam` and after a fight / talk) finds the NPC in view: its row (`nrw`, as `rw` counts
  it), its x (`nxp`) and its art pointers (`nsp`, `ncp`). The variables overlay the enemy slots (`ehp`, `ety`), free on the map.
- `BuildRows` marks that row: right byte `$A0` (the NPC alone) or `$C0` (the NPC in the hero's row); both have pattern 0, so
  the first line writes an empty playfield. The NPC tiles are grass for the playfield (`KINDT`).
- `NpcPos` (vertical blank): `HMCLR`, `SetHorizPos` for P0, `HMOVE`. P1 keeps its place (HMP1 = 0).
- The kernel's `.hero` entry (line 2) tests `Y` (the right byte): `$A0` -> `.npc`, `$C0` -> `.both`, else the hero row as before.
  `.npc`: lines 3..23 write `GRP0` and `COLUP0` from the pointers; `.both` adds `GRP1` / `COLUP1` for the hero (the NPC first:
  it can stand at x = 4, cycle 24); line 24 zeroes both sprites and loads the next row like the other setup lines.
- The hero row's line 2 gained 8 cycles for the two tests, so 3 `nop`s and the `bit` were removed; `tools/check_kernel.py`: 0 violations. `tools/test_npc.py` walks the town: 262 lines in every frame, the NPC drawn on exactly
  the lines its art has, none when out of view, the hero always drawn.

Space: the art of the NPCs (21 + 21 bytes each) is in the fixed bank (the kernel reads it through pointers while its own bank
is selected). The hero's colour arrays are stored once per view (two walking frames share them) to make room in banks 4 / 7.

## Ground colour

`COLUBK` is the ground: `SetBg` picks `COL_GRASS` in the world and `COL_ROCK` in a town (also on the talk screen).
