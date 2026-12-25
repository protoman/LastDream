; Last Dream textured, 3F / SuperBank. Only the engine is assembled here; tools/mkrom.py
; puts it together with the pre-rendered banks.   dasm main.asm -f3 -DMAPPER=1|2 -I../gen_rom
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
sp	ds 2
tmp	ds 1
tmp2	ds 1
mtmp	ds 1
nx	ds 1
ny	ds 1
mvd	ds 1
tres	ds 1
arm	ds 1
tfr	ds 2
ys	ds 1
yA	ds 1
yB	ds 1
yC	ds 1

	seg Code
	IF MAPPER == MAPPER_SB
	org $1000
	rorg $1000
	ELSE
	org $1800
	rorg $1800
	ENDIF
	include "engine.asm"
