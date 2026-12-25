; ==============================================================================
; The battle screen: sprites + text. The fight is a static screen, so there is time for real pictures.
;   top    : 4 rows of 20 lines: enemy i (P0, double width) on the left, hero i (P1) on the right,
;            8 x 10 art lines drawn twice as tall, one colour per art line (gen/art.inc)
;   bottom : 4 lines of text, 12 characters of 3x5 pixels, the 48 pixel two player trick of temple_of_fate:
;            P0 and P1 with three copies each, six pointers to blocks of two characters (5 bytes each)
; Runs in the fixed bank; its data is in ARTBANK, which is selected for the whole picture.
; ==============================================================================
tPtr = tp

	MAC TEXTLINE		; one scanline of the 48 pixel string (as in temple_of_fate/src/text.asm)
	ldy #{1}
	lda (tPtr),y
	sta GRP0
	sta WSYNC
	lda (tPtr+2),y
	sta GRP1
	lda (tPtr+4),y
	sta GRP0
	lda (tPtr+6),y
	sta tmp
	lda (tPtr+8),y
	tax
	lda (tPtr+10),y
	tay
	lda tmp
	sta GRP1
	stx GRP0
	sty GRP1
	sta GRP0
	ENDM

; ---- vblank part: both players are sprites, in their columns
BattleSetup:
	subroutine
	lda artbk		; ARTBANK (fight) or TALKBANK: the same code and table layout in both
	sta $3F
	lda #0
	sta GRP0
	sta GRP1
	sta ENAM0
	sta ENAM1
	sta ENABL
	sta PF0
	sta PF1
	sta PF2
	sta CTRLPF
	sta VDELP0
	sta VDELP1
	sta REFP0
	sta REFP1
	sta HMCLR		; no leftover fine motion (the map's ball)
	lda #5			; P0: one copy, double width
	sta NUSIZ0
	lda #0
	sta NUSIZ1
	jsr SetBg		; the ground of the place: grass in the fields, rock in a town
	lda #XE
	ldx #0
	jsr PosObj
	lda #XH
	ldx #1
	jsr PosObj
	sta WSYNC
	sta HMOVE
	sta WSYNC
	sta HMCLR
	rts

; A = x, X = object (0 = P0, 1 = P1). The same code as temple_of_fate's TxPosObj: one WSYNC, the loop
; must not cross a page (a taken branch over a page costs a cycle).
	IF ((. + 6) & $FF) >= $FC
	align 256
	ENDIF
PosObj:
	subroutine
	sec
	sbc #POSADJ
	sta WSYNC
	sec
.div:	sbc #15
	bcs .div
	eor #7
	asl
	asl
	asl
	asl
	sta HMP0,x
	sta RESP0,x
	rts

; ---- the picture: 192 lines
BattleKernel:
	subroutine
	lda artbk		; ARTBANK (fight) or TALKBANK: the same code and table layout in both
	sta $3F
	sta WSYNC
	lda #0
	sta VBLANK
	ldx #TOPM
.top:	sta WSYNC
	dex
	bne .top
	lda #0
	sta tn
.row:	sta WSYNC		; gap of 3 lines: the pointers of the row are made while the timer runs
	lda #0
	sta GRP0
	sta GRP1
	lda #4			; INTIM reads 0 from (4-1) * 64 cycles on: ends inside the third line whatever RowSetup takes
	sta TIM64T
	ldx tn
	jsr RowSetup
.gw:	lda INTIM
	bne .gw
	ldy #19
.sl:	sta WSYNC
	lda (sp),y
	sta GRP0
	lda (sp+2),y
	sta COLUP0
	lda (sp+4),y
	sta GRP1
	lda (sp+6),y
	sta COLUP1
	dey
	bpl .sl
	inc tn
	lda tn
	cmp #4
	bne .row
	; ---- the text: both players become the 48 pixel string
	sta WSYNC
	lda #0
	sta GRP0
	sta GRP1
	sta COLUBK
	lda #3
	sta NUSIZ0
	sta NUSIZ1
	lda #1
	sta VDELP0
	sta VDELP1
	lda #0			; flush the delayed copies of GRP0 / GRP1 (they still held the last sprite line)
	sta GRP1
	sta GRP0
	sta GRP1
	lda #55
	ldx #0
	jsr PosObj
	lda #63
	ldx #1
	jsr PosObj
	sta WSYNC
	sta HMOVE
	sta WSYNC
	sta HMCLR
	lda #0
	sta tn
.tl:	sta WSYNC		; gap of 9 lines: the six pointers of the line (TxBuild takes up to ~540 cycles)
	lda #10
	sta TIM64T
	jsr TxBuild
.tw:	lda INTIM
	bne .tw
	jsr Draw2x
	inc tn
	lda tn
	cmp #4
	bne .tl
	ldx #TAILM
.tail:	sta WSYNC
	dex
	bne .tail
	lda #2
	sta VBLANK
	rts

Draw2x:
	subroutine
	sta WSYNC
	TEXTLINE 4
	TEXTLINE 4
	TEXTLINE 3
	TEXTLINE 3
	TEXTLINE 2
	TEXTLINE 2
	TEXTLINE 1
	TEXTLINE 1
	TEXTLINE 0
	TEXTLINE 0
	lda #0
	sta WSYNC
	sta GRP0
	sta GRP1
	sta GRP0
	sta GRP1
	rts

