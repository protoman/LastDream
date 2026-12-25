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
	jmp GameStart


GameStart:
	subroutine
.rel:	lda INPT4		; wait until fire is let go
	bpl .rel
	jsr SkDetect		; the game needs a SaveKey
	bcc .key
	jmp NoKey
.key:	lda #15			; a new game starts here, unless the key says otherwise
	sta px
	lda #16
	sta py
	lda #0
	sta prog
	sta mode
	lda #$A5
	sta rng
	jsr NextFight
	FCALL LoadGame
	bcc .loaded
	FCALL NewGame
.loaded:
	IFCONST STARTX
	lda #STARTX		; screenshots: start somewhere else
	sta px
	lda #STARTY
	sta py
	lda #STARTFACE
	sta face
	ENDIF
	lda #$80
	sta oldfire
	sta PLb+8		; sentinel: the kernel stops when it loads this row
	lda #COL_GRASS
	sta COLUBK
	FCALL SetBall
	lda #$32		; score mode (left/right half colours), 8 pixel ball
	sta CTRLPF
	lda #HEROX
	ldx #1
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

	IFCONST FIGHTDEMO
	lda #1			; screenshots: start in a fight
	sta ftrn
	sta mode
	ENDIF

MainLoop:
	subroutine
	lda mode
	beq .map
	jsr FightRun		; a fight: returns when it is won (a loss restarts from the key)
.map:	DOVSYNC
	lda #44
	sta TIM64T
	SELMAP
	lda #3
	sta row
	lda #8
	sta rowend
	jsr BuildRows
	inc wcnt
	lda wcnt
	and #$20		; the water: one of two banks that differ in which blue is the first tone
	beq .b4
	lda #TABBANK2
	bne .bsel
.b4:	lda #TABBANK
.bsel:	sta $3F
	jsr HeroPrep		; the hero's row, from the rows just built
	lda INSTAT		; the timer already ran out: too much work, background goes red
	bpl .vok
	lda #COL_FAIL
	sta COLUBK
.vok:
.vw:	lda INTIM
	bne .vw
	jsr KernelW
	FCALL Action		; may take several frames (I2C): before the overscan timer is set
	lda #35			; (one tick less than the block ROM: Action costs ~30 cycles)
	sta TIM64T
	SELMAP
	jsr Input
	jsr Rnd			; the number of frames spent walking is the randomness
	lda #0
	sta row
	lda #3
	sta rowend
	jsr BuildRows
	lda INSTAT
	bpl .ook
	lda #COL_FAIL
	sta COLUBK
.ook:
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
	lda #3
	sta face
	jmp .cand
.nR:	asl
	bcs .nL
	dex
	lda #2
	sta face
	jmp .cand
.nL:	asl
	bcs .nD
	iny
	lda #0
	sta face
	jmp .cand
.nD:	asl
	bcs .none
	dey
	lda #1
	sta face
.cand:	stx nx
	sty ny
	jsr MapPtr
	ldy #0
	lda (mp),y
	and #$FE		; sea (2) and mountains (3) block
	cmp #2
	beq .none
	lda (mp),y
	sta ftrn
	lda nx
	sta px
	lda ny
	sta py
	lda #MOVEDELAY
	sta mvd
	inc anim
	lda anim
	and #1
	sta anim
	jsr SetCam
	lda ftrn		; grass and forest only: sea, cities and the rest are safe
	cmp #2
	bcs .none
	inc steps
	lda steps
	cmp nenc
	bcc .none
	lda #1
	sta mode		; a fight starts after this frame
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
; BuildRows: rows row..rowend-1 of the view -> PLb/PRb (2 bytes per row).
; Tiles are taken right to left so that tile 0 ends in bit 0 of the pattern.
; The kind of a half is its last non-grass tile (the map rules make it unique).
; ---------------------------------------------------------------------------
BuildRows:
	subroutine
	lda cy
	clc
	adc row
	tay
	ldx cx
	jsr MapPtr
.brow:	lda #0
	sta pat
	sta zk
	ldy #4
.l:	lda (mp),y
	tax
	lda KINDT,x
	beq .l0
	sta zk
.l0:	cmp #1			; carry = this tile is not grass
	rol pat
	dey
	bpl .l
	ldx zk
	lda pat
	ora KSH,x
	ldx row
	sta PLb,x
	lda #0
	sta pat
	sta zk
	ldy #9
.r:	lda (mp),y
	tax
	lda KINDT,x
	beq .r0
	sta zk
.r0:	cmp #1
	rol pat
	dey
	cpy #4
	bne .r
	ldx zk
	lda pat
	ora KSH,x
	ldx row
	cpx #PROW
	bne .np
	and #$FE		; the player's tile is left empty: the ball is drawn there
	ora #$80		; and this row carries the "ball on" flag
.np:	sta PRb,x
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


	include "fightrun.asm"
	include "battle.asm"
	include "savekey.asm"

; ---------------------------------------------------------------------------
; Small tables: kind of a tile id (0 grass, 1 forest, 2 sea, 3 city), kind -> bits 5-6
; ---------------------------------------------------------------------------
KINDT:	.byte 0,1,2,4,3,3,3,3	; tile id -> kind (4 = mountains: kind bits 0, but pattern bits set)
KSH:	.byte $00,$20,$40,$60,$00

	echo "engine size:", (* - ENGINE_START), "bytes of 2048"
