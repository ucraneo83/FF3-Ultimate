; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: menu/equip_gba.asm                                                   |
; |                                                                            |
; | description: equip/relic menu in the GBA layout (English)                  |
; +----------------------------------------------------------------------------+

; The GBA equip menu in 8-pixel rows (equip.asm has the windows, cursors and
; tables):
;   rows  1-4   options (2x2) and the title window
;   rows  5-12  the slots, the portrait on the right
;   rows 13-23  the item list (left) and the stats (right), 9 rows
;   rows 24-27  the description of the slot or list item, two lines
; The texts of the top windows and the description are in the bg1 b buffer
; (bg1 hdma: rows 0-13 show its rows 0-13, rows 25-26 its rows 14-15), so the bg3
; pool keeps the stats and the title. Bank $c3 is full: this is in the
; bestiary bank (jsl, rtl).

.if LANG_EN

.segment "bestiary_code"

EQUIP_DESC_LAST = $7f9ef8               ; word: item described ($ffff: none,
                                        ; options; $fffd: empty slot; $fffe:
                                        ; redraw) (config menu bytes)
EQUIP_DESC_BUF  = $7fa320               ; positioned description (64 bytes)
EQUIP_ROW_BUF   = $7fa370               ; positioned ": nn" (8 bytes)
EQUIP_DESC_CELLS = 30
EQUIP_DESC_MAX  = 58                    ; characters
LIST_NAME_PX    = 72                    ; a full name in a list: icon and 8 cells

; ------------------------------------------------------------------------------

; bg3 vertical scroll (hdma channel 5): rows 2-3 four pixels down, so the
; title (row 3) is centered in its window
EquipGbaBG3VTbl:
        hdma_word 16, 0
        hdma_word 16, 4
        hdma_word 1, 0
        hdma_end

; ------------------------------------------------------------------------------

; [ init: L/R buttons, description redrawn ]

        .a8
.proc EquipGbaInit_ext
        php
        rep     #$20
        .a16
        lda     #$fffe
        sta     f:EQUIP_DESC_LAST
        lda     #VWF_ALT_EQUIP          ; bg1 and bg3 tilemaps on alternate
        sta     f:$7f0000+VWF_ALTDMA    ; frames (vblank time)
        sep     #$20
        .a8
        lda     #BUTTONS::EQUIP
        jsl     ButtonMarks_ext
        rep     #$30
        .a16
        .i16
        jsr     EquipDescTitle          ; now, not after the fade in
        plp
        rtl
        .a8
.endproc

; ------------------------------------------------------------------------------

; [ clear the new stats and their arrows (no item selected) ]

        .a8
.proc EquipGbaClearNew_ext
        php
        rep     #$30
        .a16
        .i16
        ldx     #.loword(BG_SCREEN::BG3A + 27 * 2 + 14 * 64)
        ldy     #9
@Row:   lda     #0
        sta     f:$7e0000,x
        sta     f:$7e0002,x
        sta     f:$7e0004,x
        sta     f:$7e0006,x
        txa
        clc
        adc     #64
        tax
        dey
        bne     @Row
        plp
        rtl
        .a8
.endproc

; ------------------------------------------------------------------------------

; [ arrows before the new stats ]

        .a8
.proc EquipGbaArrows_ext
        php
        rep     #$30
        .a16
        .i16
        phx
        phy
        ldx     #.loword(BG_SCREEN::BG3A + 27 * 2 + 14 * 64)
        ldy     #9
        lda     #BG3_TEXT_COLOR::TEAL << 8 | $d5        ; right arrow
@Row:   sta     f:$7e0000,x
        pha
        txa
        clc
        adc     #64
        tax
        pla
        dey
        bne     @Row
        ply
        plx
        plp
        rtl
        .a8
.endproc

; ------------------------------------------------------------------------------

; [ draw the name of a list row ($7e9e89: positioned text) ]

        .a8
        .i16
.proc ListRowName_ext
        php
        rep     #$20
        .a16
        lda     #LIST_NAME_PX           ; a full GBA name only if it fits
        sta     f:$7f0000+VWF_LCAP      ; before the colon
        lda     #$9e89
        sta     z:ze7
        sep     #$20
        .a8
        lda     #$7e
        sta     z:ze9
        jsl     VwfDrawPos_ext
        rep     #$20
        .a16
        lda     #0
        sta     f:$7f0000+VWF_LCAP
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ draw one row of the item list: the name, then ": nn" ]

