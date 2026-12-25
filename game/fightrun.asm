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
	lda #COL_GRASS
	sta COLUBK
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
