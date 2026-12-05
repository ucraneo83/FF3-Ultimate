; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: menu/status_gba.asm                                                  |
; |                                                                            |
; | description: status menu in the GBA layout (English)                       |
; +----------------------------------------------------------------------------+

; The GBA status menu in 8-pixel rows (status.asm has the windows and the
; positions of the numbers):
;   rows  1-10  name, class, LV/HP/MP, experience, the portrait on the left;
;               the title window top right
;   rows 11-26  page 1: the stats (bg3a) and the battle commands
;               page 2: the equipment and the esper (bg1c)
; A switches the pages: the lower part of bg3 shows bg3a (page 1) or the
; blank bg3c (page 2), bg1 shows bg1c there on page 2 (hdma 5 and 7), and bg2
; shows bg2a or bg2c (a copy of the windows without the command window).
; Gogo: SELECT sets the commands (A on the SNES). Bank $c3 is full: this is
; in the bestiary bank (jsl, rtl).

.if LANG_EN

.segment "bestiary_code"

STATUS_PAGE     = $7f9efc               ; byte: 0 stats, 1 equipment (config
                                        ; menu bytes)
STATUS_SEL      = $7f9efd               ; byte: SELECT held (raw pad)
STATUS_TOGGLED  = $7f9efe               ; byte: the page changed this frame
STATUS_BUF      = $7fa320               ; positioned text (32 bytes)
STATUS_BG1V_TBL = $7e9849               ; hdma 7 (bg1 vertical scroll)
STATUS_SPLIT    = 88                    ; first scanline of the lower window

; ------------------------------------------------------------------------------

; bg3 vertical scroll: rows 2-3 four pixels down (the title centered in its
; window); page 2: the lower part shows the blank bg3c
StatusGbaBG3VTbl2:
        hdma_word 16, 0
        hdma_word 16, 4
        hdma_word STATUS_SPLIT - 32, 0
        hdma_word 127, 256
        hdma_word 224 - STATUS_SPLIT - 127, 256
        hdma_end

; ------------------------------------------------------------------------------

; [ init (status and party status): page 1 ]

        .a8
.proc StatusGbaInit_ext
        php
        sep     #$20
        rep     #$10
        .a8
        .i16
        lda     #$02
        sta     hDMA5::CTRL
        lda     #<hBG3VOFS
        sta     hDMA5::HREG
        lda     #^EquipGbaBG3VTbl
        sta     hDMA5::ADDR_B
        sta     hDMA5::HDMA_B
        lda     #BIT_5
        tsb     z:zEnableHDMA
        lda     z:zMenuState
        cmp     #MENU_STATE::STATUS_INIT
        bne     :+
        lda     #BIT_6 | BIT_2          ; the main menu's layer and window 1
        trb     z:zEnableHDMA           ; hdma (they hide the L/R icons)
        lda     #0
        sta     hWH0                    ; window 1 = [$00,$ff]
        lda     #$ff
        sta     hWH1
:
        lda     #0
        sta     f:STATUS_PAGE
        jsr     StatusGbaApply
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ status menu input: A shows the other page, SELECT is Gogo's A ]

; The menu's button map makes SELECT an R press (SetDefaultBtnMap), so the
; raw pad is read: a new SELECT press without R is not R, and on page 1 it
; is the A press of Gogo's command select (field_menu.asm).

        .a8
.proc StatusGbaInput_ext
        php
        sep     #$20
        rep     #$10
        .a8
        .i16
        lda     #0
        sta     f:STATUS_TOGGLED
        lda     z:zRawCtrlState+1
        and     #>JOY_SELECT
        tax                             ; x = SELECT held
        lda     f:STATUS_SEL
        bne     @NoSel                  ; not a new press
        cpx     #0
        beq     @NoSel
        lda     z:zRawCtrlState
        bit     #JOY_R
        bne     :+
        lda     z:zNewCtrlState_L       ; not R
        and     #<~JOY_R
        sta     z:zNewCtrlState_L
:       lda     f:STATUS_PAGE
        bne     @NoSel
        lda     z:zNewCtrlState_L       ; Gogo: the A press
        ora     #JOY_A
        sta     z:zNewCtrlState_L
        txa
        sta     f:STATUS_SEL
        plp
        rtl
@NoSel: txa
        sta     f:STATUS_SEL
        lda     z:zNewCtrlState_L
        bit     #JOY_A
        beq     @Done
        and     #<~JOY_A
        sta     z:zNewCtrlState_L
        lda     #$20                    ; select sound effect
        sta     f:hAPUIO0
        lda     f:STATUS_PAGE
        eor     #1
        sta     f:STATUS_PAGE
        lda     #1
        sta     f:STATUS_TOGGLED
        jsr     StatusGbaApply
@Done:  plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ status menu, before Gogo's commands ]

