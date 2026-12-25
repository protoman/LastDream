; Last Dream - textured overworld, 3E (64K ROM + cart RAM).
; dasm main.asm -f3 -I../gen_gfx
	processor 6502
	include "tia.inc"
	include "config.inc"
	include "mapinfo.inc"

	seg.u Vars
	org $80
BC	ds 8
px	ds 1
py	ds 1
cx	ds 1
cy	ds 1
mp	ds 2
src	ds 2
dst	ds 2
gp	ds 2
dr	ds 2
dw	ds 2
tid	ds 10
tmp	ds 1
tmp2	ds 1
mtmp	ds 1
ctmp	ds 1
nx	ds 1
ny	ds 1
oldfire	ds 1
tres	ds 1
arm	ds 1
tfr	ds 2
fbank	ds 1			; RAM bank on screen
bback	ds 1			; RAM bank being built
busy	ds 1
brow	ds 1
zl	ds 1
zr	ds 1
r8	ds 1
ci	ds 1
ci2	ds 1
fcnt	ds 1

	seg Code
BANKNO	SET 0
	REPEAT 31
	org BANKNO * $800
	rorg $1000
	IF BANKNO == MAPBANK
	include "map.inc"
	ELSE
	.byte 0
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
