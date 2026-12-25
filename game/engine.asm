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
	sta NUSIZ0		; the TIA powers up with random values: no stray copies of the hero
	sta NUSIZ1
	sta VDELP0
	sta VDELP1
	sta REFP0
	sta REFP1
	jmp GameStart


GameStart:
	subroutine
.rel:	lda INPT4		; wait until fire is let go
	bpl .rel
	FCALL SkDetect		; the game needs a SaveKey (the driver is in the fight bank)
	bcc .key
	jmp NoKey
.key:	lda #MAPBANK		; the world map, the battle art
	sta mapbk
	lda #ARTBANK
	sta artbk
	lda #15			; a new game starts here, unless the key says otherwise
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
	IFCONST STARTTOWN		; screenshots: start inside the town (STARTTALK = n: talking to NPC n)
	lda #TOWNBANK
	sta mapbk
	ENDIF
	IFCONST STARTTALK
	lda #STARTTALK
	sta npc
	lda #2
	sta mode
	ENDIF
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
	jsr SetBg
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
	cmp #2
	beq .talk
	jsr FightRun		; a fight: returns when it is won (a loss restarts from the key)
	jmp .map
.talk:	jsr TalkRun		; a town talk screen: returns when the last page is read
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
	jsr NpcPos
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
	lda mapbk		; in the town fire talks to the NPC in front of the hero
	cmp #MAPBANK
	beq .nofire
	lda INPT4
	and #$80
	tax
	lda oldfire
	stx oldfire
	cmp #$80		; released before ...
	bne .nofire
	txa
	bne .nofire		; ... and pressed now
	jsr FrontTile
	sec
	sbc #8
	cmp #NPC_COUNT		; tile ids 8 + n are the NPCs
	bcs .nofire
	sta npc
	lda #2
	sta mode
	rts
.nofire:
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
	IFCONST AUTOUP			; screenshots: hold the stick up
	lda #$EF
	ELSE
	lda SWCHA
	ENDIF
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
	sta ftrn
	tax
	lda BLOCK,x
	bne .none
	cpx #4			; the city of the world map: into the town
	beq .enter
	cpx #5			; the gate of the town: back to the world map
	beq .leave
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
	lda mapbk		; no fights in the town
	cmp #MAPBANK
	bne .none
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
.enter:	ldx face		; into the town through the gate of the side the hero came from (moving up = from the south)
	lda ENTX,x
	sta px
	lda ENTY,x
	sta py
	lda #TOWNBANK
	sta mapbk
	bne .swap
.leave:	ldx face		; out of the gate the hero walked through: to the world tile outside the city on that side
	lda LEVX,x
	sta px
	lda LEVY,x
	sta py
	lda #MAPBANK
	sta mapbk
.swap:	lda #MOVEDELAY
	sta mvd
	SELMAP			; the rows of the overscan are built from the new map
	jsr SetBg
	jmp SetCam

; the tile the hero looks at (A = its id)
FrontTile:
	subroutine
	ldx px
	ldy py
	lda face
	beq .d
	cmp #2
	bcc .u
	beq .l
	inx
	bne .go
.d:	iny
	bne .go
.u:	dey
	bne .go
.l:	dex
.go:	jsr MapPtr
	ldy #0
	lda (mp),y
	rts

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
	FCALL NpcFind		; the NPC in view (fight bank); back to the map's bank
	SELMAP
	rts

; the ground colour of the map in view: a town stands on rock
SetBg:
	subroutine
	lda #COL_GRASS
	ldx mapbk
	cpx #TOWNBANK
	bne .s
	lda #COL_ROCK
.s:	sta COLUBK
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
	and #$FE		; the player's tile is left empty: the hero is drawn there
	ora #$80		; and this row carries the "hero" flag
.np:	inx			; the NPC's row (no lit tile in it): $A0 = the NPC alone, $C0 = the NPC in the hero's row
	cpx nrw
	bne .nx
	lda #$A0
	cpx #PROW+1
	bne .nx
	lda #$C0
.nx:	dex
	sta PRb,x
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

; ---------------------------------------------------------------------------
; Small tables: kind of a tile id (0 grass, 1 forest, 2 sea, 3 city), kind -> bits 5-6
; ---------------------------------------------------------------------------
; tile id -> kind (4 = mountains: kind bits 0, but pattern bits set; 5 = the gate and 8..11 = NPCs: look like grass,
; the NPCs are P0 sprites)
;           0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15
KINDT:	.byte 0,1,2,4,3,0,3,3,0,0,0,0,1,1,1,1
KSH:	.byte $00,$20,$40,$60,$00
; the hero's face = the direction it moved: 0 down, 1 up, 2 left, 3 right
; arrival in the town, just inside the gate of the far side: north, south, east, west
ENTX:	.byte 15,15,26,5
ENTY:	.byte 4,27,15,15
; arrival on the world map, just outside the city on the side of the gate: south, north, west, east
LEVX:	.byte CITY_X,CITY_X,CITY_X-1,CITY_X+2
LEVY:	.byte CITY_Y+2,CITY_Y-1,CITY_Y,CITY_Y
; 1 = the hero cannot walk there: sea, mountains, houses, NPCs, the town's tree wall
BLOCK:	.byte 0,0,1,1,0,0,1,1,1,1,1,1,1,1,1,1

	include "npcmap.inc"

	echo "engine size:", (* - ENGINE_START), "bytes of 2048"
