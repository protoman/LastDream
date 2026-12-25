; ==============================================================================
; The map kernel and the hero, in the tables bank (TABBANK is selected while it runs).
; 8 rows x 24 lines. Normal row: 1 first line + 22 plain lines + 1 setup line (see docs/kernel_timing.md).
; The hero's row (the right pattern has bit 7) is 1 first line + 1 hero line 2 + 21 hero lines + 1 last line:
; its playfield bytes are in RAM (HeroPrep), so a line has time for the hero, a sprite of P1.
; The hero's colour is COLUP1, which is also the right half's tile colour in score mode: it is set for the
; hero's pixels and put back to the tile colour before the tile next to the hero (x = 96) is drawn.
; ==============================================================================
HL0 = fhp		; the hero's row: 6 playfield bytes, the right half's colour, two pointers
HL1 = fhp+1		; (they share the fight's RAM: the fight is over when the map is drawn, and
HL2 = fhp+2		; HeroPrep makes them again in every frame)
HR0 = fhp+3
HR1 = fhp+4
HR2 = fhp+5
HZC = fhp+6
HSP = fhp+7		; 2 bytes: shape of the hero (21 lines, top = index 20)
HCP = fhp+9		; 2 bytes: its colours
HRB = fhp+11		; the right colour of the next band (tone A or B)
HLB = fhp+12		; the left colour of the next band

HeroPrep:
	subroutine
	ldx PLb+PROW
	lda PT0,x
	sta HL0
	lda PT1,x
	sta HL1
	lda PT2,x
	sta HL2
	ldy PRb+PROW
	lda PT0,y
	sta HR0
	lda PT1,y
	sta HR1
	lda PT2,y
	sta HR2
	lda CTX,y
	sta HZC
	eor #BANDX		; the first band after the first line is tone B
	sta HRB
	ldx PLb+PROW
	lda CTX,x
	eor #BANDX
	sta HLB
	ldx face
	lda HVIEW,x		; 0 front, 1 back, 2 side
	asl
	ora anim
	tax
	lda FSLO,x
	sta HSP
	lda FSHI,x
	sta HSP+1
	lda FCLO,x
	sta HCP
	lda FCHI,x
	sta HCP+1
	ldx face
	lda HREFL,x		; side view faces right: mirror it for left
	sta REFP1
	rts
HVIEW:	.byte 0,1,2,2
HREFL:	.byte 0,0,8,0

KernelW:
	subroutine
	lda #0
	sta rw
	ldx PLb
	ldy PRb
	lda CTX,x
	sta COLUP0
	sta WSYNC
	lda #0			; the picture starts: video on
	sta VBLANK
; the playfield of a plain line plus the right colour of this line (tone A or B by bm). Windows with the
; line entered at cycle 2..11: right PF0 [27.7,49), PF1 [38.3,54.3), PF2 [49,65): checked by tools/check_kernel.py
	MAC PFLINE
	lda PT0,x
	sta PF0
	lda PT1,x
	sta PF1
	lda PT2,x
	sta PF2
	lda cR			; the colour of the right half for this line: the register is free in the
	eor bm			; slack between the halves (the left half is done at x = 80, the right starts at 49.3)
	sta COLUP1
	lda PT0,y
	sta PF0
	lda PT1,y
	sta PF1
	lda PT2,y
	sta PF2
	ENDM

