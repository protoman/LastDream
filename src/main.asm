; Last Dream - mapper test: scrolling overworld, 3E / 3F / SuperBank builds.
; Build with: dasm main.asm -f3 -DMAPPER=0|1|2   (see Makefile)
	processor 6502
	include "tia.inc"
	include "config.inc"
	include "mapinfo.inc"

; ---- zero page ----
	seg.u Vars
	org $80
L0	ds 8			; per view row: playfield bytes, left half
L1	ds 8
L2	ds 8
R0	ds 8			; right half
R1	ds 8
R2	ds 8
CL	ds 8			; colour of the left / right half
CR	ds 8
EN	ds 8			; ball enable per row
BC	ds 8			; test screen: bar colours
px	ds 1			; player, world tile coordinates
py	ds 1
cx	ds 1			; camera = top-left tile of the 10x8 view
cy	ds 1
mp	ds 2
src	ds 2
dst	ds 2
row	ds 1
rowend	ds 1
T0	ds 1
T1	ds 1
T2	ds 1
T3	ds 1
T4	ds 1
T5	ds 1
zl	ds 1
zr	ds 1
tmp	ds 1
tmp2	ds 1
mtmp	ds 1
nx	ds 1
ny	ds 1
mvd	ds 1
oldfire	ds 1
tres	ds 1
arm	ds 1
tfr	ds 2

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
	.byte 0			; (raw output starts at the first byte written)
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
