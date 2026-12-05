; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: menu/party_gba.asm                                                   |
; |                                                                            |
; | description: party select menu, GBA layout (english)                       |
; +----------------------------------------------------------------------------+

; The GBA party select: the message ("Please form 3 parties.") on the top left
; and "Formation" on the top right; the character window shows the name, the
; class (or the status icons / Wounded, as on the SNES) and the esper; the
; three party windows have no window around them. The character list keeps the
; SNES two rows of eight (the GBA shows one row of seven and scrolls: its
; screen is shorter). A wounded character is drawn darker, as on the GBA: OBJ
; palette 1 (the party menu shows one portrait, in palette 0) gets a dark copy
; of the first wounded character's palette; a second wounded character with
; another palette uses it too. The events that open the party menu restore
; the characters first (max_hp, status cleared), so it is rarely seen.

.if LANG_EN

.segment "bestiary_code"

; ------------------------------------------------------------------------------

; [ party menu init (screen off): dark palette for wounded characters ]

.proc PartyInitGfx_ext
        .a8
        .i16
        php
        phb
        lda     #$00
        pha
        plb
        lda     #$ff                    ; no character asked
        jsr     ShopDimScan
        lda     ze0
        beq     :+
        ldy     #32                     ; obj palette 1
        jsr     ShopDimPal
:       plb
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ palette of a party menu character sprite ]

; y = sprite task (data bank $7e); sets the task's palette override: $02 (obj
; palette 1) for a wounded character, 0 otherwise; keeps a, x, y, ze0-zec

.proc PartyDimTask_ext
        .a8
        .i16
        php
        phb
        phx
        phy
        ldx     #12
:       lda     ze0,x
        pha
        dex
        bpl     :-
        lda     a:.loword(wTaskProp::w7e35c9),y ; character slot
        pha
        lda     #$00
        pha
        plb
        pla
        longa
        and     #$00ff
        asl
        tax
        lda     f:CharPropPtrs,x
        tax
        shorta
        lda     a:0,x                   ; actor
        jsr     ShopDimScan
        lda     ze3
        beq     :+
        lda     #$02                    ; obj palette 1
:       xba
        ldx     #0
:       pla
        sta     ze0,x
        inx
        cpx     #13
        bne     :-
        xba
        ply
        phy
        tyx
        sta     f:$7e0000 + .loword(wTaskProp::Pal),x
        ply
        plx
        plb
        plp
        rtl
.endproc

.segment "menu_code"

.endif
