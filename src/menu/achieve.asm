; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: menu/achieve.asm                                                     |
; |                                                                            |
; | description: achievements list (main menu)                                 |
; +----------------------------------------------------------------------------+

; The Steam edition's achievements less Customer Appreciation (27) (ex/achieve_ex.asm unlocks them), from
; the main menu's Achievements entry (Advance's Quicksave place). Pages of 5:
; each row an icon (sprites; in colour when unlocked, grey when not) and the
; name (gray when locked); the cursor's achievement is described below. It
; shares the bestiary's menu states as the music player does: zBestMode =
; ACH_MODE. Up/down move the cursor (turning the page at the ends), L/R and
; left/right turn the page, B returns to the main menu.
;
; Data (tools/gen_achievements.py, untracked): names and descriptions,
; 24x24 icons (9 tiles each, all 28 in sprite vram $2600, the portraits'
; place) and their colour and grey palettes.

.if LANG_EN

ACH_MODE = $c0                          ; zBestMode: bit 7 the music player's path
ACH_ROWS = 5
ACH_ICON_TILE = $60                     ; sprite tiles of the icons (vram $2600)
ACH_ICON_VRAM = $2600
ACH_ICON_X = 26
ACH_ROW_Y = 40                          ; first row's top (screen)
ACH_ICON_SIZE = 9 * 32

