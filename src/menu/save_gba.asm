; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: menu/save_gba.asm                                                    |
; |                                                                            |
; | description: title menu and save / load screens, GBA layout (english)     |
; +----------------------------------------------------------------------------+

; The GBA shows one file at a time, laid out like the main menu, with a column
; on the right: title, "File n / 3" and the A / B hints (or the question and
; Yes / No), the location, time / steps / gil. A star marks a file that has
; cleared the game. The SNES has no title screen menu, so the load menu starts
; with a small window: New Game, Load Game, Extra (as the GBA title screen).
;
; load screen modes (zLoadMode):
;   0 title menu          zTopSel: 0 New Game, 1 Load Game, 2 Extra
;   1 extra menu          zTopSel: 0 Bestiary, 1 Music Player
;   2 file (bestiary)     zTopSel: file 0-2
;   3 file (load game)    zTopSel: file 0-2
; the save screen shows files too (zTopSel: file 0-2)

.if LANG_EN

FILE_QUICK      = $7f9ef0               ; byte: FILE_QUICK_ON = redraw without
FILE_QUICK_ON   = $a5                   ; a fade (menu bank 7f ram)

FILE_KIND_SAVE          = 0             ; column kinds
FILE_KIND_LOAD          = 1
FILE_KIND_PICK          = 2
FILE_KIND_SAVE_CONFIRM  = 3
FILE_KIND_LOAD_CONFIRM  = 4

.segment "menu_code"

; ------------------------------------------------------------------------------

; [ save screen init ]

SaveInitEN:
        jsr     DisableInterrupts
        lda     f:FILE_QUICK
        cmp     #FILE_QUICK_ON
        beq     :+
        lda     rSelSaveSlot            ; the last file used
        jsr     SlotToFile
:       jsr     FileScreenSetup
        jsr     SlotValidity
        jsr     LoadCharPal             ; before the portraits' palettes
        jsr     LoadMiscMenuSpritePal
        lda     #FILE_KIND_SAVE
        jsr     DrawFileScreen
        lda     #MENU_STATE::SAVE_SELECT
        jmp     FileScreenShow

; ------------------------------------------------------------------------------

; [ load screen init ]

LoadInitEN:
        jsr     DisableInterrupts
        jsl     TitleChoice_ext         ; the title's pick (ex/title_menu_ex.asm)
        cmp     #1
        bne     :+
        jmp     TitleNewGame            ; New Game: at once
:       cmp     #5
        bne     :+
        lda     #1                      ; Music Player (from the Extra list)
        sta     zLoadMode
        jmp     MusicOpen
:       cmp     #2
        beq     :+
        cmp     #4
        bne     @NoPick
        lda     #2                      ; Bestiary: pick a file
        bra     :++
:       lda     #3                      ; Load Game: the files
:       sta     zLoadMode
        lda     $307ff0                 ; the last file saved
        jsr     SlotToFile
        bra     @Go
