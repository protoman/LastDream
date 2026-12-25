; Atari 2600 registers (only what this project uses).
; The TIA is also visible at $40-$7F. On 3F carts every write to $00-$3F is a
; bankswitch (and Stella gives the whole range to the cart), so ALL TIA access goes
; through the mirror at +$40. Same cycles, same effect, no side effects. (RIOT is
; unaffected.)
TB      = $40
VSYNC   = $00 + TB
VBLANK  = $01 + TB
WSYNC   = $02 + TB
NUSIZ0  = $04 + TB
NUSIZ1  = $05 + TB
COLUP0  = $06 + TB
COLUP1  = $07 + TB
COLUPF  = $08 + TB
COLUBK  = $09 + TB
CTRLPF  = $0A + TB
REFP0   = $0B + TB
REFP1   = $0C + TB
PF0     = $0D + TB
PF1     = $0E + TB
PF2     = $0F + TB
RESBL   = $14 + TB
GRP0    = $1B + TB
GRP1    = $1C + TB
ENAM0   = $1D + TB
ENAM1   = $1E + TB
ENABL   = $1F + TB
HMBL    = $24 + TB
VDELP0  = $25 + TB
VDELP1  = $26 + TB
HMOVE   = $2A + TB
HMCLR   = $2B + TB
INPT4   = $0C + TB
RESP0   = $10 + TB
HMP0    = $20 + TB
; RIOT (not affected by the mirror)
SWCHA   = $0280
INTIM   = $0284
TIM64T  = $0296
INSTAT  = $0285
SWACNT  = $0281
