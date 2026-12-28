; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: ex/items_inv.asm                                                     |
; |                                                                            |
; | description: 9-bit inventory add/remove, equipment 9th bits                |
; +----------------------------------------------------------------------------+

.a8
.i16

; ------------------------------------------------------------------------------

; [ internal: 9th bit of inventory slot x ]

; In: X = slot (0-255). Out: A = 0/1. Keeps X, Y. (a8, i16)

.proc GetHiX
        phx
        phy
        rep     #$20
        .a16
        txa
        and     #$00ff
        pha
        and     #$0007
        tax
        sep     #$20
        .a8
        lda     f:ItemHiBitTbl,x
        rep     #$20
        .a16
        and     #$00ff
        tay
        pla
        lsr3
        tax
        sep     #$20
        .a8
        tya
        and     f:$7e0000+ITEM_HI_INV,x
        beq     :+
        lda     #1
:       ply
        plx
        rts
.endproc

; [ internal: set the 9th bit of inventory slot x to a (0/1) ]

.proc SetHiX
        pha
        phx
        phy
        rep     #$20
        .a16
        txa
        and     #$00ff
        pha
        and     #$0007
        tax
        sep     #$20
        .a8
        lda     f:ItemHiBitTbl,x
        rep     #$20
        .a16
        and     #$00ff
        tay
        pla
        lsr3
        tax
        sep     #$20
        .a8
        lda     5,s                     ; value (stack: y, x, value)
        beq     Clear
        tya
        ora     f:$7e0000+ITEM_HI_INV,x
        bra     Store
Clear:  tya
        eor     #$ff
        and     f:$7e0000+ITEM_HI_INV,x
Store:  sta     f:$7e0000+ITEM_HI_INV,x
        ply
        plx
        pla
        rts
.endproc

; ------------------------------------------------------------------------------

; [ add one item to the inventory (9-bit IncItemQty) ]

; In: A = item id low byte, ITEM_HI_CUR = 9th bit (cleared). Keeps X, Y.

.proc InvAddItem_ext
        php
        sep     #$20
        rep     #$10
        .a8
        .i16
        phx
        phy
        pha                             ; low byte (2,s)
        lda     f:ITEM_HI_CUR
        pha                             ; 9th bit (1,s)
        lda     #0
        sta     f:ITEM_HI_CUR
        lda     2,s                     ; adding "empty" ($ff, bit 0) does nothing
        cmp     #$ff
        bne     :+
        lda     1,s
        beq     Done
:       ldx     #0
Find:   lda     f:$7e1869,x
        cmp     2,s
        bne     Next
        jsr     GetHiX
        cmp     1,s
        beq     Found
Next:   inx
        cpx     #$0100
        bne     Find
        ldx     #0                      ; not in the inventory: first empty slot
Empty:  lda     f:$7e1869,x
        cmp     #$ff
        beq     New
        inx
        cpx     #$0100
        bne     Empty
        bra     Done                    ; inventory full
New:    lda     2,s
        sta     f:$7e1869,x
        lda     #1
        sta     f:$7e1969,x
        lda     1,s
        jsr     SetHiX
        bra     Done
Found:  lda     f:$7e1969,x
        cmp     #MAX_ITEM_QTY
        beq     Done
        inc
        sta     f:$7e1969,x
Done:   pla
        pla
        ply
        plx
        plp
        rtl
.endproc

; [ remove one item from the inventory (9-bit DecItemQty) ]

; In: A = item id low byte, ITEM_HI_CUR = 9th bit (cleared). Keeps X, Y.

.proc InvRemoveItem_ext
        php
        sep     #$20
        rep     #$10
        .a8
        .i16
        phx
        phy
        pha
        lda     f:ITEM_HI_CUR
        pha
        lda     #0
        sta     f:ITEM_HI_CUR
        ldx     #0
Find:   lda     f:$7e1869,x
        cmp     2,s
        bne     Next
        jsr     GetHiX
        cmp     1,s
        beq     Found
