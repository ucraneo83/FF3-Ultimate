; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: ex/items_fld.asm                                                     |
; |                                                                            |
; | description: field/event helpers for items $100+                           |
; +----------------------------------------------------------------------------+

.a8
.i16

; ------------------------------------------------------------------------------

; [ event: give one SNES item (9th bit 0) ]

; In: A = item id. Keeps X, Y.

.proc InvAddSnes_ext
        php
        sep     #$20
        .a8
        pha
        lda     #0
        sta     f:ITEM_HI_CUR
        pla
        jsl     InvAddItem_ext
        plp
        rtl
.endproc

; [ event: take one SNES item (9th bit 0) ]

.proc InvRemoveSnes_ext
        php
        sep     #$20
        .a8
        pha
        lda     #0
        sta     f:ITEM_HI_CUR
        pla
        jsl     InvRemoveItem_ext
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ move the equipped item at $161f,x to the inventory (keeps its 9th bit) ]

; In: X = character data offset + slot (16-bit). Keeps X, Y.

.proc EquipToInvX_ext
        php
        sep     #$20
        rep     #$10
        .a8
        .i16
        lda     f:$7e161f,x
        cmp     #$ff
        beq     Done                    ; empty slot
        pha                             ; item
        phx
        phy
        rep     #$20
        .a16
        txa
        clc
        adc     #$161f
        tax                             ; x = address of the equipment byte
        sep     #$20
        .a8
        jsl     EquipHiAt_ext           ; 9th bit of the slot
        sta     f:ITEM_HI_CUR
        ldy     #0                      ; clear it (address = y + x)
        lda     #0
        jsl     EquipHiSet_ext
        ply
        plx
        lda     #$ff
        sta     f:$7e161f,x             ; empty the slot
        pla
        jsl     InvAddItem_ext          ; uses (and clears) ITEM_HI_CUR
Done:   plp
        rtl
.endproc

; [ clear the equipment 9th bits of the character at data offset y ]

.proc EquipHiClearCharY_ext
        php
        rep     #$30
        .a16
        .i16
        phx
        phy
        tya
        clc
        adc     #$161f
        jsr     EquipHiAddr             ; x = character
        sep     #$20
        .a8
        lda     #0
        sta     f:$7e0000+ITEM_HI_EQUIP,x
        ply
        plx
        plp
        rtl
.endproc

.a8
.i16

; ------------------------------------------------------------------------------
