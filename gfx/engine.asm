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
	jsr Test3E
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

; ===========================================================================
; Test screen: eight bars of 24 lines, green = ok, red = failed, grey = n/a.
; Press fire to start.
; ===========================================================================
NAMASK = $00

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
; The picture is 64 "lines" (8 tile rows x 8 bitmap rows), each shown for 3
; scanlines. Every line is 8 bytes in a RAM bank: 6 playfield bytes, one colour
; per half screen, one player sprite byte. Two RAM banks hold two pictures: one
; is on screen, the other is rebuilt one tile row per frame and then swapped in.
; ===========================================================================
GameStart:
	subroutine
.rel:	lda INPT4
	bpl .rel
	lda #15
	sta px
	lda #16
	sta py
	lda #$80
	sta oldfire
	lda #0
	sta busy
	sta fcnt
	lda #1
	sta $3E
	jsr ClrSp
	lda #2
	sta $3E
	jsr ClrSp
	lda #COL_GRASS
	sta COLUBK
	lda #COL_PLAYER
	sta COLUP1
	lda #0
	sta CTRLPF
	sta NUSIZ1
	lda #82
	ldx #1
	jsr SetHorizPos
	sta WSYNC
	sta HMOVE
	jsr SetCam
	lda #1
	sta fbank		; (swapped below: the first build goes to bank 2)
	lda #2
	sta bback
	lda #0
	sta brow
.ib:	jsr PartA
	jsr PartB
	inc brow
	lda brow
	cmp #8
	bne .ib
	lda #2
	sta fbank
	lda #1
	sta bback

MainLoop:
	subroutine
	DOVSYNC
	lda #44
	sta TIM64T
	lda busy
	beq .vw
	jsr PartB
	inc brow
	lda brow
	cmp #8
	bne .vw
	lda bback		; whole picture rebuilt: swap the two banks
	ldx fbank
	sta fbank
	stx bback
	lda #0
	sta busy
.vw:	jsr CheckOvr
.vw2:	lda INTIM
	bne .vw2
	jsr Kernel
	lda #36
	sta TIM64T
	jsr Input
	lda busy
	beq .ow
	jsr PartA
.ow:	jsr CheckOvr
.ow2:	lda INTIM
	bne .ow2
	sta WSYNC
	jmp MainLoop

; timer already expired when the work is done = the frame ran long: red background
CheckOvr:
	subroutine
	bit INSTAT
	bpl .ok
	lda #$44
	sta COLUBK
.ok:	rts

ClrSp:
	subroutine
	ldy #63
	lda #0
.c:	sta B_SP + WP,y
	dey
	bpl .c
	rts

; ---------------------------------------------------------------------------
; Kernel: 192 scanlines, 3 per picture line (Y = 63..0, bottom-up storage).
; ---------------------------------------------------------------------------
Kernel:
	subroutine
	lda fbank
	sta $3E
	ldy #63
	lda #0
	sta WSYNC
	sta VBLANK
	jmp .b1
.line:	sta WSYNC
.b1:	SCAN
	sta WSYNC
	SCAN
	sta WSYNC
	SCAN
	dey
	bmi .end
	jmp .line
.end:	sta WSYNC
	lda #2
	sta VBLANK
	rts

; A = x position, X = object (1 = P1). Fine position applied by HMOVE.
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
; Input (overscan). Only while no picture is being rebuilt.
; ---------------------------------------------------------------------------
Input:
	subroutine
	inc fcnt
	lda busy
	bne .out
	lda #0
	sta $3E			; map RAM bank
	IF DEMO >= 2
	lda #$80
	ldx fcnt
	txa
	and #15
	bne .df
	lda #0
	jmp .fd
.df:	lda #$80
.fd:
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
	lda busy
	bne .out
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
	jsr MapPtr
	ldy #0
	lda (mp),y
	cmp #2
	beq .out
	lda nx
	sta px
	lda ny
	sta py
	jsr SetCam
	jmp StartBuild
.out:	rts

StartBuild:
	lda #1
	sta busy
	lda #0
	sta brow
	rts

; fire: grass <-> forest under the player, straight into cart RAM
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
.grow:	lda mp			; a tree needs 4 clear columns each side (one colour per half)
	sec
	sbc #4
	sta mp
	lda mp+1
	sbc #0
	sta mp+1
	ldy #8
