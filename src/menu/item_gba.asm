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
ITEM_TARGET_DESC_TILES = 10             ; in 9 columns of 10 tiles (80 pixels),
ITEM_TARGET_DESC_PITCH = 12             ; lines 12 pixels apart
ITEM_TARGET_DESC_LINES = 6
DESC_TEXT_ROW = 4                       ; a line's first pixel row in the buffer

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

; [ copy letter graphics to the description buffer (GBA menu font) ]

; ff6 advance: the descriptions (BigTextTask, big_text.asm) are drawn in the
; GBA menu font (vwf.asm VwfFont), 8 pixels high from row DESC_TEXT_ROW of the
; line; the buffer ($7ea271) is in columns of 2 tiles, 8x16 (32 bytes), the
; second line $380 after the first.
; a = letter, z8d = pen x (advanced by the letter's width), zed = the line's
; offset in the buffer

.proc CopySmallLetterGfx_ext
        .a8
        .i16
        ldy     #32
        jsr     DescLetter
        rtl
.endproc

; [ draw the wrapped description at DESC_TEXT (item target select) ]

; the lines ($01) in columns of ITEM_TARGET_DESC_TILES tiles

.proc ItemTargetDrawText_ext
        .a8
        .i16
        ldx     #0
        stx     zed
        stz     z8d
Loop:   lda     f:$7e0000+DESC_TEXT,x
        beq     Done
        cmp     #$01
        bne     Letter
        stz     z8d                     ; next line
        longa
        lda     zed
        clc
        adc     #ITEM_TARGET_DESC_PITCH * 2
        sta     zed
        cmp     #ITEM_TARGET_DESC_LINES * ITEM_TARGET_DESC_PITCH * 2
        shorta
        bcs     Done                    ; no room
        bra     Next
Letter: phx
        ldy     #ITEM_TARGET_DESC_TILES * 16
        jsr     DescLetter
        plx
Next:   inx
        bra     Loop
Done:   rtl
.endproc

; [ one letter in the GBA menu font ]

; a = letter, y = bytes per buffer column, z8d = pen x, zed = line offset;
; the glyph's planes are swapped: its shadow (colour 1) is colour 2 of the
; description palette, as the big font's

.proc DescLetter
        .a8
        .i16
        sty     ze0                     ; bytes per column
        cmp     #$d3
        bne     :+
        lda     #$c2                    ; no open quote in the menu font
:       cmp     #$80
        bcc     Done
        longa
        and     #$00ff
        sec
        sbc     #$0080
        sta     ze2
        asl
        asl
        asl
        asl
        clc
        adc     ze2                     ; 17 bytes per letter
        adc     #.loword(VwfFont)
        sta     ze7
        shorta
        lda     #^VwfFont
        sta     ze9
        lda     [ze7]                   ; width
        beq     Done                    ; no GBA glyph
        longa
        lda     z8d
        and     #$00f8
        asl
        asl
        sta     ze2                     ; column * 32
        lda     ze0
        lsr
        lsr
        lsr
        lsr
        lsr
        tay                             ; column size / 32
        lda     zed
:       clc
        adc     ze2
        dey
        bne     :-
        tax                             ; the column's offset
        lda     z8d
        and     #$0007
        sta     ze2                     ; shift
        shorta
        ldy     #1
Row:    iny                             ; plane 1 -> plane 0
        jsr     Byte
        dey                             ; plane 0 -> plane 1
        jsr     Byte
        iny
        iny
        cpy     #17
        bne     Row
        lda     [ze7]
        clc
        adc     z8d
        sta     z8d
Done:   rts

; glyph byte y, shifted right by the pen, into buffer byte x and the next
; column's; x + 1
Byte:   lda     [ze7],y
        xba
        lda     #0
        longa
        phx
        ldx     ze2
        beq     :++
:       lsr
        dex
        bne     :-
:       plx
        shorta
        pha
        xba
        ora     f:$7ea271 + DESC_TEXT_ROW * 2,x
        sta     f:$7ea271 + DESC_TEXT_ROW * 2,x
        longa
        txa
        clc
        adc     ze0
        tax
        shorta
        pla
        ora     f:$7ea271 + DESC_TEXT_ROW * 2,x
        sta     f:$7ea271 + DESC_TEXT_ROW * 2,x
        longa
        txa
        sec
        sbc     ze0
        tax
        inx
        shorta
        rts
.endproc

; ------------------------------------------------------------------------------

; [ word wrap the description at DESC_TEXT in lines of 72 pixels ($01) ]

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
        lda     DESC_TEXT,y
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
        sta     DESC_TEXT-1,x
        stz     ze0
Fits:   lda     ze0
        clc
        adc     ze1
        sta     ze0
        tyx
        lda     DESC_TEXT,x
        beq     Done
        lda     #$ff                    ; snes line break: space
        sta     DESC_TEXT,x
        lda     #$ff
        jsr     Width
        clc
        adc     ze0
        sta     ze0
        inx
        bra     Word
Done:   plb
        rtl

; letter width (the GBA menu font, DescLetter)
Width:  cmp     #$d3
        bne     :+
        lda     #$c2
:       sec
        sbc     #$80
        bcs     :+
        lda     #0
        rts
:       phx
        longa
        and     #$00ff
        sta     ze2
        asl
        asl
        asl
        asl
        clc
        adc     ze2
        tax
        shorta
        lda     f:VwfFont,x
        plx
        rts
.endproc

; ------------------------------------------------------------------------------

; [ description tilemap (item target select) ]

; column n of the graphics buffer: tiles $100 + 10n + t, t = 0-9, from bg3
; row ITEM_TARGET_DESC_ROW, column ITEM_TARGET_DESC_COL + n

ITEM_TARGET_DESC_ROW = 12
ITEM_TARGET_DESC_COL = 21

.proc ItemTargetDescMap_ext
        .a8
        .i16
        longa
        ldx     #0                      ; column * 2
        lda     #$3500
Col:    ldy     #ITEM_TARGET_DESC_TILES
        phx
Tile:   sta     f:wBG3Tiles::ScreenA + ITEM_TARGET_DESC_ROW * 64 + ITEM_TARGET_DESC_COL * 2,x
        inc
        pha
        txa
        clc
        adc     #64
        tax
        pla
        dey
        bne     Tile
        plx
        inx2
        cpx     #ITEM_TARGET_DESC_COLS * 2
        bne     Col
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