; ram ($7f, after the bestiary's)
ACH_SAVED45 = $7fa33e                   ; z45 bit 0 (palette dma) before
ACH_ANIM = $7fa340                      ; sprite animation: frame, $fe
ACH_FRAME = $7fa344                     ; sprite frame: count, x, y, tile, attr...

; ==============================================================================

.segment "menu_code"

.a8
.i16

; ------------------------------------------------------------------------------

; [ main menu: achievements ]

SelectMainMenuAchieve:
        jsr     PlaySelectSfx
        jsl     AchEval_ext
        ldy     #$fffe                  ; BestiaryInit: undo the main menu's
        sty     zBKillOfs               ; setup as the load screen's
        lda     #ACH_MODE
        sta     zBestMode
        stz     zBestPage               ; (the cursor row in AchInitScreen: the
        lda     #MENU_STATE::BESTIARY_INIT      ; main menu's still shows now)
        sta     zNextMenuState
        stz     zMenuState              ; MENU_STATE::FADE_OUT
        rts

; ------------------------------------------------------------------------------

; [ the rest of BestiaryInit ]

AchInitScreen:
        stz     z4e
        ldy     zZero
        sty     zBG1VScroll
        ldy     #near AchHeaderWindow
        jsr     DrawWindow
        ldy     #near AchListWindow
        jsr     DrawWindow
        ldy     #near AchDescWindow
        jsr     DrawWindow
        jsr     TfrBG2ScreenAB
        jsr     ClearBG1ScreenB
        jsr     ClearBG3ScreenA
        jsr     ClearBG3ScreenB
        jsr     TfrBG3ScreenAB
        lda     z45
        and     #BIT_0
        sta     f:ACH_SAVED45
        jsl     AchLoadIcons_ext        ; vram, palette buffer
        lda     #BIT_0                  ; palette dma every frame
        tsb     z45
        jsr     AchShowList
        jsr     BestCursorOn
        lda     #0
        ldy     #near AchIconTask
        jsr     CreateTask
        jsr     TfrBG1ScreenAB
        lda     #MENU_STATE::FADE_IN
        sta     zMenuState
        lda     #MENU_STATE::BESTIARY_SELECT
        sta     zNextMenuState
        jmp     EnableInterrupts

; ------------------------------------------------------------------------------

; [ input ]

AchInput:
        lda     zNewCtrlState_H
        bit     #>JOY_B
        beq     @NotBack
        jsr     PlayCancelSfx
        lda     f:ACH_SAVED45
        bne     :+
        lda     #BIT_0
        trb     z45
:       lda     #MENU_STATE::FIELD_MENU_INIT
        sta     zNextMenuState
        stz     zMenuState              ; MENU_STATE::FADE_OUT
        rts

; L/R or left/right: previous/next page
@NotBack:
        lda     z4e
        pha
        lda     zRepCtrlState_L
        and     #JOY_L
        bne     @Prev
        lda     zRepCtrlState_L
        and     #JOY_R
        bne     @Next
        lda     zRepCtrlState_H
        bit     #>JOY_LEFT
        bne     @Prev
        bit     #>JOY_RIGHT
        bne     @Next

; up on the first row, down on the last row: turn the page
        bit     #>JOY_UP
        beq     @Down
        lda     z4e
        bne     @Move
        jsr     AchPrevPage
        lda     #ACH_ROWS - 1           ; (clamped on a shorter page)
        sta     z4e
        bra     @Redraw
@Down:  bit     #>JOY_DOWN
        beq     @Move
        lda     z54
        dec
        cmp     z4e
        bne     @Move
        jsr     AchNextPage
        stz     z4e
        bra     @Redraw
@Prev:  jsr     AchPrevPage
        bra     @Redraw
@Next:  jsr     AchNextPage
        bra     @Redraw
@Move:  jsr     MoveCursor
        ldy     #near AchCursorPos
        jsr     UpdateCursorPos
        pla
        cmp     z4e
        beq     @Done
        jsr     PlayMoveSfx
        jmp     AchShowList             ; the new row's description
@Redraw:
        pla
        jmp     AchShowList
@Done:  rts

AchPrevPage:
        jsr     PlayMoveSfx
        lda     zBestPage
        bne     :+
        lda     #ACH_PAGES
:       dec
        sta     zBestPage
        rts

AchNextPage:
        jsr     PlayMoveSfx
        lda     zBestPage
        inc
        cmp     #ACH_PAGES
        bne     :+
        clr_a
:       sta     zBestPage
        rts

; ------------------------------------------------------------------------------

; [ draw the page and place the cursor ]

AchShowList:
        jsr     ClearBG1ScreenA
        jsl     AchDraw_ext             ; a: rows on this page (z4e clamped)
        pha
        lda     z4e
        pha
        ldy     #near AchCursorProp
        jsr     LoadCursor
        pla
        sta     z4e
        pla
        sta     z54
        ldy     #near AchCursorPos
        jmp     UpdateCursorPos

; ------------------------------------------------------------------------------

; [ task: the icons (sprite frame ACH_FRAME, rebuilt by AchDraw_ext) ]

AchIconTask:
        ldx     zTaskOffset
        lda     near wTaskProp::State,x
        bne     @Run
        longa
        lda     #.loword(ACH_ANIM)
        sta     near wTaskProp::AnimPtr,x
        lda     #0
        sta     near wTaskProp::PosX_H,x
        sta     near wTaskProp::PosY_H,x
        shorta
        lda     #^ACH_ANIM
        sta     near wTaskProp::AnimBank,x
        inc     near wTaskProp::State,x
        jsr     InitAnimTask
@Run:   lda     zBestMode
        cmp     #ACH_MODE
        bne     @End
        jsr     UpdateAnimTask
        sec
        rts
@End:   clc
        rts

; ------------------------------------------------------------------------------

AchCursorProp:
        cursor_prop {0, 0}, {1, ACH_ROWS}, NO_XY_WRAP

AchCursorPos:
        .repeat ACH_ROWS, i
        cursor_pos {8, ACH_ROW_Y + 4 + i * 24}
        .endrep

AchHeaderWindow:                        window_pos BG2A, {1, 1}, {28, 1}
AchListWindow:                          window_pos BG2A, {1, 4}, {28, 16}
AchDescWindow:                          window_pos BG2A, {1, 22}, {28, 3}

; ==============================================================================

.segment "bestiary_code"

.a8
.i16

; ------------------------------------------------------------------------------

; [ icons to sprite vram (screen off); palette buffer = cgram ]

AchLoadIcons_ext:
        lda     #$80
        sta     f:hVMAINC
        lda     #<ACH_ICON_VRAM
        sta     f:hVMADDL
        lda     #>ACH_ICON_VRAM
        sta     f:hVMADDH
        lda     #$01
        sta     f:hDMA0::CTRL
        lda     #<hVMDATAL
        sta     f:hDMA0::HREG
        lda     #<AchIconGfx
        sta     f:hDMA0::ADDR
        lda     #>AchIconGfx
        sta     f:hDMA0::ADDR+1
        lda     #^AchIconGfx
        sta     f:hDMA0::ADDR_B
        lda     #<(ACH_COUNT * ACH_ICON_SIZE)
        sta     f:hDMA0::SIZE
        lda     #>(ACH_COUNT * ACH_ICON_SIZE)
        sta     f:hDMA0::SIZE+1
        lda     #BIT_0
        sta     f:hMDMAEN
; cgram to the palette buffer: palette dma every frame keeps it as it is
        lda     #0
        sta     f:hCGADD
        ldx     zZero
:       lda     f:hRCGDATA
        sta     f:wPalBuf,x
        inx
        cpx     #$0200
        bne     :-
; the icons' animation: one frame, held
        lda     #<ACH_FRAME
        sta     f:ACH_ANIM
        lda     #>ACH_FRAME
        sta     f:ACH_ANIM+1
        lda     #$fe
        sta     f:ACH_ANIM+2
        lda     #0
        sta     f:ACH_FRAME
        rtl

; ------------------------------------------------------------------------------

; [ draw the page (bg1 buffer), its icons and palettes; out: a = rows ]

AchDraw_ext:
        phb
        lda     #$7e
        pha
        plb
; rows on this page; the cursor on one of them
        lda     zBestPage
        asl
        asl
        clc
        adc     zBestPage               ; page * 5
        sta     zBEntry
        stz     zBEntry+1
        lda     #ACH_COUNT
        sec
        sbc     zBEntry
        cmp     #ACH_ROWS
        bcc     :+
        lda     #ACH_ROWS
:       sta     zBRows
        lda     z4e
        cmp     zBRows
        bcc     :+
        lda     zBRows
        dec
        sta     z4e
:
; title and count
        lda     #BG1_TEXT_COLOR::TEAL
        sta     zTextColor
        best_label AchTxtTitle, 2, 2
        lda     #BG1_TEXT_COLOR::DEFAULT
        sta     zTextColor
        jsr     AchCountGot
        sta     zBNum
        stz     zBNum+1
        stz     zBZero
        ldx     #best_pos 23, 2
        ldy     #2
        jsr     BestNum
        best_label AchTxtSlash, 25, 2
        lda     #ACH_COUNT
        sta     zBNum
        stz     zBNum+1
        ldx     #best_pos 26, 2
        ldy     #2
        jsr     BestNum
; names
        stz     zBCol                   ; row
@Row:   lda     zBCol
        cmp     zBRows
        beq     @Desc
        clc
        adc     zBEntry
        jsr     AchIsGot
        lda     #BG1_TEXT_COLOR::DEFAULT
        bcs     :+
        lda     #BG1_TEXT_COLOR::GRAY
:       sta     zTextColor
        lda     zBCol                   ; bg1 line 6 + 3 * row
        asl
        adc     zBCol
        adc     #6
        longa
        and     #$00ff
        xba
        lsr
        lsr                             ; * 64
        clc
        adc     #best_pos 7, 0
        tax
        lda     zBCol
        and     #$00ff
        clc
        adc     zBEntry
        asl
        asl
        asl
        asl
        asl                             ; * ACH_NAME_SIZE
        clc
        adc     #near AchNameTbl
        tay
        shorta
        jsr     BestPutStrY
        inc     zBCol
        bra     @Row
; the cursor's description, two lines
@Desc:  lda     #BG1_TEXT_COLOR::DEFAULT
        sta     zTextColor
        longa
        lda     z4e
        and     #$00ff
        clc
        adc     zBEntry
        xba
        lsr                             ; * 2 * ACH_DESC_SIZE
        clc
        adc     #near AchDescTbl
        sta     zBTmp
        tay
        shorta
        ldx     #best_pos 2, 23
        jsr     BestPutStrY
        longa
        lda     zBTmp
        clc
        adc     #ACH_DESC_SIZE
        tay
        shorta
        ldx     #best_pos 2, 25
        jsr     BestPutStrY
        jsr     AchBuildFrame
        plb
        lda     zBRows
        rtl

.assert ACH_NAME_SIZE = 32, error, "AchDraw_ext"
.assert ACH_DESC_SIZE = 64, error, "AchDraw_ext"

; ------------------------------------------------------------------------------

; [ carry set if achievement a is unlocked ]

AchIsGot:
        pha
        lsr
        lsr
        lsr
        longa
        and     #$00ff
        tax
        shorta
        longa
        lda     1,s
        and     #$0007
        tay
        shorta
        lda     f:ACH_GOT,x
:       dey
        bmi     :+
        lsr
        bra     :-
:       lsr                             ; the bit to carry
        pla
        rts

; [ a = number unlocked ]

AchCountGot:
        lda     #0
        sta     zBTmp2
        ldx     #0
:       txa
        phx
        jsr     AchIsGot
        plx
        bcc     :+
        inc     zBTmp2
:       inx
        cpx     #ACH_COUNT
        bne     :--
        lda     zBTmp2
        rts

; ------------------------------------------------------------------------------

; [ the page's icons: sprite frame and palettes (sprite palettes 1-5) ]

AchBuildFrame:
        stz     zBCol                   ; row
        ldy     #1                      ; frame offset (after the count)
@Row:   lda     zBCol
        cmp     zBRows
        jeq     @Done
; palette: colour or grey
        clc
        adc     zBEntry
        sta     zBTmp2
        phy
        jsr     AchIsGot
        ply
        longa
        lda     #0
        bcs     :+
        lda     #32
:       sta     zBTmp
        lda     zBTmp2
        and     #$00ff
        asl
        asl
        asl
        asl
        asl
        asl                             ; * 64
        clc
        adc     zBTmp
        tax
        lda     zBCol
        and     #$00ff
        asl
        asl
        asl
        asl
        asl
        sta     zBTmp                   ; row * 32
        phy
        ldy     #0
:       phx
        lda     f:AchPal,x
        ldx     zBTmp
        sta     f:wPalBuf::SpritePal1,x
        plx
        inx
        inx
        inc     zBTmp
        inc     zBTmp
        iny
        cpy     #16
        bne     :-
        ply
; tile of the icon's first 8x8: ACH_ICON_TILE + entry * 9
        lda     zBTmp2
        and     #$00ff
        sta     zBTmp
        asl
        asl
        asl
        clc
        adc     zBTmp
        clc
        adc     #ACH_ICON_TILE
        sta     zBTmp                   ; tile (9 bits)
        shorta
; 9 sprites: 3 rows of 3 (frame in bank $7f: no long,y store)
        phb
        lda     #^ACH_FRAME
        pha
        plb
        stz     zBDir                   ; piece 0-8
@Piece: lda     zBDir
        jsr     AchMod3                 ; a = column, x = row
        asl
        asl
        asl
        adc     #ACH_ICON_X
        sta     a:.loword(ACH_FRAME),y           ; x (8x8)
        iny
        txa
        asl
        asl
        asl
        sta     zBTmp2
        lda     zBCol                   ; y = top + row * 24 + 8 * line
        asl
        adc     zBCol
        asl
        asl
        asl
        adc     #ACH_ROW_Y
        adc     zBTmp2
        sta     a:.loword(ACH_FRAME),y
        iny
        longa
        lda     zBDir
        and     #$00ff
        clc
        adc     zBTmp
        shorta
        sta     a:.loword(ACH_FRAME),y           ; tile
        iny
        xba
        and     #$01                    ; tile bit 8
        sta     zBTmp2
        lda     zBCol
        inc
        asl                             ; palette row + 1
        ora     #$30                    ; priority 3
        ora     zBTmp2
        sta     a:.loword(ACH_FRAME),y
        iny
        inc     zBDir
        lda     zBDir
        cmp     #9
        bne     @Piece
        plb
        inc     zBCol
        jmp     @Row
@Done:  lda     zBRows                  ; 9 sprites per row
        asl
        asl
        asl
        adc     zBRows
        sta     f:ACH_FRAME
        rts

; a = n (0-8) -> a = n % 3, x = n / 3
AchMod3:
        ldx     #0
:       cmp     #3
        bcc     :+
        sbc     #3
        inx
        bra     :-
:       rts

; ------------------------------------------------------------------------------

.include "assets/data/achieve/achieve_text.inc"

ACH_PAGES = (ACH_COUNT + ACH_ROWS - 1) / ACH_ROWS

AchIconGfx:     .incbin "assets/data/achieve/achieve_icons.4bpp"
AchPal:         .incbin "assets/data/achieve/achieve_pal.bin"

AchTxtTitle:    raw_text ACH_TITLE
AchTxtSlash:    raw_text MUSIC_SLASH

.endif  ; LANG_EN
