; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: ex/colosseum_ex.asm                                                  |
; |                                                                            |
; | description: colosseum with 9-bit wagers, prizes and opponents             |
; +----------------------------------------------------------------------------+

; Advance's colosseum table has 271 entries: the SNES ones ($00-$ff, the same
; data) plus 15 for the new items $100-$10e (ColosseumPropEx, copied from the
; user's GBA ROM at build time).  Byte 1 of an entry, always $40 on the SNES,
; holds the 9th bit of the prize (bit 0) and of the monster (bit 4).
;
; RAM ($0205-$0209 are the SNES variables; $020a-$020d are unused there):
;   $0205 wager (low byte)       $020a wager 9th bit (set by the menu)
;   $0206 monster (low byte)     $020c monster 9th bit
;   $0207 prize (low byte)       $020b prize 9th bit
;   $0209 hide the prize name    $020d 9th bit of the item in the colosseum
;                                      victory message

COL_WAGER_HI    = $00020a
COL_PRIZE_HI    = $00020b
COL_MONSTER_HI  = $00020c
COL_MSG_HI      = $00020d
COLOSSEUM_EX_SIZE = 15 * 4
EXCALIPOOR_LO   = $0e                   ; item $10e

; ------------------------------------------------------------------------------

; [ load the colosseum entry of the wagered item (9-bit LoadColosseumProp) ]

.proc LoadColosseumPropEx_ext
        php
        rep     #$30
        .a16
        .i16
        phx
        lda     f:$000205
        and     #$00ff
        asl2
        tax
        sep     #$20
        .a8
        lda     f:COL_WAGER_HI
        lsr
        bcc     Snes
        cpx     #COLOSSEUM_EX_SIZE
        bcs     Empty                   ; no such item: as an empty entry
        lda     f:ColosseumPropEx,x
        sta     f:$000206
        lda     f:ColosseumPropEx+2,x
        sta     f:$000207
        lda     f:ColosseumPropEx+3,x
        sta     f:$000209
        lda     f:ColosseumPropEx+1,x
        bra     Hi
Empty:  ldx     #0
Snes:   lda     f:ColosseumProp,x
        sta     f:$000206
        lda     f:ColosseumProp+2,x
        sta     f:$000207
        lda     f:ColosseumProp+3,x
        sta     f:$000209
        lda     f:ColosseumProp+1,x
Hi:     pha
        and     #$01
        sta     f:COL_PRIZE_HI
        pla
        lsr4
        and     #$01
        sta     f:COL_MONSTER_HI
        lda     #0
        sta     f:COL_MSG_HI
        plx
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ colosseum menu: x += $500 (256 * 5) for a monster $100+ (keeps a) ]

; x = offset into MonsterGfxProp (5 bytes per monster)

.proc ColosseumMonsterGfxX_ext
        php
        rep     #$20
        .a16
        pha
        lda     f:COL_MONSTER_HI
        and     #$0001
        beq     :+
        txa
        clc
        adc     #$0500
        tax
:       pla
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ colosseum menu: name pointer += 256 * size for a monster $100+ (keeps a) ]

; After GetMonsterNamePtr: +$ef = name table, $eb = name size.

.proc ColosseumMonsterNamePtr_ext
        php
        rep     #$20
        .a16
        pha
        lda     f:COL_MONSTER_HI
        and     #$0001
        beq     Done
        lda     $eb
        and     #$00ff
        xba
        clc
        adc     $ef
        sta     $ef
        sep     #$20
        .a8
        lda     $f1
        adc     #0
        sta     $f1
        rep     #$20
        .a16
Done:   pla
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ colosseum victory: 9th bit of the prize (keeps a) ]

; ITEM_HI_CUR for LoadItemProp, COL_MSG_HI for the "got <item>" message.

.proc ColosseumPrizeHi_ext
        php
        sep     #$20
        .a8
        pha
        lda     f:COL_PRIZE_HI
        and     #$01
        sta     f:ITEM_HI_CUR
        sta     f:COL_MSG_HI
        pla
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ battle message item name (variable 0): 9th bit of a colosseum prize ]

; Sets ITEM_HI_CUR in a colosseum battle once the prize was given (keeps a).

.proc ColosseumMsgItemHi_ext
        php
        sep     #$20
        .a8
        pha
        lda     f:COL_MSG_HI
        cmp     #COL_MSG_REWARD         ; formation prize (reward_ex.asm)
        beq     Set
        lda     f:$7e3a97               ; colosseum mode
        beq     :+
        lda     f:COL_MSG_HI
        beq     :+
Set:    lda     #1
        sta     f:ITEM_HI_CUR
:       pla
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ event $9a: excalipoor ]

; As in Advance: wagering Excalipoor sends the party to map $0de (8,8) after
; the colosseum battle (Gilgamesh's event).  The battle itself is the normal
; one (Tomb Thumb for a hidden Merit Award); the wager is lost.

.proc ColosseumExcalipoor_ext
        php
        sep     #$20
        .a8
        lda     f:$000205
        cmp     #EXCALIPOOR_LO
        bne     No
        lda     f:COL_WAGER_HI
        beq     No
        lda     #$e0                    ; map startup flags
        sta     f:$0011fa
        lda     #0
        sta     $58                     ; load a new map
        sta     f:$001f65
        lda     #$de
        sta     f:$001f64
        lda     #8
        sta     f:$001fc0
        sta     f:$001fc1
No:     plp
        rtl
.endproc
