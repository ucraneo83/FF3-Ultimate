; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: menu/shop_gba.asm                                                    |
; |                                                                            |
; | description: shop menu, GBA layout (english)                               |
; +----------------------------------------------------------------------------+

; The GBA shop: the message on the top left and the shop name on the top
; right; Buy, and Sell over Exit, with the gil (number over "Gil") beside them.
; Buy: the list ("name : price") and a window with the gil, Stocked and
; Equipped. The quantity: "name : n", the price, a d-pad with the steps (Up:
; +10, Down: -10, Right: +1, Left: -1) and the description under it. Sell: two
; columns of 8 rows and the description at the bottom. The party window shows
; every recruited character (as on the SNES, two rows of seven); one who can
; equip the item raises an arm with a heart beside him (the SNES: E/+/-/=
; icons and a hop), and a wounded one is drawn darker.
;
; The options row has two lines 8 pixels apart (Sell over Exit), so the
; options / sell screen has its own bg3 scroll table (ShopScrollHDMATblA in
; shop.asm); buy and quantity keep the SNES table (12-pixel rows).
; Darker characters: OBJ palettes 0 and 1 (not used by the shop) get a dark
; copy of the first two palettes of wounded characters (a third palette uses
; the first copy). The heart is menu sprite tile SHOP_HEART_TILE (blank in the
; menu sprite graphics) in OBJ palette 6, colors 13-15 (the status icon
; colors, not shown in the shop); the d-pad is four bg3 font codes the
; english small font leaves blank.

.if LANG_EN

SHOP_HEART_TILE         = $1c           ; menu sprite tile
SHOP_DPAD_TILE          = $fb           ; bg3 codes $fb-$fe: top left, top
                                        ; right, bottom left, bottom right

.segment "bestiary_code"

; ------------------------------------------------------------------------------

; [ shop init (screen off): heart and d-pad graphics, darker palettes ]

.proc ShopInitGfx_ext
        .a8
        .i16
        php
        phb
        lda     #$00
        pha
        plb
        longa
        lda     #$2000 + SHOP_HEART_TILE * 16
        sta     hVMADDL
        ldx     #0
:       lda     f:ShopHeartGfx,x
        sta     hVMDATAL
        inx2
        cpx     #32
        bne     :-
        lda     #$6000 + SHOP_DPAD_TILE * 8
        sta     hVMADDL
        ldx     #0
:       lda     f:ShopDpadGfx,x
        sta     hVMDATAL
        inx2
        cpx     #64
        bne     :-
        shorta
        lda     #128 + 6 * 16 + 13      ; obj palette 6, colors 13-15
        sta     hCGADD
        ldx     #0
:       lda     f:ShopHeartPal,x
        sta     hCGDATA
        sta     f:$7e0000 + .loword(wPalBuf::SpritePal6) + 13 * 2,x
        inx
        cpx     #6
        bne     :-
        lda     #$ff                    ; no character asked
        jsr     ShopDimScan
        lda     ze0
        beq     :+
        ldy     #0                      ; obj palette 0
        jsr     ShopDimPal
:       lda     ze1
        beq     :+
        ldy     #32                     ; obj palette 1
        jsr     ShopDimPal
:       plb
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ sprite palette for a character (a = actor) ]

