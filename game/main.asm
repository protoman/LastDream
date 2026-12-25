; Last Dream - mapper test: scrolling overworld, 3E / 3F / SuperBank builds.
; Build with: dasm main.asm -f3 -DMAPPER=0|1|2   (see Makefile)
	processor 6502
	include "tia.inc"
	include "config.inc"
	include "mapinfo.inc"

; ---- zero page ----
	seg.u Vars
	org $80
PLb	ds 9			; view rows: pattern + kind of the left half (row 8 = sentinel)
PRb	ds 9			; same for the right half (bit 7 = the player's row)
BC	ds 2			; (the battle's 8 sprite pointers are PRb+3 .. BC+1)
px	ds 1			; player, world tile coordinates
py	ds 1
cx	ds 1			; camera = top-left tile of the 10x8 view
cy	ds 1
mp	ds 2
src	ds 2
row	ds 1
rowend	ds 1
pat	ds 1
zk	ds 1
lc	ds 1
rw	ds 1
nl	ds 1
wcnt	ds 1			; map frame counter: the water swaps its tones every 32 frames
mapbk	ds 1			; the bank of the map in view: MAPBANK (world) or TOWNBANK
artbk	ds 1			; the art bank of the battle / talk screen
cL	ds 1			; the row's left colour (tone A), kernel
cR	ds 1			; the row's right colour
bm	ds 1			; 0 in a band of tone A, BANDX in a band of tone B
tmp	ds 1
tmp2	ds 1
mtmp	ds 1
nx	ds 1
ny	ds 1
mvd	ds 1
oldfire	ds 1
prog	ds 1			; story stage (mirror of the key)
face	ds 1			; the hero: 0 down, 1 up, 2 left, 3 right
anim	ds 1			; walking frame, changes at every step
SkBuf	ds 8			; SaveKey transfer buffer
SkB	ds 1
SkT	ds 1
SkL	ds 1
SkN	ds 1
; ---- fight (docs/ram_and_save.md: these will share the overlay area, the prototype keeps them apart)
mode	ds 1			; 0 = map, 1 = fight
steps	ds 1			; steps since the last fight
nenc	ds 1			; steps until the next one
rng	ds 1			; 8 bit LFSR, never 0
ftrn	ds 1			; tile under the player when the fight began (0 grass, 1 forest)
fend	ds 1			; 0 running, 1 won, 2 lost
form	ds 1			; formation id
fs	ds 1			; 0 = the party chooses, 1 = the enemies act
fa	ds 1			; acting party member
ft	ds 1			; target enemy
ea	ds 1			; acting enemy
ftm	ds 1			; pause (frames) after an action
fjoy	ds 1			; joystick bits of the last frame (edges)
fhp	ds 4			; party HP / MP / status (the hot blocks) and level
fmp	ds 4
fst	ds 4
flv	ds 4
ehp	ds 4			; enemy HP
ety	ds 4			; enemy type of each slot (0 = none), from the formation in ROM
bmsg	ds 1			; battle text: message id (MSG_xxx) and its number
bnum	ds 1
tn	ds 1			; battle kernel: text line, sprite row, message index
mi	ds 1
fcnt	ds 1			; frame counter of the fight (the highlight blinks)
rwxp	ds 2			; reward of the fight
rwgd	ds 2
fa2	ds 1			; temporaries
ftmp	ds 1
ftmp2	ds 1
ftmp3	ds 1
; the battle kernel's pointers live where the map keeps its view rows (not used during a fight; the
; sentinel PLb+8 is put back when the fight ends): 12 bytes of text pointers + 8 of sprite pointers
opx = rwxp		; where the world map was left (the town: no fights, so the reward bytes are free)
opy = rwxp+1
npc = fa		; the town talk screen (no fight runs then): the NPC, its page counter
dpg = ftm
nsp = ehp		; the NPC sprite in view (town map): 2 bytes shape pointer, 2 bytes colour pointer (the enemy slots
ncp = ehp+2		; are free while the map runs; NpcFind makes them again whenever the map comes back)
nrw = ety		; the row (1..8, as the kernel counts: rw) it is on, 0 = no NPC in view
nxp = ety+1		; its x position for SetHorizPos
tp = PLb
sp = PRb+3
VAREND = *
	IF VAREND > $F2
	ERR			; the stack lives in $F2-$FF
	ENDIF

	seg Code
	IF MAPPER == MAPPER_SB
; ---------------------------------------------------------------------------
; SuperBank: 32 banks of 4K. Lower 2K = the engine, identical in every bank,
; upper 2K = the data window. Bank n is selected by touching $0800+n.
; ---------------------------------------------------------------------------
BANKNO	SET 0
	REPEAT 32
	org BANKNO * $1000
	rorg $1000
	include "engine.asm"
	IF * > $1800
	ERR
	ENDIF
	org BANKNO * $1000 + $800
	rorg $1800
	IF BANKNO == MAPBANK
	include "map.inc"
	ENDIF
	org BANKNO * $1000 + $800 + $7F0
	rorg $1FF0
	.byte BANKNO ^ $5A
	org BANKNO * $1000 + $FFA
	rorg $1FFA
	.word Start, Start, Start
BANKNO	SET BANKNO + 1
	REPEND
	ELSE
; ---------------------------------------------------------------------------
; 3E / 3F: 31 data banks of 2K that show up at $1000-$17FF, the engine in the
; last 2K that is always at $1800-$1FFF.
; ---------------------------------------------------------------------------
BANKNO	SET 0
	REPEAT 31
	org BANKNO * $800
	rorg $1000
	IF BANKNO == MAPBANK
	include "map.inc"
	ELSE
	IF BANKNO == TABBANK
SEAC	SET COL_SEA
	include "tabs.inc"
	include "kernel.asm"
	ELSE
	IF BANKNO == TABBANK2
SEAC	SET COL_SEA ^ BANDX
	include "tabs.inc"
	include "kernel.asm"
	ELSE
	IF BANKNO == FBANK
	include "fight.asm"
	ELSE
	IF BANKNO == ARTBANK
	include "art_tab.inc"
	include "battletx.asm"
	include "art_dat.inc"
	ELSE
	IF BANKNO == TALKBANK
	include "talk_tab.inc"
	include "battletx.asm"
	include "talk_dat.inc"
	include "talk_npcs.inc"
	ELSE
	IF BANKNO == TOWNBANK
	include "town.inc"
	ELSE
	.byte 0			; (raw output starts at the first byte written)
	ENDIF
	ENDIF
	ENDIF
	ENDIF
	ENDIF
	ENDIF
	ENDIF
	org BANKNO * $800 + $7F0
	rorg $17F0
	.byte BANKNO ^ $5A
BANKNO	SET BANKNO + 1
	REPEND
	org $F800
	rorg $1800
	include "engine.asm"
	org $FFFA
	rorg $1FFA
	.word Start, Start, Start
	ENDIF
