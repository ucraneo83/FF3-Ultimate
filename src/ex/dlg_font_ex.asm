; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: ex/dlg_font_ex.asm                                                   |
; |                                                                            |
; | description: field dialogue letters in the GBA dialogue font               |
; +----------------------------------------------------------------------------+

; The field dialogue draws its letters in the GBA dialogue font with the GBA's
; own shadow (right, below and diagonal, hand-tuned on a few glyphs), where the
; SNES made the shadow from the letter (one pixel right and down). Each letter
; is 12 rows of body and 12 rows of shadow, 16-bit words with the letter's
; first column at bit 11 (the LargeFontGfx format), for the dialogue codes
; $20-$7f; tools/gba_dlg_font.py makes the data from the user's GBA ROM
; (untracked). The widths are FontWidth (gfx/font_gfx.asm).

.a8
.i16

; [ load letter graphics (from field/text.asm LoadLetterGfx) ]

; $cd = letter ($20-$7f), $bf = text x position; the buffers at $7e9023 and
; $7e9063 (the next tile's part) are cleared. Body to $7e9003 (plane 1),
; shadow to $7e9043 (plane 2), 12 rows, shifted to the x position within the
; tile ($bf & 7; 4 = no shift), the part past the tile to $7e9023 / $7e9063.

.proc LoadLetterGfx_ext
        .a8
        .i16
        php
        phb
        longa
        lda     z:$cd
        and     #$00ff
        sec
        sbc     #$20
        cmp     #$60
        bcc     :+
        lda     #$5f                    ; not a letter: space
:       asl3                            ; x = letter * 24
        sta     z:$1e
        asl
        clc
        adc     z:$1e
        tax
        lda     z:$bf
        and     #$0007
        sec
        sbc     #4                      ; shift: x position - 4
        shorta
        pha
        lda     #$7e
        pha
        plb
        pla
        longa
        ldy     #0
        cmp     #0
        beq     NoShift
        bmi     LeftShift

; right shift (1-3): the part past the tile to the next tile's buffer
        sta     z:$1e
Right:  lda     z:$1e
        sta     z:$20
        lda     f:DlgBodyGfx,x
        phx
        tyx                             ; (ror has no abs,y mode)
:       lsr
        ror     $9023,x
        dec     z:$20
        bne     :-
        sta     $9003,x
        plx
        lda     z:$1e
        sta     z:$20
        lda     f:DlgShadowGfx,x
        phx
        tyx
:       lsr
        ror     $9063,x
        dec     z:$20
        bne     :-
        sta     $9043,x
        plx
        inx2
        iny2
        cpy     #24
        bne     Right
        bra     Done

; left shift (1-4)
LeftShift:
        eor     #$ffff
        inc
        sta     z:$1e
Left:   lda     z:$1e
        sta     z:$20
        lda     f:DlgBodyGfx,x
:       asl
        dec     z:$20
        bne     :-
        sta     $9003,y
        lda     z:$1e
        sta     z:$20
        lda     f:DlgShadowGfx,x
:       asl
        dec     z:$20
        bne     :-
        sta     $9043,y
        inx2
        iny2
        cpy     #24
        bne     Left
        bra     Done

NoShift:
        lda     f:DlgBodyGfx,x
        sta     $9003,y
        lda     f:DlgShadowGfx,x
        sta     $9043,y
        inx2
        iny2
        cpy     #24
        bne     NoShift

Done:   shorta
        plb
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ battle: draw a large-font letter (from btlgfx/menu.asm DrawLargeTextLetter) ]

; a8: a = letter (battle code $80-$df), b = alt. text color flag; x = the
; battle text tile buffer (.loword(wLargeTextGfxBuf)); db = $7e; z7a ($7a) =
; text x position. Same layout and colors as the SNES routine: the buffer is
; columns of 2 tiles ($20 bytes per 8 pixels), the letter's rows from row 4;
; body in both planes (color 3), shadow in plane 0 (color 1); alt. color: body
; in plane 1 only, clearing plane 0 under it from the x position on.

