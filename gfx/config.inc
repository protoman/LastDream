; Textured build, 3E only. See ../README.md.
WINBASE = $1000		; 3E window: ROM bank or RAM bank, $1000-$17FF
MAPBANK = 3		; ROM bank with the 32x32 map
MARKOFS = $7F0
MARKADDR = WINBASE + MARKOFS
PROW = 4		; view row where the player stands

	IFNCONST AUTOSTART
AUTOSTART = 0
	ENDIF
	IFNCONST DEMO
DEMO = 0
	ENDIF

COL_GRASS  = $C8
COL_PLAYER = $46
COL_OK     = $C8
COL_FAIL   = $44
COL_NA     = $04

; RAM bank layout (both picture buffers, one per bank). 64 bytes per array,
; one entry per 3 scanlines (8 per tile row). Read port $1000+, write port $1400+.
B_L0 = $1000
B_L1 = $1040
B_L2 = $1080
B_R0 = $10C0
B_R1 = $1100
B_R2 = $1140
B_CL = $1180		; colour of the left half, per line
B_CR = $11C0		; colour of the right half
B_SP = $1200		; player sprite
WP   = $0400		; write port = read port + WP

	MAC SELROM
	lda #{1}
	sta $3F
	ENDM

	MAC TESTBANK
	SELROM {1}
	lda MARKADDR
	eor #({1} ^ $5A)
	ora tmp
	sta tmp
	ENDM

	MAC DOVSYNC
	lda #2
	sta VSYNC
	sta WSYNC
	sta WSYNC
	sta WSYNC
	lda #0
	sta VSYNC
	ENDM

; one scanline of the picture (see engine.asm, Kernel). Starts at cycle 0 of the line.
	MAC SCAN
	lda B_L0,y
	sta PF0
	lda B_CL,y
	sta COLUPF
	lda B_L1,y
	sta PF1
	lda B_L2,y
	sta PF2
	ldx B_CR,y
	lda B_R0,y
	sta PF0
	lda B_R1,y
	sta.w PF1
	stx COLUPF		; colour of the right half, right at the middle of the line
	lda B_R2,y
	sta PF2
	lda B_SP,y
	sta GRP1
	ENDM
