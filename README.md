# Last Dream: mapper test ROMs

A small scrolling overworld (Final Fantasy 1 style: green land, forests, a city, sea all
round) built three times, to find out which large-ROM mapper a cart supports.

| ROM | mapper | size | what it uses |
|---|---|---|---|
| `bin/last_dream_3e.bin` | 3E | 64K | ROM banks **and cart RAM** (map is copied ROM -> RAM and played from RAM) |
| `bin/last_dream_3f.bin` | 3F | 64K | ROM banks only (map read from a ROM bank) |
| `bin/last_dream_sb.bin` | SuperBank | 128K | ROM banks only |

Build: `make` (needs `dasm` and python3). Stella: `make run-3e` / `run-3f` / `run-sb`
(`stella -bs 3E|3F|SB file`). Verified in Stella 7.0: all three run, 262 lines per frame.

## On the real cart

1. Start with the cart's mapper set by hand if its menu allows it (3E / 3F / SB), or rename
   per its documentation.
2. A **test screen** comes first: 8 bars, top to bottom. Green = ok, red = failed,
   grey = not applicable. **Press fire to start the game** (Stella: Space or Left Ctrl); it starts by itself after about 8 seconds.

| bar | tests | builds |
|---|---|---|
| 1 | ROM banks 1, 2, 4, 8, 16 each answer with their own marker | all |
| 2 | the map bank reads back with the right checksum | all |
| 3 | RAM bank 0 write and read back | 3E |
| 4-7 | 4K, 8K, 16K, 32K of RAM are really separate 1K banks | 3E |
| 8 | the map was copied ROM -> RAM and reads back correctly | 3E |

A black screen = the cart does not run that mapper. On 3E, bars 4-7 turning red from some
point on just means the cart has less RAM (4K or 8K is plenty for now).
3. Game: joystick walks one tile per ~8 frames, sea blocks. On **3E, fire plants or removes
   a tree** under you, written straight into cart RAM; walk away and you see it. That is
   the RAM test you can see.

## How it is built

* 3E / 3F: engine in the fixed last 2K (`$1800-$1FFF`), data banks of 2K appear at
  `$1000-$17FF`. 3E: RAM bank 0 (1K, read port `$1000`, write port `$1400`) holds the map.
* SB: the same 2K engine is copied into the lower half of **every** 4K bank, so switching
  the bank under the running code is safe; the upper half is the data window.
* **All TIA access uses the mirror at `$40-$7F`.** On 3F every write to `$00-$3F` is a
  bankswitch, and Stella hands that whole range to the cart (reads of INPT4 fail
  otherwise). Stella's own `3F.asm` test ROM does the same.
* View 10 x 8 tiles, tile 16 px x 24 lines. Playfield is rewritten every line (left half
  early, right half once the beam has passed). The two halves get their colour from
  score mode (COLUP0 / COLUP1), so **one colour per half per row**: `tools/mkmap.py`
  refuses a map where two different non-grass tile types are closer than 5 columns.
  The player is the ball; its tile is left empty in the playfield.
* Frame budget: map rows are rebuilt every frame (3 rows in overscan, 5 in vblank).

## Files

`src/main.asm` (layout per mapper), `src/engine.asm` (everything that runs),
`src/config.inc` (mapper macros), `tools/mkmap.py` (map), `tools/snap.sh` (Stella picture),
`make shots` / `make demos` (screenshot builds: no test screen / auto-walk, test only).

## Textured build: `release/last_dream_3e_gfx.bin` (3E only)

Same test screen, then a map drawn with 4x8 bitmaps instead of blocks: pine forests with brown
trunks, a stone castle (the 2x2 city), banded water, and a knight sprite (P1) for the player.
Source in `gfx/` (build: `make gfx`), the other ROMs are untouched.

* Each picture line (8 per tile row, 3 scanlines each) is 8 bytes in a RAM bank: 6 playfield
  bytes, a colour for each half screen (so colour changes per line: trunks, water bands) and a
  sprite byte. The kernel just reads them.
* Two RAM banks hold two pictures. The one on screen is never touched: the other is rebuilt
  one tile row per frame (PartA in overscan, PartB in vblank), then swapped. A step takes ~9 frames.
