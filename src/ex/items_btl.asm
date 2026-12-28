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
; Monsters (X >= 8) have no hand list entry: always item + 1, as on the SNES.

.proc WeaponAnimNum_ext
        php
        rep     #$30
        .a16
        .i16
        phx
        pha                             ; item (low byte)
        txa
        and     #$00ff
        cmp     #8
        bcc     :+
        clc                             ; monster: no 9th bit
        bra     Item
:       lsr                             ; character, carry = left hand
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
Item:   pla                             ; item (keeps carry = 9th bit)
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

; Throw and Jump for items $100+. The throw list, the queued action and the
; battle core only carry the item's low byte, so the 9th bit travels beside it:
;   THROW_LIST_HI: per throw/tools list entry (indexed like wToolsThrowItemList)
;   THROW_SEL:     per character, 9th bit of the item picked in the throw list
;   THROW_HI:      per character * 2, 9th bit of the queued throw (until the
;                  thrown or returned item is settled by the battle core)
;   THROW_CORE_HI: 9th bit for the item properties of the current item command
;   THROW_GFX_HI:  9th bit for the attack name and the throw animation
; (free bank $7e ram above the battle graphics variables)

THROW_LIST_HI = $7eed00                 ; 768 bytes
THROW_SEL = $7ef000                     ; 4 bytes
THROW_HI = $7ef004                      ; 8 bytes
THROW_CORE_HI = $7ef00c
THROW_GFX_HI = $7ef00d
MIMIC_HI = $7ef00e                      ; 9th bit of the throw saved for Gogo's Mimic

BTL_CUR_CHAR = $7e62ca                  ; w7e62ca: character using the menu
BTL_THROW_ITEM = $7e7a85                ; w7e7a85: item picked for throw/tools
BTL_ATTACK_NAME = $7e57d5               ; w7e57d5: attack name (escape, index)
BTL_BIG_TEXT_NOW = $7e62ac              ; w7e62ac: draw big text immediately
BTL_ATTACK_NAME_TYPE = $7e3412          ; w7e3412: attack name type
BTL_ITEM_OBTAINED = $7e32f4             ; w7e32f4: item obtained/returned (char * 2)

; GBA jump/throw animation bytes of items $100-$10e (djjjtttt, like
; ItemJumpThrowAnim), extracted from the Advance ROM at build
ItemJumpThrowEx:
        .incbin "assets/data/battle_ex/item_jump_throw_ex.bin"

; [ clear the 9th bits at battle start ]

.proc ClearThrowHi_ext
        php
        sep     #$20
        .a8
        lda     #0
        sta     f:THROW_SEL
        sta     f:THROW_SEL+1
        sta     f:THROW_SEL+2
        sta     f:THROW_SEL+3
        sta     f:THROW_HI
        sta     f:THROW_HI+2
        sta     f:THROW_HI+4
        sta     f:THROW_HI+6
        sta     f:THROW_CORE_HI
        sta     f:THROW_GFX_HI
        sta     f:MIMIC_HI
        plp
        rtl
.endproc

; [ mimic data saved: 9th bit of a throw ]

; (from SaveMimicAction) A = the saved command. THROW_GFX_HI still holds the
; 9th bit of the throw that was just executed. Keeps A, X, Y.

.proc MimicSaveHi_ext
        php
        sep     #$20
        .a8
        pha
        cmp     #BATTLE_CMD::THROW
        bne     Lo
        lda     f:THROW_GFX_HI
        bra     Set
Lo:     lda     #0
Set:    sta     f:MIMIC_HI
        pla
        plp
        rtl
.endproc

