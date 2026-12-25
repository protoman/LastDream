; ---------------------------------------------------------------------------
; Engine, shared by the three builds. Everything here must fit in 2K.
; ---------------------------------------------------------------------------
ENGINE_START = *

Start:
	subroutine
	sei
	cld
	ldx #$FF
	txs
	lda #0
	ldx #$7F
.clr:	sta $80,x		; zero page RAM only (never touch $00-$3F: 3F decodes it)
	dex
	bpl .clr
	lda #2
	sta VBLANK
	lda #0
	sta PF0
	sta PF1
	sta PF2
	sta GRP0
	sta GRP1
	sta ENAM0
	sta ENAM1
	sta ENABL
	sta CTRLPF
	jsr RunTests
	IF AUTOSTART == 0
	jsr TestScreen
	ENDIF
	jmp GameStart

; ===========================================================================
; Self test: what the cart can do, shown as coloured bars
;  bit0 ROM banks 1,2,4,8,16 answer with their own marker
;  bit1 the map bank reads back with the right checksum
;  3E only:
;  bit2 RAM bank 0 write / read back   bit3..6 RAM 4K, 8K, 16K, 32K are
;  separate banks   bit7 map copied ROM -> RAM and read back OK
; ===========================================================================
RunTests:
	subroutine
	lda #0
	sta tres
	sta tmp
	TESTBANK 1
	TESTBANK 2
	TESTBANK 4
	TESTBANK 8
	TESTBANK 16
	lda tmp
	bne .t1
	lda tres
	ora #$01
	sta tres
.t1:
	SELROM MAPBANK
	jsr ChkWin
	cmp #MAP_CHK
	bne .t2
	lda tres
	ora #$02
	sta tres
.t2:
	IF MAPPER == MAPPER_3E
	jsr Test3E
	ENDIF
	rts

; sum of the 1K at WINBASE (whatever is selected there) -> A
ChkWin:
	subroutine
	lda #<WINBASE
	sta mp
	lda #>WINBASE
	sta mp+1
	lda #0
	ldx #4
.page:	ldy #0
.b:	clc
	adc (mp),y
	iny
	bne .b
	inc mp+1
	dex
	bne .page
	rts

	IF MAPPER == MAPPER_3E
Test3E:
	subroutine
	lda #0
	sta $3E			; RAM bank 0 into the window
	ldy #0
.w:	tya
	eor #$A5
	sta $1400,y		; write port is $1400-$17FF
	sta $1700,y
	iny
	bne .w
	ldy #0
.r:	tya
	eor #$A5
	cmp $1000,y		; read port is $1000-$13FF
	bne .f0
	cmp $1300,y
	bne .f0
	iny
	bne .r
	lda tres
	ora #$04
	sta tres
.f0:
	lda #4
	jsr TestRamN
	bne .n8
	lda tres
	ora #$08
	sta tres
.n8:	lda #8
	jsr TestRamN
	bne .n16
	lda tres
	ora #$10
	sta tres
.n16:	lda #16
	jsr TestRamN
	bne .n32
	lda tres
	ora #$20
	sta tres
.n32:	lda #32
	jsr TestRamN
	bne .cp
	lda tres
	ora #$40
	sta tres
.cp:	jsr CopyMap
	lda #0
	sta $3E
	jsr ChkWin
	cmp #MAP_CHK
	bne .done
	lda tres
	ora #$80
	sta tres
.done:	rts

; A = number of 1K RAM banks to check. Z set when they are all separate.
TestRamN:
	subroutine
	sta tmp2
	ldx #0
.w:	stx $3E
	txa
	eor #$C3
	sta $1402
	inx
	cpx tmp2
	bne .w
	ldx #0
.r:	stx $3E
	txa
	eor #$C3
	cmp $1002
	bne .fail
	inx
	cpx tmp2
	bne .r
	lda #0
	rts
.fail:	lda #1
	rts

; map: ROM bank MAPBANK -> RAM bank 0, byte by byte (both are windowed at $1000)
CopyMap:
	subroutine
	lda #0
	sta src
	sta dst
	lda #>WINBASE
	sta src+1
	lda #(>WINBASE) + 4
	sta dst+1
	ldx #4
.page:	ldy #0
.b:	lda #MAPBANK
	sta $3F
	lda (src),y
	sta tmp
	lda #0
	sta $3E
	lda tmp
	sta (dst),y
	iny
	bne .b
	inc src+1
	inc dst+1
	dex
	bne .page
	rts
	ENDIF

; ===========================================================================
; Test screen: eight bars of 24 lines, green = ok, red = failed, grey = n/a.
; Press fire to start.
; ===========================================================================
	IF MAPPER == MAPPER_3E
NAMASK = $00
	ELSE
NAMASK = $FC
	ENDIF

