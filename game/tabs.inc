; Kernel tables, 6 x 256 bytes, indexed by a view row byte:
;   bits 0-4 = tiles 0-4 of the half on/off, bits 5-6 = kind, bit 7 = player row
; (this file is assembled at the start of its bank: every table sits on a page boundary)
; PF layout of a half: PF0 = tile 0 (high nibble), PF1 = tiles 1,2 (high, low), PF2 = tiles 3,4 (low, high)
; Every tile is 4 playfield pixels, all on (the two tones come from the colour bands of the kernel).
; In the registers PF0 bits 4..7 run left to right, PF1 bits 7..0, PF2 bits 0..7.
IDX	SET 0
	REPEAT 256
KD	SET (IDX >> 5) & 3
HI	SET $F0
	.byte ((IDX & 1) * HI)
IDX	SET IDX + 1
	REPEND
IDX	SET 0
	REPEAT 256
KD	SET (IDX >> 5) & 3
HI	SET $F0
LO	SET $0F
	.byte (((IDX >> 1) & 1) * HI) | (((IDX >> 2) & 1) * LO)
IDX	SET IDX + 1
	REPEND
IDX	SET 0
	REPEAT 256
KD	SET (IDX >> 5) & 3
HI	SET $F0
LO	SET $0F
	.byte (((IDX >> 3) & 1) * LO) | (((IDX >> 4) & 1) * HI)
IDX	SET IDX + 1
	REPEND
; colour of a half (CTX, used for both halves); $80 = the sentinel row: colour 0 ends the picture
IDX	SET 0
	REPEAT 256
	IF IDX == $80
	.byte 0
	ELSE
	IF ((IDX >> 5) & 3) == 0
	IF (IDX & $1F) != 0
	.byte COL_MOUNT		; kind 0 with pattern bits: mountains
	ELSE
	.byte COL_GRASS
	ENDIF
	ENDIF
	IF ((IDX >> 5) & 3) == 1
	.byte COL_FOREST
	ENDIF
	IF ((IDX >> 5) & 3) == 2
	.byte SEAC
	ENDIF
	IF ((IDX >> 5) & 3) == 3
	.byte COL_CITY
	ENDIF
	ENDIF
IDX	SET IDX + 1
	REPEND
