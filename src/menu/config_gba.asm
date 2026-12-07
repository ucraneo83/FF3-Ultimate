; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: menu/config_gba.asm                                                  |
; |                                                                            |
; | description: config menu in the GBA layout (English)                       |
; +----------------------------------------------------------------------------+

; One list of 12 options that scrolls a row at a time (15 rows of 16 pixels on
; bg1: magic order takes 4, the rest 1; 8 are shown), the option's name in a
; window at the top left and a help window at the bottom:
;   z4a = 0: the cursor is on the option names, the help text describes the
;            option; A selects it (the bestiary opens)
;   z4a = 1: the cursor is on the option's value, the help text describes the
;            value; A or B goes back (A on Shortcut / Multiple opens the
;            command arrange / controller menu)
; Left and right change the value in both modes, as on the SNES.
; The help texts' three lines are 12 pixels apart: bg3 rows 22, 24 and 26 with
; an hdma (channel 7) changing the bg3 vertical scroll at each line.
; Vblank: each frame dma 1 sends the bg3 screen (name, help) and, while an
; option's value is being redrawn, dma 2 sends its bg1 rows; the whole bg1 map
; every frame (the SNES config) and the bg3 map would not fit.
; The help and name texts come from the GBA (tools/gba_text_import.py,
; assets/text_gba/menu_text.en.txt); src/menu/menu_text.en.inc has short ones.

.if LANG_EN

.segment "menu_code"

CONFIG_ROWS             = 12
CONFIG_ROW_CMD          = 3
CONFIG_ROW_CTRL         = 9
CONFIG_ROW_BESTIARY     = 11
CONFIG_SHOWN            = 8             ; rows of 16 pixels shown
CONFIG_UNITS            = 15            ; rows of 16 pixels in the list
CONFIG_MAX_PX           = (CONFIG_UNITS - CONFIG_SHOWN) * 16
CONFIG_SCROLL_STEP      = 4             ; pixels per frame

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
        lda     #$ff
        sta     f:CONFIG_HELP_ROW
        sta     f:CONFIG_TITLE_ROW
        lda     #0
        sta     f:CONFIG_TOP
        sta     f:CONFIG_DIRTY_CNT
        jsr     ConfigShowRow
        lda     f:CONFIG_TOP
        asl
        asl
        asl
        asl
        sta     f:CONFIG_SCROLL_PX
        jsr     ConfigSetScroll
        jsr     ConfigUpdateCursor
        jsr     DrawConfigHelp
        jsr     ConfigTfr
        jsr     InitConfigHelpHDMA
        jsr     CreateCursorTask
        lda     #MENU_STATE::FADE_IN
        sta     zMenuState
        lda     #MENU_STATE::CONFIG_SELECT
        sta     zNextMenuState
        jmp     EnableInterrupts

; ------------------------------------------------------------------------------

; [ menu state $0e: config ]

ConfigSelectEN:
        jsr     ConfigScrollStep
        bcs     @Show                   ; scrolling
        lda     z4a
        bne     @Value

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
        sta     zNextMenuState
        stz     zMenuState              ; MENU_STATE::FADE_OUT
        rts
@NoB:   jsr     ConfigLeftRight
        bcs     @Show
        lda     zNewCtrlState_L
        bit     #JOY_A
        beq     @Show
        lda     z4e
        sta     z5f
        cmp     #CONFIG_ROW_BESTIARY
        bne     @Enter
        jmp     SelectConfigOptionBestiary
@Enter: jsr     PlaySelectSfx
        lda     #1
        sta     z4a
        bra     @Show

; values
@Value: lda     zNewCtrlState_H
        bit     #>JOY_B
        beq     @NoB2
        jsr     PlayCancelSfx
        stz     z4a
        bra     @Show
@NoB2:  jsr     ConfigLeftRight
        bcs     @Show
        lda     zNewCtrlState_L
        bit     #JOY_A
        beq     @Show
        lda     z4e
        sta     z5f
        cmp     #CONFIG_ROW_CMD
        bne     :+
        jsr     SelectConfigOption_03   ; shortcut: command arrange menu
        bra     @Left
:       cmp     #CONFIG_ROW_CTRL
        bne     @Back
        jsr     SelectConfigOption_08   ; multiple: controller menu
@Left:  lda     zMenuState
        bne     @Back
        rts                             ; to the other menu
@Back:  jsr     PlaySelectSfx
        stz     z4a