TestScreen:
	subroutine
	lda tres
	sta tmp
	lda #NAMASK
	sta tmp2
	ldx #0
.c:	lsr tmp
	lda #COL_FAIL
	bcc .s1
	lda #COL_OK
.s1:	lsr tmp2
	bcc .s2
	lda #COL_NA
.s2:	sta BC,x
	inx
	cpx #8
	bne .c
	lda #0
	sta arm
	sta tfr
	sta tfr+1
.frame:
	DOVSYNC
	lda #44
	sta TIM64T
.v:	lda INTIM
	bne .v
	lda #0
	ldx #0
	sta WSYNC
	sta VBLANK
.s:	lda BC,x
	sta COLUBK
	ldy #19
.l:	sta WSYNC
	dey
	bne .l
	sta WSYNC
	lda #0
	sta COLUBK
	ldy #3
.g:	sta WSYNC
	dey
	bne .g
	inx
	cpx #8
	sta WSYNC
	bne .s
	lda #2
	sta VBLANK
	lda #36
	sta TIM64T
	inc tfr			; no fire after ~8.5 s: start anyway
	bne .nt
	inc tfr+1
	lda tfr+1
	cmp #2
	bcs .exit
.nt:	lda INPT4
	bmi .up
	lda arm
	bne .exit
	jmp .ow
.up:	lda #1
	sta arm
.ow:	lda INTIM
	bne .ow
	sta WSYNC
	jmp .frame
.exit:	rts

; ===========================================================================
; Game
; ===========================================================================
GameStart:
	subroutine
.rel:	lda INPT4		; wait until fire is let go
	bpl .rel
	lda #15
	sta px
	lda #16
	sta py
	lda #$80
	sta oldfire
	lda #2
	sta EN+PROW
	lda #COL_GRASS
	sta COLUBK
	lda #COL_PLAYER
	sta COLUPF
	lda #$32		; score mode (left/right half colours), 8 pixel ball
	sta CTRLPF
	lda #84
	ldx #4
	jsr SetHorizPos
	sta WSYNC
	sta HMOVE
	jsr SetCam
	SELMAP
	lda #0
	sta row
	lda #8
	sta rowend
	jsr BuildRows

MainLoop:
	subroutine
	DOVSYNC
	lda #44
	sta TIM64T
	SELMAP
	lda #3
	sta row
	lda #8
	sta rowend
	jsr BuildRows
.vw:	lda INTIM
	bne .vw
	jsr Kernel
	lda #36
	sta TIM64T
	SELMAP
	jsr Input
	lda #0
	sta row
	lda #3
	sta rowend
	jsr BuildRows
.ow:	lda INTIM
	bne .ow
	sta WSYNC
	jmp MainLoop

; ---------------------------------------------------------------------------
; Joystick: one step every MOVEDELAY frames, sea blocks. 3E: fire plants a
; tree (or removes it) under the player, straight into cart RAM.
; ---------------------------------------------------------------------------
Input:
	subroutine
	IF MAPPER == MAPPER_3E
	IF DEMO >= 2
	lda #$80
	ldx mvd
	cpx #3
	bne .df
	lda #0
.df:
	ELSE
	lda INPT4
	ENDIF
	and #$80
	sta tmp2
	bne .fdone
	lda oldfire
	beq .fdone
	jsr Plant
.fdone:	lda tmp2
	sta oldfire
	ENDIF
	lda mvd
	beq .try
	dec mvd
	rts
.try:
	IF DEMO
	lda #$7F
	ELSE
	lda SWCHA
	ENDIF
	ldx px
	ldy py
	asl
	bcs .nR
	inx
	jmp .cand
.nR:	asl
	bcs .nL
	dex
	jmp .cand
.nL:	asl
	bcs .nD
	iny
	jmp .cand
.nD:	asl
	bcs .none
	dey
.cand:	stx nx
	sty ny
	jsr MapPtr
	ldy #0
	lda (mp),y
	cmp #2
	beq .none
	lda nx
	sta px
	lda ny
	sta py
	lda #MOVEDELAY
	sta mvd
	jmp SetCam
.none:	rts

	IF MAPPER == MAPPER_3E
Plant:
	subroutine
	ldx px
	ldy py
	jsr MapPtr
	ldy #0
	lda (mp),y
	beq .grow
	cmp #1
	bne .out
	lda #0
	beq .put
.grow:	lda #1
.put:	pha
	lda mp+1
	clc
	adc #4			; write port = read port + $400
	sta mp+1
	pla
	sta (mp),y
.out:	rts
	ENDIF

SetCam:
	subroutine
	lda px
	sec
	sbc #5
	sta cx
	lda py
	sec
	sbc #4
	sta cy
	rts