; carry set: the page changed this frame or it is page 2 (the caller sets the
; cursor and skips Gogo's commands)

        .a8
.proc StatusGbaWait_ext
        php
        sep     #$20
        .a8
        lda     f:STATUS_TOGGLED
        ora     f:STATUS_PAGE
        beq     @One
        plp
        sec
        rtl
@One:   plp
        clc
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ show the page STATUS_PAGE (hdma 5 and 7, bg2 scroll) ]

        .a8
.proc StatusGbaApply
        lda     f:STATUS_PAGE
        bne     @Two
        ldy     #.loword(EquipGbaBG3VTbl)
        sty     hDMA5::ADDR
        lda     #BIT_7
        trb     z:zEnableHDMA
        ldy     #0
        sty     z:zBG2VScroll
        rts
@Two:   ldy     #.loword(StatusGbaBG3VTbl2)
        sty     hDMA5::ADDR
        rep     #$20
        .a16
        lda     z:zBG1VScroll
        sta     f:STATUS_BG1V_TBL+1
        clc
        adc     #256
        sta     f:STATUS_BG1V_TBL+4
        sta     f:STATUS_BG1V_TBL+7
        sep     #$20
        .a8
        lda     #STATUS_SPLIT
        sta     f:STATUS_BG1V_TBL
        lda     #127
        sta     f:STATUS_BG1V_TBL+3
        lda     #224 - STATUS_SPLIT - 127
        sta     f:STATUS_BG1V_TBL+6
        lda     #0
        sta     f:STATUS_BG1V_TBL+9
        lda     #$02
        sta     hDMA7::CTRL
        lda     #<hBG1VOFS
        sta     hDMA7::HREG
        ldy     #.loword(STATUS_BG1V_TBL)
        sty     hDMA7::ADDR
        lda     #^STATUS_BG1V_TBL
        sta     hDMA7::ADDR_B
        sta     hDMA7::HDMA_B
        lda     #BIT_7
        tsb     z:zEnableHDMA
        ldy     #256
        sty     z:zBG2VScroll
        rts
.endproc

; ------------------------------------------------------------------------------

; [ copy the bg2 windows to bg2c (page 2: no command window) ]

        .a8
.proc StatusGbaCopyBG2_ext
        php
        phb
        rep     #$30
        .a16
        .i16
        ldx     #.loword(BG_SCREEN::BG2A)
        ldy     #.loword(BG_SCREEN::BG2C)
        lda     #$07ff
        mvn     #$7e, #$7e
        plb
        plp
        rtl
        .a8
.endproc

; ------------------------------------------------------------------------------

; [ portrait y position: status menus, else the sub-menus' ]

; out: a16

        .a16
.proc StatusGbaPortraitY_ext
        lda     z:zMenuState
        and     #$00ff
        cmp     #MENU_STATE::STATUS_INIT
        beq     @Status
        cmp     #MENU_STATE::STATUS_WAIT
        beq     @Status
        cmp     #MENU_STATE::PARTY_STATUS_INIT
        beq     @Status
        lda     #$0038
        rtl
@Status:
        lda     #$0020
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ draw the labels of both pages and page 2 (equipment, esper) ]

; zSelCharPropPtr = character data; the esper name is drawn by the caller

        .a8
.proc StatusGbaPage2_ext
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

; L/R icons (bg3a corners), clear bg1c rows 12-25
        rep     #$20
        .a16
        lda     #BG3_TEXT_COLOR::DEFAULT << 8 | BUTTON_ICON_TILE
        sta     a:.loword(BG_SCREEN::BG3A + 0 * 2 + 0 * 64)
        inc
        sta     a:.loword(BG_SCREEN::BG3A + 0 * 2 + 1 * 64)
        inc
        sta     a:.loword(BG_SCREEN::BG3A + 31 * 2 + 0 * 64)
        inc
        sta     a:.loword(BG_SCREEN::BG3A + 31 * 2 + 1 * 64)
        ldx     #.loword(BG_SCREEN::BG1C + 12 * 64)
        lda     #0
@Clear: sta     a:0,x
        inx
        inx
        cpx     #.loword(BG_SCREEN::BG1C + 26 * 64)
        bne     @Clear

; title (bg3, centered by hdma 5); page 1 labels (bg1a): commands, next,
; set commands (Gogo) or blank
        sep     #$20
        .a8
        lda     #BG3_TEXT_COLOR::TEAL
        sta     z:zTextColor
        ldx     #.loword(StatusGbaTitleText)
        jsr     StatusDrawText
        lda     #BG1_TEXT_COLOR::TEAL
        sta     z:zTextColor
        ldx     #.loword(StatusCmdsText)
        jsr     StatusDrawText
        lda     #BG1_TEXT_COLOR::DEFAULT
        sta     z:zTextColor
        ldx     #.loword(StatusNextText)
        jsr     StatusDrawText
        ldy     z:zSelCharPropPtr
        lda     a:0,y
        cmp     #CHAR_PROP::GOGO
        bne     @NoGogo
        ldx     #.loword(StatusSetCmdsText)
        jsr     StatusDrawText
        bra     @Page2
