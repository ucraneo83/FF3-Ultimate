; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: ex/items_btl.asm                                                     |
; |                                                                            |
; | description: battle helpers for items $100+                                |
; +----------------------------------------------------------------------------+

; uses BTL_ITEM_LIST (wItemList: +0 item id, +1 usage flags, bit 0 = 9th bit)

.a8
.i16

; ------------------------------------------------------------------------------

; Weapon animations for items $100+. FF6 Advance keeps the SNES weapon
; animation table unchanged; these borrow the animation of a SNES weapon of
; the same kind (same jump/throw animation class in the GBA data).
; $ff = no weapon animation (not a weapon).

NewWeaponAnimItem:
        .byte   ITEM::ILLUMINA          ; $100 apocalypse
        .byte   ITEM::VALIANTKNIFE      ; $101 zwill crossblade
        .byte   ITEM::SKY_RENDER        ; $102 zanmato
        .byte   ITEM::STRIKER           ; $103 oborozuki
        .byte   ITEM::AURA_LANCE        ; $104 longinus
        .byte   ITEM::TIGER_FANGS       ; $105 godhand
        .byte   ITEM::RAGNAROK          ; $106 save the queen
        .byte   ITEM::MAGUS_ROD         ; $107 stardust rod
        .byte   ITEM::RAINBOW_BRSH      ; $108 angel brush
        .byte   ITEM::TRUMP             ; $109 final trump
        .byte   ITEM::HOLY_LANCE        ; $10a gungnir
        .byte   $ff                     ; $10b dueling mask
        .byte   ITEM::MORNING_STAR      ; $10c scorpion tail
        .byte   $ff                     ; $10d bone wrist
        .byte   ITEM::EXCALIBUR         ; $10e excalipoor

; [ weapon animation number of an attacker's hand item ]

; In:  A = hand item id (low byte), X = attacker index (+1 for the left hand)
; Out: A = item + 1, or the borrowed animation for items $100+. Keeps X, Y.

.proc WeaponAnimNum_ext
        php
        rep     #$30
        .a16
        .i16
        phx
        pha                             ; item (low byte)
        txa
        and     #$00ff
        lsr                             ; character, carry = left hand
        bcc     :+
        adc     #3                      ; + 4 entries: left-hand list
:       clc
        adc     #256                    ; hand lists follow the 256 inventory entries
        pha
        asl2
        clc
        adc     1,s                     ; * 5 (entry size)
        tax
        pla
        sep     #$20
        .a8
        lda     f:BTL_ITEM_LIST+1,x
        lsr                             ; 9th bit -> carry
        rep     #$20
        .a16
        pla                             ; item
        sep     #$20
        .a8
        bcs     New
        inc                             ; SNES item: item + 1 ($ff -> 0, unarmed)
        bra     Done
New:    rep     #$20
        .a16
        and     #$00ff
        tax
        sep     #$20
        .a8
        lda     f:NewWeaponAnimItem,x
        inc
Done:   plx
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ find item $40 in the battle item list, ignoring items $100+ ]

; (replaces FindInventoryItem) Out: X = list offset, carry clear if found.

.proc FindInvSnes_ext
        ldx     #0
        lda     $40
        cmp     #$ff
        beq     NotFound
Loop:   cmp     f:BTL_ITEM_LIST,x
        bne     Next
        pha
        lda     f:BTL_ITEM_LIST+1,x
        lsr                             ; 9th bit: a different item
        pla
        bcc     Found
Next:   inx
        inx
        inx
        inx
        inx
        cpx     #$0500
        bne     Loop
NotFound:
        sec
        rtl
Found:  clc
        rtl
.endproc

; [ tools/throw list: a = usage flags of list entry y & $38, 0 for items $100+ ]

; Items $100+ are left out of the throw list for now (the list has no room for
; the 9th bit). Keeps X, Y; sets the zero flag from the result.

.proc ThrowListCheck_ext
        phx
        tyx
        lda     f:BTL_ITEM_LIST+1,x
        plx
        bit     #$01
        bne     Zero
        and     $38
        rtl
Zero:   lda     #0
        rtl
.endproc

.a8
.i16

; ------------------------------------------------------------------------------

; ------------------------------------------------------------------------------

; [ monster graphics: a (16-bit) = monster id -> 5 * graphics index ]

; Monster graphics entries 384-415 are the esper graphics, so monsters
; $180+ (ff6 advance) use entries 416+.

        .a16
.proc MonsterGfxOfs_ext
        cmp     #$0180
        bcc     :+
        clc
        adc     #416 - 384
:       pha
        asl2
        clc
        adc     1,s
        sta     1,s
        pla
        rtl
.endproc
        .a8

; ------------------------------------------------------------------------------

; [ add monster graphics offset ] (replaces btlgfx AddMonsterGfxOffset)

; 4-6: graphics index * 8 (24-bit), w7e81a8: graphics index
; index < 000: snes sprite, offset from MonsterGfx
; index >= 000: ff6 advance sprite, 32-byte tile index from MonsterGfxEx
; (MonsterGfxEx never crosses a bank, so no carry into the bank byte)

.import MonsterGfx, MonsterGfxEx

.proc AddMonsterGfxOffset_ext
        .a8
        lda     f:$7e81a9               ; high byte of graphics index
        cmp     #$70
        bcs     @advance
        lda     $64
        clc
        adc     #<MonsterGfx
        sta     $64
        lda     $65
        adc     #>MonsterGfx
        sta     $65
        lda     $66
        adc     #^MonsterGfx
        sta     $66
        rtl
@advance:
        rep     #$20
        .a16
        lda     f:$7e81a8
        and     #$0fff                  ; tile index
        asl
        asl
        asl
        asl
        asl
        clc
        adc     #.loword(MonsterGfxEx)
        sta     $64
        sep     #$20
        .a8
        lda     #^MonsterGfxEx
        sta     $66
        rtl
.endproc