; $7e9e89 = the name (positioned at the row's icon cell), ze5 = list index,
; zTextColor = its color

        .a8
.proc EquipGbaListRow_ext
        php
        sep     #$20
        rep     #$10
        .a8
        .i16
        jsl     ListRowName_ext
        rep     #$20
        .a16
        lda     f:$7e9e89
        clc
        adc     #9 * 2                  ; the colon 9 cells after the icon
        sta     f:EQUIP_ROW_BUF
        lda     z:ze5
        and     #$00ff
        tax
        lda     f:$7e9d8a,x             ; inventory slot
        and     #$00ff
        tax
        lda     f:$7e1969,x             ; quantity
        and     #$00ff
        ldy     #0
@Tens:  cmp     #10
        bcc     @Ones
        sbc     #10
        iny
        bra     @Tens
@Ones:  sep     #$20
        .a8
        clc
        adc     #ZERO_CHAR
        sta     f:EQUIP_ROW_BUF+4
        tya
        beq     :+
        clc
        adc     #ZERO_CHAR
        bra     :++
:       lda     #$ff
:       sta     f:EQUIP_ROW_BUF+3
        lda     #COLON_CHAR
        sta     f:EQUIP_ROW_BUF+2
        lda     #0
        sta     f:EQUIP_ROW_BUF+5
        rep     #$20
        .a16
        lda     #COLON_CHAR             ; the colon on its column
        sta     f:$7f0000+VWF_COLS
        lda     #.loword(EQUIP_ROW_BUF)
        sta     z:ze7
        sep     #$20
        .a8
        lda     #^EQUIP_ROW_BUF
        sta     z:ze9
        jsl     VwfDrawPos_ext
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ title and description (each frame, from the equip/relic states) ]

        .a8
.proc EquipGbaDesc_ext
        php
        phb
        sep     #$20
        rep     #$10
        .a8
        .i16
        lda     #$7e
        pha
        plb
        lda     z:zTextColor
        pha
        jsr     EquipDescItem
        .a16
        cmp     f:EQUIP_DESC_LAST
        beq     @Done
        sta     f:EQUIP_DESC_LAST
        cmp     #$ffff
        bne     :+
        jsr     EquipDescTitle          ; options: the menu's title
        lda     #$ffff
:       jsr     EquipDescDraw
@Done:  sep     #$20
        .a8
        pla
        sta     z:zTextColor
        plb
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ the item to describe ]

; out: a16 = item (9 bits), $fffd: an empty slot, $ffff: none (db = $7e)

        .a8
.proc EquipDescItem
        lda     z:zMenuState
        cmp     #MENU_STATE::EQUIP_SLOT_SELECT
        beq     @Equip
        cmp     #MENU_STATE::EQUIP_REMOVE_SELECT
        beq     @Equip
        cmp     #MENU_STATE::RELIC_SLOT_SELECT
        beq     @Relic
        cmp     #MENU_STATE::RELIC_REMOVE_SELECT
        beq     @Relic
        cmp     #MENU_STATE::EQUIP_ITEM_SELECT
        beq     @List
        cmp     #MENU_STATE::RELIC_ITEM_SELECT
        beq     @List
        rep     #$20
        .a16
        lda     #$ffff
        rts

; a slot of the character: field $1f-$24
        .a8
@Relic: lda     #$23
        bra     @Slot
@Equip: lda     #$1f
@Slot:  clc
        adc     z:z4b
        rep     #$30
        .a16
        and     #$00ff
        sta     z:ze0                   ; field
        lda     z:zSelIndex
        and     #$00ff
        asl
        tax
        lda     z:zCharPropPtr,x
        tay                             ; character data
        clc
        adc     z:ze0
        pha                             ; its field
        ldx     z:ze0
        sep     #$20
        .a8
        jsl     EquipHiGet_ext          ; 9th bit
        xba
        plx
        lda     a:0,x
        cmp     #$ff
        beq     @Empty
        rep     #$20
        .a16
        rts

; the list's item
        .a8
@List:  lda     $9d89                   ; list length
        beq     @Empty
        rep     #$30
        .a16
        lda     z:z4b
        and     #$00ff
        tax
        lda     $9d8a,x                 ; inventory slot
        and     #$00ff
        tay
        tax
        sep     #$20
        .a8
        jsl     InvItemHi_ext           ; 9th bit
        xba
        lda     $1869,x
        cmp     #$ff
        beq     @Empty
        rep     #$20
        .a16
        rts
        .a8
@Empty: rep     #$20
        .a16
        lda     #$fffd
        rts
.endproc

; ------------------------------------------------------------------------------

; [ draw the title "Equip" (bg3, teal) ]

        .a16
.proc EquipDescTitle
        sep     #$20
        .a8
        jsr     EquipIsRelic            ; the relic menu: "Relics"
        rep     #$20
        .a16
        lda     #.loword(EquipTitleEquipText)
        bcc     :+
        lda     #.loword(RelicTitleText)
:       sta     z:ze7
        sep     #$20
        .a8
        lda     #^EquipTitleEquipText
        bcc     :+
        lda     #^RelicTitleText
:       sta     z:ze9
        lda     #BG3_TEXT_COLOR::TEAL
        sta     z:zTextColor
        jsl     VwfDrawPos_ext
        rep     #$20
        .a16
        rts