@Show:  jsr     ConfigUpdateCursor
        jsr     DrawConfigHelp
        jmp     ConfigTfr

; ------------------------------------------------------------------------------

; [ left or right: change the option's value ]

; carry set if it changed

ConfigLeftRight:
        lda     zRepCtrlState_H
        bit     #>(JOY_LEFT | JOY_RIGHT)
        beq     @No
        lda     z4e
        cmp     #CONFIG_ROW_BESTIARY
        beq     @No
        jsr     ConfigMarkRow
        clr_a
        lda     z4e
        asl
        tax
        jsr     (near ConfigChangeTbl,x)
        sec
        rts
@No:    clc
        rts

ConfigChangeTbl:
        .addr   ChangeConfigOption_00
        .addr   ChangeConfigOption_01
        .addr   ChangeConfigOption_02
        .addr   ChangeConfigOption_03
        .addr   ChangeConfigOption_04
        .addr   ChangeConfigOption_05
        .addr   ChangeConfigOption_06
        .addr   ChangeConfigOption_07
        .addr   ConfigChangeMagicOrder
        .addr   ChangeConfigOption_08
        .addr   ChangeConfigOptionAutoDash

ConfigChangeMagicOrder:
        jsr     PlayMoveSfx
        jmp     ChangeConfigOption_09

; ------------------------------------------------------------------------------

; [ scroll the list so that the option under the cursor is shown ]

ConfigShowRow:
        clr_a
        lda     z4e
        tax
        lda     f:ConfigRowUnit,x
        cmp     f:CONFIG_TOP
        bcs     :+
        sta     f:CONFIG_TOP            ; above the shown rows
        rts
:       clc
        adc     f:ConfigRowUnits,x
        sec
        sbc     #CONFIG_SHOWN           ; last row - 7
        bcc     @Done
        beq     @Done
        cmp     f:CONFIG_TOP
        bcc     @Done
        sta     f:CONFIG_TOP            ; below the shown rows
@Done:  rts

; ------------------------------------------------------------------------------

; [ move the list toward its scroll position ]

; carry set if it moved

ConfigScrollStep:
        lda     f:CONFIG_TOP
        asl
        asl
        asl
        asl
        sta     ze0
        lda     f:CONFIG_SCROLL_PX
        cmp     ze0
        beq     @Done
        bcc     @Down
        sec
        sbc     #CONFIG_SCROLL_STEP
        bra     @Set
@Down:  clc
        adc     #CONFIG_SCROLL_STEP
@Set:   sta     f:CONFIG_SCROLL_PX
        jsr     ConfigSetScroll
        sec
        rts
@Done:  clc
        rts

; ------------------------------------------------------------------------------

; [ bg1 vertical scroll from the list's scroll position ]

ConfigSetScroll:
        longa
        lda     f:CONFIG_SCROLL_PX
        and     #$00ff
        clc
        adc     #$fffb
        sta     zBG1VScroll
        shorta
        rts

; ------------------------------------------------------------------------------

; [ cursor position: the option's name or its value ]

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
        adc     #41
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
        lda     #8                      ; left of the option's name
        sta     z55
        rts
:       jsr     ConfigGetValue
        sta     ze0
        clr_a
        lda     z4e
        tax
        lda     f:ConfigValueNum,x
        beq     @Two
        lda     ze0                     ; numerals: column 14 + 2 * value
        asl
        bra     @Col
@Two:   lda     ze0                     ; two values: column 14 or 22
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

Tbl:    .addr   BattleMode, BattleSpeed, MsgSpeed, CmdSet, Gauge, Sound
        .addr   Cursor, Reequip, MagicOrder, Ctrl, AutoDash, None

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
Sound:
        lda     $1d4e
        and     #$20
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
Ctrl:
        lda     $1d54
        and     #$80
        bra     Bool
AutoDash:
        lda     f:SAVE_EX_FLAGS
        and     #SAVE_EX_FLAG_AUTODASH
        beq     :+
        lda     #0                      ; on
        rts
:       lda     #1                      ; off
        rts
None:
        lda     #0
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

; dma 1: bg3 screen a (option name, help text), every frame
; dma 2: the bg1 rows of a changed option, until the vwf has sent the tiles of
;        its new text and one frame more (vwf.asm keeps a tilemap waiting while
;        its tiles are queued)

ConfigTfr:
        jsr     InitDMA1BG3ScreenA
        lda     f:CONFIG_DIRTY_CNT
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
        beq     :+
        sta     f:CONFIG_TITLE_ROW
        jsr     DrawConfigTitle
:       lda     z4a
        beq     @Desc
        jsr     ConfigGetValue
        sta     ze2
        clr_a
        lda     z4e
        tax
        lda     f:ConfigValueMulti,x
        beq     :+
        lda     ze2
:       clc
        adc     f:ConfigValueGroup,x
        bra     @Group
@Desc:  lda     z4e                     ; help groups 0-11: the options
@Group: cmp     f:CONFIG_HELP_ROW
        beq     @Done
        sta     f:CONFIG_HELP_ROW
        jmp     DrawConfigHelpRow
@Done:  rts

; ------------------------------------------------------------------------------

; [ draw help text group a (three lines) ]

DrawConfigHelpRow:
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
@Line:  phy
        phx
        longa
        lda     f:ConfigHelpGroups,x
        jsr     DrawConfigFarText
        plx
        ply
        inx2
        dey
        bne     @Line
        rts

; [ draw the help window's lines blank (controller menu over it) ]

DrawConfigHelpBlank:
        longa
        lda     #.loword(ConfigHelpBlankText0)
        jsr     DrawConfigFarText
        longa
        lda     #.loword(ConfigHelpBlankText1)
        jsr     DrawConfigFarText
        longa
        lda     #.loword(ConfigHelpBlankText2)
        jmp     DrawConfigFarText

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

; [ hdma: bg3 vertical scroll, help text lines 12 pixels apart ]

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

; bg3 rows 22, 24, 26 at lines 182, 194, 206 (scroll -5 shows row n at 8n+5)
ConfigHelpHDMATbl:
        hdma_word 127, -5
        hdma_word 54, -5
        hdma_word 9, -6
        hdma_word 12, -2
        hdma_word 1, 2
        hdma_end

; ------------------------------------------------------------------------------

; the tables and texts are in another bank (bank $c3 is full)
.segment "bestiary_code"

; list position (rows of 16 pixels) and height of each option
ConfigRowUnit:
        .byte   0, 1, 2, 3, 4, 5, 6, 7, 8, 12, 13, 14
ConfigRowUnits:
        .byte   1, 1, 1, 1, 1, 1, 1, 1, 4, 1, 1, 1

; values drawn as numerals 1-6 (battle speed, message speed, magic order)
ConfigValueNum:
        .byte   0, 1, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0

; help text of the values: group (+ value if ConfigValueMulti)
ConfigValueGroup:
        .byte   12, 14, 15, 16, 18, 20, 22, 24, 8, 26, 28, 11
ConfigValueMulti:
        .byte   1, 0, 0, 1, 1, 1, 1, 1, 0, 1, 1, 0

; help text groups: 0-11 the options, 12-29 the values
ConfigHelpGroups:
        .repeat 12, i
        .addr   .ident(.sprintf("ConfigHelp%dText0", i))
        .addr   .ident(.sprintf("ConfigHelp%dText1", i))
        .addr   .ident(.sprintf("ConfigHelp%dText2", i))
        .endrep
        .repeat 18, i
        .addr   .ident(.sprintf("ConfigVHelp%dText0", i))
        .addr   .ident(.sprintf("ConfigVHelp%dText1", i))
        .addr   .ident(.sprintf("ConfigVHelp%dText2", i))
        .endrep

ConfigNameTextTbl:
        .repeat 12, i
        .addr   .ident(.sprintf("ConfigName%dText", i))
        .endrep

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
ConfigVHelp14Text0:     pos_text CONFIG_VHELP_14_0
ConfigVHelp14Text1:     pos_text CONFIG_VHELP_14_1
ConfigVHelp14Text2:     pos_text CONFIG_VHELP_14_2
ConfigVHelp15Text0:     pos_text CONFIG_VHELP_15_0
ConfigVHelp15Text1:     pos_text CONFIG_VHELP_15_1
ConfigVHelp15Text2:     pos_text CONFIG_VHELP_15_2
ConfigVHelp16Text0:     pos_text CONFIG_VHELP_16_0
ConfigVHelp16Text1:     pos_text CONFIG_VHELP_16_1
ConfigVHelp16Text2:     pos_text CONFIG_VHELP_16_2
ConfigVHelp17Text0:     pos_text CONFIG_VHELP_17_0
ConfigVHelp17Text1:     pos_text CONFIG_VHELP_17_1
ConfigVHelp17Text2:     pos_text CONFIG_VHELP_17_2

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

.segment "menu_code"

.endif
