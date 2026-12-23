; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: menu/config_gba.asm                                                  |
; |                                                                            |
; | description: config menu in the GBA layout (English)                       |
; +----------------------------------------------------------------------------+

; The GBA config: two pages of 13 options (rows of 16 pixels on bg1, 8 to a
; page; magic order takes 4), the option's name in a window at the top left
; and a help window at the bottom.  Down from the last option of page 1 shows
; page 2 at once (and up from its first one page 1), with the arrows on the
; list border.
;   z4a = 0: the cursor is on the option names, the help text describes the
;            option; left and right do nothing; A on a setting puts the cursor
;            on its value, on Font Color / Window Colors opens the colour
;            screen, on Bestiary the bestiary; B leaves
;   z4a = 1: the cursor is on a value (CONFIG_PICK), the name's cursor stays,
;            flashing; left and right move it (wrapping), the help text
;            describes that value, and the magic order list and the window
;            pattern show it; A makes it the setting, B goes back without
;            changing it
; Colour screen (menu states $50, $51; the SNES page scroll in Japanese): the
; R, G and B of the font colour or of one of the window pattern's 7 colours
; (L and R pick it), left and right change them, Select gives the default
; colours, A keeps the changes and B undoes them (both back to the list).
; The help texts' three lines are 12 pixels apart: bg3 rows 22, 24 and 26 with
; an hdma (channel 7) changing the bg3 vertical scroll at each line.
; Vblank: each frame dma 1 sends the bg3 screen (name, help) and, while a
; value is being redrawn, dma 2 sends its bg1 rows; the whole bg1 map every
; frame (the SNES config) and the bg3 map would not fit.  A window pattern
; being shown takes dma 1 for its graphics for two frames.
; The help and name texts come from the GBA (tools/gba_text_import.py,
; assets/text_gba/menu_text.en.txt); src/menu/menu_text.en.inc has short ones.

.if LANG_EN

.segment "menu_code"

CONFIG_ROWS             = 13
CONFIG_ROW_MAGIC        = 8
CONFIG_ROW_WINDOW       = 9
CONFIG_ROW_FONT         = 10            ; colour screen: font color
CONFIG_ROW_COLORS       = 11            ; colour screen: window colors
CONFIG_ROW_BESTIARY     = 12
CONFIG_SHOWN            = 8             ; rows of 16 pixels on a page
CONFIG_UNITS            = 16            ; rows of 16 pixels in the list
CONFIG_MAX_PX           = (CONFIG_UNITS - CONFIG_SHOWN) * 16 ; page 2

CONFIG_COLOR_INIT       = MENU_STATE::CONFIG_SCROLL_DOWN
CONFIG_COLOR_EDIT       = MENU_STATE::CONFIG_SCROLL_UP

; ------------------------------------------------------------------------------

; [ menu state $0d: config (init) ]

ConfigInitEN:
        jsr     DisableInterrupts
        jsr     BestRestore             ; after the bestiary (bestiary.asm)
        stz     z4a                     ; option names
        jsr     InitWindow2PosHDMA
        jsr     DrawConfigMenu
        lda     z5f                     ; restore cursor position
        and     #$7f
        sta     z5f
        sta     z4e
        sta     z4b
        lda     #1                      ; not a page: set the scroll
        sta     f:CONFIG_SCROLL_PX
        jsr     ConfigShowRow
        jsr     ConfigUpdateCursor
        lda     #MENU_STATE::CONFIG_SELECT
; fallthrough

; [ end of an init: help, transfers, cursor, fade in to state a ]

ConfigInitEnd:
        sta     zNextMenuState
        lda     #$ff
        sta     f:CONFIG_HELP_ROW
        sta     f:CONFIG_TITLE_ROW
        lda     #0
        sta     f:CONFIG_DIRTY_CNT
        sta     f:CONFIG_WGFX
        jsr     DrawConfigHelp
        jsr     ConfigTfr
        jsr     InitConfigHelpHDMA
        jsr     CreateCursorTask
        lda     #MENU_STATE::FADE_IN
        sta     zMenuState
        jmp     EnableInterrupts

; ------------------------------------------------------------------------------

; [ menu state $0e: config ]

ConfigSelectEN:
        lda     z4a
        bne     ConfigValueEN

; option names
        jsr     MoveCursor
        lda     z4e
        sta     z4b
        jsr     ConfigShowRow
        lda     zNewCtrlState_H
        bit     #>JOY_B
        beq     @NoB
        jsr     PlayCancelSfx
        lda     #MENU_STATE::FIELD_MENU_INIT
        bra     @Leave
@NoB:   lda     zNewCtrlState_L
        bit     #JOY_A
        jeq     ConfigShow
        lda     z4e
        sta     z5f
        cmp     #CONFIG_ROW_BESTIARY
        bne     :+
        jmp     SelectConfigOptionBestiary
:       cmp     #CONFIG_ROW_FONT
        bcc     @Pick
        jsr     PlaySelectSfx           ; font color, window colors
        lda     #CONFIG_COLOR_INIT
@Leave: sta     zNextMenuState
        stz     zMenuState              ; MENU_STATE::FADE_OUT
        rts
@Pick:  jsr     PlaySelectSfx
        inc     z4a                     ; the cursor on the value
        jsr     ConfigGetValue
        sta     f:CONFIG_PICK
        jsr     _c32f06                 ; the name's cursor stays, flashing
        bra     ConfigShow