@NoGogo:
        rep     #$20
        .a16
        lda     #.loword(BG_SCREEN::BG1A + 18 * 2 + 23 * 64)
        sta     f:STATUS_BUF
        lda     #VWF_FIT | 12 << 8      ; 12 blank cells
        sta     f:STATUS_BUF+2
        lda     #$00ff
        sta     f:STATUS_BUF+4
        jsr     StatusDrawBuf

; page 2 (bg1c)
@Page2: sep     #$20
        .a8
        ldx     #.loword(StatusNextText2)
        jsr     StatusDrawText
        lda     #BG1_TEXT_COLOR::TEAL
        sta     z:zTextColor
        ldx     #0
@Label: phx
        rep     #$20
        .a16
        txa
        asl
        tax
        lda     f:StatusEqLabelTbl,x
        tax
        sep     #$20
        .a8
        jsr     StatusDrawText
        plx
        inx
        cpx     #7
        bne     @Label

; equipped items: fields $1f-$24, rows 14-19
        lda     #BG1_TEXT_COLOR::DEFAULT
        sta     z:zTextColor
        ldx     #$1f
@Item:  phx
        ldy     z:zSelCharPropPtr
        jsl     EquipHiGet_ext          ; 9th bit
        sta     z:ze1
        rep     #$20
        .a16
        tya
        clc
        adc     1,s                     ; + field
        tay
        sep     #$20
        .a8
        lda     a:0,y
        sta     z:ze0
        cmp     #$ff
        bne     @Has
        lda     z:ze1
        beq     @Next                   ; empty slot
@Has:   rep     #$20
        .a16
        lda     z:ze0                   ; * 13 (ITEM_NAME::ITEM_SIZE)
        asl
        adc     z:ze0
        asl
        asl
        adc     z:ze0
        tax
        lda     1,s                     ; field -> row 14-19
        and     #$00ff
        sec
        sbc     #$1f - 14
        asl
        asl
        asl
        asl
        asl
        asl                             ; * 64
        clc
        adc     #.loword(BG_SCREEN::BG1C + 14 * 2)
        sta     f:STATUS_BUF
        sep     #$20
        .a8
        lda     #^STATUS_BUF
        pha
        plb
        ldy     #2
@Copy:  lda     f:ItemName,x
        sta     a:.loword(STATUS_BUF),y
        inx
        iny
        cpy     #2 + ITEM_NAME::ITEM_SIZE
        bne     @Copy
        lda     #0
        sta     a:.loword(STATUS_BUF),y
        lda     #$7e
        pha
        plb
        jsr     StatusDrawBuf
@Next:  sep     #$20
        .a8
        plx
        inx
        cpx     #$25
        bne     @Item
        pla
        sta     z:zTextColor
        plb
        plp
        rtl
.endproc

; [ draw the positioned text at x (this bank) / the buffer ]

        .a8
.proc StatusDrawText
        rep     #$20
        .a16
        txa
        sta     z:ze7
        sep     #$20
        .a8
        lda     #^StatusDrawText
        sta     z:ze9
        jsl     VwfDrawPos_ext
        rts
.endproc

.proc StatusDrawBuf
        rep     #$20
        .a16
        lda     #.loword(STATUS_BUF)
        sta     z:ze7
        sep     #$20
        .a8
        lda     #^STATUS_BUF
        sta     z:ze9
        jsl     VwfDrawPos_ext
        rts
.endproc

StatusEqLabelTbl:
        .addr   StatusEqRHandText, StatusEqLHandText, StatusEqHeadText
        .addr   StatusEqBodyText, StatusEqRelic1Text, StatusEqRelic2Text
        .addr   StatusEqEsperText

StatusGbaTitleText:        pos_text STATUS_TITLE
StatusCmdsText:         pos_text STATUS_CMDS
StatusNextText:         pos_text STATUS_NEXT
StatusNextText2:        pos_text STATUS_NEXT2
StatusSetCmdsText:      pos_text STATUS_SET_CMDS
StatusEqRHandText:      pos_text STATUS_EQ_RHAND
StatusEqLHandText:      pos_text STATUS_EQ_LHAND
StatusEqHeadText:       pos_text STATUS_EQ_HEAD
StatusEqBodyText:       pos_text STATUS_EQ_BODY
StatusEqRelic1Text:     pos_text STATUS_EQ_RELIC1
StatusEqRelic2Text:     pos_text STATUS_EQ_RELIC2
StatusEqEsperText:      pos_text STATUS_EQ_ESPER

        .a8                             ; the menu code's modes
        .i16
.segment "menu_code"

.endif  ; LANG_EN
