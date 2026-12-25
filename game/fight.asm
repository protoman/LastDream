; ==============================================================================
; The fight: code and tables in ROM bank FBANK (3F window $1000-$17FF).
; Called from the fixed bank by FCALL (fightrun.asm). This code may call the fixed bank
; (SkGet, SkPut, Rnd), but it must never select another ROM bank: it would pull itself away.
;
; Decisions (docs/ram_and_save.md draft 6):
;  * party fixed at 4, class by slot; HP is 1 byte (cap 255); level comes from XP (ROM table);
;    stats from class + level (ROM table); no equipment yet.
;  * turn order: party 0..3, then enemies 0..3. Only "attack" so far.
;  * a fight is a formation id (ROM) + 1 byte of HP per enemy.
;  * key: 4 records of 8 bytes at SK_PARTY: HP, MP, status, XP (2), spare (3).
; ==============================================================================

; ---- class tables, indexed by the party slot (0 warrior, 1 thief, 2 black mage, 3 white mage)
HP0:	.byte 30,24,18,20
HPL:	.byte 12, 9, 6, 7
AT0:	.byte  8, 6, 4, 3
ATL:	.byte  3, 2, 1, 1
DFC:	.byte  4, 3, 1, 2

; ---- XP needed for level 2..8
THRLO:	.byte 20, 60,120,200, $2C, $A4, $30
THRHI:	.byte  0,  0,  0,  0,   1,   1,   2

; ---- enemy types (0 = empty slot): Imp, Wolf, Ogre
EHPT:	.byte  0,12,20,30
EATT:	.byte  0, 5, 8,11
EDFT:	.byte  0, 1, 2, 4
EXPT:	.byte  0, 6,10,16
EGDT:	.byte  0, 8,12,20

; ---- formations: 4 enemy types each
FORMT:	.byte 1,1,0,0		; 0: two imps
	.byte 2,1,1,0		; 1: a wolf and two imps
	.byte 3,2,2,0		; 2: an ogre and two wolves

; A = level, X = member -> A = class stat + level * per level (HP). X is kept.
FMaxHP subroutine
	tay
	lda HP0,x
.l:	clc
	adc HPL,x
	dey
	bne .l
	rts

FAtk subroutine
	tay
	lda AT0,x
.l:	clc
	adc ATL,x
	dey
	bne .l
	rts

; tmp (lo), tmp2 (hi) = XP -> A = level 1..8
FLevel subroutine
	ldy #0
.l:	lda tmp
	cmp THRLO,y
	lda tmp2
	sbc THRHI,y
	bcc .done
	iny
	cpy #7
	bne .l
.done:	iny
	tya
	rts

; X = enemy slot -> Y = its type (set by FStart from the formation). X is kept.
FEType subroutine
	ldy ety,x
	rts

; ------------------------------------------------------------------------------
; New game: the 4 party records (HP full for level 1, no MP, no status, XP 0).
; ------------------------------------------------------------------------------
FNewParty subroutine
	ldx #0
.m:	stx fa2
	lda #1
	jsr FMaxHP
	sta SkBuf
	lda #0
	ldy #7
.z:	sta SkBuf,y
	dey
	bne .z
	lda fa2
	asl
	asl
	asl
	clc
	adc #<SK_PARTY
	tax
	lda #>SK_PARTY
	adc #0
	ldy #8
	jsr SkPut
	ldx fa2
	inx
	cpx #4
	bne .m
	rts

; ------------------------------------------------------------------------------
; The fight starts: read the 4 records into the fight RAM, pick the enemies.
; ------------------------------------------------------------------------------
FStart subroutine
	ldx #0
.m:	stx fa2
	txa
	asl
	asl
	asl
	clc
	adc #<SK_PARTY
	tax
	lda #>SK_PARTY
	adc #0
	ldy #8
	jsr SkGet
	ldx fa2
	lda SkBuf
	sta fhp,x
	lda SkBuf+1
	sta fmp,x
	lda SkBuf+2
	sta fst,x
	lda SkBuf+3
	sta tmp
	lda SkBuf+4
	sta tmp2
	jsr FLevel
	ldx fa2
	sta flv,x
	inx
	cpx #4
	bne .m
	jsr Rnd			; formation: terrain + one random step
	and #1
	clc
	adc ftrn
	cmp #3
	bcc .f
	lda #2