; A row is 24 lines in bands of 3: A A A | B B B | A A A | ... | B B B (tone B = tone A eor BANDX).
; line 1 (first) and 2 (second) and 3 (a band end) are band A; then 6 bands of 3 lines, then the last band
; (2 plain lines and the setup line) is B.
.first:	lda PT0,x		; ---- first line of a row (entered 5 cycles into the line)
	sta PF0
	lda PT1,x
	sta PF1
	lda PT2,x
	sta PF2
	lda CTX,y		; colour of the right half (the left one was set by the setup line)
	sta COLUP1
	sta cR
	lda PT0,y
	sta PF0
	lda PT1,y
	sta PF1
	lda PT2,y
	sta PF2
	cpy #$80		; carry = the hero's row
	lda #7
	sta lc
	inc rw
	sta WSYNC
	bcs .hero
	jmp .second		; (the hero's row is right below: a branch could not reach it from here)
; ---- the hero's row. Entered at cycle 3 of its second line. The registers X and Y are not needed any more:
; the last line makes them again for the next row.
.hero:	cpy #$A0		; a row with an NPC (no lit tile in it, see below): Y = its right byte, $A0 / $C0
	beq .npc
	cpy #$C0
	beq .both
	lda HL0			; line 2: no hero pixels yet, only the playfield (windows: left PF0 <22.7, PF1 <28, PF2 <38.7;
	sta PF0			; right PF0 27.7..49, PF1 38.3..54.3, PF2 49..65)
	lda HL1
	sta PF1
	lda HL2
	sta PF2
	nop
	nop
	lda HR0
	sta PF0
	nop
	nop
	lda HR1
	sta PF1
	lda HR2
	sta PF2
	ldy #20
	ldx HZC
	sta WSYNC
	jmp .hb3		; (hero line 3 is the end of the first band: tone A, then B follows)
;
; ---- an NPC row (P0, drawn like the hero but from its own pointers). Its row has no lit tile within 9 tiles
; (tools/mkmap.py checks it), so the playfield stays empty: nothing is written to it, and COLUP0 / COLUP1 are free
; for the sprites. Entered in line 2 (nothing is drawn there); lines 3..23 draw, line 24 sets the next row up.
.npc:	ldy #20
	sta WSYNC
.nl:	lda (nsp),y
	sta GRP0
	lda (ncp),y
	sta COLUP0
	dey
	sta WSYNC
	bpl .nl
	bmi .nlast
; the NPC and the hero in one row: the same, with the hero (P1) added
.both:	ldy #20
	sta WSYNC
.bl:	lda (nsp),y
	sta GRP0		; (first: the NPC can stand at the left edge, x = 4, cycle 24)
	lda (ncp),y
	sta COLUP0
	lda (HSP),y
	sta GRP1		; the hero starts at x = 84, cycle 50.7
	lda (HCP),y
	sta COLUP1
	dey
	sta WSYNC
	bpl .bl
.nlast:	lda #0			; line 24: the sprites off, the next row's bytes (like the hero's last line)
	sta GRP0
	sta GRP1
	ldx rw
	lda PLb,x
	sta nl
	ldy PRb,x
	ldx nl
	lda CTX,x
	sta COLUP0
	sta WSYNC
	beq .exit3
	jmp .first
.exit3:	lda #2
	sta VBLANK
	rts

	MAC HCORE		; one hero line, entered at cycle 3 (the right colour is in X, the line in Y)
	lda HL0
	sta PF0			; write at 8
	lda HL1
	sta PF1			; 14
	lda HL2
	sta PF2			; 20
	lda (HSP),y
	sta GRP1		; 28: the hero starts at x = 84, cycle 50.7
	lda (HCP),y
	sta COLUP1		; 36: its colour for this line
	lda HR0
	sta PF0			; 42
	lda HR1
	sta PF1			; 48
	nop
	stx COLUP1		; 53: the tile colour is back after the hero's last pixel (x = 91) and before x = 96
	lda HR2
	sta PF2			; 59
	ENDM
; hero lines 3..23 (Y = 20..0): line 3 closes the first band (A); then bands of 3 lines B A B A B A and a last band of
; 2 lines (B) before the last line. The colours of the next band wait in HRB (right, X) and HLB (left, COLUP0).
.hb1:	HCORE			; band line 1: prepare the right colour of the NEXT band
	lda HRB
	eor #BANDX
	sta HRB
	dey
	sta WSYNC
	bit $80
	HCORE			; band line 2: the left colour of the next band; ends after the last band
	lda HLB
	eor #BANDX
	sta HLB
	dey
	sta WSYNC
	bpl .hb3
	lda HL0			; ---- last line (2 cycles in): like a setup line, with the hero's bytes
	sta PF0
	lda HL1
	sta PF1
	lda HL2
	sta PF2
	lda #0
	sta GRP1
	ldx rw
	lda HR0
	sta PF0
	lda PLb,x
	sta nl
	lda HR1
	sta PF1
	lda HR2
	sta PF2
	ldy PRb,x
	ldx nl
	lda CTX,x
	sta COLUP0
	sta WSYNC
	beq .exit2
	jmp .first
.exit2:	lda #2
	sta VBLANK
	rts

.hb3:	HCORE			; band line 3: switch to the colours of the next band
	dey
	ldx HRB
	lda HLB
	sta COLUP0
	sta WSYNC
	jmp .hb1

.second:			; ---- second line (entered at cycle 2): the left colour of the row for the bands
	lda PT0,x
	sta PF0
	lda PT1,x
	sta PF1
	lda PT2,x
	sta PF2
	lda CTX,x		; (these 7 cycles are also the gap between the halves)
	sta cL
	lda PT0,y
	sta PF0
	lda PT1,y
	sta PF1
	lda PT2,y
	sta PF2
	lda #0
	sta bm
	sta WSYNC
	bit $80			; ---- line 3: the end of band A: switch to tone B (entered at cycle 3)
	PFLINE
	lda bm
	eor #BANDX
	sta bm
	eor cL			; the left colour of the NEXT line (the left half is done): tone of the new band
	sta COLUP0
	sta WSYNC
	jmp .l1
.l1:	PFLINE			; ---- band line 1 (entered at cycle 3)
	lda cL
	eor bm
	sta COLUP0
	sta WSYNC
	bit $80			; ---- band line 2: counts the bands; the last band has only two plain lines
	PFLINE
	lda cL
	eor bm
	sta COLUP0
	dec lc
	sta WSYNC
	beq .setup
	nop			; ---- band line 3: switch the tone for the next band
	PFLINE
	lda bm
	eor #BANDX
	sta bm
	eor cL
	sta COLUP0
	sta WSYNC
	jmp .l1
.setup:	lda PT0,x		; ---- setup line (entered at cycle 3)
	sta PF0
	lda PT1,x
	sta PF1
	lda PT2,x
	sta PF2
	ldx rw
	lda PT0,y
	sta PF0
	lda PLb,x
	sta nl
	lda PT1,y
	sta PF1
	lda PT2,y
	sta PF2
	ldy PRb,x
	ldx nl
	lda CTX,x
	sta COLUP0
	sta WSYNC
	beq .exit		; the flags are still those of the colour load
	jmp .first
.exit:	lda #2
	sta VBLANK
	rts

; the NPC sprite is placed in the vertical blank (P1, the hero, stays where it is)
NpcPos:
	subroutine
	lda nrw
	beq .none
	sta HMCLR
	lda nxp
	ldx #0
	jsr SetHorizPos
	sta WSYNC
	sta HMOVE
.none:	rts

	include "hero.inc"