Next:   inx
        cpx     #$0100
        bne     Find
        bra     Done
Found:  lda     f:$7e1969,x
        cmp     #1
        beq     Last
        dec
        sta     f:$7e1969,x
        bra     Done
Last:   lda     #0
        sta     f:$7e1969,x
        lda     #$ff
        sta     f:$7e1869,x
        lda     #0
        jsr     SetHiX
Done:   pla
        pla
        ply
        plx
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ internal: equipment byte address -> char / bit mask ]

; In: A (16-bit) = address of an equipment byte ($161f + 37 * char + slot).
; Out: X = character (byte in ITEM_HI_EQUIP), Y = bit mask for the slot.

.a16
.i16
.proc EquipHiAddr
        sec
        sbc     #$161f
        ldx     #0
Loop:   cmp     #37
        bcc     Got
        sbc     #37
        inx
        bra     Loop
Got:    phx
        tax                             ; slot 0-5
        sep     #$20
        .a8
        lda     f:ItemHiBitTbl,x
        rep     #$20
        .a16
        and     #$00ff
        tay
        plx
        rts
.endproc

; [ 9th bit of the equipment byte at address x ]

; In: X = address of the equipment byte. Out: A (8-bit) = 0/1. Keeps X, Y.

.a8
.proc EquipHiAt_ext
        php
        rep     #$30
        .a16
        phx
        phy
        lda     f:$7e0000,x             ; an empty slot ($ff) has none, whatever
        and     #$00ff                  ; the bit says (a broken Ogre Nix set it
        eor     #$00ff                  ; until 2026-12-26: in saves)
        beq     Empty
        txa
        jsr     EquipHiAddr
        sep     #$20
        .a8
        tya
        and     f:$7e0000+ITEM_HI_EQUIP,x
        beq     :+
        lda     #1
:       ply
        plx
        plp
        rtl
        .a16
Empty:  sep     #$20                    ; a, b = 0
        .a8
        bra     :-
.endproc