.f:	sta form
	lda form
	asl
	asl
	sta ftmp
	ldx #0
.e:	txa
	clc
	adc ftmp
	tay
	lda FORMT,y
	sta ety,x
	tay
	lda EHPT,y
	sta ehp,x
	inx
	cpx #4
	bne .e
	lda #0
	sta fs
	sta fa
	sta ea
	sta ft
	sta fend
	sta bnum
	lda #MSG_FIGHT
	sta bmsg
	lda #45
	sta ftm
	rts

; ------------------------------------------------------------------------------
; One step of the fight per frame (in overscan).
; ------------------------------------------------------------------------------
FLogic subroutine
	lda ftm
	beq .go
	dec ftm
	rts
.go:	lda fs
	beq .party
	cmp #1
	bne .over
	jmp .enemies
.over:	cmp #2			; the message of a won / lost fight has been shown: finish
	bne .lostw
	lda #1
	sta fend
	rts
.lostw:	lda #2
	sta fend
	rts
; ---- the party's turn
.party:	lda #MSG_PROMPT
	sta bmsg
	ldx fa
	lda fhp,x
	bne .alive
	jmp FAdv		; a dead member passes
.alive:	ldx ft			; the target must be alive
	lda ehp,x
	bne .tok
	lda #1
	jsr FMoveT
.tok:	lda SWCHA		; up / down moves the target (new presses only)
	and #$30
	sta ftmp
	eor fjoy
	and fjoy
	sta ftmp2
	lda ftmp
	sta fjoy
	lda ftmp2
	and #$10
	beq .nu
	lda #3			; up = previous
	jsr FMoveT
.nu:	lda ftmp2
	and #$20
	beq .nd
	lda #1			; down = next
	jsr FMoveT
.nd:	lda INPT4		; fire (new press): attack
	and #$80
	tax
	lda oldfire
	stx oldfire
	cmp #$80
	bne .no
	txa
	bne .no
	; damage = attack + 0..7 - enemy defence, at least 1
	ldx fa
	lda flv,x
	jsr FAtk
	sta ftmp
	jsr Rnd
	and #7
	clc
	adc ftmp
	sta ftmp
	ldx ft
	jsr FEType
	lda ftmp
	sec
	sbc EDFT,y
	beq .one
	bcs .dm
.one:	lda #1
.dm:	sta ftmp
	ldx ft
	lda ehp,x
	sec
	sbc ftmp
	bcs .hp
	lda #0
.hp:	sta ehp,x
	lda ftmp
	sta bnum
	lda #MSG_HIT
	sta bmsg
	lda ehp
	ora ehp+1
	ora ehp+2
	ora ehp+3
	bne .more
	lda #2			; every enemy is down: show VICTORY!, then fend = 1
	sta fs
	lda #MSG_WIN
	sta bmsg
	lda #90
	sta ftm
	rts
.more:	lda #30
	sta ftm
	jmp FAdv
.no:	rts

; ---- the enemies' turn
.enemies:
	ldx ea
	cpx #4
	bcs .endE
	lda ehp,x
	bne .act
	inc ea			; a dead enemy passes
	rts
.act:	jsr FEType
	lda EATT,y
	sta ftmp
.pick:	jsr Rnd			; a random living member (at least one lives: a loss ends the fight)
	and #3
	tay
	lda fhp,y
	beq .pick
	sty ftmp2
	jsr Rnd
	and #3
	clc
	adc ftmp
	ldy ftmp2
	sec
	sbc DFC,y
	beq .one2
	bcs .dm2
.one2:	lda #1
.dm2:	sta ftmp
	lda fhp,y
	sec
	sbc ftmp
	bcs .hp2
	lda #0
.hp2:	sta fhp,y
	inc ea
	lda ftmp
	sta bnum
	lda #MSG_HURT
	sta bmsg
	lda #30
	sta ftm
	lda fhp
	ora fhp+1
	ora fhp+2
	ora fhp+3
	bne .rt
	lda #3			; the whole party is down: DEFEAT, then fend = 2
	sta fs
	lda #MSG_LOSE
	sta bmsg
	lda #90
	sta ftm