* Needs at least 3 RAM banks (map + 2 pictures): bar 4 (4K) on the test screen must be green.
* A red background = a frame ran long (should never happen).
* Fire plants a tree only where the whole half screen stays one colour (no sea/city within
  4 columns), otherwise it does nothing.

## Textured build for 3F and SuperBank: `release/last_dream_3f_gfx.bin`, `release/last_dream_sb_gfx.bin`

Same look as the 3E textured build (pines, castle, banded sea, knight), without cart RAM.
Source in `gfx_rom/` + `tools/mkrom.py` (build: `make gfx-rom`).

* No RAM to build pictures in, so they are **pre-rendered in ROM**: bank n (n = 0..21) holds the
  finished picture lines for camera column cx = n, for every map row (8 planes x 256 bytes).
  A frame selects the bank for cx and the kernel reads from line cy*8. Nothing is built at
  runtime, so there is no per-frame work at all.
* The kernel has three phases (rows above the player / the player's row / rows below); only
  the player's row writes the sprite.
* Bank 22 holds the tile ids (collision). Banks 0-21 keep their test marker in an unused byte.
* The map cannot be edited (fire does nothing): that needs RAM, see the 3E build.

## Real game prototype: `game/` (3F only), `release/last_dream_3f_save.bin`

* Table kernel: the view is 2 bytes per row, ROM tables expand it while the picture is drawn (`docs/kernel_timing.md`).
* SaveKey (right port, 24LC256, driver from `temple_of_fate`): **required**, a red screen without one. New game, position,
  one chest at tile (15,14): fire on it gives 10 gold once and raises the story stage (the player's ball changes hue);
  fire anywhere else saves the position. Layout and rules: `docs/ram_and_save.md`.
* Test without Stella: `make shots-game && ../temple_of_fate/.venv/bin/python tools/test_savekey.py` (25 checks: blank key,
  chest, no double reward, save point, reload, wrong version, no key, 262 line frames).
* Not run in Stella or on the real cart. Stella plugs a SaveKey in by itself (the ROM carries the opening bytes of the usual driver).

## Fight prototype (game/, 3F)
`bin/last_dream_3f_fight.bin` = the SaveKey prototype plus a turn-based fight (see docs/ram_and_save.md, section 8).
Walk on grass or forest: after 10-25 steps a fight starts. Up / down choose the target, fire attacks.
Tests: `make shots-game && ../temple_of_fate/.venv/bin/python tools/test_fight.py` (and `test_savekey.py`).
Not tried in Stella or on the cart.

## Battle screen and hero sprite (game/, 3F)
`bin/last_dream_3f_hero.bin` (= `release/`): the SaveKey game with the sprite battle screen (heroes and monsters as sprites,
text from the 3x5 font, see `game/battle.asm`, `tools/mkart.py`) and the hero as a sprite on the map (`game/kernel.asm`).
Checks: `tools/test_savekey.py`, `tools/test_fight.py`, `tools/check_kernel.py` (every TIA write of the map picture against
its window). `tools/snap.sh` takes Stella snapshots on a hidden virtual display (Xvfb). Screenshots in `screenshots/`.
Not tried on the cart.

## NPC sprites and the rock ground

NPCs are real sprites on the town map (P0), one in view at a time, and the town stands on grey rock. See
`docs/kernel_timing.md` ("NPC sprites on the town map"). `tools/test_npc.py` checks them.

## Four gates

The town has a gate on each side. Walking into the city from a side puts the hero just inside the gate of that side
(`ENTX` / `ENTY` in `game/engine.asm`); walking out of a gate puts it on the world tile outside the city on that side
(`LEVX` / `LEVY`), so holding the stick never loops. `tools/test_gates.py` checks all four.

## License

GNU General Public License, version 2 (see `LICENSE`).

## Town and NPCs
Walk onto the city of the world map to enter the town (`tools/mkmap.py` draws both maps; the tile ids are in its header and in
`game/engine.asm`, tables KINDT / BLOCK). In the town fire talks to the NPC the hero faces (tile ids 8..11 = NPC 0..3). The talk
screen reuses the battle kernel with a second art bank (`TALKBANK`; `tools/mkart.py`, list `NPCS`, holds the sprites and the pages:
4 lines of 12 characters). The gate in the south wall leads back. `tools/test_town.py` walks through all of it headless.
Known limit: on the map the NPCs are brown two-tone blocks (sprites for NPCs on the map need a new kernel); the talk screen shows their sprite.
