; Text and sprite pointer builders of the battle screen: they run while ARTBANK is selected, so they live in it.
; ---- X = row 0..3: the four pointers of its two sprites (sp: shape 0, colour 0, shape 1, colour 1)
RowSetup:
	subroutine
	ldy #0			; enemy: blank when it is gone
	lda ehp,x
	beq .e
	ldy ety,x
.e:	lda SHLO,y
	sta sp
	lda SHHI,y
	sta sp+1
	lda CLLO,y
	sta sp+2
	lda CLHI,y
	sta sp+3
	cpy #0
	beq .h0
	lda fcnt		; the target blinks white while the party chooses
	and #8
	beq .h0
	lda fs
	bne .h0
	cpx ft
	bne .h0
	lda #<ColHi
	sta sp+2
	lda #>ColHi
	sta sp+3
.h0:	ldy #8			; hero: a gravestone when down
	lda fhp,x
	beq .h
	txa
	clc
	adc #4
	tay
.h:	lda SHLO,y
	sta sp+4
	lda SHHI,y
	sta sp+5
	lda CLLO,y
	sta sp+6
	lda CLHI,y
	sta sp+7
	cpy #8
	beq .out
	lda fcnt		; the acting hero blinks white
	and #8
	beq .out
	lda fs
	bne .out
	cpx fa
	bne .out
	lda #<ColHi
	sta sp+6
	lda #>ColHi
	sta sp+7
.out:	rts


; A = pair id, X = column * 2: pointer of that column. X is kept.
PutCol:
	subroutine
	tay
	lda PBLO,y
	sta tp,x
	lda PBHI,y
	sta tp+1,x
	rts

; A = number 0..255, X = column * 2: three digits as two columns (leading zeros blank)
NumCols:
	subroutine
	ldy #0
.h:	cmp #100
	bcc .hd
	sbc #100
	iny
	bne .h
.hd:	sty ftmp
	ldy #0
.t:	cmp #10
	bcc .td
	sbc #10
	iny
	bne .t
.td:	sty ftmp2
	clc
	adc #PR_DB0		; second column: (unit, blank)
	sta ftmp3
	lda ftmp
	beq .noh
	lda #PR_DD10		; (hundreds, tens) for 100..299
	ldy ftmp
	cpy #2
	bcc .h1
	clc
	adc #10
.h1:	clc
	adc ftmp2
	bne .put
.noh:	lda ftmp2		; (blank, tens); 0 = two blanks
	clc
	adc #PR_BD0
.put:	jsr PutCol
	inx
	inx
	lda ftmp3
	jmp PutCol

; the six pointers and the colour of text line tn
TxBuild:
	subroutine
	lda fs
	cmp #4
	bne .nt
	lda bmsg		; the talk screen (fs = 4): line tn of the page is message row bmsg + tn
	clc
	adc tn
	jmp .msgx
.nt:	lda tn
	beq .msg
	cmp #3
	beq .tgt
	; ---- lines 1, 2: two party members, "FI 042 TH 033"
	sec
	sbc #1
	asl
	sta mi
	ldy mi
	lda CLSID,y
	ldx #0
	jsr PutCol
	ldy mi
	lda fhp,y
	ldx #2
	jsr NumCols
	inc mi
	ldy mi
	lda CLSID,y
	ldx #6
	jsr PutCol
	ldy mi
	lda fhp,y
	ldx #8
	jsr NumCols
	lda #$1E
	bne .col
	; ---- line 0: the message, two of its columns may be a number
.msg:	lda bmsg
.msgx:	asl
	asl
	asl
	sta mi
	ldx #0
.mc:	ldy mi
	lda MSGT,y
	jsr PutCol
	inc mi
	inx
	inx
	cpx #12
	bne .mc
	ldy mi			; mi is now the message's index + 6: the column of its number
	lda MSGT,y
	beq .mdone
	asl
	tax
	lda bnum
	jsr NumCols
.mdone:	lda #$0E
	bne .col
	; ---- line 3: the target, "WOLF HP 020"
.tgt:	ldx ft
	lda ehp,x
	bne .tg
	ldx #0
.tb:	lda #0
	jsr PutCol
	inx
	inx
	cpx #12
	bne .tb
	lda #$3E
	bne .col
.tg:	ldy ety,x
	sty mi
	lda ENA,y
	ldx #0
	jsr PutCol
	ldy mi
	lda ENB,y
	ldx #2
	jsr PutCol
	lda #PID_HP1
	ldx #4
	jsr PutCol
	lda #PID_HP2
	ldx #6
	jsr PutCol
	ldx ft
	lda ehp,x
	ldx #8
	jsr NumCols
	lda #$3E
.col:	sta COLUP0
	sta COLUP1
	rts
