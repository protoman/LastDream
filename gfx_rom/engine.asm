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
; Game. No RAM to build pictures in: the bank selected for camera column cx
; already holds the finished picture lines for every map row.
; ===========================================================================
GameStart:
	subroutine
.rel:	lda INPT4
	bpl .rel
	lda #15
	sta px
	lda #16
	sta py
	lda #0
	sta mvd
	lda #COL_GRASS
	sta COLUBK
	lda #COL_PLAYER
	sta COLUP1
	lda #0
	sta CTRLPF
	sta NUSIZ1
	sta GRP1
	lda #82
	ldx #1
	jsr SetHorizPos
	sta WSYNC
	sta HMOVE
	jsr SetCam

MainLoop:
	subroutine
	DOVSYNC
	lda #44
	sta TIM64T
	jsr Prep
.vw:	lda INTIM
	bne .vw
	jsr Kernel
	lda #36
	sta TIM64T
	jsr Input
.ow:	lda INTIM
	bne .ow
	sta WSYNC
	jmp MainLoop

; per frame: first picture line (cy*8), where the 3 kernel phases end, the sprite
; pointer (sp + Y = SPR for the first sprite line), and the bank for this camera column
Prep:
	subroutine
	lda cy
	asl
	asl
	asl
	sta ys
	clc
	adc #32
	sta yA
	sta tmp
	clc
	adc #8
	sta yB
	clc
	adc #24
	sta yC
	lda #<SPR
	sec
	sbc tmp
	sta sp
	lda #>SPR
	sbc #0
	sta sp+1
	lda cx
	SELA
	rts

; ---------------------------------------------------------------------------
; Kernel: lines ys .. ys+63, 3 scanlines each. Three phases (rows above the player,
; the player's row, rows below): only the player's row writes the sprite.
; ---------------------------------------------------------------------------
Kernel:
	subroutine
	ldy ys
	lda #0
	sta WSYNC
	sta VBLANK
	jmp .a1
.la:	sta WSYNC
.a1:	PLAIN
	sta WSYNC
	PLAIN
	sta WSYNC
	PLAIN
	iny
	cpy yA
	beq .pb
	jmp .la
.pb:
.lb:	sta WSYNC
	PLAIN
	lda (sp),y
	sta GRP1
	sta WSYNC
	PLAIN
	sta WSYNC
	PLAIN
	iny
	cpy yB
	beq .pc
	jmp .lb
.pc:	lda #0
	sta GRP1
.lc:	sta WSYNC
	PLAIN
	sta WSYNC
	PLAIN
	sta WSYNC
	PLAIN
	iny
	cpy yC
	beq .end
	jmp .lc
.end:	sta WSYNC
	lda #2
	sta VBLANK
	rts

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

Input:
	subroutine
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
	bcs .out
	dey
.cand:	stx nx
	sty ny
	lda #TILEBANK
	SELA
	ldx nx
	ldy ny
	jsr MapPtr
	ldy #0
	lda (mp),y
	cmp #2
	beq .out
	lda nx
	sta px
	lda ny
	sta py
	lda #MOVEDELAY
	sta mvd
	jmp SetCam
.out:	rts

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

; X = x, Y = y  ->  mp = MAPWIN + y*32 + x
MapPtr:
	subroutine
	tya
	lsr
	lsr
	lsr
	clc
	adc #>MAPWIN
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

	include "sprite.inc"
	echo "engine size:", (* - ENGINE_START), "bytes of 2048"