; X = x, Y = y  ->  mp = WINBASE + y*32 + x
MapPtr:
	subroutine
	tya
	lsr
	lsr
	lsr
	clc
	adc #>WINBASE
	sta mp+1
	tya
	asl
	asl
	asl
	asl
	asl
	stx mtmp
	clc
	adc mtmp
	sta mp
	bcc .n
	inc mp+1
.n:	rts

; ---------------------------------------------------------------------------
; BuildRows: rows row..rowend-1 of the view (10 tiles each) -> playfield bytes.
; Each half screen is 5 tiles of 4 playfield bits: PF0 = 1 tile, PF1 = 2, PF2 = 2.
; zl / zr collect the OR of the tile types of the half: that picks its colour.
; ---------------------------------------------------------------------------
BuildRows:
	subroutine
	lda cy
	clc
	adc row
	tay
	ldx cx
	jsr MapPtr
.brow:	ldy #0
	lda (mp),y
	sta zl
	tax
	lda HIT,x
	sta T0
	iny
	lda (mp),y
	tax
	ora zl
	sta zl
	lda HIT,x
	sta T1
	iny
	lda (mp),y
	tax
	ora zl
	sta zl
	lda LOT,x
	ora T1
	sta T1
	iny
	lda (mp),y
	tax
	ora zl
	sta zl
	lda LOT,x
	sta T2
	iny
	lda (mp),y
	tax
	ora zl
	sta zl
	lda HIT,x
	ora T2
	sta T2
	iny
	lda (mp),y
	sta zr
	tax
	lda HIT,x
	sta T3
	iny
	lda (mp),y
	tax
	ora zr
	sta zr
	lda HIT,x
	sta T4
	iny
	lda (mp),y
	tax
	ora zr
	sta zr
	lda LOT,x
	ora T4
	sta T4
	iny
	lda (mp),y
	tax
	ora zr
	sta zr
	lda LOT,x
	sta T5
	iny
	lda (mp),y
	tax
	ora zr
	sta zr
	lda HIT,x
	ora T5
	sta T5
	lda row			; the player's tile is left empty: the ball is drawn there
	cmp #PROW
	bne .nh
	lda #0
	sta T3
.nh:	ldx row
	lda T0
	sta L0,x
	lda T1
	sta L1,x
	lda T2
	sta L2,x
	lda T3
	sta R0,x
	lda T4
	sta R1,x
	lda T5
	sta R2,x
	ldy zl
	lda COLT,y
	sta CL,x
	ldy zr
	lda COLT,y
	sta CR,x
	lda mp
	clc
	adc #32
	sta mp
	bcc .nc
	inc mp+1
.nc:	inc row
	lda row
	cmp rowend
	beq .out
	jmp .brow
.out:	rts

; ---------------------------------------------------------------------------
; Kernel: 8 tile rows x 24 lines. The playfield is rewritten on every line
; (left half early, right half after the beam has passed the left one), the
; colours of the two halves and the ball are set on the first line of a row.
; Timing notes in README.md.
; ---------------------------------------------------------------------------
Kernel:
	subroutine
	lda #0
	ldx #0
	sta WSYNC
	sta VBLANK
.tl:	lda L0,x
	sta PF0
	lda CL,x
	sta COLUP0
	lda L1,x
	sta PF1
	lda L2,x
	sta PF2
	lda R0,x
	sta PF0
	lda CR,x
	sta COLUP1
	lda R1,x
	sta PF1
	lda R2,x
	sta PF2
	lda EN,x
	sta ENABL
	ldy #(ROWLINES - 1)
.in:	sta WSYNC
	lda L0,x
	sta PF0
	lda L1,x
	sta PF1
	lda L2,x
	sta PF2
	lda R0,x
	nop
	nop
	nop
	sta PF0
	lda R1,x
	nop
	nop
	sta PF1
	lda R2,x
	nop
	sta PF2
	dey
	bne .in
	inx
	cpx #8
	beq .end
	sta WSYNC
	jmp .tl
.end:	sta WSYNC
	lda #2
	sta VBLANK
	rts

; A = x position, X = object (4 = ball). Fine position applied by HMOVE.
SetHorizPos:
	subroutine
	sta WSYNC
	sec
.d:	sbc #15
	bcs .d
	eor #7
	asl
	asl
	asl
	asl
	sta HMP0,x
	sta RESP0,x
	rts

; ---------------------------------------------------------------------------
; Tables. PF bits per tile type: 0 grass, 1 forest, 2 sea, 4 city
; ---------------------------------------------------------------------------
HIT:	.byte $00,$F0,$F0,$F0,$F0
	subroutine
LOT:	.byte $00,$0F,$0F,$0F,$0F
	subroutine
; colour of a half = indexed by the OR of its tile types
COLT:	.byte COL_GRASS,COL_FOREST,COL_SEA,COL_SEA,COL_CITY,COL_CITY,COL_CITY,COL_CITY
	subroutine

	echo "engine size:", (* - ENGINE_START), "bytes of 2048"