; [ 9th bit of a character's equipment slot ]

; In: Y = character data pointer (+ slot offset), X = field ($1f-$24).
; Out: A (8-bit) = 0/1. Keeps X, Y.

.proc EquipHiGet_ext
        php
        rep     #$30
        .a16
        phx
        phy
        tya
        clc
        adc     3,s                     ; + field (pushed x)
        tax
        lda     f:$7e0000,x             ; empty slot, as in EquipHiAt_ext
        and     #$00ff
        eor     #$00ff
        beq     Empty
        txa
        jsr     EquipHiAddr
        sep     #$20
        .a8
        tya
        and     f:$7e0000+ITEM_HI_EQUIP,x
        beq     :+
        lda     #1
:       ply
        plx
        plp
        rtl
        .a16
Empty:  sep     #$20                    ; a, b = 0
        .a8
        bra     :-
.endproc

; [ set the 9th bit of a character's equipment slot ]

; In: Y = character data pointer (+ slot offset), X = field ($1f-$24),
;     A (8-bit) = 0/1. Keeps A, X, Y.

.proc EquipHiSet_ext
        php
        sep     #$20
        .a8
        pha
        rep     #$30
        .a16
        phx
        phy
        tya
        clc
        adc     3,s
        jsr     EquipHiAddr
        sep     #$20
        .a8
        lda     5,s                     ; value (stack: y, x, value)
        beq     Clear
        tya
        ora     f:$7e0000+ITEM_HI_EQUIP,x
        bra     Store
Clear:  tya
        eor     #$ff
        and     f:$7e0000+ITEM_HI_EQUIP,x
Store:  sta     f:$7e0000+ITEM_HI_EQUIP,x
        rep     #$30
        .a16
        ply
        plx
        sep     #$20
        .a8
        pla
        plp
        rtl
.endproc

.a8
.i16

; ------------------------------------------------------------------------------

; ------------------------------------------------------------------------------

; [ set the 9th bit of inventory slot x to a (0/1) ]

.proc InvSetHiX_ext
        php
        sep     #$20
        rep     #$10
        .a8
        .i16
        jsr     SetHiX
        plp
        rtl
.endproc

; [ swap the 9th bits of inventory slots x and y ]

.proc InvSwapHiXY_ext
        php
        sep     #$20
        rep     #$10
        .a8
        .i16
        phx
        jsr     GetHiX                  ; bit of slot x
        pha
        phx
        tyx
        jsr     GetHiX                  ; bit of slot y
        plx
        jsr     SetHiX                  ; slot x = old bit of y
        pla
        tyx
        jsr     SetHiX                  ; slot y = old bit of x
        plx
        plp
        rtl
.endproc

; [ clear the inventory 9th-bit array ]

.proc ItemHiClearInv_ext
        php
        rep     #$30
        .a16
        .i16
        phx
        lda     #0
        ldx     #32 - 2
:       sta     f:$7e0000+ITEM_HI_INV,x
        dex
        dex
        bpl     :-
        plx
        plp
        rtl
.endproc

.a8
.i16

; ------------------------------------------------------------------------------

; battle graphics: item list (wItemList, 5-byte entries) and list text buffer
BTL_ITEM_LIST = wItemList               ; +0 item id, +1 usage flags (bit 0 = 9th bit)
                                        ; (moves with the battle spell lists)
BTL_LIST_TEXT = $7e5755                 ; one row of list text (ItemListText template)

; [ battle list text command $07: ITEM_HI_CUR = 1 ]

.proc SetCurHi1_ext
        php
        sep     #$20
        .a8
        lda     #1
        sta     f:ITEM_HI_CUR
        plp
        rtl
.endproc

; [ x += 256 * 13 if ITEM_HI_CUR is set (clears it, keeps a). x is 16-bit ]

.proc AddListItemHiX_ext
        php
        sep     #$20
        .a8
        pha
        lda     f:ITEM_HI_CUR
        beq     :+
        lda     #0
        sta     f:ITEM_HI_CUR
        rep     #$21
        .a16
        txa
        adc     #13 * 256
        tax
        lda     #0                      ; b = 0 for the callers
        sep     #$20
        .a8
:       pla
        plp
        rtl
.endproc

; [ battle item list row y (list offset): write the item id into the row text;
;   items $100+ use list command $07 and get no type label ]

.proc WriteItemRowIds_ext
        php
        sep     #$20
        rep     #$10
        .a8
        .i16
        phx
        tyx
        lda     f:BTL_ITEM_LIST,x
        sta     f:BTL_LIST_TEXT+5       ; item name
        sta     f:BTL_LIST_TEXT+12      ; item type label
        lda     f:BTL_ITEM_LIST+1,x
        lsr
        bcc     :+
        lda     #$07                    ; name of an item $100+
        sta     f:BTL_LIST_TEXT+4
        lda     #$ff                    ; no type label
        sta     f:BTL_LIST_TEXT+12
:       plx
        plp
        rtl
.endproc

; [ carry set if battle list entry x is obtained item y (keeps a, x, y) ]

; a = obtained item's id; its usage flags (bit 0 = 9th bit) are at
; BTL_LOOT_LIST+1,y (only colosseum prizes can be items $100+)

BTL_LOOT_LIST = $7e602d                 ; w7e602d: items obtained in battle

.proc LootMatch_ext
        php
        sep     #$20
        .a8
        cmp     f:BTL_ITEM_LIST,x
        bne     No
        pha
        phx
        tyx
        lda     f:BTL_LOOT_LIST+1,x     ; 9th bit of the obtained item
        plx
        eor     f:BTL_ITEM_LIST+1,x     ; must equal the slot's
        lsr
        pla
        bcs     No
        plp
        sec
        rtl
No:     plp
        clc
        rtl
.endproc

.a8
.i16