; values
ConfigValueEN:
        lda     zNewCtrlState_H
        bit     #>JOY_B
        beq     @NoB
        jsr     PlayCancelSfx
        jsr     ConfigPreviewOff        ; the setting again
        bra     @Back
@NoB:   lda     zNewCtrlState_L
        bit     #JOY_A
        beq     @NoA
        jsr     PlaySelectSfx
        jsr     ConfigCommit
@Back:  stz     z4a
        lda     #1                      ; no flashing cursor
        trb     z46
        bra     ConfigShow
@NoA:   lda     zRepCtrlState_H
        bit     #>(JOY_LEFT | JOY_RIGHT)
        beq     ConfigShow
        pha
        jsr     PlayMoveSfx
        clr_a
        lda     z4e
        tax
        lda     f:ConfigValueCount,x
        sta     ze0
        pla
        bit     #>JOY_RIGHT
        bne     @Right
        lda     f:CONFIG_PICK           ; left, from the first: the last
        bne     :+
        lda     ze0
:       dec     a
        bra     @Set
@Right: lda     f:CONFIG_PICK           ; right, from the last: the first
        inc     a
        cmp     ze0
        bcc     @Set
        lda     #0
@Set:   sta     f:CONFIG_PICK
        jsr     ConfigPreview
; fallthrough

ConfigShow:
        jsr     ConfigUpdateCursor
        jsr     DrawConfigHelp
        jmp     ConfigTfr

; ------------------------------------------------------------------------------

; [ value mode: show the value under the cursor (or the setting) ]

; the magic order list and the window pattern show it; the bright value stays
; the setting

ConfigPreviewOff:
        jsr     ConfigGetValue
        bra     ConfigPreviewA

ConfigPreview:
        lda     f:CONFIG_PICK
ConfigPreviewA:
        sta     ze2
        lda     z4e
        cmp     #CONFIG_ROW_MAGIC
        bne     @Window
        jsr     ConfigMarkRow
        lda     $1d54
        pha
        and     #$f8
        ora     ze2
        sta     $1d54
        jsr     DrawConfigMagicTypeList
        pla
        sta     $1d54
        rts
@Window:
        cmp     #CONFIG_ROW_WINDOW
        bne     @Done
        lda     $1d4e
        pha
        and     #$f0
        ora     ze2
        sta     $1d4e
        jsr     ConfigLoadWindow
        pla
        sta     $1d4e
@Done:  rts

; [ load the window graphics and palette of pattern $1d4e (dma 1, 2 frames) ]

ConfigLoadWindow:
        jsr     LoadWindowGfx
        lda     #2
        sta     f:CONFIG_WGFX
        rts

; ------------------------------------------------------------------------------

; [ value mode, A: the value under the cursor becomes the setting ]

; the SNES change routines move the setting one step toward it (right: up)

ConfigCommit:
        lda     z4e
        cmp     #CONFIG_ROW_WINDOW
        bne     @Loop
        lda     $1d4e
        and     #$f0
        ora     f:CONFIG_PICK
        sta     $1d4e
        jsr     ConfigMarkRow
        jsr     DrawConfigWindowNumList
        jmp     ConfigLoadWindow
@Loop:  jsr     ConfigGetValue
        cmp     f:CONFIG_PICK
        beq     @Done
        lda     #>JOY_RIGHT
        bcc     :+                      ; below the value picked
        lda     #>JOY_LEFT
:       sta     zRepCtrlState_H
        jsr     ConfigMarkRow
        clr_a
        lda     z4e
        asl
        tax
        jsr     (near ConfigChangeTbl,x)
        bra     @Loop
@Done:  rts

ConfigChangeTbl:
        .addr   ChangeConfigOption_00   ; battle mode
        .addr   ChangeConfigOption_01   ; battle speed
        .addr   ChangeConfigOption_02   ; battle messages
        .addr   ChangeConfigOption_03   ; command settings
        .addr   ChangeConfigOption_04   ; atb gauge
        .addr   ChangeConfigOption_07   ; reequip
        .addr   ChangeConfigOption_06   ; cursor position
        .addr   ChangeConfigOptionAutoDash
        .addr   ChangeConfigOption_09   ; magic order

; ------------------------------------------------------------------------------

; [ the page of the option under the cursor ]

ConfigShowRow:
        clr_a
        lda     z4e
        tax
        lda     f:ConfigRowUnit,x
        and     #CONFIG_SHOWN           ; page 2
        asl
        asl
        asl
        asl
        cmp     f:CONFIG_SCROLL_PX
        bne     :+
        rts
:       sta     f:CONFIG_SCROLL_PX
; fallthrough

; [ bg1 vertical scroll from the page (row n at 8n - 4: the list's 8 rows
;   centred in the window, as the gba) ]

ConfigSetScroll:
        longa
        lda     f:CONFIG_SCROLL_PX
        and     #$00ff
        clc
        adc     #4
        sta     zBG1VScroll
        shorta
        rts

; ------------------------------------------------------------------------------

