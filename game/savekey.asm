; ==============================================================================
; SaveKey (24LC256 on the RIGHT port: SDA = pin 3, SCL = pin 4).
; The I2C primitives are the ones of temple_of_fate (from Rockbot / S.A.V.I.O.R.): a line is pulled
; low by making its SWACNT bit an output (the SWCHA latch stays 0), released otherwise.
; Layout: docs/ram_and_save.md. 512 bytes at SK_BASE, 8 pages of 64; every transfer is <= 8 bytes and
; inside one page, so one transfer is one atomic page write.
; ==============================================================================
SK_SDA      = $04
SK_SCL      = $08
SK_BOTH     = SK_SDA|SK_SCL
SK_CTRL_W   = $A0
SK_CTRL_R   = $A1

SK_BASE     = $7C00
SK_HDR      = SK_BASE		; page 0: header, play time, progress, one-off flags
SK_ECON     = SK_BASE+$C0	; page 3: gold (3 bytes), item counts
SK_WORLD    = SK_BASE+$100	; page 4: chests / events per map
SK_VER      = 1

SkStart subroutine
    lda #SK_SDA
    sta SWACNT
    lda #SK_BOTH
    sta SWACNT
    rts

SkStop subroutine
    lda #SK_BOTH
    sta SWACNT
    lda #SK_SDA
    sta SWACNT
    lda #0
    sta SWACNT
    rts

SkRestart subroutine
    lda #SK_SCL
    sta SWACNT
    lda #0
    sta SWACNT
    jmp SkStart

SkSend subroutine           ; send A, C=0 when the chip ACKed
    sta SkB
    ldx #8
.bit
    asl SkB
    ldy #SK_BOTH
    bcc .out
    ldy #SK_SCL
.out
    sty SWACNT
    tya
    and #SK_SDA
    sta SWACNT
    sty SWACNT
    dex
    bne .bit
    lda #SK_SCL
    sta SWACNT
    lda #0
    sta SWACNT
    lda SWCHA
    and #SK_SDA
    sta SkT
    lda #SK_SCL
    sta SWACNT
    lda #SK_BOTH
    sta SWACNT
    lda SkT
    cmp #1
    rts

SkRecv subroutine           ; receive into A; C=1 on entry: NACK (last byte)
    lda #0
    rol
    sta SkT
    lda #SK_SCL
    sta SWACNT
    ldx #8
.bit
    lda #0
    sta SWACNT
    lda SWCHA
    and #SK_SDA
    cmp #1
    rol SkB
    lda #SK_SCL
    sta SWACNT
    dex
    bne .bit
    ldy #SK_BOTH
    lda SkT
    beq .ack
    ldy #SK_SCL
.ack
    sty SWACNT
    tya
    and #SK_SDA
    sta SWACNT
    sty SWACNT
    lda #SK_SCL
    sta SWACNT
    lda SkB
    rts

; Open a transfer at address A (high), X (low). The chip does not answer while it finishes a
; write (a few ms), so the control byte is retried. C=1: no key.
    MAC SKOPENW             ; A, X = address: start a write at it. C=1: the chip did not answer. A macro: one level less on the stack of a save.
    sta tmp
    stx tmp2
    lda #250
    sta SkL
.try
    lda #0
    sta SWCHA
    sta SWACNT
    lda #SK_SDA             ; SkStart, inline: one level less on the deepest stack path
    sta SWACNT
    lda #SK_BOTH
    sta SWACNT
    lda #SK_CTRL_W
    jsr SkSend
    bcc .acked
    jsr SkStop
    dec SkL
    bne .try
    sec
    jmp .opened
.acked
    lda tmp
    jsr SkSend
    lda tmp2
    jsr SkSend
    clc
.opened
    ENDM

SkGet subroutine            ; A, X = address, Y = length (<= 8) -> SkBuf. C=1: failed
    sty SkN
    SKOPENW
    bcs .rts
    jsr SkRestart
    lda #SK_CTRL_R
    jsr SkSend
    ldy #0
.read
    sty SkL
    tya
    clc
    adc #1
    cmp SkN                 ; C=1 on the last byte: NACK it
    jsr SkRecv
    ldy SkL
    sta SkBuf,y
    iny
    cpy SkN
    bne .read
    jsr SkStop
    clc
.rts
    rts

SkPut subroutine            ; A, X = address, Y = length (<= 8, inside one page) <- SkBuf
    sty SkN
    SKOPENW
    bcs .rts
    ldy #0
.write
    sty SkL
    lda SkBuf,y
    jsr SkSend
    ldy SkL
    iny
    cpy SkN
    bne .write
    jsr SkStop
    clc
.rts
    rts

; Never run. Stella plugs a SaveKey into the right port only when the ROM holds the opening
; bytes of the usual i2c.inc driver, which this one does not use.
    .byte $a9,$08,$8d,$80,$02,$a9,$0c,$8d,$81

SkDetect subroutine         ; C=1: no SaveKey
    lda #>SK_HDR
    ldx #<SK_HDR
    SKOPENW
    bcs .rts
    jsr SkStop
    clc
.rts
    rts