.proc BtlLargeLetter_ext
        .a8
        .i16
        php
        longa
        pha                             ; 3,s: letter, 4,s: alt. color flag
        phx                             ; 1,s: buffer
        and     #$00ff
        sec
        sbc     #$80
        cmp     #$60
        bcc     :+
        lda     #$5f                    ; not a letter: space
:       asl3                            ; x = letter * 24
        sta     z:$22
        asl
        clc
        adc     z:$22
        tax
        lda     z:$7a
        and     #$0007
        phx
        asl
        tax
        lda     f:BtlLetterMask,x
        sep     #$20
        sta     z:$28                   ; pixels left of the letter (alt. color)
        rep     #$20
        plx
        lda     z:$7a
        and     #$0007
        sec
        sbc     #4                      ; shift: x position - 4
        sta     z:$1a
        lda     z:$7a
        and     #$00f8
        asl2
        clc
        adc     1,s
        tay                             ; y = the letter's tile column
        lda     #12
        sta     z:$1c

Row:    lda     f:DlgBodyGfx,x
        jsr     Shift
        sta     z:$22
        shorta
        lda     4,s
        bne     AltBody
        lda     z:$22                   ; body: both planes
        ora     a:$0028,y
        sta     a:$0028,y
        lda     z:$22
        ora     a:$0029,y
        sta     a:$0029,y
        lda     z:$23
        ora     a:$0008,y
        sta     a:$0008,y
        lda     z:$23
        ora     a:$0009,y
        sta     a:$0009,y
        lda     z:$13
        ora     a:$0048,y
        sta     a:$0048,y
        lda     z:$13
        ora     a:$0049,y
        sta     a:$0049,y
        bra     Shadow

AltBody:
        lda     z:$22                   ; body: plane 1, plane 0 cleared
        ora     a:$0029,y
        sta     a:$0029,y
        and     a:$0028,y
        eor     #$ff
        and     a:$0028,y
        sta     a:$0028,y
        lda     z:$23
        ora     a:$0009,y
        sta     a:$0009,y
        and     a:$0008,y
        eor     #$ff
        ora     z:$28
        and     a:$0008,y
        sta     a:$0008,y
        lda     z:$13
        ora     a:$0049,y
        sta     a:$0049,y
        and     a:$0048,y
        eor     #$ff
        and     a:$0048,y
        sta     a:$0048,y

Shadow: longa
        lda     f:DlgShadowGfx,x
        jsr     Shift
        sta     z:$22
        shorta
        lda     z:$22                   ; shadow: plane 0
        ora     a:$0028,y
        sta     a:$0028,y
        lda     z:$23
        ora     a:$0008,y
        sta     a:$0008,y
        lda     z:$13
        ora     a:$0048,y
        sta     a:$0048,y
        longa
        inx2
        iny2
        dec     z:$1c
        jne     Row
        plx
        pla
        plp
        rtl

; a = row (16-bit), shifted by $1a (-4..3); out: a, the part past the
; column in $13 ($12 cleared first)
Shift:  stz     z:$12
        pha
        lda     z:$1a
        beq     None
        bmi     LShift
        sta     z:$18
        pla
:       lsr
        ror     z:$12
        dec     z:$18
        bne     :-
        rts
LShift: eor     #$ffff
        inc
        sta     z:$18
        pla
:       asl
        dec     z:$18
        bne     :-
        rts
None:   pla
        rts
.endproc

; plane 0 pixels kept left of the letter (alt. color), by x position & 7
BtlLetterMask:
        .word   $00,$80,$c0,$e0,$f0,$f8,$fc,$fe

; letters $20-$7f: 12 rows of body, 12 rows of shadow
DlgBodyGfx:
        .incbin "assets/data/vwf/dlg_body.bin"
DlgShadowGfx:
        .incbin "assets/data/vwf/dlg_shadow.bin"
