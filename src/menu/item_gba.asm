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
; with 8 rows (the description below, shop_gba.asm). The item list code is shared, so the
; bg1 scroll tables and the cursor positions are chosen here by menu type.
; Bank $c3 is full: this is in the bestiary bank (jsl, rtl).

.if LANG_EN

ITEM_TARGET_DESC_COLS = 9               ; item target select: the description
ITEM_TARGET_DESC_LINES = 5              ; lines (9 tiles)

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
        .repeat 8, i
        cursor_pos {8, 87 + i * 12}
        cursor_pos {120, 87 + i * 12}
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

; shop (sell): 8 rows from line 82 (shop_gba.asm: the description below)
ShopBG1HTbl:
        hdma_word 40, $0100
        hdma_word 42, $0100
        hdma_word 96, $0000
        hdma_word 46, $0100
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

; ------------------------------------------------------------------------------

; [ word wrap the description at $7e9ec9 in lines of 72 pixels ($01) ]

; item target select (item.asm ItemTargetDrawDesc): the snes line breaks
; become spaces; a word that doesn't fit starts a new line

.proc WrapItemTargetDesc_ext
        .a8
        .i16
        phb
        lda     #$7e
        pha
        plb
        ldx     #0
        stz     ze0                     ; line width
Word:   txy                             ; measure the word
        stz     ze1
Measure:
        lda     $9ec9,y
        beq     :+
        cmp     #$01
        beq     :+
        cmp     #$ff
        beq     :+
        jsr     Width
        clc
        adc     ze1
        sta     ze1
        iny
        bra     Measure
:       lda     ze0
        beq     Fits                    ; first word of the line
        clc
        adc     ze1
        bcs     Break
        cmp     #ITEM_TARGET_DESC_COLS * 8 + 1
        bcc     Fits
Break:  lda     #$01                    ; the space before the word
        sta     $9ec8,x
        stz     ze0
Fits:   lda     ze0
        clc
        adc     ze1
        sta     ze0
        tyx
        lda     $9ec9,x
        beq     Done
        lda     #$ff                    ; snes line break: space
        sta     $9ec9,x
        lda     #$ff
        jsr     Width
        clc
        adc     ze0
        sta     ze0
        inx
        bra     Word
Done:   plb
        rtl

; letter width (the description font)
Width:  sec
        sbc     #$60
        bcs     :+
        lda     #0
        rts
:       phx
        xba
        lda     #0
        xba
        tax
        lda     f:FontWidth,x
        plx
        rts
.endproc

; ------------------------------------------------------------------------------

; [ description tilemap (item target select) ]

; line k of the graphics buffer: tiles $100 + 2 * (9k + n) (top) and the next
; (bottom), from bg3 row ITEM_TARGET_DESC_ROW + 2k, column ITEM_TARGET_DESC_COL

ITEM_TARGET_DESC_ROW = 12
ITEM_TARGET_DESC_COL = 21

.proc ItemTargetDescMap_ext
        .a8
        .i16
        longa
        ldx     #0
        lda     #$3500
Line:   ldy     #ITEM_TARGET_DESC_COLS
        phx
Col:    sta     f:wBG3Tiles::ScreenA + ITEM_TARGET_DESC_ROW * 64 + ITEM_TARGET_DESC_COL * 2,x
        inc
        sta     f:wBG3Tiles::ScreenA + (ITEM_TARGET_DESC_ROW + 1) * 64 + ITEM_TARGET_DESC_COL * 2,x
        inc
        inx2
        dey
        bne     Col
        plx
        pha
        txa
        clc
        adc     #128
        tax
        pla
        cpx     #ITEM_TARGET_DESC_LINES * 128
        bne     Line
        shorta
        rtl
.endproc

; ------------------------------------------------------------------------------

ShopBG1VTbl:
        hdma_word 30, 0
        hdma_word 30, 0
        hdma_word 10, 0
        hdma_word 4, 0
        hdma_word 4, 0
        hdma_word 4, 0
        .repeat 30, i
        hdma_word 4, -79 + 4 * (i / 3)
        .endrep
        hdma_word 30, 0
        hdma_end

.segment "menu_code"

.endif