.endproc

; ------------------------------------------------------------------------------

; [ relic menu? ]

; out: carry set in the relic menu's states (the equip code is shared)

        .a8
.proc EquipIsRelic
        lda     z:zMenuState
        cmp     #MENU_STATE::RELIC_INIT
        bcc     @No
        cmp     #MENU_STATE::RELIC_REMOVE_SELECT + 1
        bcc     @Yes
        cmp     #MENU_STATE::RELIC_SLOT_CHAR_CHANGE
        beq     @Yes
        cmp     #MENU_STATE::RELIC_REMOVE_CHAR_CHANGE
        beq     @Yes
@No:    clc
        rts
@Yes:   sec
        rts
.endproc

; ------------------------------------------------------------------------------

; [ title window text (DrawEquipTitleEquip/Remove jump here) ]

; y = the equip menu's title (bank $c3); the relic menu shows "Relics" (GBA);
; back to an rts in bank $c3 (the caller's jsr)

        .a8
.proc EquipTitlePick_ext
        jsr     EquipIsRelic
        bcs     @Relic
        sty     z:ze7
        lda     #^EquipTitleEquipText
        bra     @Draw
@Relic: ldy     #.loword(RelicTitleText)
        sty     z:ze7
        lda     #^RelicTitleText
@Draw:  sta     z:ze9
        jsl     VwfDrawPos_ext
        jml     DrawEquipTitleRts
.endproc

RelicTitleText:                         pos_text RELIC_TITLE

; ------------------------------------------------------------------------------

; [ draw the description of item a (a16; $fffd or more: none) ]

; its two lines (the GBA's, in 8-pixel rows), bg1 b rows 14 and 15; runs of
; spaces made one (a double space would start a column), the open quote is
; the close one (the menu font has no open quote)

        .a16
.proc EquipDescDraw
        ldy     #$ffff                  ; no text
        cmp     #$fffd
        bcs     :+
        asl
        tax
        lda     f:ItemDescPtrs,x
        tay
:       lda     #VWF_DESC1              ; each line has tiles of its own: the
        sta     f:$7f0000+VWF_DRES      ; list leaves no 28 free ones in a row
        lda     #.loword(BG_SCREEN::BG1B + 1 * 2 + 14 * 64)
        jsr     Line
        lda     #VWF_DESC2
        sta     f:$7f0000+VWF_DRES
        lda     #.loword(BG_SCREEN::BG1B + 1 * 2 + 15 * 64)
        jsr     Line
        lda     #0
        sta     f:$7f0000+VWF_DRES
        rts

; a16 = position, y = text offset ($ffff: none); out: y = the next line's
Line:   sta     f:EQUIP_DESC_BUF
        lda     #VWF_FIT | EQUIP_DESC_CELLS << 8
        sta     f:EQUIP_DESC_BUF+2
        lda     #.loword(ItemDesc)
        sta     z:ze0
        sep     #$20
        .a8
        lda     #^ItemDesc
        sta     z:ze2
        ldx     #4                      ; output offset
        cpy     #$ffff
        beq     @End
@Copy:  lda     [ze0],y
        beq     @Last
        iny
        cmp     #$01                    ; the line's end
        beq     @End
        cmp     #$ff
        beq     @Space
        cmp     #$d3                    ; open quote
        bne     @Put
        lda     #$c2
        bra     @Put
@Space: cpx     #4
        beq     @Copy                   ; none at the start
        lda     f:$7f0000+.loword(EQUIP_DESC_BUF)-1,x
        cmp     #$ff
        beq     @Copy                   ; one only
        lda     #$ff
@Put:   sta     f:$7f0000+.loword(EQUIP_DESC_BUF),x
        inx
        cpx     #EQUIP_DESC_MAX + 4
        bcc     @Copy
@Skip:  lda     [ze0],y                 ; too long: the rest of the line
        beq     @Last
        iny
        cmp     #$01
        beq     @End
        bra     @Skip
@Last:  ldy     #$ffff                  ; no more lines
@End:   sep     #$20
        .a8
        cpx     #4
        bne     :+
        lda     #$ff                    ; nothing: one space (blanks the cells)
        sta     f:$7f0000+.loword(EQUIP_DESC_BUF),x
        inx
:       lda     #0
        sta     f:$7f0000+.loword(EQUIP_DESC_BUF),x
        lda     #BG1_TEXT_COLOR::DEFAULT
        sta     z:zTextColor
        rep     #$20
        .a16
        lda     #.loword(EQUIP_DESC_BUF)
        sta     z:ze7
        sep     #$20
        .a8
        lda     #^EQUIP_DESC_BUF
        sta     z:ze9
        phy
        jsl     VwfDrawPos_ext
        ply
        rep     #$20
        .a16
        rts
.endproc

        .a8                             ; the menu code's modes
        .i16
.segment "menu_code"

.endif  ; LANG_EN