; out: a = wTaskProp::Pal: 0 (own palette), $01 (obj palette 0: the sprite
; data's name table bit stays set) or $02 (obj palette 1)

.proc ShopDimPal_ext
        .a8
        .i16
        php
        phb
        pha
        lda     #$00
        pha
        plb
        pla
        jsr     ShopDimScan
        plb
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ wounded characters in the shop's party window ]

; a = actor to look up ($ff: none), data bank 0
; out: ze0, ze1 = palettes (2-7) of the first two wounded characters with
;      different palettes (0: none), a = the actor's palette override

.proc ShopDimScan
        .a8
        .i16
        sta     ze7
        stz     ze0
        stz     ze1
        stz     ze3
        ldx     #0
Loop:   phx
        longa
        txa
        asl
        tax
        lda     $1edc                   ; recruited (as _c3c109)
        and     f:CharEquipMaskTbl,x
        beq     Next16
        lda     f:CharPropPtrs,x
        tay
        shorta
        lda     a:0,y                   ; actor
        cmp     #CHAR_PROP::BANON
        bcs     Next
        sta     ze9
        lda     a:$0014,y
        and     #STATUS1::DEAD
        beq     Next
        lda     ze9
        jsr     CharPal
        sta     ze2
        lda     ze9
        cmp     ze7
        bne     :+
        lda     ze2
        sta     ze3                     ; the asked actor's palette
:       lda     ze2
        cmp     ze0
        beq     Next
        cmp     ze1
        beq     Next
        lda     ze0
        bne     :+
        lda     ze2
        sta     ze0
        bra     Next
:       lda     ze1
        bne     Next
        lda     ze2
        sta     ze1
        bra     Next
Next16: shorta
Next:   plx
        inx
        cpx     #16
        bne     Loop
        lda     ze3
        beq     Done                    ; not wounded
        cmp     ze1
        beq     :+
        lda     #$01                    ; obj palette 0 (a third: the same)
        rts
:       lda     #$02                    ; obj palette 1
Done:   rts

; palette of an actor's party sprite (a = actor): the first sprite's attribute
CharPal:
        longa
        and     #$00ff
        asl
        tax
        lda     f:PartyCharAnimTbl,x
        sta     zea
        shorta
        lda     #^PartyCharAnimTbl
        sta     zec
        longa
        lda     [zea]                   ; first frame's sprite data
        sta     zea
        shorta
        ldy     #4                      ; count, x, y, tile, attribute
        lda     [zea],y
        lsr
        and     #$07
        rts
.endproc

; ------------------------------------------------------------------------------

; [ dark copy of a character palette ]

; a = palette (2-7), y = 0 / 32: obj palette 0 / 1, data bank 0

.proc ShopDimPal
        .a8
        .i16
        sty     ze4
        pha
        tya
        lsr
        clc
        adc     #128
        sta     hCGADD
        pla
        sec
        sbc     #2
        longa
        and     #$00ff
        asl5
        tax                             ; BattleCharPal offset (LoadCharPal)
        lda     #16
        sta     ze6
Loop:   lda     f:BattleCharPal,x
        jsr     Dim
        shorta
        sta     hCGDATA
        xba
        sta     hCGDATA
        xba
        longa
        phx
        ldx     ze4
        sta     f:$7e0000 + .loword(wPalBuf::SpritePal0),x
        inx2
        stx     ze4
        plx
        inx2
        dec     ze6
        bne     Loop
        shorta
        rts

; a16: each component * 3 / 8 (the GBA's wounded characters are dark)
        .a16
Dim:    sta     ze8
        and     #$001f
        jsr     Dim1
        sta     ze2
        lda     ze8
        lsr5
        and     #$001f
        jsr     Dim1
        asl5
        ora     ze2
        sta     ze2
        lda     ze8
        xba
        lsr2
        and     #$001f
        jsr     Dim1
        xba
        asl2
        ora     ze2
        rts

Dim1:   sta     zea
        asl
        clc
        adc     zea
        lsr3
        rts
        .a8
.endproc

; ------------------------------------------------------------------------------

; heart (4bpp, colors 13 pink, 14 light, 15 dark)
ShopHeartGfx:
        .byte   $36, $00, $5f, $20, $7f, $00, $3e, $02, $1c, $04, $08, $08, $00, $00, $00, $00
        .byte   $36, $36, $7f, $7f, $7f, $7f, $3e, $3e, $1c, $1c, $08, $08, $00, $00, $00, $00

ShopHeartPal:
        .word   $4dbf, $733f, $3919

; d-pad (2bpp: light cross, dark edge): rows 11 and 12 of the quantity
; window; the snes scroll table shows lines 0-6 of row 11 and 3-7 of row 12
; (screen lines 76-87), the cross is on lines 1-6 and 3-7
ShopDpadGfx:
        .byte   $00, $00, $07, $00, $07, $03, $07, $03, $3f, $07, $3f, $1f, $3f, $1e, $00, $00  ; top left
        .byte   $00, $00, $c0, $00, $c0, $80, $c0, $80, $f8, $c0, $f8, $f0, $f8, $f0, $00, $00  ; top right
        .byte   $00, $00, $00, $00, $00, $00, $3f, $1f, $3f, $07, $07, $03, $07, $03, $07, $00  ; bottom left
        .byte   $00, $00, $00, $00, $00, $00, $f8, $f0, $f8, $c0, $c0, $80, $c0, $80, $c0, $00  ; bottom right

.segment "menu_code"

.endif
