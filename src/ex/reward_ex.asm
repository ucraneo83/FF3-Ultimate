; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: ex/reward_ex.asm                                                     |
; |                                                                            |
; | description: item prizes for winning specific formations                   |
; +----------------------------------------------------------------------------+

; Advance gives a new item for every win against 11 of the Soul Shrine
; formations (GBA table at 0x0967e4, read after a victory).  The table is
; copied from the user's GBA ROM at build time: formation word, item word,
; ended by formation 0.
;
; The "got <item>" message needs the item's 9th bit.  It goes through the
; colosseum's message byte ($020d) with its own marker value.

COL_MSG_REWARD  = $a5                   ; $020d: prize of this routine

; ------------------------------------------------------------------------------

; [ prize of the formation just beaten ]

; In: X = formation (16-bit index).  Out: carry set if there is a prize, with
; A = item id low byte and ITEM_HI_CUR = its 9th bit.  Keeps X and Y.

.proc FormationRewardEx_ext
        php
        rep     #$30
        .a16
        .i16
        phx
        phy
        txy                             ; y = formation
        ldx     #0
Loop:   lda     f:FormationReward,x
        beq     None
        tya
        cmp     f:FormationReward,x
        beq     Found
        inx4
        bra     Loop
Found:  lda     f:FormationReward+2,x
        sep     #$20
        .a8
        pha
        xba
        and     #$01
        sta     f:ITEM_HI_CUR
        beq     :+
        lda     #COL_MSG_REWARD
        sta     f:COL_MSG_HI
:       pla
        rep     #$10
        .i16
        ply
        plx
        plp
        sec
        rtl
None:   ply
        plx
        plp
        clc
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ after the prize message: later item names are 8-bit again ]

.proc FormationRewardDoneEx_ext
        php
        sep     #$20
        .a8
        lda     #0
        sta     f:COL_MSG_HI
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

FormationReward:
        .incbin "assets/data/battle_ex/formation_reward.bin"

; ------------------------------------------------------------------------------
