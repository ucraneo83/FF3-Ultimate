; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: menu/item_gba.asm                                                    |
; |                                                                            |
; | description: item list in the GBA layout (English)                         |
; +----------------------------------------------------------------------------+

; The GBA item menu: the option bar on top, the list (two columns) under it
; and the description in a window at the bottom, so the list is 40 lines
; higher than on the SNES. The colosseum's item list moves with it; the shop's
; sell list keeps the SNES place (its options and gil windows are above it)
; until the shop gets its GBA layout. The item list code is shared, so the
; bg1 scroll tables and the cursor positions are chosen here by menu type.
; Bank $c3 is full: this is in the bestiary bank (jsl, rtl).

.if LANG_EN

.segment "bestiary_code"

; ------------------------------------------------------------------------------

; [ carry set: the shop ]

.proc ItemListIsShop
        .a8
        lda     f:$000200               ; menu type
        cmp     #MENU_TYPE::SHOP
        beq     :+
        clc
        rts
:       sec
        rts
.endproc

; ------------------------------------------------------------------------------

; [ item list cursor positions: +$e7 ]

.proc ItemListCursorPtr_ext
        .a8
        .i16
        ldy     #.loword(ItemListCursorPosGBA)
        jsr     ItemListIsShop
        bcc     :+
        ldy     #.loword(ShopSellCursorPos)
:       sty     ze7
        lda     #^ItemListCursorPosGBA
        sta     ze9
        rtl
.endproc

ItemListCursorPosGBA:
        .repeat 10, i
        cursor_pos {8, 52 + i * 12}
        cursor_pos {120, 52 + i * 12}
        .endrep

ShopSellCursorPos:
        .repeat 10, i
        cursor_pos {8, 92 + i * 12}
        cursor_pos {120, 92 + i * 12}
        .endrep

; ------------------------------------------------------------------------------

; [ init bg1 scroll hdma tables (item list) ]

.proc InitItemBG1Tbls_ext
        .a8
        .i16
        jsl     LoadItemBG1VTbl_ext
        phb
        lda     #$00
        pha
        plb
        ldy     #$9a09                  ; bg1 hscroll table, +$7e0000
        sty     hWMADDL
        ldx     #0
        jsr     ItemListIsShop
        bcc     :+
        ldx     #ShopBG1HTbl - ItemBG1HTbl
:       ldy     #ShopBG1HTbl - ItemBG1HTbl
Loop:   lda     f:ItemBG1HTbl,x
        sta     hWMDATA
        inx
        dey
        bne     Loop
        plb
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ load bg1 vscroll hdma table (item list) ]

; the 30 4-line groups get the list's scroll position ($49 * 16)

.proc LoadItemBG1VTbl_ext
        .a8
        .i16
        phb
        lda     #$00
        pha
        plb
        ldy     #$9849                  ; bg1 vscroll table, +$7e0000
        sty     hWMADDL
        ldx     #0
        jsr     ItemListIsShop
        bcc     :+
        ldx     #ShopBG1VTbl - ItemBG1VTbl
:       ldy     #18                     ; the first 6 lines
Top:    lda     f:ItemBG1VTbl,x
        sta     hWMDATA
        inx
        dey
        bne     Top
        ldy     #30
Group:  lda     f:ItemBG1VTbl,x         ; scanlines
        sta     hWMDATA
        inx
        tdc
        lda     z49                     ; vertical scroll position
        asl
        asl
        asl
        asl
        rep     #$20
        .a16
        clc
        adc     f:ItemBG1VTbl,x
        sep     #$20
        .a8
        sta     hWMDATA
        xba
        sta     hWMDATA
        inx
        inx
        dey
        bne     Group
        ldy     #4                      ; last line, end
End:    lda     f:ItemBG1VTbl,x
        sta     hWMDATA
        inx
        dey
        bne     End
        plb
        rtl
.endproc

; ------------------------------------------------------------------------------

; item menu, colosseum: the list from line 47
ItemBG1HTbl:
        hdma_word 40, $0100
        hdma_word 7, $0100
        hdma_word 120, $0000
        hdma_word 30, $0100
        hdma_end

; shop (sell): the list from line 87, as on the snes
ShopBG1HTbl:
        hdma_word 40, $0100
        hdma_word 47, $0100
        hdma_word 120, $0000
        hdma_word 30, $0100
        hdma_end

; the description window at the bottom: bg1 blank there
ItemBG1VTbl:
        hdma_word 15, 128
        hdma_word 8, 128
        hdma_word 8, 128
        hdma_word 4, 128
        hdma_word 4, 128
        hdma_word 8, 40
        .repeat 30, i
        hdma_word 4, -44 + 4 * (i / 3)
        .endrep
        hdma_word 30, 128
        hdma_end

ShopBG1VTbl:
        hdma_word 39, 128
        hdma_word 8, 0
        hdma_word 12, 4
        hdma_word 12, 8
        hdma_word 8, 128
        hdma_word 8, 0
        .repeat 30, i
        hdma_word 4, -84 + 4 * (i / 3)
        .endrep
        hdma_word 30, 0
        hdma_end

.segment "menu_code"

.endif