@NoPick:
        lda     zLoadMode               ; the Extra list (back from the music
        cmp     #1                      ; player): the title's instead
        bne     @Go
        lda     #2
        jsl     TitleBack_ext
        bcc     @Go
        lda     #MENU_STATE::TERMINATE
        sta     zMenuState
        rts
@Go:
        jsr     LoadExtraRestore        ; the bestiary changes these
        jsr     FileScreenSetup
        lda     #$02
        sta     z46
        jsr     SlotValidity
        lda     zLoadMode
        cmp     #2
        bcs     @File
        jsr     DrawTitleMenu
        jsr     LoadCharPal
        jsr     LoadMiscMenuSpritePal
        ldy     #near LoadExtraCursorProp
        jsr     LoadCursor
        jsr     InitGameLoadCursor
        jsr     CreateCursorTask
        jsr     TitleCursor
        bra     @Show
@File:  jsr     LoadCharPal             ; before the portraits' palettes
        jsr     LoadMiscMenuSpritePal
        lda     zLoadMode
        cmp     #2                      ; mode 2: pick, 3: load
        beq     :+
        lda     #FILE_KIND_LOAD
        bra     :++
:       lda     #FILE_KIND_PICK
:       jsr     DrawFileScreen
@Show:  lda     #MENU_STATE::LOAD_SELECT
        jmp     FileScreenShow

; ------------------------------------------------------------------------------

; [ show the screen: fade in, or at once after changing the file or mode ]

;    a = the next menu state

FileScreenShow:
        pha
        lda     f:FILE_QUICK
        cmp     #FILE_QUICK_ON
        bne     @Fade
        clr_a
        sta     f:FILE_QUICK
        pla
        sta     zMenuState
        jsr     EnableInterrupts        ; brightness 1: a fade follows
        lda     #$0f                    ; usually; none here
        sta     zScreenBrightness
        rts
@Fade:  pla
        sta     zNextMenuState
        lda     #MENU_STATE::SAVE_FADE_IN
        sta     zMenuState
        jmp     EnableInterrupts

; [ redraw the screen (a = its init state) ]

FileRedraw:
        sta     zMenuState
        lda     #FILE_QUICK_ON
        sta     f:FILE_QUICK
        rts

; [ zTopSel = file of slot a (1-3; anything else: file 1) ]

SlotToFile:
        dec
        cmp     #3
        bcc     :+
        clr_a
:       sta     zTopSel
        rts

; ------------------------------------------------------------------------------

; [ screen setup: as the main menu's ]

FileScreenSetup:
        lda     #BIT_0 | BIT_1 | BIT_5 | BIT_6 | BIT_7
        trb     zEnableHDMA
        jsr     DisableDMA2
        jsr     DisableWindow2PosHDMA
        lda     #BIT_2                  ; window 1 position hdma
        tsb     zEnableHDMA
        jsr     ClearBGScroll
        ldy     zZero
        sty     zBG1HScroll
        sty     zBG2HScroll
        sty     zBG3HScroll
        ldy     #2
        sty     zBG1VScroll
        lda     #$03
        sta     hBG1SC
        lda     #$43
        sta     hBG3SC
        jmp     LoadGrayCharPal

; ------------------------------------------------------------------------------

; [ check the three files: z91, z93, z95 = checksum, 0 invalid ]

SlotValidity:
        jsr     PushSRAM
        lda     #1
@Slot:  sta     zSelSaveSlot
        jsr     LoadSaveSlot
        jsr     CalcSaveSlotChecksum
        jsr     CheckSaveSlotChecksum
        lda     zSelSaveSlot
        dec
        asl
        longa
        and     #$00ff
        tax
        shorta
        sty     z91,x
        lda     zSelSaveSlot
        inc
        cmp     #4
        bne     @Slot
        jmp     PopSRAM

; [ checksum of file zTopSel: z flag set if invalid ]

FileValid:
        clr_a
        lda     zTopSel
        asl
        tax
        ldy     z91,x
        rts

; ------------------------------------------------------------------------------

; [ clear the screen buffers ]

FileClear:
        jsr     ClearBG2ScreenA
        jsr     ClearBG2ScreenB
        jsr     ClearBG1ScreenA
        jsr     ClearBG1ScreenB
        jsr     ClearBG3ScreenA
        jsr     ClearBG3ScreenB
        jmp     ClearBG3ScreenC

; ------------------------------------------------------------------------------

; [ draw the file screen of file zTopSel (screen off) ]

;    a = column kind (save, load, pick)
; $1600 is the current game before and after (the backup stays for SaveGame)

DrawFileScreen:
        pha
        jsr     PushSRAM
        jsr     FileClear
        lda     zTopSel
        inc
        sta     zSelSaveSlot
        jsr     FileValid
        beq     @Empty
        lda     zSelSaveSlot
        jsr     LoadSaveSlot
        jsr     InitCharProp
        jsr     _c36989
        jsr     FileWindows
        jsr     FileParty
        jsl     InitFileBG3VScrollHDMA_ext
        bra     @Column
@Empty: jsr     FileWindows
        jsl     InitFileBG3VScrollHDMA_ext
        jsl     FileEmptyText_ext
@Column:
        pla
        jsl     FileColumnText_ext
        jsr     FileTransfer
        jsr     PopSRAM
        jmp     InitCharProp

; [ draw the confirm screen: $1600 holds the file (screen off) ]

;    a = column kind

DrawFileConfirm:
        pha
        jsr     FileClear
        lda     zSelSaveSlot
        jsr     SlotToFile
        pla
        pha
        jsr     FileWindowsKind
        jsr     FileParty
        pla
        jsl     FileColumnText_ext
        jmp     FileTransfer

; ------------------------------------------------------------------------------

; [ windows ]

FileWindows:
        clr_a                           ; select kinds
FileWindowsKind:
        pha
        jsr     InitFontColor
        jsr     LoadWindowGfx
        clr_a
        jsl     InitGradientHDMA
        ldy     #near MainMenuCharWindow
        jsr     DrawWindow
        pla
        cmp     #FILE_KIND_SAVE_CONFIRM
        bcs     @Confirm
        ldy     #near FileTitleWindow
        jsr     DrawWindow
        ldy     #near FileChoiceWindow
        jsr     DrawWindow
        bra     @Rest
@Confirm:
        ldy     #near MainMenuOptionsWindow
        jsr     DrawWindow
@Rest:  ldy     #near MainMenuTimeWindow
        jsr     DrawWindow
        ldy     #near MainMenuStepsWindow
        jmp     DrawWindow

; [ party, time, steps, gil and location of the file in $1600 ]

FileParty:
        jsr     LoadPortraitGfx
        jsr     LoadPortraitPal
        jsr     _c33193
        jsr     DrawGilStepsText        ; its ':' first: the time over it
        jmp     _c33295

FileTransfer:
        jsr     TfrBG2ScreenAB
        jsr     TfrBG1ScreenAB
        jsr     TfrBG3ScreenAB
        jmp     TfrBG3ScreenCD

; ------------------------------------------------------------------------------

; [ title menu / extra menu (screen off) ]

DrawTitleMenu:
        jsr     FileClear
        jsr     InitFontColor
        jsr     LoadWindowGfx
        clr_a
        jsl     InitGradientHDMA
        ldy     #near TitleMenuWindow
        jsr     DrawWindow
        lda     zLoadMode
        beq     :+
        jsr     MusicUnlocked
        lda     #1
        bcc     :+
        inc                             ; with the music player
:       jsl     TitleMenuText_ext
        jmp     FileTransfer

; [ the title menu cursor ]

TitleCursor:
        lda     #88
        sta     z55
        stz     z56
        lda     zTopSel
        asl4
        clc
        adc     #83                     ; text rows 11, 13, 15
        sta     z57
        stz     z58
        rts

; ------------------------------------------------------------------------------

; [ up/left, down/right: previous / next file; carry set if it changed ]

;    a = the screen's init state

FileKeys:
        pha
        lda     zNewCtrlState_H
        bit     #>(JOY_UP | JOY_LEFT)
        bne     @Prev
        bit     #>(JOY_DOWN | JOY_RIGHT)
        bne     @Next
        pla
        clc
        rts
@Prev:  lda     zTopSel
        dec
        bpl     @Set
        lda     #2
        bra     @Set
@Next:  lda     zTopSel
        inc
        cmp     #3
        bcc     @Set
        clr_a
@Set:   sta     zTopSel
        jsr     PlayMoveSfx
        pla
        jsr     FileRedraw
        sec
        rts

; ------------------------------------------------------------------------------

; [ menu state $14: save select ]

SaveSelectEN:
        lda     #MENU_STATE::SAVE_INIT
        jsr     FileKeys
        bcs     @Done
        lda     zNewCtrlState_H
        bit     #>JOY_B
        beq     @NotBack
        jsr     PlayCancelSfx
        lda     z9f
        sta     zNextMenuState
        lda     #MENU_STATE::SAVE_FADE_OUT
        sta     zMenuState
@Done:  rts
@NotBack:
        lda     zNewCtrlState_L
        bit     #JOY_A
        beq     @Done
        lda     zTopSel
        inc
        sta     zSelSaveSlot
        jsr     FileValid
        bne     @Confirm
        lda     zSelSaveSlot            ; empty: save at once
        sta     rSaveSlotToLoad
        jsr     PlaySuccessSfx
        jsr     SaveGame
        lda     zPrevMenuState
        sta     zNextMenuState
        lda     #MENU_STATE::SAVE_FADE_OUT
        sta     zMenuState
        rts
@Confirm:
        jsr     PlaySelectSfx
        jsr     PushSRAM
        lda     zSelSaveSlot
        jsr     LoadSaveSlot
        jsr     InitCharProp
        jsr     _c36989
        lda     #MENU_STATE::SAVE_CONFIRM_INIT
        sta     zNextMenuState
        lda     #MENU_STATE::SAVE_FADE_OUT
        sta     zMenuState
        rts

; ------------------------------------------------------------------------------

; [ menu state $21: load select ]

LoadSelectEN:
        lda     zLoadMode
        cmp     #2
        bcc     TitleSelect
        lda     #MENU_STATE::LOAD_INIT
        jsr     FileKeys
        bcs     FileDone
        lda     zNewCtrlState_H
        bit     #>JOY_B
        beq     @NotBack
        lda     zLoadMode               ; the files (3: Load Game, 2: Bestiary),
        cmp     #3                      ; opened by the title: back to the
        beq     :+                      ; title's main list / Extra list
        lda     #1
        bra     :++
:       lda     #0
:       jsl     TitleBack_ext
        bcc     :+
        jmp     TitleLeave
:       jsr     PlayCancelSfx
        lda     zLoadMode               ; 3: back on Load Game
        sec                             ; 2: back on Bestiary
        sbc     #2
        sta     zTopSel
        eor     #1                      ; mode 3 -> 0, mode 2 -> 1
        sta     zLoadMode
        lda     #MENU_STATE::LOAD_INIT
        jmp     FileRedraw
@NotBack:
        lda     zNewCtrlState_L
        bit     #JOY_A
        beq     FileDone
        jsr     FileValid
        beq     FileInvalid
        jsr     PlaySelectSfx
        lda     zTopSel
        inc
        sta     zSelSaveSlot
        lda     zLoadMode
        cmp     #2
        beq     @Pick
        jsr     PushSRAM
        lda     zSelSaveSlot
        sta     rSelSaveSlot
        jsr     LoadSaveSlot
        jsr     InitCharProp
        jsr     _c36989
        jsr     PopTimers
        lda     #MENU_STATE::LOAD_CONFIRM_INIT
        bra     @Go
@Pick:  lda     zSelSaveSlot
        jsr     LoadBestiaryOfs
        jsr     BestReset               ; open the list at its first entry
        lda     #MENU_STATE::BESTIARY_INIT
@Go:    sta     zNextMenuState
        lda     #MENU_STATE::SAVE_FADE_OUT
        sta     zMenuState
FileDone:
        rts
FileInvalid:
        jsr     PlayInvalidSfx
        jmp     CreateMosaicTask

; title menu and extra menu
TitleSelect:
        clr_a                           ; entries - 1
        lda     zLoadMode
        beq     @Three
        jsr     MusicUnlocked
        lda     #0
        rol
        bra     :+
@Three: lda     #2
:       sta     ze0
        lda     zNewCtrlState_H
        bit     #>JOY_UP
        beq     @Down
        lda     zTopSel
        dec
        bpl     @Move
        lda     ze0
        bra     @Move
@Down:  bit     #>JOY_DOWN
        beq     @Place
        lda     ze0
        cmp     zTopSel
        beq     @Wrap
        lda     zTopSel
        inc
        bra     @Move
@Wrap:  clr_a
@Move:  sta     zTopSel
        jsr     PlayMoveSfx
@Place: jsr     TitleCursor
        lda     zNewCtrlState_H
        bit     #>JOY_B
        beq     @NotBack
        lda     zLoadMode
        beq     FileDone
        lda     #1                      ; the Extra list, opened by the title:
        jsl     TitleBack_ext           ; back to the title
        bcc     :+
        jmp     TitleLeave
:
        jsr     PlayCancelSfx
        stz     zLoadMode
        lda     #2                      ; back on Extra
        bra     @Redraw
@NotBack:
        lda     zNewCtrlState_L
        bit     #JOY_A
        beq     FileDone
        lda     zLoadMode
        bne     @Extra
        lda     zTopSel
        beq     @NewGame
        cmp     #1
        beq     @LoadGame
        jsr     PlaySelectSfx
        lda     #1
        sta     zLoadMode
        clr_a
        bra     @Redraw
@LoadGame:
        jsr     PlaySelectSfx
        lda     #3
        sta     zLoadMode
        lda     $307ff0                 ; the last file saved
        jsr     SlotToFile
        bra     @Again
@NewGame:
        jsr     PlaySelectSfx
        jsr     ResetGameTime
        lda     #1
        sta     rSelSaveSlot
        stz     rSaveSlotToLoad
        stz     r0205
        lda     #MENU_STATE::TERMINATE
        sta     zNextMenuState
        lda     #MENU_STATE::SAVE_FADE_OUT
        sta     zMenuState
        rts
@Extra: lda     zTopSel
        beq     @Bestiary
        jmp     MusicOpen               ; music.asm
@Bestiary:
        ldy     z91                     ; any saved file?
        bne     @Pick
        ldy     z93
        bne     @Pick
        ldy     z95
        bne     @Pick
        jmp     FileInvalid
@Pick:  jsr     PlaySelectSfx
        lda     #2
        sta     zLoadMode
        lda     $307ff0
        jsr     SlotToFile
        bra     @Again
@Redraw:
        sta     zTopSel
@Again: lda     #MENU_STATE::LOAD_INIT
        jmp     FileRedraw

; ------------------------------------------------------------------------------

; [ the title's New Game (as TitleSelect's) / back to the title ]

TitleNewGame:
        jsr     ResetGameTime
        lda     #1
        sta     rSelSaveSlot
        stz     rSaveSlotToLoad
        stz     r0205
        lda     #MENU_STATE::TERMINATE
        sta     zMenuState
        rts

TitleLeave:
        jsr     PlayCancelSfx
        lda     #MENU_STATE::TERMINATE
        sta     zNextMenuState
        lda     #MENU_STATE::SAVE_FADE_OUT
        sta     zMenuState
        rts

FileTitleWindow:                        window_pos BG2A, {20, 1}, {9, 2}
FileChoiceWindow:                       window_pos BG2A, {20, 5}, {9, 9}
TitleMenuWindow:                        window_pos BG2A, {10, 9}, {10, 7}

; ==============================================================================

.segment "bestiary_code"

; [ draw the texts of the right column ]

;    a = column kind, zSelSaveSlot = file (1-3)

        .a8
        .i16
.proc FileColumnText_ext
        php
        sta     z:ze0
        cmp     #FILE_KIND_SAVE_CONFIRM
        bcs     Confirm
        asl
        longa
        and     #$00ff
        tax
        lda     f:FileTitleTbl,x
        tax
        shorta
        lda     #BG3_TEXT_COLOR::TEAL
        sta     z:zTextColor
        jsr     FileText
        lda     #BG3_TEXT_COLOR::DEFAULT
        sta     z:zTextColor
        ldx     #.loword(FileLabelText)
        jsr     FileText
        ldx     #.loword(FileNumTbl)
        jsr     FileNumber
        lda     #BUTTONS::FILE        ; ff6 advance: the buttons (button_gba.asm)
        jsl     ButtonMarks_ext
        ldx     #.loword(FileConfirmAText)
        jsr     FileText
        ldx     #.loword(FileBackText)
        jsr     FileText
        jsr     FileCleared
        bcc     Done
        longa
        lda     #BG3_TEXT_COLOR::DEFAULT << 8 | STAR_ICON_TILE
        sta     f:$7e0000 | .loword(BG_SCREEN::BG3A + 25 * 2 + 7 * 64)
        shorta
        bra     Done
Confirm:
        lda     #BG3_TEXT_COLOR::DEFAULT
        sta     z:zTextColor
        ldx     #.loword(FileLabel2Text)
        jsr     FileText
        ldx     #.loword(FileNum2Tbl)
        jsr     FileNumber
        lda     z:ze0
        cmp     #FILE_KIND_SAVE_CONFIRM
        bne     :+
        ldx     #.loword(FileSaveMsg1Text)
        jsr     FileText
        ldx     #.loword(FileSaveMsg2Text)
        bra     :++
:       ldx     #.loword(FileLoadMsgText)
:       jsr     FileText
        ldx     #.loword(FileYesText)
        jsr     FileText
        ldx     #.loword(FileNoText)
        jsr     FileText
        jsr     FileCleared
        bcc     Done
        longa
        lda     #BG3_TEXT_COLOR::DEFAULT << 8 | STAR_ICON_TILE
        sta     f:$7e0000 | .loword(BG_SCREEN::BG3A + 25 * 2 + 1 * 64)
        shorta
Done:   plp
        rtl
.endproc

; [ "n / 3" from the table at x ]

        .a8
        .i16
.proc FileNumber
        longa
        txa
        sta     z:ze2
        lda     z:zSelSaveSlot
        dec
        and     #$0003
        asl
        clc
        adc     z:ze2
        tax
        lda     f:$10000 * ^FileNumber,x
        tax
        shorta
        jsr     FileText
        rts
.endproc

; [ carry set: the file shown has cleared the game ]

        .a8
        .i16
.proc FileCleared
        longa
        lda     z:zSelSaveSlot
        dec
        asl
        and     #$0006
        tax
        shorta
        ldy     z:z91,x                 ; saved file?
        beq     No
        longa
        txa
        lsr
        inc
        xba                             ; slot * $400 (SAVE_EX_SIZE)
        asl
        asl
        tax
        lda     f:SAVE_EX_MAGIC,x
        cmp     #SAVE_EX_MAGIC_VALUE
        bne     NoLong
        lda     f:SAVE_EX_FLAGS,x
        and     #SAVE_EX_FLAG_CLEARED
        beq     NoLong
        shorta
        sec
        rts
NoLong: shorta
No:     clc
        rts
.endproc

; [ "EMPTY" in the party window ]

        .a8
        .i16
.proc FileEmptyText_ext
        php
        lda     #BG1_TEXT_COLOR::DEFAULT
        sta     z:zTextColor
        ldx     #.loword(FileEmptyText)
        jsr     FileText
        plp
        rtl
.endproc

; [ title menu texts ]

;    a = 0 title menu, 1 extra menu, 2 extra menu with the music player

        .a8
        .i16
.proc TitleMenuText_ext
        php
        pha
        lda     #BG1_TEXT_COLOR::DEFAULT
        sta     z:zTextColor
        pla
        bne     Extra
        ldx     #.loword(TitleNewText)
        jsr     FileText
        ldx     #.loword(TitleLoadText)
        jsr     FileText
        ldx     #.loword(TitleExtraText)
        jsr     FileText
        bra     Done
Extra:  pha
        ldx     #.loword(TitleBestiaryText)
        jsr     FileText
        pla
        cmp     #2
        bne     Done
        ldx     #.loword(TitleMusicText)
        jsr     FileText
Done:   plp
        rtl
.endproc

; [ draw the positioned text at x (this bank) ]

        .a8
        .i16
.proc FileText
        longa
        txa
        sta     z:ze7
        shorta
        lda     #^FileText
        sta     z:ze9
        jsl     VwfDrawPos_ext
        rts
.endproc

; ------------------------------------------------------------------------------

FileTitleTbl:   .addr   FileSaveTitleText, FileLoadTitleText, FilePickTitleText
FileNumTbl:     .addr   FileNum1Text, FileNum2Text, FileNum3Text
FileNum2Tbl:    .addr   FileTop1Text, FileTop2Text, FileTop3Text

FileSaveTitleText:      pos_text FILE_SAVE_TITLE
FileLoadTitleText:      pos_text FILE_LOAD_TITLE
FilePickTitleText:      pos_text FILE_PICK_TITLE
FileLabelText:          pos_text FILE_LABEL
FileLabel2Text:         pos_text FILE_LABEL_TOP
FileNum1Text:           pos_text FILE_NUM_1
FileNum2Text:           pos_text FILE_NUM_2
FileNum3Text:           pos_text FILE_NUM_3
FileTop1Text:           pos_text FILE_TOP_1
FileTop2Text:           pos_text FILE_TOP_2
FileTop3Text:           pos_text FILE_TOP_3
FileConfirmAText:       pos_text FILE_CONFIRM_A
FileBackText:           pos_text FILE_BACK_B
FileSaveMsg1Text:       pos_text FILE_SAVE_MSG_1
FileSaveMsg2Text:       pos_text FILE_SAVE_MSG_2
FileLoadMsgText:        pos_text FILE_LOAD_MSG
FileYesText:            pos_text FILE_YES
FileNoText:             pos_text FILE_NO
FileEmptyText:          pos_text FILE_EMPTY
TitleNewText:           pos_text TITLE_MENU_NEW
TitleLoadText:          pos_text TITLE_MENU_LOAD
TitleExtraText:         pos_text TITLE_MENU_EXTRA
TitleBestiaryText:      pos_text TITLE_MENU_BESTIARY
TitleMusicText:         pos_text TITLE_MENU_MUSIC

        .a8                             ; the menu code's modes
        .i16
.segment "menu_code"

.endif  ; LANG_EN
