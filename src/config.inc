; ---------------------------------------------------------------------------
; Mapper selection (dasm -DMAPPER=n) and the macros that hide the differences
;   0 = 3E  64K ROM (32 x 2K banks) + up to 32K RAM (1K banks)
;   1 = 3F  64K ROM (32 x 2K banks)
;   2 = SB  128K ROM (32 x 4K banks, SuperBank)
; In every build the code lives in a part of the cart that never switches and
; the map data sits in a 2K "window" that does:
;   3E / 3F : code in the fixed last 2K ($1800-$1FFF), window at $1000-$17FF
;   SB      : the same 2K of code is copied into the lower half of EVERY bank
;             ($1000-$17FF), window at $1800-$1FFF
; ---------------------------------------------------------------------------
MAPPER_3E = 0
MAPPER_3F = 1
MAPPER_SB = 2

	IF MAPPER == MAPPER_SB
WINBASE = $1800
	ELSE
WINBASE = $1000
	ENDIF

	IFNCONST AUTOSTART
AUTOSTART = 0		; 1 = skip the test screen (used for screenshots)
	ENDIF

	IFNCONST DEMO
DEMO = 0		; 1 = hold right, 2 = hold right + press fire once per step (tests only)
	ENDIF

MAPBANK = 3		; ROM bank that holds the 32x32 map
MARKOFS = $7F0		; every bank has (bank ^ $5A) at this window offset
MARKADDR = WINBASE + MARKOFS

PROW = 4		; view row / column where the player stands
ROWLINES = 24		; scanlines per tile row (8 rows = 192 lines)
MOVEDELAY = 7		; frames between two steps

; NTSC colours (PAL-M uses the same timing, the hues differ a little)
COL_GRASS  = $C8
COL_FOREST = $C2
COL_SEA    = $86
COL_CITY   = $0E
COL_PLAYER = $46
COL_OK     = $C8
COL_FAIL   = $44
COL_NA     = $04

; ---- select a ROM bank into the window (constant bank number) ----
	MAC SELROM
	IF MAPPER == MAPPER_SB
	bit $0800 + {1}
	ELSE
	lda #{1}
	sta $3F
	ENDIF
	ENDM

; ---- select whatever holds the map for reading (RAM bank 0 on 3E) ----
	MAC SELMAP
	IF MAPPER == MAPPER_3E
	lda #0
	sta $3E
	ELSE
	SELROM MAPBANK
	ENDIF
	ENDM

; ---- one bank of the ROM bank test: tmp |= marker ^ expected ----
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
