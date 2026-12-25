; ==============================================================================
; The fight loop, in the fixed bank. The frame (VSYNC, timers, Kernel) has to be here: the Kernel
; selects the table bank, so nothing running from the window may call it. The steps themselves are in
; fight.asm (bank FBANK), reached with FCALL.
; ==============================================================================

; 8 bit LFSR (taps $B8), 255 steps, never 0
Rnd:
	subroutine
	lda rng
	lsr
	bcc .n
	eor #$B8
.n:	sta rng
	rts

; next fight in 10..25 steps
NextFight:
	subroutine
	lda #0
	sta steps
	jsr Rnd
	and #15
	clc
	adc #FIGHT_MIN
	sta nenc
	rts

FightRun:
	subroutine
	lda #0
	sta fend
	sta oldfire		; fire has to be let go before it counts
	lda #$30
	sta fjoy
	lda #ARTBANK
	sta artbk
	FCALL FStart		; the I2C reads: the screen is not drawn meanwhile
.f:	inc fcnt
	DOVSYNC
	lda #44
	sta TIM64T
	jsr BattleSetup
	lda INSTAT
	bpl .vok
	lda #COL_FAIL
	sta COLUBK
.vok:
.vw:	lda INTIM
	bne .vw
	jsr BattleKernel
	lda fend
	bne .end
	lda #35
	sta TIM64T
	FCALL FLogic
	lda INSTAT
	bpl .ook
	lda #COL_FAIL
	sta COLUBK
.ook:
.ow:	lda INTIM
	bne .ow
	sta WSYNC
	jmp .f
.end:	cmp #2
	beq .lost
	FCALL FWin		; gold, then the members: reload from the key is never needed
	lda #0
	sta mode
	jsr NextFight
FightToMap:
	jsr SetBg
	lda #0
	sta oldfire
	sta NUSIZ0
	sta NUSIZ1
	sta VDELP0
	sta VDELP1
	sta GRP0
	sta GRP1
	lda #$80
	sta PLb+8		; the map kernel's sentinel (the battle used that byte)
	lda #$32
	sta CTRLPF
	lda #HEROX
	ldx #1
	jsr SetHorizPos
	sta WSYNC
	sta HMOVE
	FCALL NpcFind		; (the fight and the talk screen used its variables)
	SELMAP
	lda #0
	sta row
	lda #8
	sta rowend
	jmp BuildRows		; the map view again (BuildRows returns to MainLoop)
.lost:	lda #0			; nothing was written: the key still holds the state before the fight
	sta mode
	ldx #$FF
	txs
	jmp GameStart

; ---- the talk screen of the town: the NPC on the left, the party on the right, four lines of text. Fire turns the page,
; the last page returns to the map.
TalkRun:
	subroutine
	lda #TALKBANK
	sta artbk
	sta $3F
	ldx npc
	lda NPCSPR,x		; the NPC's sprite slot, the first message row, the number of pages
	sta ety
	lda NPCROW,x
	sta bmsg
	lda NPCNP,x
	sta dpg
	ldx #3
	lda #1
.pa:	sta fhp,x		; the whole party stands there
	lda #0
	sta ehp,x
	lda #1
	dex
	bpl .pa
	lda #1
	sta ehp			; (the first slot is the NPC)
	lda #4
	sta fs			; 4 = the talk screen for TxBuild
	lda #0
	sta fjoy		; fire has to be let go first
.f:	inc fcnt
	DOVSYNC
	lda #44
	sta TIM64T
	jsr BattleSetup
.vw:	lda INTIM
	bne .vw
	jsr BattleKernel
	lda #35
	sta TIM64T
	lda INPT4
	and #$80
	tax
	lda fjoy
	stx fjoy
	cmp #$80
	bne .ow
	txa
	bne .ow
	lda bmsg		; next page
	clc
	adc #4
	sta bmsg
	dec dpg
	beq .end
.ow:	lda INTIM
	bne .ow
	sta WSYNC
	jmp .f
.end:	lda #0
	sta mode
	sta fs
	lda #ARTBANK
	sta artbk
	lda #0
	sta oldfire		; fire has to be let go before it talks again
	jmp FightToMap

; the game needs a SaveKey: a red screen until RESET
NoKey subroutine
.f:	DOVSYNC
	ldx #37
.a:	sta WSYNC
	dex
	bne .a
	lda #0
	sta VBLANK
	sta PF0
	sta PF1
	sta PF2
	sta CTRLPF
	lda #COL_FAIL
	sta COLUBK
	ldx #192
.b:	sta WSYNC
	dex
	bne .b
	lda #2
	sta VBLANK
	ldx #30
.c:	sta WSYNC
	dex
	bne .c
	jmp .f
