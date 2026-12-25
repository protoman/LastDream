; ==============================================================================
; What the game keeps in the SaveKey (docs/ram_and_save.md). Prototype: a new game, the position,
; one chest at CHEST_X/CHEST_Y that gives 10 gold once and advances the story stage.
; Page 0 header: 'L' 'D' version flags map px py facing | play time (3) progress ...
; ==============================================================================
CHEST_X = 13
CHEST_Y = 16
CHEST_GOLD = 10

; C=1: no valid save. Otherwise px, py and prog are loaded.
LoadGame subroutine
	lda #>SK_HDR
	ldx #<SK_HDR
	ldy #8
	jsr SkGet
	bcs .no
	lda SkBuf
	cmp #'L
	bne .no
	lda SkBuf+1
	cmp #'D
	bne .no
	lda SkBuf+2
	cmp #SK_VER
	bne .no
	lda SkBuf+5
	sta px
	lda SkBuf+6
	sta py
	lda #>(SK_HDR+8)
	ldx #<(SK_HDR+8)
	ldy #4
	jsr SkGet
	bcs .no
	lda SkBuf+3
	sta prog
	clc
	rts
.no:	sec
	rts

; A new game: the other pages first, the header LAST (it is what says "there is a game").
NewGame subroutine
	ldy #7			; gold and item counts
	lda #0
.z:	sta SkBuf,y
	dey
	bpl .z
	lda #>SK_ECON
	ldx #<SK_ECON
	ldy #8
	jsr SkPut
	lda #>SK_WORLD		; chests and events
	ldx #<SK_WORLD
	ldy #8
	jsr SkPut
	lda #0			; play time (3), progress, spare
	sta SkBuf
	sta SkBuf+1
	sta SkBuf+2
	lda prog
	sta SkBuf+3
	lda #>(SK_HDR+8)
	ldx #<(SK_HDR+8)
	ldy #8
	jsr SkPut
	jsr FNewParty		; the 4 party records (page 1)
	lda #'L
	sta SkBuf
	lda #'D
	sta SkBuf+1
	lda #SK_VER
	sta SkBuf+2
	lda #1
	sta SkBuf+3
	lda #0
	sta SkBuf+4
	lda px
	sta SkBuf+5
	lda py
	sta SkBuf+6
	lda #0
	sta SkBuf+7
	lda #>SK_HDR
	ldx #<SK_HDR
	ldy #8
	jmp SkPut

; the ball (the player) changes hue with the story stage
SetBall subroutine
	lda prog
	asl
	asl
	asl
	asl
	clc
	adc #COL_PLAYER
	sta COLUPF
	rts

; fire: on the chest, open it; anywhere else, save the position
Action subroutine
	lda mapbk		; the key's save point and chest are in the world map
	cmp #MAPBANK
	bne .no
	lda INPT4
	and #$80
	tax
	lda oldfire
	stx oldfire
	cmp #$80		; was released ...
	bne .no
	txa
	bne .no			; ... and is pressed now
	lda px
	cmp #CHEST_X
	bne .pos
	lda py
	cmp #CHEST_Y
	beq OpenChest
.pos:	lda px			; save point: position
	sta SkBuf
	lda py
	sta SkBuf+1
	lda #>(SK_HDR+5)
	ldx #<(SK_HDR+5)
	ldy #2
	jmp SkPut
.no:	rts

; Reward first, then the flag, then the story stage (a power cut can duplicate a reward, never lose one).
OpenChest subroutine
	lda #>SK_WORLD
	ldx #<SK_WORLD
	ldy #1
	jsr SkGet
	lda SkBuf
	and #1
	bne .done		; already open
	lda #>SK_ECON		; gold += CHEST_GOLD (24 bit)
	ldx #<SK_ECON
	ldy #3
	jsr SkGet
	lda SkBuf
	clc
	adc #CHEST_GOLD
	sta SkBuf
	bcc .g
	inc SkBuf+1
	bne .g
	inc SkBuf+2
.g:	lda #>SK_ECON
	ldx #<SK_ECON
	ldy #3
	jsr SkPut
	lda #1			; the chest is open
	sta SkBuf
	lda #>SK_WORLD
	ldx #<SK_WORLD
	ldy #1
	jsr SkPut
	inc prog		; story stage +1
	lda prog
	sta SkBuf
	lda #>(SK_HDR+11)
	ldx #<(SK_HDR+11)
	ldy #1
	jsr SkPut
	jsr SetBall
.done:	rts