.chk:	lda (mp),y
	cmp #2
	bcs .no
	dey
	bpl .chk
	lda mp
	clc
	adc #4
	sta mp
	bcc .ok
	inc mp+1
.ok:	ldy #0
	lda #1
.put:	pha
	lda mp+1
	clc
	adc #4
	sta mp+1
	pla
	sta (mp),y
	jsr StartBuild
.out:	rts
.no:	rts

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
; PartA (overscan): tile ids of row `brow` from the map, which kinds of tile each
;   half holds, and the 2 x 8 colours -> back buffer.
; PartB (vblank): blit the 10 tile bitmaps into the back buffer, sprite on row PROW.
; ---------------------------------------------------------------------------
PartA:
	subroutine
	lda #0
	sta $3E
	lda cy
	clc
	adc brow
	tay
	ldx cx
	jsr MapPtr
	ldx #9
.rd:	txa
	tay
	lda (mp),y
	sta tid,x
	dex
	bpl .rd
	lda #0
	sta zl
	sta zr
	ldx #4
.z:	ldy tid,x
	lda ZT,y
	ora zl
	sta zl
	ldy tid+5,x
	lda ZT,y
	ora zr
	sta zr
	dex
	bpl .z
	lda #7
	sec
	sbc brow		; the picture is stored bottom row first
	asl
	asl
	asl
	sta r8
	lda zl
	asl
	asl
	asl
	sta ci
	lda zr
	asl
	asl
	asl
	sta ci2
	lda bback
	sta $3E
	ldx #7
.cl:	txa
	ora ci
	tay
	lda COLT,y
	sta ctmp
	txa
	clc
	adc r8
	tay
	lda ctmp
	sta B_CL + WP,y
	txa
	ora ci2
	tay
	lda COLT,y
	sta ctmp
	txa
	clc
	adc r8
	tay
	lda ctmp
	sta B_CR + WP,y
	dex
	bpl .cl
	rts

PartB:
	subroutine
	lda bback
	sta $3E
	ldx #0
.tile:	ldy tid,x
	lda TOFF,y
	clc
	adc CGLO,x
	sta gp
	lda CGHI,x
	adc #0
	sta gp+1
	lda CDLO,x
	clc
	adc r8
	sta dr
	sta dw
	lda CDHI,x
	sta dr+1
	clc
	adc #>WP
	sta dw+1
	ldy #7
	lda CMODE,x
	bne .mix
.cp:	lda (gp),y
	sta (dw),y
	dey
	bpl .cp
	jmp .nx
.mix:	lda (gp),y
	ora (dr),y
	sta (dw),y
	dey
	bpl .mix
.nx:	inx
	cpx #10
	beq .td
	jmp .tile
.td:	lda brow
	cmp #PROW
	bne .done
	ldx #7
.sp:	txa
	clc
	adc r8
	tay
	lda SPRITE,x
	sta B_SP + WP,y
	dex
	bpl .sp
.done:	rts

; ---------------------------------------------------------------------------
; Tables. Tile ids: 0 grass, 1 forest, 2 sea, 3..6 city (TL TR BL BR)
; ---------------------------------------------------------------------------
ZT:	.byte 0,1,2,4,4,4,4		; kind bits of a tile id (forest 1, sea 2, city 4)
TOFF:	.byte 0,8,16,24,32,40,48	; tile id * 8 = offset of its bitmap
; per tile column of a row: bitmap table (GH = left nibble, GL = right nibble of
; the register), destination array, and whether it is OR-ed onto an earlier tile.
CGLO:	.byte <GH,<GH,<GL,<GL,<GH,<GH,<GH,<GL,<GL,<GH
CGHI:	.byte >GH,>GH,>GL,>GL,>GH,>GH,>GH,>GL,>GL,>GH
CDLO:	.byte <B_L0,<B_L1,<B_L1,<B_L2,<B_L2,<B_R0,<B_R1,<B_R1,<B_R2,<B_R2
CDHI:	.byte >B_L0,>B_L1,>B_L1,>B_L2,>B_L2,>B_R0,>B_R1,>B_R1,>B_R2,>B_R2
CMODE:	.byte 0,0,1,0,1,0,0,1,0,1

	include "glyphs.inc"

	echo "engine size:", (* - ENGINE_START), "bytes of 2048"
