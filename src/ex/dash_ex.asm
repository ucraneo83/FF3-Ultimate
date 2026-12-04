; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: ex/dash_ex.asm                                                       |
; |                                                                            |
; | description: dash (b button or the auto-dash config option)               |
; +----------------------------------------------------------------------------+

; As Advance (GBA 0x081403C0, called where the SNES sets the party's speed
; for a step on a field map; the world map has its own movement code):
;   - events can turn the sprint shoes off ($1eb8 bit 1): speed 2, no dash;
;   - otherwise speed 2, or 3 with the sprint shoes (they don't count on maps
;     $d9-$db, the cave to the Sealed Gate);
;   - +1 while B is held or with auto-dash on, so 4 with both.

.a8
.i16

.proc PlayerSpeed_ext
        .a8
        lda     f:$7e1eb8
        and     #$02
        bne     Walk                    ; disabled by an event
        lda     f:$7e11df
        and     #$20
        beq     NoShoes
        lda     z:$83                   ; map index (high byte)
        bne     Shoes
        lda     z:$82
        cmp     #$d9
        bcc     Shoes
        cmp     #$dc
        bcc     NoShoes                 ; cave to the Sealed Gate
Shoes:  lda     #3
        bra     Dash
NoShoes:
        lda     #2
Dash:   pha
        lda     z:$07                   ; b button (current controller state)
        bmi     Faster
        lda     f:SAVE_EX_FLAGS
        and     #SAVE_EX_FLAG_AUTODASH
        bne     Faster
        pla
        rtl
Faster: pla
        inc
        rtl
Walk:   lda     #2
        rtl
.endproc