; [ cursor position: the option's name or the value picked ]

ConfigUpdateCursor:
        clr_a
        lda     z4e
        tax
        lda     f:ConfigRowUnit,x
        longa
        and     #$00ff
        asl
        asl
        asl
        asl
        clc
        adc     #32
        sta     ze0
        lda     f:CONFIG_SCROLL_PX
        and     #$00ff
        eor     #$ffff
        sec
        adc     ze0
        shorta
        sta     z57                     ; y
        lda     z4a
        bne     :+
        lda     #16                     ; left of the option's name
        sta     z55
        rts
:       lda     f:ConfigValueCount,x
        cmp     #2
        beq     @Two
        lda     f:CONFIG_PICK           ; numerals: column 14 + 2 * value
        asl
        bra     @Col
@Two:   lda     f:CONFIG_PICK           ; two values: column 14 or 22
        beq     @Col
        lda     #22 - 14
@Col:   clc
        adc     #14
        asl
        asl
        asl
        sec
        sbc     #16
        sta     z55                     ; x
        rts

; ------------------------------------------------------------------------------

; [ value of the option under the cursor ]

; out: a = value (0: the first one shown)

.proc ConfigGetValue
        clr_a
        lda     z4e
        asl
        tax
        jmp     (near Tbl,x)

Tbl:    .addr   BattleMode, BattleSpeed, MsgSpeed, CmdSet, Gauge, Reequip
        .addr   Cursor, AutoDash, MagicOrder, Window, None, None, None

BattleMode:
        lda     $1d4d
        and     #$08
        bra     Bool
BattleSpeed:
        lda     $1d4d
        and     #$07
        rts
MsgSpeed:
        lda     $1d4d
        lsr
        lsr
        lsr
        lsr
        and     #$07
        rts
CmdSet:
        lda     $1d4d
        and     #$80
        bra     Bool
Gauge:
        lda     $1d4e
        and     #$80
        bra     Bool
Cursor:
        lda     $1d4e
        and     #$40
        bra     Bool
Reequip:
        lda     $1d4e
        and     #$10
        bra     Bool
MagicOrder:
        lda     $1d54
        and     #$07
        rts
Window:
        lda     $1d4e
        and     #$0f
        rts
AutoDash:
        lda     f:SAVE_EX_FLAGS
        and     #SAVE_EX_FLAG_AUTODASH
        beq     :+
None:   lda     #0                      ; on
        rts
:       lda     #1                      ; off
        rts
Bool:   beq     :+
        lda     #1
:       rts
.endproc

; ------------------------------------------------------------------------------

; [ the option's bg1 rows will be sent (its value is redrawn) ]

ConfigMarkRow:
        clr_a
        lda     z4e
        tax
        lda     f:ConfigRowUnit,x
        asl
        clc
        adc     #5
        sta     ze0                     ; first row
        lda     f:ConfigRowUnits,x
        asl
        clc
        adc     ze0
        sta     ze1                     ; row after the last
; fallthrough

; [ bg1 rows ze0 to ze1 - 1 will be sent ]

ConfigMarkRows:
        lda     f:CONFIG_DIRTY_CNT
        beq     @Set
        lda     f:CONFIG_DIRTY_ROW      ; rows not sent yet: send both
        cmp     ze0
        bcs     :+
        sta     ze0
:       clc
        adc     f:CONFIG_DIRTY_N
        cmp     ze1
        bcc     @Set
        sta     ze1
@Set:   lda     ze0
        sta     f:CONFIG_DIRTY_ROW
        lda     ze1
        sec
        sbc     ze0
        sta     f:CONFIG_DIRTY_N
        lda     #2
        sta     f:CONFIG_DIRTY_CNT
        rts

; ------------------------------------------------------------------------------

; [ set the vram transfers for the next vblank ]

; dma 1: bg3 screen a (option name, help text), every frame, except while it
;        sends a window pattern's graphics (ConfigLoadWindow)
; dma 2: the bg1 rows of a changed option, until the vwf has sent the tiles of
;        its new text and one frame more (vwf.asm keeps a tilemap waiting while
;        its tiles are queued)

ConfigTfr:
        lda     f:CONFIG_WGFX
        beq     :+
        dec     a
        sta     f:CONFIG_WGFX
        bra     :++
:       jsr     InitDMA1BG3ScreenA
:       lda     f:CONFIG_DIRTY_CNT
        beq     @Off
        lda     #^wBG1Tiles::ScreenA
        sta     zDMA2Src_B
        longa
        lda     f:CONFIG_DIRTY_ROW
        and     #$00ff
        asl
        asl
        asl
        asl
        asl
        sta     zDMA2Dest               ; bg1 screens a and b at vram $0000
        asl
        clc
        adc     #near wBG1Tiles::ScreenA
        sta     zDMA2Src
        lda     f:CONFIG_DIRTY_N
        and     #$00ff
        xba
        lsr
        lsr                             ; 64 bytes per row
        sta     zDMA2Size
        lda     f:$7f0000+VWF_QHEAD
        cmp     f:$7f0000+VWF_QTAIL
        shorta
        bne     @Wait                   ; tiles still queued
        lda     f:CONFIG_DIRTY_CNT
        dec     a
        sta     f:CONFIG_DIRTY_CNT
@Wait:  rts
@Off:   jmp     DisableDMA2

; ------------------------------------------------------------------------------

; [ draw the option's name and help text if they changed ]

DrawConfigHelp:
        lda     z4e
        cmp     f:CONFIG_TITLE_ROW
        beq     @Help
        sta     f:CONFIG_TITLE_ROW
        jsr     DrawConfigTitle
@Help:  clr_a
        lda     z4e
        tax
        lda     z4a
        beq     @Desc
        lda     f:ConfigValueMulti,x
        beq     @Value
        lda     f:CONFIG_PICK
@Value: clc
        adc     f:ConfigValueGroup,x
        bra     @Group
@Desc:  txa                             ; help groups 0-12: the options
@Group: cmp     f:CONFIG_HELP_ROW
        bne     @Draw
        rts
@Draw:  sta     f:CONFIG_HELP_ROW

; draw help text group a (three lines)
        longa
        and     #$00ff
        sta     ze0
        asl
        adc     ze0
        asl
        tax
        shorta
        lda     #BG3_TEXT_COLOR::DEFAULT
        sta     zTextColor
        ldy     #3
; fallthrough

; [ draw y texts of the config text bank, from ConfigHelpGroups + x ]

DrawConfigFarList:
@Loop:  phy
        phx
        longa
        lda     f:ConfigHelpGroups,x
        jsr     DrawConfigFarText
        plx
        ply
        inx
        inx
        dey
        bne     @Loop
        rts

; [ draw the help window's lines blank (controller menu over it) ]

DrawConfigHelpBlank:
        ldx     #ConfigHelpBlankList - ConfigHelpGroups
        ldy     #3
        bra     DrawConfigFarList

; [ draw positioned text a (a16) in the config text bank ]

        .a16
DrawConfigFarText:
        sta     ze7
        shorta
        lda     #^ConfigHelpGroups
        sta     ze9
        jmp     DrawPosTextFar

; ------------------------------------------------------------------------------

; [ draw the option's name (window at the top left) ]

DrawConfigTitle:
        lda     #BG3_TEXT_COLOR::DEFAULT
        sta     zTextColor
        clr_a
        lda     z4e
        asl
        tax
        longa
        lda     f:ConfigNameTextTbl,x
        jmp     DrawConfigFarText

; ------------------------------------------------------------------------------

; [ draw the list (DrawConfigMenu) ]

        .a8
DrawConfigListEN:
        lda     #BG1_TEXT_COLOR::TEAL
        sta     zTextColor
        ldx     #near ConfigLabelTextList2
        ldy     #sizeof_ConfigLabelTextList2
        jsr     DrawPosKanaList
        lda     #BG1_TEXT_COLOR::DEFAULT
        sta     zTextColor
        ldx     #near ConfigLabelTextList4
        ldy     #sizeof_ConfigLabelTextList4
        jsr     DrawPosList
        jsr     DrawActiveWaitText
        jsr     DrawBattleSpeedText
        jsr     DrawMsgSpeedText
        jsr     DrawCmdConfigText
        jsr     DrawGaugeConfigText
        jsr     DrawReequipConfigText
        jsr     DrawCursorConfigText
        jsl     BestDrawAutoDashRow_ext ; auto-dash and bestiary rows
        jsl     BestDrawConfigRow_ext
        jsr     DrawConfigMagicOrder
        jmp     DrawConfigWindowNumList

; ------------------------------------------------------------------------------

; [ hdma: bg3 vertical scroll, help text lines 8 pixels apart (as the gba) ]

        .a8
InitConfigHelpHDMA:
        lda     #$02                    ; one register, written twice
        sta     hDMA7::CTRL
        lda     #<hBG3VOFS
        sta     hDMA7::HREG
        ldy     #near ConfigHelpHDMATbl
        sty     hDMA7::ADDR
        lda     #^ConfigHelpHDMATbl
        sta     hDMA7::ADDR_B
        sta     hDMA7::HDMA_B
        lda     #BIT_7
        tsb     zEnableHDMA
        rts

; [ the other menus opened from config ]

DisableConfigHelpHDMA:
        lda     #BIT_7
        trb     zEnableHDMA
        rts

; bg3 row 2 (option name, Config) at line 16, in the one-row windows at the
; top (as the gba), then rows 22, 24, 26 at lines 179, 187, 195 (scroll -5
; shows row n at 8n+5)
ConfigHelpHDMATbl:
        hdma_word 32, 0
        hdma_word 95, -5
        hdma_word 51, -5
        hdma_word 8, -3
        hdma_word 8, 5
        hdma_word 1, 13
        hdma_end

; ------------------------------------------------------------------------------

; [ menu state $50: font color / window colors (init) ]

ConfigColorInitEN:
        jsr     DisableInterrupts
        jsl     ConfigColorSave_ext     ; for B
        lda     z4e                     ; colour being changed: the font
        cmp     #CONFIG_ROW_COLORS
        lda     $1d54
        and     #$c7
        bcc     :+
        ora     #$08                    ; window colors: the first one
:       sta     $1d54
        jsr     ClearBG2ScreenA
        ldy     #near ConfigColorWindow
        jsr     DrawWindow
        ldy     #near ConfigPanelWindow
        jsr     DrawWindow
        ldy     #near ConfigHelpWindow
        jsr     DrawWindow
        ldy     #near ConfigKeysWindow
        jsr     DrawWindow
        ldy     #near ConfigNameWindow  ; over the list windows' top
        jsr     DrawWindow
        ldy     #near ConfigLabelWindow
        jsr     DrawWindow
        jsr     TfrBG2ScreenAB
        jsr     ClearBG1ScreenA
        jsr     ClearBG1ScreenB
        jsr     ClearBG3ScreenA
        jsr     ClearBG3ScreenB
        lda     #BG3_TEXT_COLOR::TEAL
        sta     zTextColor
        ldy     #near ConfigTitleText
        jsr     DrawPosKana
        lda     #BG3_TEXT_COLOR::DEFAULT
        sta     zTextColor
        lda     #BUTTONS::CONFIG        ; ff6 advance: the buttons (button_gba.asm)
        jsl     ButtonMarks_ext
        ldy     #near ConfigConfirmText
        jsr     DrawPosText
        ldy     #near ConfigBackText
        jsr     DrawPosText
        ldx     #ConfigColorTextList - ConfigHelpGroups
        ldy     #7                      ; r, g, b, more, less, select, default
        lda     z4e
        cmp     #CONFIG_ROW_COLORS
        bne     :+
        iny                             ; window colors: l/r color
        lda     #BUTTONS::COLORS
        jsl     ButtonMarks_ext         ; (keeps x, y)
:       jsr     DrawConfigFarList
        jsl     ConfigColorBarPal_ext
        lda     #0
        sta     f:CONFIG_RGB
        lda     #>JOY_SELECT            ; select: only a new press
        sta     f:CONFIG_SEL
        ldy     #$fffb                  ; bg1 row n at 8n + 5, as bg3
        sty     zBG1VScroll
        jsr     ConfigColorDraw
        jsr     TfrBG1ScreenAB
        jsr     TfrBG3ScreenAB
        jsr     ConfigColorCursor
        lda     #CONFIG_COLOR_EDIT
        jmp     ConfigInitEnd

; ------------------------------------------------------------------------------

; [ menu state $51: font color / window colors ]

ConfigColorEN:
        lda     zNewCtrlState_H
        bit     #>JOY_B
        beq     @NoB
        jsr     PlayCancelSfx
        jsl     ConfigColorRestore_ext  ; the colours from before
        jsr     ConfigColorPal
        bra     @Leave
@NoB:   lda     zNewCtrlState_L
        bit     #JOY_A
        beq     @NoA
        jsr     PlaySelectSfx
@Leave: lda     #MENU_STATE::CONFIG_INIT
        sta     zNextMenuState
        stz     zMenuState              ; MENU_STATE::FADE_OUT
        rts
@NoA:   lda     zRawCtrlState+1         ; select (the menus map it to R)
        and     #>JOY_SELECT
        sta     ze0
        lda     f:CONFIG_SEL
        eor     #$ff
        and     ze0                     ; newly pressed
        pha
        lda     ze0
        sta     f:CONFIG_SEL
        pla
        beq     @NoSel
        jsr     PlaySelectSfx
        jsl     ConfigColorDefault_ext  ; default colours, first colour
        jsr     ConfigColorPal
        bra     @Draw
@NoSel: lda     z4e
        cmp     #CONFIG_ROW_COLORS
        bne     @NoLR
        lda     zNewCtrlState_L
        and     #JOY_L | JOY_R
        beq     @NoLR
        jsr     PlayMoveSfx
        jsl     ConfigColorPick_ext     ; previous / next window colour
        bra     @Draw
@NoLR:  lda     zRepCtrlState_H
        bit     #>(JOY_UP | JOY_DOWN)
        beq     @NoUD
        jsl     ConfigColorRow_ext      ; carry set: moved
        bcc     @Show
        jsr     PlayMoveSfx
        bra     @Show
@NoUD:  bit     #>(JOY_LEFT | JOY_RIGHT)
        beq     @Show
        jsr     PlayMoveSfx
        jsr     ConfigColorGet          ; z9a: the colour
        clr_a
        lda     f:CONFIG_RGB
        asl
        tax
        jsr     (near ConfigColorChangeTbl,x) ; one more or less
@Draw:  jsr     ConfigColorDraw
@Show:  jsr     ConfigColorCursor
        jmp     ConfigTfr

ConfigColorChangeTbl:
        .addr   ChangeConfigOption_0c   ; red
        .addr   ChangeConfigOption_0d   ; green
        .addr   ChangeConfigOption_0e   ; blue

; [ colour screen: draw the bars (and the window colours) ]

ConfigColorDraw:
        jsr     UpdateConfigColorBars
        jsl     ConfigColorSwatch_ext
        lda     #5                      ; send bg1 rows 5-14
        sta     ze0
        lda     #15
        sta     ze1
        jmp     ConfigMarkRows

; [ colour screen: cursor left of r, g or b ]

ConfigColorCursor:
        lda     f:CONFIG_RGB
        sta     ze0
        asl
        adc     ze0                     ; rows 8, 11, 14
        asl
        asl
        asl
        adc     #65
        sta     z57
        lda     #16
        sta     z55
        rts

; [ colour screen: z9a = the colour being changed ]

ConfigColorGet:
        jsl     ConfigColorOfs_ext      ; x = its offset from $1d55
        ldy     $1d55,x
        sty     z9a
        rts

; [ colour screen: palettes from the font and window colours ]

ConfigColorPal:
        jsr     InitFontColor
        jsl     ConfigPatOfs_ext        ; y = window pattern * 14
        jmp     UpdateWindowPal

; ------------------------------------------------------------------------------

; the tables and texts are in another bank (bank $c3 is full)
.segment "bestiary_code"

; list position (rows of 16 pixels) and height of each option
ConfigRowUnit:
        .byte   0, 1, 2, 3, 4, 5, 6, 7, 8, 12, 13, 14, 15
ConfigRowUnits:
        .byte   1, 1, 1, 1, 1, 1, 1, 1, 4, 1, 1, 1, 1

; values of each option (two: columns 14 and 22, more: numerals 1-n)
ConfigValueCount:
        .byte   2, 6, 6, 2, 2, 2, 2, 2, 6, 8, 0, 0, 0

; help text of the values: group (+ value if ConfigValueMulti)
ConfigValueGroup:
        .byte   13, 15, 16, 17, 19, 21, 23, 25, 8, 9, 10, 11, 12
ConfigValueMulti:
        .byte   1, 0, 0, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0

; help text groups: 0-12 the options, 13-26 the values
ConfigHelpGroups:
        .repeat 13, i
        .addr   .ident(.sprintf("ConfigHelp%dText0", i))
        .addr   .ident(.sprintf("ConfigHelp%dText1", i))
        .addr   .ident(.sprintf("ConfigHelp%dText2", i))
        .endrep
        .repeat 14, i
        .addr   .ident(.sprintf("ConfigVHelp%dText0", i))
        .addr   .ident(.sprintf("ConfigVHelp%dText1", i))
        .addr   .ident(.sprintf("ConfigVHelp%dText2", i))
        .endrep
ConfigHelpBlankList:
        .addr   ConfigHelpBlankText0
        .addr   ConfigHelpBlankText1
        .addr   ConfigHelpBlankText2
ConfigColorTextList:
        .addr   ConfigColorRTextEN
        .addr   ConfigColorGTextEN
        .addr   ConfigColorBTextEN
        .addr   ConfigPanelMoreText
        .addr   ConfigPanelLessText
        .addr   ConfigPanelSelectText
        .addr   ConfigPanelDefaultText
        .addr   ConfigPanelColorText    ; window colors only

ConfigNameTextTbl:
        .repeat 13, i
        .addr   .ident(.sprintf("ConfigName%dText", i))
        .endrep

; ------------------------------------------------------------------------------

; [ colour screen: font colour and the window pattern's colours, for B ]

ConfigColorSave_ext:
        phb
        php
        shorta
        longi
        lda     #$7e
        pha
        plb
        jsr     ConfigPatOfs            ; y = pattern * 14
        ldx     #0
        longa
        lda     $1d55
        sta     f:CONFIG_BACKUP
@Loop:  lda     $1d57,y
        sta     f:CONFIG_BACKUP+2,x
        iny
        iny
        inx
        inx
        cpx     #14
        bne     @Loop
        plp
        plb
        rtl

ConfigColorRestore_ext:
        phb
        php
        shorta
        longi
        lda     #$7e
        pha
        plb
        jsr     ConfigPatOfs
        ldx     #0
        longa
        lda     f:CONFIG_BACKUP
        sta     $1d55
@Loop:  lda     f:CONFIG_BACKUP+2,x
        sta     $1d57,y
        iny
        iny
        inx
        inx
        cpx     #14
        bne     @Loop
        plp
        plb
        rtl

; [ colour screen, Select: the default font colour or window colours ]

; and the first window colour (as the GBA)

ConfigColorDefault_ext:
        phb
        php
        shorta
        longi
        lda     #$7e
        pha
        plb
        lda     z4e
        cmp     #CONFIG_ROW_COLORS
        beq     @Window
        ldx     #$7fff                  ; white
        stx     $1d55
        bra     @Done
@Window:
        lda     $1d54
        and     #$c7
        ora     #$08
        sta     $1d54
        jsr     ConfigPatOfs
        lda     $1d4e
        longa
        and     #$000f
        asl
        asl
        asl
        asl
        asl
        tax                             ; pattern * $20 (WindowPal)
        lda     #7
        sta     ze0
@Loop:  lda     f:WindowPal+2,x
        sta     $1d57,y
        inx
        inx
        iny
        iny
        dec     ze0
        bne     @Loop
@Done:  plp
        plb
        rtl

; [ colour screen, L or R: the previous or next window colour (wrapping) ]

        .a8
ConfigColorPick_ext:
        lda     $1d54
        and     #$38
        lsr
        lsr
        lsr
        sta     ze0                     ; 1-7
        lda     zNewCtrlState_L
        bit     #JOY_R
        bne     @Next
        lda     ze0
        dec     a
        bne     @Set
        lda     #7
        bra     @Set
@Next:  lda     ze0
        inc     a
        cmp     #8
        bcc     @Set
        lda     #1
@Set:   asl
        asl
        asl
        sta     ze0
        lda     $1d54
        and     #$c7
        ora     ze0
        sta     $1d54
        rtl

; [ colour screen, up or down (a: buttons): r, g, b (carry set: moved) ]

ConfigColorRow_ext:
        bit     #>JOY_UP
        bne     @Up
        lda     f:CONFIG_RGB
        cmp     #2
        bcs     @No
        inc     a
        bra     @Set
@Up:    lda     f:CONFIG_RGB
        beq     @No
        dec     a
@Set:   sta     f:CONFIG_RGB
        sec
        rtl
@No:    clc
        rtl

; [ colour screen: x = offset of the colour being changed from $1d55 ]

ConfigColorOfs_ext:
        php
        longa
        lda     $1d54
        and     #$0038
        beq     @Font
        lsr
        lsr                             ; colour * 2
        sta     ze0
        jsr     ConfigPatOfs
        tya
        clc
        adc     ze0
@Font:  tax
        plp
        rtl

; [ y = window pattern * 14 (its colours from $1d57) ]

ConfigPatOfs_ext:
        jsr     ConfigPatOfs
        rtl

ConfigPatOfs:
        php
        longa
        lda     f:$001d4e
        and     #$000f
        asl
        pha                             ; 2 * pattern
        asl
        asl
        asl
        sec
        sbc     1,s                     ; 16 * pattern - 2 * pattern
        tay
        pla
        plp
        rts

; [ colour screen: the window pattern's colours and the arrow under the one
;   being changed (bg1 rows 5 and 6, columns 9-15) ]

        .a8
ConfigColorSwatch_ext:
        lda     z4e
        cmp     #CONFIG_ROW_COLORS
        bne     @Done
        php
        longa
        ldx     #0
        lda     #$3c01                  ; window palette, colour tiles 1-7
@Loop:  sta     f:wBG1Tiles::ScreenA+(5*32+9)*2,x
        pha
        lda     #0
        sta     f:wBG1Tiles::ScreenA+(6*32+9)*2,x
        pla
        inc     a
        inx
        inx
        cpx     #14
        bne     @Loop
        lda     $1d54
        and     #$0038
        lsr
        lsr                             ; colour * 2
        tax
        lda     #$34d4                  ; up arrow, green bar palette
        sta     f:wBG1Tiles::ScreenA+(6*32+8)*2,x
        plp
@Done:  rtl

; [ colour screen: bar palettes 4-6 (red, green, blue, as the GBA) ]

ConfigColorBarPal_ext:
        php
        longa
        ldx     #0
@Loop:  lda     f:ConfigBarPal,x
        sta     f:wPalBuf::BGPal4+2,x
        lda     f:ConfigBarPal+6,x
        sta     f:wPalBuf::BGPal5+2,x
        lda     f:ConfigBarPal+12,x
        sta     f:wPalBuf::BGPal6+2,x
        inx
        inx
        cpx     #6
        bne     @Loop
        plp
        rtl

; colours 1-3 of the bar glyphs: fill edge, frame, fill centre
ConfigBarPal:
        .word   $34dc, $56fa, $41dc     ; red
        .word   $1aeb, $56fa, $4b94     ; green
        .word   $6dc5, $56fa, $6eab     ; blue

; ------------------------------------------------------------------------------

ConfigHelpBlankText0:   pos_text CONFIG_HELP_BLANK_0
ConfigHelpBlankText1:   pos_text CONFIG_HELP_BLANK_1
ConfigHelpBlankText2:   pos_text CONFIG_HELP_BLANK_2

ConfigHelp0Text0:       pos_text CONFIG_HELP_0_0
ConfigHelp0Text1:       pos_text CONFIG_HELP_0_1
ConfigHelp0Text2:       pos_text CONFIG_HELP_0_2
ConfigHelp1Text0:       pos_text CONFIG_HELP_1_0
ConfigHelp1Text1:       pos_text CONFIG_HELP_1_1
ConfigHelp1Text2:       pos_text CONFIG_HELP_1_2
ConfigHelp2Text0:       pos_text CONFIG_HELP_2_0
ConfigHelp2Text1:       pos_text CONFIG_HELP_2_1
ConfigHelp2Text2:       pos_text CONFIG_HELP_2_2
ConfigHelp3Text0:       pos_text CONFIG_HELP_3_0
ConfigHelp3Text1:       pos_text CONFIG_HELP_3_1
ConfigHelp3Text2:       pos_text CONFIG_HELP_3_2
ConfigHelp4Text0:       pos_text CONFIG_HELP_4_0
ConfigHelp4Text1:       pos_text CONFIG_HELP_4_1
ConfigHelp4Text2:       pos_text CONFIG_HELP_4_2
ConfigHelp5Text0:       pos_text CONFIG_HELP_5_0
ConfigHelp5Text1:       pos_text CONFIG_HELP_5_1
ConfigHelp5Text2:       pos_text CONFIG_HELP_5_2
ConfigHelp6Text0:       pos_text CONFIG_HELP_6_0
ConfigHelp6Text1:       pos_text CONFIG_HELP_6_1
ConfigHelp6Text2:       pos_text CONFIG_HELP_6_2
ConfigHelp7Text0:       pos_text CONFIG_HELP_7_0
ConfigHelp7Text1:       pos_text CONFIG_HELP_7_1
ConfigHelp7Text2:       pos_text CONFIG_HELP_7_2
ConfigHelp8Text0:       pos_text CONFIG_HELP_8_0
ConfigHelp8Text1:       pos_text CONFIG_HELP_8_1
ConfigHelp8Text2:       pos_text CONFIG_HELP_8_2
ConfigHelp9Text0:       pos_text CONFIG_HELP_9_0
ConfigHelp9Text1:       pos_text CONFIG_HELP_9_1
ConfigHelp9Text2:       pos_text CONFIG_HELP_9_2
ConfigHelp10Text0:      pos_text CONFIG_HELP_10_0
ConfigHelp10Text1:      pos_text CONFIG_HELP_10_1
ConfigHelp10Text2:      pos_text CONFIG_HELP_10_2
ConfigHelp11Text0:      pos_text CONFIG_HELP_11_0
ConfigHelp11Text1:      pos_text CONFIG_HELP_11_1
ConfigHelp11Text2:      pos_text CONFIG_HELP_11_2
ConfigHelp12Text0:      pos_text CONFIG_HELP_12_0
ConfigHelp12Text1:      pos_text CONFIG_HELP_12_1
ConfigHelp12Text2:      pos_text CONFIG_HELP_12_2

ConfigVHelp0Text0:      pos_text CONFIG_VHELP_0_0
ConfigVHelp0Text1:      pos_text CONFIG_VHELP_0_1
ConfigVHelp0Text2:      pos_text CONFIG_VHELP_0_2
ConfigVHelp1Text0:      pos_text CONFIG_VHELP_1_0
ConfigVHelp1Text1:      pos_text CONFIG_VHELP_1_1
ConfigVHelp1Text2:      pos_text CONFIG_VHELP_1_2
ConfigVHelp2Text0:      pos_text CONFIG_VHELP_2_0
ConfigVHelp2Text1:      pos_text CONFIG_VHELP_2_1
ConfigVHelp2Text2:      pos_text CONFIG_VHELP_2_2
ConfigVHelp3Text0:      pos_text CONFIG_VHELP_3_0
ConfigVHelp3Text1:      pos_text CONFIG_VHELP_3_1
ConfigVHelp3Text2:      pos_text CONFIG_VHELP_3_2
ConfigVHelp4Text0:      pos_text CONFIG_VHELP_4_0
ConfigVHelp4Text1:      pos_text CONFIG_VHELP_4_1
ConfigVHelp4Text2:      pos_text CONFIG_VHELP_4_2
ConfigVHelp5Text0:      pos_text CONFIG_VHELP_5_0
ConfigVHelp5Text1:      pos_text CONFIG_VHELP_5_1
ConfigVHelp5Text2:      pos_text CONFIG_VHELP_5_2
ConfigVHelp6Text0:      pos_text CONFIG_VHELP_6_0
ConfigVHelp6Text1:      pos_text CONFIG_VHELP_6_1
ConfigVHelp6Text2:      pos_text CONFIG_VHELP_6_2
ConfigVHelp7Text0:      pos_text CONFIG_VHELP_7_0
ConfigVHelp7Text1:      pos_text CONFIG_VHELP_7_1
ConfigVHelp7Text2:      pos_text CONFIG_VHELP_7_2
ConfigVHelp8Text0:      pos_text CONFIG_VHELP_8_0
ConfigVHelp8Text1:      pos_text CONFIG_VHELP_8_1
ConfigVHelp8Text2:      pos_text CONFIG_VHELP_8_2
ConfigVHelp9Text0:      pos_text CONFIG_VHELP_9_0
ConfigVHelp9Text1:      pos_text CONFIG_VHELP_9_1
ConfigVHelp9Text2:      pos_text CONFIG_VHELP_9_2
ConfigVHelp10Text0:     pos_text CONFIG_VHELP_10_0
ConfigVHelp10Text1:     pos_text CONFIG_VHELP_10_1
ConfigVHelp10Text2:     pos_text CONFIG_VHELP_10_2
ConfigVHelp11Text0:     pos_text CONFIG_VHELP_11_0
ConfigVHelp11Text1:     pos_text CONFIG_VHELP_11_1
ConfigVHelp11Text2:     pos_text CONFIG_VHELP_11_2
ConfigVHelp12Text0:     pos_text CONFIG_VHELP_12_0
ConfigVHelp12Text1:     pos_text CONFIG_VHELP_12_1
ConfigVHelp12Text2:     pos_text CONFIG_VHELP_12_2
ConfigVHelp13Text0:     pos_text CONFIG_VHELP_13_0
ConfigVHelp13Text1:     pos_text CONFIG_VHELP_13_1
ConfigVHelp13Text2:     pos_text CONFIG_VHELP_13_2

ConfigName0Text:        pos_text CONFIG_NAME_0
ConfigName1Text:        pos_text CONFIG_NAME_1
ConfigName2Text:        pos_text CONFIG_NAME_2
ConfigName3Text:        pos_text CONFIG_NAME_3
ConfigName4Text:        pos_text CONFIG_NAME_4
ConfigName5Text:        pos_text CONFIG_NAME_5
ConfigName6Text:        pos_text CONFIG_NAME_6
ConfigName7Text:        pos_text CONFIG_NAME_7
ConfigName8Text:        pos_text CONFIG_NAME_8
ConfigName9Text:        pos_text CONFIG_NAME_9
ConfigName10Text:       pos_text CONFIG_NAME_10
ConfigName11Text:       pos_text CONFIG_NAME_11
ConfigName12Text:       pos_text CONFIG_NAME_12

ConfigColorRTextEN:     pos_text CONFIG_COLOR_R
ConfigColorGTextEN:     pos_text CONFIG_COLOR_G
ConfigColorBTextEN:     pos_text CONFIG_COLOR_B
ConfigPanelMoreText:    pos_text CONFIG_PANEL_MORE
ConfigPanelLessText:    pos_text CONFIG_PANEL_LESS
ConfigPanelSelectText:  pos_text CONFIG_PANEL_SELECT
ConfigPanelDefaultText: pos_text CONFIG_PANEL_DEFAULT
ConfigPanelColorText:   pos_text CONFIG_PANEL_COLOR

.segment "menu_code"

.endif
