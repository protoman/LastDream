# Last Dream: RAM budget and SaveKey format (draft 6)

Decisions this is built on
1. The game needs **a SaveKey** (mandatory). No key at boot: a "SAVEKEY REQUIRED" screen until RESET
   (same as `temple_of_fate`, which already has the I2C driver, detection and the Stella quirk).
2. **Console RAM (128 bytes) is the only RAM the game may depend on.** Cart RAM (3E) is a bonus
   for speed or effects, never for state, so the game runs on 3F / SuperBank carts too.
3. **State that only changes on events lives in the SaveKey**, is read when needed and written when
   the event happens ("write-through"). RAM keeps only what the frame loop or a fight touches every frame.
4. **The party is fixed at 4 members.** They only exist in fights, so their HP / MP / status are **not in RAM
   outside a fight**: the key holds them, a fight loads them at its start and writes them back at its end.
   Fights are rare on purpose.
5. **One save slot.** The game saves itself as it goes (write-through), there is no load menu.
6. **World progress is ONE counter** (1 byte, stage 0-255). The story is strictly sequential: one quest at a time,
   always in the same order. The counter is mirrored in the key (page 0): read at boot, incremented when a stage
   is completed. RAM is only the fast copy the map code looks at. (A second byte would give 65536 stages if
   256 ever feels short.)
7. **The map in ROM never changes.** A path that opens after a quest is a ROM override entry
   (map, x, y, minimum stage, replacement tile): the map code applies it when `progress >= stage`.
   Nothing is written to a map, in RAM or in the key.
8. Scope is a **simple game**: no quest table is needed, the counter is the quest state. Only things that
   happen outside the sequence (opened chests, one-off NPCs) need flags.

## 1. Three places for data

| where | what | how it is used |
|---|---|---|
| ROM | maps, tiles, text, enemy / shop / spell / class tables, level curves, path overrides | read only, never copied to RAM |
| SaveKey | everything that persists: story, quests, chests, items, gold, party stats and current HP/MP | read on demand, written on events |
| RAM | position, camera, progress counter, input, mode, dialog cursor, fight work area | changes every frame or fight turn |

Rule of thumb: if it is shown or checked rarely (menu, shop, NPC, chest, quest door), read it from the
key at that moment. If the kernel or the fight loop needs it every frame, it is in RAM.

## 2. RAM budget (128 bytes, $80-$FF)

| block | bytes | notes |
|---|---|---|
| stack | 14 | $F2-$FF. Deepest path is a save step inside a message frame: keep calls <= 4 deep |
| system | 6 | frame counter, RNG (2), mode, submode, timer |
| input | 3 | joystick, fire + previous fire, repeat delay |
| world | 8 | map id, px, py, facing, camera x/y, steps since last fight, vehicle/flags |
| progress | 1 | the story stage (see section 5) |
| scratch | 8 | temporaries, I2C bit/byte counters |
| **overlay** | **35** | **one user at a time**, picked by `mode` (below) |
| **total used** | **75** | **53 bytes free** |

The 46 free bytes are reserve: they are what lets a design change land without redoing this table.
Gold and the party's HP/MP are **not** in RAM outside their own screens: the menu and shops read them
from the key when they open.

### Overlay area (35 bytes, a union by mode)
| mode | contents |
|---|---|
| fight | party HP / MP / status 4 x 3 = 12, levels 4, enemy HP 4 (type comes from the formation id, 1), turn state 6 (phase, actor, target, enemy actor, pause, joystick edge), reward 4, temps 4 = 35 |
| menu / shop | cursor 2, list pointer 2, item + quantity 4, price 3, scroll 2 = 13 |
| text / dialog | six glyph pointers 12, text pointer 2, index, speed = 16 |
| SaveKey transfer | 8 byte buffer, address 2, count/length 3 = 13 |
| map mode | 8 view rows x 2 bytes + sentinel = 18 (`PLb`/`PRb`, table kernel), builder + kernel temps 9 = 27 |

**Draft 5:** the view rows are 2 bytes each (a 5 bit tile pattern + kind per half, expanded by ROM tables while the
picture is drawn), built and run on the 3F prototype in `game/` (see `docs/kernel_timing.md`). Map mode needs 27
bytes, so the fight is the largest overlay user (35, draft 6). Earlier drafts had 64 bytes of view rows here.