.rt:	rts
.endE:	lda #0
	sta fs
	sta fa
	rts

; next acting member; after the 4th, the enemies act
FAdv subroutine
	inc fa
	lda fa
	cmp #4
	bcc .r
	lda #0
	sta fa
	sta ea
	lda #1
	sta fs
.r:	rts

; A = 1 (next) or 3 (previous): move the target to another living enemy
FMoveT subroutine
	sta ftmp3
.l:	lda ft
	clc
	adc ftmp3
	and #3
	sta ft
	tax
	lda ehp,x
	beq .l
	rts

; ------------------------------------------------------------------------------
; Won: gold first, then each member's record (a member who fell gets up with 1 HP: there is no inn yet).
; ------------------------------------------------------------------------------
FWin subroutine
	lda #0
	sta rwxp
	sta rwxp+1
	sta rwgd
	sta rwgd+1
	ldx #0
.s:	jsr FEType
	lda EXPT,y
	clc
	adc rwxp
	sta rwxp
	bcc .a
	inc rwxp+1
.a:	lda EGDT,y
	clc
	adc rwgd
	sta rwgd
	bcc .b
	inc rwgd+1
.b:	inx
	cpx #4
	bne .s
	lda #>SK_ECON		; gold += reward (24 bit)
	ldx #<SK_ECON
	ldy #3
	jsr SkGet
	lda SkBuf
	clc
	adc rwgd
	sta SkBuf
	lda SkBuf+1
	adc rwgd+1
	sta SkBuf+1
	bcc .g
	inc SkBuf+2
.g:	lda #>SK_ECON
	ldx #<SK_ECON
	ldy #3
	jsr SkPut
	ldx #0
.m:	stx fa2
	txa
	asl
	asl
	asl
	clc
	adc #<SK_PARTY
	tax
	lda #>SK_PARTY
	adc #0
	ldy #8
	jsr SkGet
	ldx fa2
	lda fhp,x
	bne .up
	lda #1			; a fallen member gets up, with no XP
	sta SkBuf
	bne .w
.up:	sta SkBuf
	lda SkBuf+3		; XP += reward, at most $FFFF
	clc
	adc rwxp
	sta SkBuf+3
	lda SkBuf+4
	adc rwxp+1
	sta SkBuf+4
	bcc .w2
	lda #$FF
	sta SkBuf+3
	sta SkBuf+4
.w2:	lda fmp,x
	sta SkBuf+1
	lda fst,x
	sta SkBuf+2
.w:	lda fa2
	asl
	asl
	asl
	clc
	adc #<SK_PARTY
	tax
	lda #>SK_PARTY
	adc #0
	ldy #8
	jsr SkPut
	ldx fa2
	inx
	cpx #4
	bne .m
	rts

; ---- the save game logic lives in this bank too (the fixed bank is full)
	include "save.asm"
	include "savekey.asm"

; ---- the NPC in view (the town has no two in view together: tools/mkmap.py checks it): its row, x and art.
; Called with FCALL after every change of the camera (SetCam); returns with the fight bank selected.
NpcFind:
	subroutine
	lda #0
	sta nrw
	lda mapbk
	cmp #TOWNBANK
	bne .done
	ldx #NPC_COUNT-1
.l:	lda NPCY,x
	sec
	sbc cy
	cmp #8			; the row in view
	bcs .n
	tay
	lda NPCX,x
	sec
	sbc cx
	cmp #10			; the column in view
	bcs .n
	asl
	asl
	asl
	asl
	clc
	adc #1			; the sprite starts 3 pixels after this position (the hero: x 81 -> 84)
	sta nxp
	iny
	sty nrw
	lda NSLO,x
	sta nsp
	lda NSHI,x
	sta nsp+1
	lda NCLO,x
	sta ncp
	lda NCHI,x
	sta ncp+1
	rts
.n:	dex
	bpl .l
.done:	rts
	include "npcpos.inc"
	include "npctab.inc"
