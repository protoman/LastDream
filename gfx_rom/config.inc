; Textured build for the mappers without cart RAM: 3F (MAPPER=1) and SuperBank (MAPPER=2).
; The pictures are pre-rendered in ROM, see tools/mkrom.py.
MAPPER_3E = 0
MAPPER_3F = 1
MAPPER_SB = 2

	IF MAPPER == MAPPER_SB
WINBASE = $1800
	ELSE
WINBASE = $1000
	ENDIF

MAPBANK = 0		; bank whose first 1K the test screen checksums
MARKOFS = $0FF		; every bank has (bank ^ $5A) here (plane 0, row 31: never shown)
MARKADDR = WINBASE + MARKOFS
TILEBANK = 22		; bank with the 32x32 tile ids (collision)
MAPWIN = WINBASE + $400
MOVEDELAY = 7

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

; planes of the window: 256 bytes each, indexed by map_row*8 + bitmap_row
P_L0 = WINBASE
P_L1 = WINBASE + $100
P_L2 = WINBASE + $200
P_R0 = WINBASE + $300
P_R1 = WINBASE + $400
P_R2 = WINBASE + $500
P_CL = WINBASE + $600
P_CR = WINBASE + $700

	MAC SELROM
	IF MAPPER == MAPPER_SB
	bit $0800 + {1}
	ELSE
	lda #{1}
	sta $3F
	ENDIF
	ENDM

; bank number in A
	MAC SELA
	IF MAPPER == MAPPER_SB
	tax
	lda $0800,x
	ELSE
	sta $3F
	ENDIF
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

; one scanline, starts at cycle 0, ends at cycle 57 (timing notes in ../README.md)
	MAC PLAIN
	lda P_L0,y
	sta PF0
	lda P_CL,y
	sta COLUPF
	lda P_L1,y
	sta PF1
	lda P_L2,y
	sta PF2
	ldx P_CR,y
	lda P_R0,y
	sta PF0
	lda P_R1,y
	sta.w PF1
	stx COLUPF
	lda P_R2,y
	sta PF2
	ENDM