Never two of them at once. A fight does its key transfers only at its start, between turns, and at its end,
so the transfer buffer can share the fight's scratch bytes while no turn is running.

## 3. SaveKey layout (24LC256, 32 KB, right port: SDA pin 3, SCL pin 4)

* Base **`SK_BASE = $7C00`**, 512 bytes = 8 pages of 64. (`temple_of_fate` uses $7E00, Rockbot $7F40,
  S.A.V.I.O.R. $7F80/$7FE0: no overlap. Ask for a slot before any public release.)
* **One slot** (decided). The slot is the whole 512 bytes.
* **One event = one page write.** A page write is the chip's atomic unit, so a power cut leaves either the
  old or the new page. Data that changes together is placed in the same page.
* Every transfer is <= 8 bytes (the driver's buffer) and inside one page.

| page | address | holds | bytes |
|---|---|---|---|
| 0 | $7C00 | **header + progress**: `'L' 'D'` (2), version, flags (bit0 = a game exists), map id, px, py, facing (8), play time (3), **progress (1)**, one-off flags (256 bits = 32), spare 20 | 64 |
| 1 | $7C40 | **the party**: 4 records of 8 bytes (32), spare 32 | 64 |
| 2 | $7C80 | reserved (equipment, spells if they are ever needed) | 64 |
| 3 | $7CC0 | **economy**: gold (3), item counts (48 types x 1 byte), spare 13 | 64 |
| 4 | $7D00 | **world flags**: chests / events per map (16 maps x 2 bytes = 32), key items (64 bits = 8), shop and NPC state (24) | 64 |
| 5 | $7D40 | **counters** (kills, steps, chests) (8), spare 56 (the old quest table is gone: progress is the quest state) | 64 |
| 6-7 | $7D80 | reserved (options, high scores) | 128 |

Party record (**8 bytes**, draft 6). The party is fixed, so the **class is the slot** (0 warrior, 1 thief,
2 black mage, 3 white mage) and is not stored. Level, max HP, attack and defence are **derived** from
class + XP by ROM tables (`HP0/HPL/AT0/ATL/DFC` and the XP thresholds in `game/fight.asm`). HP is one byte (cap 255).
There is no equipment to store yet; when it comes it follows the story stage (decided: given, not swapped).

| offset | bytes | field |
|---|---|---|
| 0 | 3 | **hot block**: HP now, MP now, status |
| 3 | 2 | XP (16 bit) |
| 5 | 3 | spare |

One 8 byte transfer reads or writes a member; the four members are one 32 byte block of page 1.

Integrity: pages have no checksum (a byte write would force rewriting the whole page). The header's
`'L' 'D'` + version, written **last** when a new game is created, says "valid game". The chip's
ACK polling confirms each write finished. A wrong version = "new game".

## 4. Events: what is read, what is written

Ordering rule when an event needs two pages: **write the player's gain first, the flag last**, so a power
cut can only duplicate a reward, never lose one. (A cost, like a purchase, is one page write so it is atomic.)

| event | reads | writes |
|---|---|---|
| boot | page 0: position, progress (into RAM), play time | none |
| new game | none | pages 0-5, header last |
| enter a map | none | page 0: map id, px, py (7 bytes) |
| step (random fight counter) | none | none (RAM) |
| open a chest | page 4 flag byte | page 3 item byte (or gold), then page 4 flag byte |
| set a one-off flag (NPC, event) | 1 byte | 1 byte (page 0) |
| finish a stage (progress + 1) | none (RAM has it) | the reward, then the progress byte on page 0; RAM is updated after the write |
| talk to an NPC / check a door | 1-2 flag bytes (a door: RAM progress) | none |
| buy / sell | gold + item count (same page) | **one page-3 write** covering gold and item |
| use an item in the menu | item count, the member's hot block | page 3 item byte; hot block if it heals |
| open the menu | gold (3), 4 hot blocks, levels | none |
| **fight starts** | the 4 records (4 reads of 8 bytes): HP/MP/status into the overlay, XP only to get the level | none |
| a fight turn | nothing: attack and defence come from ROM tables by class and level | none |
| **fight won** | the 4 records (to add the XP) | page 3 gold first, then each member's record (HP/MP/status, XP). A fallen member gets up with 1 HP and no XP until there is an inn |
| fight lost | none | none (game over reloads from the key) |
| inn / rest | gold, hot blocks | hot blocks (HP/MP full) **first**, then gold |
| save point | none | page 0: position and play time (all else is already in the key) |

Everything is persistent the moment it happens. Only position and play time are written lazily
(on map change and at save points), so a cut loses at most the walk since the last one.

## 5. World progress (paths that open)

* `progress` is **1 byte in RAM**: the current stage of the story, 0 to 255. It only ever goes up by one.
* Every gate is a compare: `progress >= N` (a path opens, a door unlocks, a shop gets new stock),
  `progress == N` (an NPC says the line for this stage). One `cmp` and a branch.
* Overrides are a ROM table, sorted by map: `map, x, y, stage, tile`. When a map is entered (and when the stage
  advances) the engine applies the entries whose `stage <= progress` to the tile it reads. The map
  itself is not changed, so there is nothing to save but the counter.
* Fine grained facts that happen outside the sequence (a chest was opened) stay in the key as flags, page 4.

## 6. Timing

* Transfers happen in overscan / vblank, a few bytes per frame, as a **state machine** that runs
  one step per frame (like `SaveStepRun` in `temple_of_fate`, whose full checkpoint took ~570 lines).
* Each page write also needs the chip's ~5 ms write cycle before the next access (poll the ACK).
* A fight start is 4 reads and a fight end up to 4 member writes (each in its own page write): spread over
  frames behind a short "..." or fade, which the player takes as part of the fight transition.
* **To measure on the first build:** lines per byte for a read and for a write, to set how many bytes
  one frame may move. Until measured, assume one 8 byte read per frame and one write per frame.
* Wear: the 24LC256 is rated about a million writes per byte. Position (page 0) is written once per
  map change, not per step; HP/MP only at fight end and rests. The record pages are written once per fight,
  so even 10 fights an hour for a year is far below the limit.

## 7. Next

Build order: SaveKey driver + boot check (reuse `temple_of_fate/src/savekey.asm`), then this layout with a tiny
"walk, open a chest, set a milestone, reload" test, then the fight.

Still open, small:
1. New game when a save exists: how does the player erase it? (suggestion: hold fire at the title screen
   for 3 seconds, with a confirmation)
2. Is "SAVEKEY REQUIRED" acceptable on a emulator that has no SaveKey? Stella can emulate one
   (Stella 7: "SaveKey" in the controller settings), so it is, but it needs that setting on.

## 8. The fight (prototype, draft 6)

Built in `game/fight.asm` (bank 5) and `game/fightrun.asm` (fixed bank); tested headless by `tools/test_fight.py`.

* **Trigger:** 10 to 25 steps on grass or forest (a counter in RAM, random target); sea and cities are safe.
* **Formation:** picked by terrain plus one random bit: 0 two imps, 1 a wolf and two imps, 2 an ogre and two wolves.
  The enemy types (HP, attack, defence, XP, gold) are ROM tables; only each enemy's HP is in RAM.
* **Turns:** fixed order, party 0..3 then enemies 0..3. The party only attacks; up / down choose the target
  among the living enemies, fire attacks. Damage = attack + 0..7 - defence (party) or attack + 0..3 - defence (enemy), at least 1.
* **Screen:** the same table kernel as the map, no new kernel. Enemy i is a bar on the left, party member i a bar on
  the right (rows 2i and 2i+1). One tile of an enemy bar is 4 HP; a party bar is HP against its max in 5 steps.
  The acting member and the target are drawn in the "city" colour. No text yet.
* **Frame:** 262 lines on every fight frame, as on the map. The key transfers at the start and the end are not
  drawn (the screen is not refreshed while they run): a static "..." screen is still to do.
* **Code size:** the fight code is in its own 2K ROM bank. The fixed bank only has the frame loop, the random
  number generator and the call glue (engine now `$767` of 2048 bytes). The Kernel selects the table bank, so
  the frame skeleton cannot live in the bank that holds the fight code.
* **RAM in the prototype:** the fight variables are kept apart from the map ones (not overlaid yet): all of
  `game/main.asm` still fits under the stack.
* **Lost:** nothing is written; the game restarts from the key, as in the table of section 4.