; [ mimic loaded: a mimicked throw gets the item's 9th bit ]

; (from LoadMimicAction) X = the mimicking character. Keeps A, X, Y.

.proc MimicLoadHi_ext
        php
        sep     #$20
        .a8
        pha
        lda     f:$7e3f20               ; w7e3f20: mimicked command
        cmp     #BATTLE_CMD::THROW
        bne     Done
        lda     f:MIMIC_HI
        sta     f:THROW_HI,x
Done:   pla
        plp
        rtl
.endproc

; [ tools/throw list: a = usage flags of item list entry y & $38 ]

; X = tools/throw list offset; saves the 9th bit at THROW_LIST_HI,x.
; Keeps X, Y; sets the zero flag from the result.

.proc ThrowListCheck_ext
        phx
        tyx
        lda     f:BTL_ITEM_LIST+1,x
        plx
        pha
        and     #$01
        sta     f:THROW_LIST_HI,x
        pla
        and     $38
        rtl
.endproc

; [ throw/tools list row: a = item id, y = list offset ]

; (replaces the item id writes of DrawThrowListText)

.proc ThrowRowIds_ext
        sta     f:BTL_LIST_TEXT+5       ; item name
        sta     f:BTL_LIST_TEXT+12      ; item type label
        cmp     #ITEM::EMPTY
        beq     Done
        phx
        tyx
        lda     f:THROW_LIST_HI,x
        plx
        lsr
        bcc     Done
        lda     #$07                    ; name of an item $100+
        sta     f:BTL_LIST_TEXT+4
        lda     #$ff                    ; no type label
        sta     f:BTL_LIST_TEXT+12
Done:   rtl
.endproc

; [ throw/tools item picked: a = item id, x = list offset ]

.proc ThrowSelHi_ext
        sta     f:BTL_THROW_ITEM
        phx
        lda     f:THROW_LIST_HI,x
        pha
        rep     #$20
        .a16
        lda     f:BTL_CUR_CHAR
        and     #$0003
        tax
        sep     #$20
        .a8
        pla
        sta     f:THROW_SEL,x
        plx
        rtl
.endproc

; [ find the inventory slot of a confirmed item/throw action ]

; In:  a = item id (low byte), b = battle command
; Out: carry set and x = item list offset if found. Keeps Y.
; Also saves the 9th bit of a throw for the battle core (THROW_HI).

.proc FindActionItem_ext
        pha                             ; item
        xba
        cmp     #BATTLE_CMD::THROW
        php
        rep     #$20
        .a16
        lda     f:BTL_CUR_CHAR
        and     #$0003
        tax
        sep     #$20
        .a8
        lda     #0
        plp
        bne     :+
        lda     f:THROW_SEL,x
:       pha                             ; 9th bit
        rep     #$20
        .a16
        txa
        asl
        tax
        sep     #$20
        .a8
        lda     1,s
        sta     f:THROW_HI,x
        ldx     #0
Loop:   lda     f:BTL_ITEM_LIST,x
        cmp     2,s
        bne     Next
        lda     f:BTL_ITEM_LIST+1,x
        and     #$01
        cmp     1,s
        beq     Found
Next:   inx
        inx
        inx
        inx
        inx
        cpx     #$0500
        bne     Loop
        pla
        pla
        clc
        rtl
Found:  pla
        pla
        sec
        rtl
.endproc

; [ item command starts: attack name type = item, 9th bit of a throw ]

; Y = attacker; zb5 = battle command. Keeps X, Y.

.proc ThrowExecHi_ext
        php
        sep     #$20
        rep     #$10
        .a8
        .i16
        phx
        lda     #1
        sta     f:BTL_ATTACK_NAME_TYPE
        lda     $b5
        cmp     #BATTLE_CMD::THROW
        bne     Lo
        cpy     #8
        bcs     Lo                      ; monster
        tyx
        lda     f:THROW_HI,x
        bra     Set
Lo:     lda     #0
Set:    sta     f:THROW_CORE_HI
        sta     f:THROW_GFX_HI
        plx
        plp
        rtl
.endproc

; [ battle core item properties pointer, 9th bit from THROW_CORE_HI ]

; (replaces GetItemPropPtr) In: a = item id (8-bit).
; Out: c (16-bit) = 30 * (item + 256 * 9th bit). Keeps the flags, X, Y.
; The Clr entry also clears THROW_CORE_HI (last use of the item command).

ItemPropPtrHiClr_ext:
        php
        sep     #$20
        .a8
        xba
        lda     f:THROW_CORE_HI
        pha
        lda     #0
        sta     f:THROW_CORE_HI
        pla
        bra     ItemPropMul

ItemPropPtrHi_ext:
        php
        sep     #$20
        .a8
        xba
        lda     f:THROW_CORE_HI
ItemPropMul:
        and     #$01
        xba                             ; c = item + 256 * 9th bit
        rep     #$20
        .a16
        asl
        pha                             ; 2x
        asl
        asl
        asl
        asl
        sec
        sbc     1,s                     ; 32x - 2x
        sta     1,s
        pla
        plp
        rtl
        .a8

; [ item returned/obtained: a = item of character x (x = char * 2) ]

; (replaces lda w7e32f4,x) Settles a queued throw: sets ITEM_HI_CUR for a
; returned item $100+ and clears THROW_HI. Keeps X, Y.

.proc ThrowReturnHi_ext
        php
        sep     #$20
        rep     #$10
        .a8
        .i16
        phx
        rep     #$20
        .a16
        txa
        and     #$00ff
        tax
        sep     #$20
        .a8
        lda     f:THROW_HI,x
        xba                             ; b = 9th bit of a queued throw
        lda     #0
        sta     f:THROW_HI,x
        lda     f:BTL_ITEM_OBTAINED,x
        cmp     #ITEM::EMPTY
        beq     Done
        xba
        sta     f:ITEM_HI_CUR
        xba
Done:   plx
        plp
        rtl
.endproc

; [ attack name: draw immediately, 9th bit of a thrown item's name ]

.proc AttackNameHi_ext
        lda     f:BTL_ATTACK_NAME
        cmp     #$0e                    ; item name
        bne     :+
        lda     f:THROW_GFX_HI
        beq     :+
        lda     #1
        sta     f:ITEM_HI_CUR
:       lda     #1
        sta     f:BTL_BIG_TEXT_NOW
        rtl
.endproc

; [ throw animation: a = item id (low byte) ]

; Out: x = item + 1 (for items $100+, the SNES weapon whose fight animation
; they borrow + 1), a = jump/throw animation byte, n flag set from it.

.proc ThrowAnimHi_ext
        php
        rep     #$30
        .a16
        .i16
        and     #$00ff
        tax
        sep     #$20
        .a8
        lda     f:THROW_GFX_HI
        bne     New
        txa
        inc                             ; item + 1 ($ff -> 0)
        rep     #$20
        .a16
        and     #$00ff
        tax
        sep     #$20
        .a8
        lda     f:ItemJumpThrowAnim,x
        bra     Done
New:    lda     f:ItemJumpThrowEx,x
        pha
        lda     f:NewWeaponAnimItem,x
        inc
        rep     #$20
        .a16
        and     #$00ff
        tax
        sep     #$20
        .a8
        pla
Done:   plp
        pha
        pla
        rtl
.endproc

; [ jump animation: a = attacker (character slot) ]

; Out: a = jump/throw animation byte of the hand item used with jump.

.proc JumpAnimHi_ext
        php
        rep     #$30
        .a16
        .i16
        and     #$0003
        pha
        asl
        asl
        clc
        adc     1,s                     ; * 5 (entry size)
        sta     1,s
        pla
        clc
        adc     #256 * 5                ; right-hand list entry
        tax
        sep     #$20
        .a8
        lda     f:BTL_ITEM_LIST+1,x
        and     #$10                    ; can be used with jump
        bne     Hand
        rep     #$20
        .a16
        txa
        clc
        adc     #4 * 5                  ; left-hand list entry
        tax
        sep     #$20
        .a8
        lda     f:BTL_ITEM_LIST+1,x
        and     #$10
        bne     Hand
        ldx     #ITEM::UNARMED
        bra     Tbl
Hand:   lda     f:BTL_ITEM_LIST+1,x
        lsr                             ; 9th bit -> carry
        lda     f:BTL_ITEM_LIST,x
        rep     #$20
        .a16
        and     #$00ff
        bcs     New
        inc                             ; item + 1 ($ff -> $100: unarmed is 0)
        and     #$00ff
        tax
        sep     #$20
        .a8
Tbl:    lda     f:ItemJumpThrowAnim,x
        plp
        rtl
New:    .a16
        tax
        sep     #$20
        .a8
        lda     f:ItemJumpThrowEx,x
        plp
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
        lda     #0                      ; b = 0 for the callers
        sep     #$20
        .a8
        lda     #^MonsterGfxEx
        sta     $66
        rtl
.endproc
