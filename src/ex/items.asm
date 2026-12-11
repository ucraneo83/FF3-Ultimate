; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: ex/items.asm                                                         |
; |                                                                            |
; | description: extended (9-bit) item ids                                     |
; +----------------------------------------------------------------------------+

; Items $100-$10E are stored like SNES items (low byte in the inventory /
; equipment slot) plus a 9th bit kept in free saved RAM:
;   ITEM_HI_INV   1 bit per inventory slot (slot n: byte n/8, bit n%8)
;   ITEM_HI_EQUIP 1 byte per character (bits 0-5 = equipment slots)
;   ITEM_HI_MAGIC 2 bytes, ITEM_HI_MAGIC_VALUE when the arrays are valid
;   ITEM_HI_CUR   9th bit of the item the menu is about to look up
; The original game never clears these bytes (power-on garbage ends up in
; saves), so they are cleared on a new game, and when a save without the
; marker is loaded.

.a8
.i16

; ------------------------------------------------------------------------------

; [ get the 9th bit of an inventory slot's item ]

; In:  Y = inventory slot (0-255)
; Out: A (8-bit) = 0 or 1 (always 0 for an empty slot). X, Y, sizes kept.

.proc InvItemHi_ext
        php
        rep     #$30
        .a16
        .i16
        phx
        phy
        tya
        and     #$00ff
        tax
        sep     #$20
        .a8
        lda     f:$7e1869,x             ; empty slot: no 9th bit
        cmp     #$ff
        beq     Zero
        rep     #$20
        .a16
        txa
        pha                             ; slot
        and     #$0007
        tax                             ; bit in the byte
        sep     #$20
        .a8
        lda     f:ItemHiBitTbl,x
        rep     #$20
        .a16
        and     #$00ff
        tay                             ; y = bit mask
        pla
        lsr3
        tax                             ; x = byte in the bit array
        sep     #$20
        .a8
        tya                             ; a = bit mask
        and     f:$7e0000+ITEM_HI_INV,x
        beq     Zero
        lda     #1
        bra     Done
Zero:   lda     #0
Done:   ply
        plx
        plp
        rtl
.endproc

ItemHiBitTbl:
        .byte   $01,$02,$04,$08,$10,$20,$40,$80

; ------------------------------------------------------------------------------

; [ new game: clear the 9th-bit arrays ]

.proc ItemHiNewGame_ext
        php
        rep     #$30
        jsr     ItemHiClear
        jsl     SaveExNewGame_ext       ; also clear the extended save block
        plp
        rtl
.endproc

; [ save loaded: clear the 9th-bit arrays unless this hack wrote them ]

; also loads the extended save block of the slot (menu rSaveSlotToLoad, $021f)

.proc ItemHiValidate_ext
        php
        rep     #$30
        .a16
        lda     f:$7e0000+ITEM_HI_MAGIC
        cmp     #ITEM_HI_MAGIC_VALUE
        beq     :+
        jsr     ItemHiClear
:       sep     #$20
        .a8
        lda     f:$7e021f               ; rSaveSlotToLoad (asserted in menu/save.asm)
        jsl     SaveExLoad_ext
        jsr     CharNameCase            ; old saves: "EDGAR" -> "Edgar"
        plp
        rtl
.endproc

; [ old saves: default names in capitals -> the Advance names ]

; Saves from the original SNES game (and RC1 games started before the GBA
; names) keep the default names in capitals ("EDGAR"). A name equal to the
; character's default name but for case becomes the Advance name ("Edgar");
; names the player typed are kept. Characters 0-15, 6 letters each.

.include "src/text/char_name.inc"

.proc CharNameCase
        php
        phb
        sep     #$20
        rep     #$10
        .a8
        .i16
        lda     #$7e
        pha
        plb
        ldy     #0                      ; character block ($1600 + $25 * n)
@Char:  lda     $1600,y                 ; actor
        cmp     #16
        bcs     @Next
        rep     #$20
        .a16
        and     #$00ff
        asl
        pha
        asl
        clc
        adc     1,s
        tax                             ; x = the default name in CharName
        pla
        sep     #$20
        .a8
        phy
        phx
        lda     #CHAR_NAME::ITEM_SIZE
        pha                             ; 1,s: letters left
@Cmp:   lda     f:CharName,x
        jsr     CharNameFold
        pha
        lda     $1602,y
        jsr     CharNameFold
        cmp     1,s
        beq     :+
        pla
        bra     @Diff
:       pla
        inx
        iny
        lda     1,s
        dec
        sta     1,s
        bne     @Cmp
        pla                             ; the same but for case: the default
        plx
        ply
        phy
        lda     #CHAR_NAME::ITEM_SIZE
        pha
@Copy:  lda     f:CharName,x
        sta     $1602,y
        inx
        iny
        lda     1,s
        dec
        sta     1,s
        bne     @Copy
        pla
        ply
        bra     @Next
@Diff:  pla
        plx
        ply
@Next:  rep     #$21
        .a16
        tya
        adc     #$0025
        tay
        sep     #$20
        .a8
        cpy     #$0025 * 16
        bne     @Char
        plb
        plp
        rts
.endproc

; a = menu code; lower case letters ($9a-$b3) -> capitals ($80-$99)
.proc CharNameFold
        cmp     #$9a
        bcc     :+
        cmp     #$b4
        bcs     :+
        sbc     #$1a - 1                ; carry clear
:       rts
.endproc

.a16
.i16
.proc ItemHiClear
        phx
        lda     #0
        ldx     #32 - 2
:       sta     f:$7e0000+ITEM_HI_INV,x
        dex
        dex
        bpl     :-
        ldx     #16 - 2
:       sta     f:$7e0000+ITEM_HI_EQUIP,x
        dex
        dex
        bpl     :-
        lda     #ITEM_HI_MAGIC_VALUE
        sta     f:$7e0000+ITEM_HI_MAGIC
        sep     #$20
        .a8
        lda     #0
        sta     f:ITEM_HI_CUR
        rep     #$20
        .a16
        plx
        rts
.endproc

.a8
.i16

; ------------------------------------------------------------------------------
