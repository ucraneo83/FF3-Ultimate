; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: menu/bestiary.asm                                                    |
; |                                                                            |
; | description: bestiary (config menu): monster list and detail pages         |
; +----------------------------------------------------------------------------+

; It opens from the config menu (live kill counts) or from the load screen's
; Extra choice (the counts of a chosen save slot, read from its SAVE_EX
; copy without loading the game).
;
; The menu states (bank $c3) handle the input; the drawing code and the data
; are in their own bank (segment bestiary_code), called with jsl.
;
; List: 9 monsters per page in Advance's order (assets/data/battle_ex/
; bestiary.bin), with the number slain (BESTIARY_KILLS, counted in
; ex/cactuar_ex.asm).  Up/down move the cursor, L/R and left/right turn the
; page, A opens a monster slain at least once, B returns to the config menu.
; Detail: 4 pages (picture; stats, steal and drops; elements; type and
; status immunity).  A turns the page, L/R and left/right go to the
; previous/next slain monster, B returns to the list.  The picture page is
; drawn by BestiaryInit after a fade out (its graphics need the screen off),
; and leaving it fades too (BestiaryInit restores the palettes and the
; window gradient it changes).

.if LANG_EN

.include "src/text/monster_name.inc"
.include "src/text/item_name.inc"
.include "src/text/status_name.inc"
.import MonsterProp, MonsterItems

BEST_ROWS = 9
BEST_PAGES = (BESTIARY_COUNT + BEST_ROWS - 1) / BEST_ROWS
BEST_DETAIL_PAGES = 4
BEST_KILLS_MAX = 999                    ; Advance shows up to 999

; menu variables while the bestiary is open
zBestPage := z64                        ; list page (0 to BEST_PAGES - 1)
zBestMode := z65                        ; 0: list, 1-4: detail page
; z4e: cursor row

; scratch (menu temporaries $e0-$fd, only used inside one call)
zBEntry := $e0                          ; +entry (0-based)
zBId := $e2                             ; +monster id
zBKills := $e4                          ; +number slain
zBZero := $e6                           ; numbers: $80 = leading zeros
zBPtr := ze7                            ; ++source text ($e7-$e9)
zBNum := $ea                            ; +number to draw
zBDest := $ec                           ; +destination (bg1 buffer)
zBSkip := $ee                           ; digits not drawn
zBLead := $ef                           ; $80 once a digit is drawn
zBLen := $f0                            ; +maximum text length
zBTmp := $f2                            ; +
zBTmp2 := $f4                           ; +
zBRowAddr := $f6                        ; +current line (bg1 buffer)
zBRows := $f8                           ; list rows drawn
zBCol := $f9                            ; text column (0 or 1)
zBBits := $fa                           ; element or item bits
zBDir := $fb                            ; 0: next, $ff: previous
zBDrawn := $fb                          ; two-column lists: entries drawn
zBProp := $fc                           ; +offset in MonsterProp (id * 32)
zBShowCursor := $ff                     ; $80: detail page shows the cursor

MONSTER_PROP_SIZE = 32

; monster properties used here (src/data/monster_prop.mac)
.scope BEST_PROP
        ATTACK = 1
        EVADE = 3
        MBLOCK = 4
        DEFENSE = 5
        MAG_DEF = 6
        MAG_PWR = 7
        HP = 8
        MP = 10
        EXP = 12
        GIL = 14
        LEVEL = 16
        FLAGS = 18
        IMMUNE1 = 20
        ELEM_ABSORB = 23
        ELEM_NULL = 24
        ELEM_WEAK = 25
.endscope

; ==============================================================================

.segment "menu_code"

; ------------------------------------------------------------------------------

; [ menu state $7b: bestiary (init) ]

        array_label MENU_STATE, MENU_STATE::BESTIARY_INIT
BestiaryInit:
        jsr     DisableInterrupts
        lda     #BIT_7                  ; config help hdma off (ch7)
        trb     zEnableHDMA
        jsl     VwfInvalidate_ext       ; the picture uses the text tiles' vram
        lda     #1                      ; text in the GBA font (vwf.asm)
        sta     f:$7f0000+VWF_BEST
        lda     zBestMode               ; the picture page: its tiles are bg1
        cmp     #1                      ; $1a0-$27f, the text only gets $08-$7f
        beq     :+
        lda     #0
:       sta     f:$7f0000+VWF_LIM
        lda     #0
        sta     f:$7f0000+VWF_LIM+1
        ldy     zBKillOfs
        beq     @Config
        jsr     BestFromLoad            ; set up what the config menu sets up
@Config:
        jsr     DisableWindow2PosHDMA   ; the config menu's text mask
        lda     #$06                    ; no cursor (the tasks were reset)
        trb     z46
        jsr     LoadFontPal             ; palettes 2-4: the picture page's bg
        jsr     BestNormalHDMA          ; window gradient (off on the picture)
        ldy     #$fffb
        sty     zBG1VScroll
        ldy     zZero
        sty     zBG1HScroll
        jsr     ClearBG2ScreenA
        lda     zBestMode
        bpl     @Bestiary
        jmp     MusicInitScreen         ; music.asm
@Bestiary:
        ldy     #near BestHeaderWindow
        jsr     DrawWindow
        ldy     #near BestMainWindow
        jsr     DrawWindow
        jsr     TfrBG2ScreenAB
        jsr     ClearBG1ScreenB
        jsr     ClearBG3ScreenA
        jsr     ClearBG3ScreenB
        jsr     TfrBG3ScreenAB
        lda     zBestMode
        beq     @List
        jsr     BestShowDetail          ; picture page: loads the graphics
        jsr     TfrBG2ScreenAB          ; its battle background is on bg2
        bra     @Show
@List:  jsr     BestShowList
        jsr     BestCursorOn
@Show:  jsr     TfrBG1ScreenAB
        lda     #MENU_STATE::FADE_IN
        sta     zMenuState
        lda     #MENU_STATE::BESTIARY_SELECT
        sta     zNextMenuState
        jmp     EnableInterrupts

; ------------------------------------------------------------------------------

; [ menu state $7c: bestiary ]

        array_label MENU_STATE, MENU_STATE::BESTIARY_SELECT
BestiarySelect:
        jsr     InitDMA1BG1ScreenAB
        lda     zBestMode
        beq     :+
        bpl     @Detail
        jmp     MusicInput              ; music.asm
@Detail:
        jmp     BestDetailInput

; list: B returns to the config menu or the load screen
:       lda     zNewCtrlState_H
        bit     #>JOY_B
        beq     :+
        jsr     PlayCancelSfx
        lda     #MENU_STATE::CONFIG_INIT
        ldy     zBKillOfs
        beq     @Leave
        lda     #MENU_STATE::LOAD_INIT
@Leave: sta     zNextMenuState
        stz     zMenuState              ; MENU_STATE::FADE_OUT
        rts

; L/R or left/right: previous/next page
:       lda     zRepCtrlState_L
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
        jsr     BestPrevPage
        lda     z54
        dec
        sta     z4e
        bra     @Cursor
@Down:  bit     #>JOY_DOWN
        beq     @Move
        lda     z54
        dec
        cmp     z4e
        bne     @Move
        jsr     BestNextPage
        stz     z4e
        bra     @Cursor
@Prev:  jsr     BestPrevPage
        bra     @Cursor
@Next:  jsr     BestNextPage
        bra     @Cursor
@Move:  jsr     MoveCursor
@Cursor:
        ldy     #near BestCursorPos
        jsr     UpdateCursorPos

; A: detail pages (monsters slain at least once)
        lda     zNewCtrlState_L
        bit     #JOY_A
        beq     @Done
        jsl     BestEntrySlain_ext
        bcc     @Invalid
        jsr     PlaySelectSfx
        lda     #1
        sta     zBestMode
        lda     #$06                    ; hide the cursor
        trb     z46
        jmp     BestFadeDetail
@Invalid:
        jmp     PlayInvalidSfx
@Done:  rts

; ------------------------------------------------------------------------------

; [ bestiary detail pages: input ]

BestDetailInput:
        lda     zNewCtrlState_H
        bit     #>JOY_B
        beq     :+
        jsr     PlayCancelSfx
        lda     zBestMode
        cmp     #1
        bne     @ToList
        stz     zBestMode               ; leave the picture page with a fade
        jmp     BestFadeDetail
@ToList:
        jsr     BestShowList
        jmp     BestCursorOn

; A: next page
:       lda     zNewCtrlState_L
        bit     #JOY_A
        beq     :+
        jsr     PlayMoveSfx
        lda     zBestMode
        inc
        cmp     #BEST_DETAIL_PAGES + 1
        bne     @SetPage
        lda     #1
        sta     zBestMode
        bra     BestFadeDetail
@SetPage:
        sta     zBestMode
        cmp     #2                      ; leave the picture page with a fade
        bne     @Show
        jmp     BestFadeDetail
@Show:  jmp     BestShowDetail

; L/R or left/right: previous/next slain monster
:       lda     zRepCtrlState_L
        and     #JOY_L
        bne     @Prev
        lda     zRepCtrlState_L
        and     #JOY_R
        bne     @Next
        lda     zRepCtrlState_H
        bit     #>JOY_LEFT
        bne     @Prev
        bit     #>JOY_RIGHT
        beq     @Done
@Next:  clc
        bra     @Step
@Prev:  sec
@Step:  jsl     BestStepSlain_ext
        bcc     @Done
        jsr     PlayMoveSfx
        lda     zBestMode
        cmp     #1
        beq     BestFadeDetail
        bra     BestShowDetail
@Done:  rts

; ------------------------------------------------------------------------------

; [ draw the list page and place the cursor ]

BestShowList:
        stz     zBestMode
        jsr     ClearBG1ScreenA
        jsl     BestDrawList_ext        ; A: rows on this page
        pha
        lda     z4e
        pha
        ldy     #near BestCursorProp
        jsr     LoadCursor
        pla
        sta     z4e
        pla
        sta     z54
        cmp     z4e                     ; keep the cursor on the page
        beq     :+
        bcs     :++
:       dec
        sta     z4e
:       ldy     #near BestCursorPos
        jmp     UpdateCursorPos

; ------------------------------------------------------------------------------

; [ draw the current detail page ]

BestShowDetail:
        jsr     ClearBG1ScreenA
        jsl     BestDrawDetail_ext      ; carry set: the cursor points at a part
        bcs     BestCursorOn
        lda     #$06                    ; hide the cursor (ends its task)
        trb     z46
        rts

; ------------------------------------------------------------------------------

; [ show the cursor ]

; The cursor task ends itself when the cursor is hidden, so it is only
; created when the cursor is off.

BestCursorOn:
        lda     z46
        and     #$06
        bne     :+
        lda     #$06                    ; cursor 1 is active
        tsb     z46
        jmp     CreateCursorTask
:       rts

; ------------------------------------------------------------------------------

; [ fade out, then BestiaryInit draws the page (zBestMode) ]

BestFadeDetail:
        lda     #MENU_STATE::BESTIARY_INIT
        sta     zNextMenuState
        stz     zMenuState              ; MENU_STATE::FADE_OUT
        rts

; ------------------------------------------------------------------------------

; [ previous/next list page ]

BestPrevPage:
        jsr     PlayMoveSfx
        lda     zBestPage
        bne     :+
        lda     #BEST_PAGES
:       dec
        sta     zBestPage
        jmp     BestShowList

BestNextPage:
        jsr     PlayMoveSfx
        lda     zBestPage
        inc
        cmp     #BEST_PAGES
        bne     :+
        clr_a
:       sta     zBestPage
        jmp     BestShowList

; ------------------------------------------------------------------------------

; [ config menu: open the bestiary ]

SelectConfigOptionBestiary:
        jsr     PlaySelectSfx
        ldy     zZero
        sty     zBKillOfs               ; the live kill counts
        stz     zBestMode               ; open the list on its first page
        stz     zBestPage
        stz     z4e
        lda     z5f                     ; come back to config page 2
        ora     #$80
        sta     z5f
        lda     #MENU_STATE::BESTIARY_INIT
        sta     zNextMenuState
        stz     zMenuState              ; MENU_STATE::FADE_OUT
        rts

; ------------------------------------------------------------------------------

; [ window gradient of the config menu (bg2 color math) ]

BestNormalHDMA:
        ldx     #.loword(MenuAddSubHDMATbl_00)
        stx     hDMA4::ADDR
        lda     #^MenuAddSubHDMATbl_00
        sta     hDMA4::ADDR_B
        rts

; ------------------------------------------------------------------------------

BestCursorProp:
        cursor_prop {0, 0}, {1, BEST_ROWS}, NO_XY_WRAP

BestCursorPos:
        .repeat BEST_ROWS, i
        cursor_pos {16, 57 + i * 16}
        .endrep

BestHeaderWindow:                       window_pos BG2A, {1, 1}, {28, 2}
BestMainWindow:                         window_pos BG2A, {1, 5}, {28, 20}

; ------------------------------------------------------------------------------

; [ the screen setup the config menu already has (opened from the load screen) ]

BestFromLoad:
        lda     #BIT_0 | BIT_1 | BIT_5 | BIT_6 | BIT_7
        trb     zEnableHDMA             ; the load screen's scroll tables
        lda     #0
        jsl     InitGradientHDMA        ; field menu window gradient
        lda     #$02
        sta     hBG1SC
        ldy     zZero
        sty     zBG2VScroll
        ldy     #$fffb
        sty     zBG3VScroll
        rts

; [ load screen init: undo what the bestiary changes ]

LoadExtraRestore:
        lda     #$03
        sta     hBG1SC
        ldy     zZero
        sty     zBG2VScroll
        sty     zBG3VScroll
        rts

; ------------------------------------------------------------------------------

; [ load screen title box: "New Game  Extra", extra menu or file prompt ]

LoadDrawTop:
        lda     #BG3_TEXT_COLOR::DEFAULT
        sta     zTextColor
        lda     zLoadMode
        beq     @Normal
        cmp     #1
        beq     @Menu
        ldy     #near LoadPickText
        jmp     DrawPosKana
@Normal:
        ldy     #near LoadTopText
        jmp     DrawPosKana
@Menu:  ldy     #near LoadExtraText
        jsr     DrawPosKana
        jsr     MusicUnlocked
        bcs     :+
        rts
:       ldy     #near LoadMusicText
        jmp     DrawPosKana

; ------------------------------------------------------------------------------

; [ cursor on a title box choice (modes 0 and 1) ]

LoadTopCursor:
        clr_a
        lda     zLoadMode
        asl
        ora     zTopSel
        tax
        lda     f:LoadTopCursorX,x
        sta     z55
        stz     z56
        lda     #28                     ; same line as the list's first row
        sta     z57
        stz     z58
        rts

; ------------------------------------------------------------------------------

; [ plain list, title box row: left/right choose New Game or Extra ]

; carry set if Extra was chosen (the input is used up)

LoadTopRow:
        lda     z4b
        bne     @No                     ; a save slot
        lda     zNewCtrlState_H
        bit     #>(JOY_LEFT | JOY_RIGHT)
        beq     @Place
        lda     zTopSel
        eor     #1
        sta     zTopSel
        jsr     PlayMoveSfx
@Place: jsr     LoadTopCursor
        lda     zNewCtrlState_L
        bit     #JOY_A
        beq     @No
        lda     zTopSel
        beq     @No                     ; New Game: the caller handles it
        jsr     PlaySelectSfx
        stz     zTopSel                 ; Bestiary
        lda     #1
        jsr     LoadSetMode
        sec
        rts
@No:    clc
        rts

; ------------------------------------------------------------------------------

; [ change the load screen mode (A), screen on ]

LoadSetMode:
        sta     zLoadMode
        cmp     #1
        beq     @Menu
        bcs     @File
        jsr     LoadGameLoadCursor      ; the list: title box and 3 files
        jsr     InitGameLoadCursor
        bra     @Draw
@Menu:  ldy     #near LoadExtraCursorProp
        jsr     LoadCursor
        jsr     InitGameLoadCursor
        bra     @Draw
@File:  jsr     LoadGameSaveCursor      ; the 3 files
        lda     zTopSel
        sta     z4e
        jsr     InitGameSaveCursor
@Draw:  jsr     LoadDrawTop
        jsr     InitDMA1BG3ScreenA
        lda     zLoadMode
        cmp     #2
        beq     @Done
        jsr     LoadTopCursor
@Done:  rts

; ------------------------------------------------------------------------------

; [ load screen init: put the cursor back on the file after the bestiary ]

LoadExtraCursorInit:
        lda     zLoadMode
        cmp     #2
        beq     @File
        cmp     #1
        beq     @Extra                  ; back from the music player
        lda     z4b
        bne     @Done
        jmp     LoadTopCursor
@Extra: ldy     #near LoadExtraCursorProp
        jsr     LoadCursor
        jsr     InitGameLoadCursor
        stz     zSelSaveSlot            ; all characters gray
        jsr     DrawSaveMenuChars
        jmp     LoadTopCursor
@File:  jsr     LoadGameSaveCursor
        lda     zTopSel
        sta     z4e
        jsr     InitGameSaveCursor
        lda     z4b
        inc
        sta     zSelSaveSlot
@Done:  rts

; ------------------------------------------------------------------------------

; [ load screen, extra menu (mode 1) and file choice (mode 2) ]

LoadExtraSelect:
        lda     zLoadMode
        cmp     #2
        beq     @File

; extra menu: Bestiary | Music Player
        stz     zSelSaveSlot            ; all characters gray
        jsr     DrawSaveMenuChars
        lda     zNewCtrlState_H
        bit     #>JOY_B
        beq     @NotBack
        jsr     PlayCancelSfx
        lda     #1                      ; back on Extra
        sta     zTopSel
        lda     #0
        jmp     LoadSetMode
@NotBack:
        lda     zNewCtrlState_H
        bit     #>(JOY_LEFT | JOY_RIGHT)
        beq     @Place
        jsr     MusicUnlocked           ; only Bestiary until the game is cleared
        bcc     @Place
        lda     zTopSel
        eor     #1
        sta     zTopSel
        jsr     PlayMoveSfx
@Place: jsr     LoadTopCursor
        lda     zNewCtrlState_L
        bit     #JOY_A
        beq     @Done
        lda     zTopSel
        beq     @Bestiary
        jmp     MusicOpen               ; music.asm
@Bestiary:
        ldy     z91                     ; any saved file?
        bne     @Pick
        ldy     z93
        bne     @Pick
        ldy     z95
        beq     @Invalid
@Pick:  jsr     PlaySelectSfx
        lda     $307ff0                 ; start on the last file saved
        dec
        cmp     #3
        bcc     :+
        clr_a
:       sta     zTopSel
        lda     #2
        jmp     LoadSetMode
@Invalid:
        jmp     PlayInvalidSfx
@Done:  rts

; choose a file
@File:  jsr     UpdateGameSaveCursor
        lda     z4b
        inc
        sta     zSelSaveSlot
        jsr     DrawSaveMenuChars
        lda     zNewCtrlState_H
        bit     #>JOY_B
        beq     @NotCancel
        jsr     PlayCancelSfx
        stz     zTopSel                 ; back on Bestiary
        lda     #1
        jmp     LoadSetMode
@NotCancel:
        lda     zNewCtrlState_L
        bit     #JOY_A
        beq     @Done2
        clr_a
        lda     z4b
        asl
        tax
        ldy     z91,x                   ; saved file?
        beq     @Empty
        jsr     PlaySelectSfx
        lda     z4b
        sta     zTopSel                 ; come back to this file
        inc
        jsr     LoadBestiaryOfs
        stz     zBestMode               ; open the list on its first page
        stz     zBestPage
        stz     z4e
        lda     #MENU_STATE::BESTIARY_INIT
        sta     zNextMenuState
        lda     #MENU_STATE::SAVE_FADE_OUT
        sta     zMenuState
@Done2: rts
@Empty: jsr     PlayInvalidSfx
        jmp     CreateMosaicTask

; ------------------------------------------------------------------------------

; [ carry set if a saved file has cleared the game (music player) ]

; Advance lists the Music Player under Extra only then.

MusicUnlocked:
        phx
        ldx     zZero
@Slot:  ldy     z91,x                   ; saved file?
        beq     @Next
        phx
        txa
        lsr
        inc
        longa
        and     #$0003
        xba                             ; slot * $400 (SAVE_EX_SIZE)
        asl
        asl
        tax
        lda     f:SAVE_EX_MAGIC,x
        cmp     #SAVE_EX_MAGIC_VALUE
        bne     @No
        lda     f:SAVE_EX_FLAGS,x
        and     #SAVE_EX_FLAG_CLEARED
        beq     @No
        shorta
        plx
        plx
        sec
        rts
@No:    shorta
        plx
@Next:  inx
        inx
        cpx     #6
        bne     @Slot
        plx
        clc
        rts

; ------------------------------------------------------------------------------

; [ kill count source for save slot A (1-3) ]

; a file saved before the extended save block existed has nothing slain

LoadBestiaryOfs:
        longa
        and     #$0003
        xba                             ; slot * $400 (SAVE_EX_SIZE)
        asl
        asl
        sta     zBKillOfs
        tax
        lda     f:SAVE_EX_MAGIC,x
        cmp     #SAVE_EX_MAGIC_VALUE
        beq     :+
        lda     #$ffff
        sta     zBKillOfs
:       shorta
        rts

; ------------------------------------------------------------------------------

LoadExtraCursorProp:
        cursor_prop {0, 0}, {1, 1}, NO_XY_WRAP

; cursor x of the title box choices: modes 0 and 1, left and right
LoadTopCursorX:
        .byte   40, 152                 ; New Game, Extra
        .byte   32, 120                 ; Bestiary, Music Player

LoadTopText:                            pos_text LOAD_TOP_TITLE
LoadExtraText:                          pos_text LOAD_EXTRA_TITLE
LoadMusicText:                          pos_text LOAD_MUSIC_TITLE
LoadPickText:                           pos_text LOAD_PICK_TITLE

; ==============================================================================

.segment "bestiary_code"

.a8
.i16

; ------------------------------------------------------------------------------

; bg1 buffer address of a tile
.define best_pos(xx, yy) near (BG_SCREEN::BG1A + (xx) * 2 + (yy) * 64)
.define best_pos_b(xx, yy) near (BG_SCREEN::BG1B + (xx) * 2 + (yy) * 64)

; draw a label (text color already set)
.mac best_label label, xx, yy
        ldx     #best_pos xx, yy
        ldy     #near label
        jsr     BestPutStrY
.endmac

.mac best_label_b label, xx, yy
        ldx     #best_pos_b xx, yy
        ldy     #near label
        jsr     BestPutStrY
.endmac

; draw a byte (3 digits) or word (5 digits) of the monster's properties
.mac best_prop_byte ofs, xx, yy
        ldx     zBProp
        lda     f:MonsterProp+ofs,x
        sta     zBNum
        stz     zBNum+1
        ldx     #best_pos xx, yy
        ldy     #3
        jsr     BestNum
.endmac

.mac best_prop_word ofs, xx, yy
        ldx     zBProp
        longa
        lda     f:MonsterProp+ofs,x
        sta     zBNum
        shorta
        ldx     #best_pos xx, yy
        ldy     #5
        jsr     BestNum
.endmac

; ------------------------------------------------------------------------------

; [ config menu: draw the bestiary row ]

BestDrawConfigRow_ext:
        phb
        lda     #1                      ; text: GBA font (vwf.asm)
        sta     f:$7f0000+VWF_BEST
        lda     #$7e                    ; data bank: the bg1 buffer
        pha
        plb
        ldx     zZero
        stx     zBKillOfs               ; the live kill counts
        lda     #BG1_TEXT_COLOR::TEAL
        sta     zTextColor
        best_label_b BestTxtTitle, 3, 1
        lda     #BG1_TEXT_COLOR::DEFAULT ; monsters slain / entries
        sta     zTextColor
        jsr     BestCountSlain
        stz     zBZero
        ldx     #best_pos_b 14, 1
        ldy     #3
        jsr     BestNum
        best_label_b BestTxtSlash, 17, 1
        ldx     #BESTIARY_COUNT
        stx     zBNum
        ldx     #best_pos_b 18, 1
        ldy     #3
        jsr     BestNum
        lda     #0
        sta     f:$7f0000+VWF_BEST
        plb
        rtl

; ------------------------------------------------------------------------------

; [ config menu: draw the auto-dash row ]

BestDrawAutoDashRow_ext:
        phb
        lda     #1                      ; text: GBA font (vwf.asm)
        sta     f:$7f0000+VWF_BEST
        lda     #$7e                    ; data bank: the bg1 buffer
        pha
        plb
        lda     #BG1_TEXT_COLOR::TEAL
        sta     zTextColor
        best_label CfgTxtAutoDash, 3, 31
        lda     f:SAVE_EX_FLAGS
        and     #SAVE_EX_FLAG_AUTODASH
        beq     :+
        lda     #BG1_TEXT_COLOR::DEFAULT ; on
        jsr     @On
        lda     #BG1_TEXT_COLOR::GRAY
        bra     @Off
:       lda     #BG1_TEXT_COLOR::GRAY    ; off
        jsr     @On
        lda     #BG1_TEXT_COLOR::DEFAULT
@Off:   sta     zTextColor
        best_label BestTxtOff, 22, 31
        lda     #0
        sta     f:$7f0000+VWF_BEST
        plb
        rtl
@On:    sta     zTextColor
        best_label BestTxtOn, 14, 31
        rts

BestTxtOn:      .byte   $8e,$a7,$00             ; On (the SNES config text)
BestTxtOff:     .byte   $8e,$9f,$9f,$00         ; Off

; ------------------------------------------------------------------------------

; [ carry set if the entry under the cursor was slain ]

BestEntrySlain_ext:
        jsr     BestGetEntry
        longa
        lda     zBKills
        cmp     #1
        shorta
        rtl

; ------------------------------------------------------------------------------

; [ go to the previous (carry set) or next slain monster ]

; carry set on return if it moved (zBestPage and z4e updated)

BestStepSlain_ext:
        stz     zBDir
        bcc     :+
        dec     zBDir
:       jsr     BestGetEntry
        ldx     zBEntry
        ldy     #BESTIARY_COUNT - 1
@Loop:  lda     zBDir
        bne     @Prev
        inx
        cpx     #BESTIARY_COUNT
        bne     @Check
        ldx     zZero
        bra     @Check
@Prev:  dex
        bpl     @Check
        ldx     #BESTIARY_COUNT - 1
@Check: phx
        longa
        txa
        asl
        tax
        jsr     BestReadKills
        plx
        and     #$7fff                  ; (flags again)
        shorta
        bne     @Found
        dey
        bne     @Loop
        clc                             ; no other slain monster
        rtl
@Found: longa
        txa
        sta     f:hWRDIVL
        shorta
        lda     #BEST_ROWS
        sta     f:hWRDIVB
        nop                             ; wait 16 cycles
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        lda     f:hRDDIVL
        sta     zBestPage
        lda     f:hRDMPYL
        sta     z4e
        sec
        rtl

; ------------------------------------------------------------------------------

; [ entry under the cursor: zBEntry, zBId, zBKills ]

BestGetEntry:
        lda     zBestPage
        sta     f:hWRMPYA
        lda     #BEST_ROWS
        sta     f:hWRMPYB
        longa
        lda     z4e
        and     #$00ff
        clc
        adc     f:hRDMPYL
        sta     zBEntry
        shorta
; fallthrough

; [ monster id and number slain of entry zBEntry ]

BestLoadEntry:
        longa
        lda     zBEntry
        asl
        tax
        lda     f:BestiaryOrder,x
        sta     zBId
        jsr     BestReadKills
        sta     zBKills
        shorta
        rts

; ------------------------------------------------------------------------------

; [ A (16-bit) = number slain of the entry at X (entry * 2), X kept ]

; z flag set if zero

        .a16
BestReadKills:
        lda     zBKillOfs
        cmp     #$ffff
        beq     @None
        phx
        txa
        clc
        adc     zBKillOfs
        tax
        lda     f:BESTIARY_KILLS,x
        plx
        and     #$7fff
        rts
@None:  lda     #0
        rts
        .a8

; ------------------------------------------------------------------------------

; [ draw the list page ]

; A on return: number of rows on the page

BestDrawList_ext:
        phb
        lda     #$7e                    ; data bank: the bg1 buffer
        pha
        plb
        lda     #BG1_TEXT_COLOR::TEAL
        sta     zTextColor
        best_label BestTxtTitle, 2, 2
        best_label BestTxtSlainAll, 11, 2
        lda     #BG1_TEXT_COLOR::DEFAULT
        sta     zTextColor

; percentage of entries slain at least once: n * 100 / 384 = n * 25 / 96
        jsr     BestCountSlain
        longa
        lda     zBNum
        asl
        asl
        asl
        sta     zBTmp                   ; n * 8
        asl
        clc
        adc     zBTmp
        adc     zBNum                   ; n * 25
        sta     f:hWRDIVL
        shorta
        lda     #96
        sta     f:hWRDIVB
        nop                             ; wait 16 cycles
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        longa
        lda     f:hRDDIVL
        sta     zBNum
        shorta
        stz     zBZero
        ldx     #best_pos 26, 2
        ldy     #3
        jsr     BestNum
        best_label BestTxtPercent, 29, 2

; rows
        lda     zBestPage
        sta     f:hWRMPYA
        lda     #BEST_ROWS
        sta     f:hWRMPYB
        stz     zBRows
        longa
        lda     #best_pos 0, 7
        sta     zBRowAddr
        lda     f:hRDMPYL
        sta     zBEntry
@Loop:  lda     zBEntry
        cmp     #BESTIARY_COUNT
        bcs     @Done
        shorta
        jsr     BestDrawListRow
        inc     zBRows
        longa
        inc     zBEntry
        lda     zBRowAddr
        clc
        adc     #2 * 64                 ; two lines down
        sta     zBRowAddr
        lda     zBRows
        and     #$00ff
        cmp     #BEST_ROWS
        bne     @Loop
@Done:  shorta
        plb
        lda     zBRows
        rtl

; ------------------------------------------------------------------------------

; [ draw one row of the list (entry zBEntry at line zBRowAddr) ]

BestDrawListRow:
        jsr     BestLoadEntry
        longa
        lda     zBEntry
        inc
        sta     zBNum
        lda     zBRowAddr
        clc
        adc     #4 * 2
        tax
        shorta
        lda     #$80                    ; "001"
        sta     zBZero
        ldy     #3
        jsr     BestNum
        longa
        lda     zBRowAddr
        clc
        adc     #8 * 2
        tax
        lda     zBKills
        shorta
        bne     :+
        ldy     #near BestTxtUnknown    ; never slain
        jmp     BestPutStrY
:       jsr     BestPutMonsterName
        jsr     BestKillsNum
        longa
        lda     zBRowAddr
        clc
        adc     #25 * 2
        tax
        shorta
        ldy     #3
        jmp     BestNum

; ------------------------------------------------------------------------------

; [ zBNum = number of entries slain at least once ]

BestCountSlain:
        longa
        stz     zBNum
        ldx     zZero
@Loop:  jsr     BestReadKills
        beq     :+
        inc     zBNum
:       inx2
        cpx     #BESTIARY_COUNT * 2
        bne     @Loop
        shorta
        rts

; ------------------------------------------------------------------------------

; [ zBNum = number slain (up to BEST_KILLS_MAX), no leading zeros ]

BestKillsNum:
        stz     zBZero
        longa
        lda     zBKills
        cmp     #BEST_KILLS_MAX + 1
        bcc     :+
        lda     #BEST_KILLS_MAX
:       sta     zBNum
        shorta
        rts

; ------------------------------------------------------------------------------

; [ draw the current detail page ]

; carry set on return: show the cursor at z55/z57 (tier parts)

BestDrawDetail_ext:
        phb
        lda     #$7e                    ; data bank: the bg1 buffer
        pha
        plb
        stz     zBShowCursor
        jsr     BestDrawDetail
        plb
        lda     zBShowCursor
        asl
        rtl

BestDrawDetail:
        jsr     BestGetEntry

; header: number, name, page
        lda     #BG1_TEXT_COLOR::DEFAULT
        sta     zTextColor
        longa
        lda     zBEntry
        inc
        sta     zBNum
        shorta
        lda     #$80
        sta     zBZero
        ldx     #best_pos 2, 2
        ldy     #3
        jsr     BestNum
        ldx     #best_pos 6, 2
        jsr     BestPutMonsterName
        stz     zBZero
        lda     zBestMode
        sta     zBNum
        stz     zBNum+1
        ldx     #best_pos 27, 2
        ldy     #1
        jsr     BestNum
        best_label BestTxtSlash, 28, 2
        lda     #BEST_DETAIL_PAGES
        sta     zBNum
        ldx     #best_pos 29, 2
        ldy     #1
        jsr     BestNum

; offset of the monster's properties
        longa
        lda     zBId
        asl
        asl
        asl
        asl
        asl
        sta     zBProp
        shorta
        lda     zBestMode
        cmp     #2
        beq     BestDrawStatPage
        bcs     :+
        jmp     BestDrawPicture
:       cmp     #3
        bne     :+
        jmp     BestDrawElemPage
:       jmp     BestDrawStatusPage

; ------------------------------------------------------------------------------

; [ detail page 2: stats, steal and drops ]

BestDrawStatPage:
        lda     #BG1_TEXT_COLOR::TEAL
        sta     zTextColor
        best_label BestTxtSlain, 2, 6
        best_label BestTxtLv, 16, 6
        best_label BestTxtHp, 2, 8
        best_label BestTxtMp, 16, 8
        best_label BestTxtBatPwr, 2, 10
        best_label BestTxtMagPwr, 16, 10
        best_label BestTxtDefense, 2, 12
        best_label BestTxtMagDef, 16, 12
        best_label BestTxtEvade, 2, 14
        best_label BestTxtMBlock, 16, 14
        best_label BestTxtGp, 2, 16
        best_label BestTxtExp, 16, 16
        best_label BestTxtSteal, 2, 18
        best_label BestTxtDrops, 2, 22
        lda     #BG1_TEXT_COLOR::DEFAULT
        sta     zTextColor
        jsr     BestKillsNum
        ldx     #best_pos 11, 6
        ldy     #3
        jsr     BestNum
        best_prop_byte BEST_PROP::LEVEL, 26, 6
        best_prop_word BEST_PROP::HP, 9, 8
        best_prop_word BEST_PROP::MP, 24, 8
        best_prop_byte BEST_PROP::ATTACK, 11, 10
        best_prop_byte BEST_PROP::MAG_PWR, 26, 10
        best_prop_byte BEST_PROP::DEFENSE, 11, 12
        best_prop_byte BEST_PROP::MAG_DEF, 26, 12
        best_prop_byte BEST_PROP::EVADE, 11, 14
        best_prop_byte BEST_PROP::MBLOCK, 26, 14
        best_prop_word BEST_PROP::GIL, 9, 16
        best_prop_word BEST_PROP::EXP, 24, 16

; steal (rare, common) and drops (rare, common)
        longa
        lda     zBId
        asl
        asl
        sta     zBTmp2                  ; offset in MonsterItems
        lda     #best_pos 9, 18
        sta     zBRowAddr
        shorta
        jsr     BestDrawItems
        ldx     zBTmp2
        inx2
        stx     zBTmp2
        ldy     #best_pos 9, 22
        sty     zBRowAddr
        jsr     BestDrawItems
        rts

; ------------------------------------------------------------------------------

; [ draw two items (MonsterItems + zBTmp2), one per line from zBRowAddr ]

BestDrawItems:
        stz     zBCol                   ; items drawn
        ldx     zBTmp2
        lda     f:MonsterItems,x
        jsr     BestDrawItem
        ldx     zBTmp2
        lda     f:MonsterItems+1,x
        jsr     BestDrawItem
        lda     zBCol
        bne     :+
        ldx     zBRowAddr               ; none
        ldy     #near BestTxtNone
        jmp     BestPutStrY
:       rts

BestDrawItem:
        cmp     #$ff
        beq     :+
        ldx     zBRowAddr
        jsr     BestPutItemName
        inc     zBCol
        jsr     BestNextLine
:       rts

; ------------------------------------------------------------------------------

; [ detail page 3: elements ]

BestDrawElemPage:
        lda     #BG1_TEXT_COLOR::TEAL
        sta     zTextColor
        best_label BestTxtElem, 2, 6
        ldy     #best_pos 0, 8
        sty     zBRowAddr
        ldx     zBProp
        lda     f:MonsterProp+BEST_PROP::ELEM_NULL,x
        ldy     #near BestTxtNull
        jsr     BestDrawElemList
        ldx     zBProp
        lda     f:MonsterProp+BEST_PROP::ELEM_WEAK,x
        ldy     #near BestTxtWeak
        jsr     BestDrawElemList
        ldx     zBProp
        lda     f:MonsterProp+BEST_PROP::ELEM_ABSORB,x
        ldy     #near BestTxtAbsorb
        jmp     BestDrawElemList

; ------------------------------------------------------------------------------

; [ draw a label (y) and the elements in a (bits 0-7), two per line ]

BestDrawElemList:
        sta     zBBits
        lda     #BG1_TEXT_COLOR::TEAL
        sta     zTextColor
        jsr     BestLineLabel
        lda     #BG1_TEXT_COLOR::DEFAULT
        sta     zTextColor
        stz     zBCol
        stz     zBDrawn
        ldy     #near BestTxtElemTbl
@Loop:  lsr     zBBits
        bcc     @Next
        phy
        jsr     BestColumnPos
        jsr     BestPutStrY
        ply
        jsr     BestNextColumn
@Next:  longa
        tya
        clc
        adc     #BESTIARY_ELEM_SIZE
        tay
        shorta
        cpy     #near BestTxtElemTbl + 8 * BESTIARY_ELEM_SIZE
        bne     @Loop
        jmp     BestEndColumns

; ------------------------------------------------------------------------------

; [ detail page 4: type and status immunity ]

BestDrawStatusPage:
        lda     #BG1_TEXT_COLOR::TEAL
        sta     zTextColor
        best_label BestTxtType, 2, 6
        lda     #BG1_TEXT_COLOR::DEFAULT
        sta     zTextColor
        ldx     zBProp
        lda     f:MonsterProp+BEST_PROP::FLAGS,x
        sta     zBBits
        ldx     #best_pos 9, 6
        and     #MONSTER_FLAG::HUMAN | MONSTER_FLAG::UNDEAD
        bne     :+
        ldy     #near BestTxtNone
        jsr     BestPutStrY
        bra     @Status
:       lda     zBBits
        and     #MONSTER_FLAG::HUMAN
        beq     :+
        ldy     #near BestTxtHuman
        jsr     BestPutStrY
        ldx     #best_pos 19, 6
:       lda     zBBits
        and     #MONSTER_FLAG::UNDEAD
        beq     @Status
        ldy     #near BestTxtUndead
        jsr     BestPutStrY

; status immunity: the statuses Advance lists, with the SNES names
@Status:
        ldy     #best_pos 0, 10
        sty     zBRowAddr
        lda     #BG1_TEXT_COLOR::TEAL
        sta     zTextColor
        ldy     #near BestTxtStatus
        jsr     BestLineLabel
        lda     #BG1_TEXT_COLOR::DEFAULT
        sta     zTextColor
        stz     zBCol
        stz     zBDrawn
        ldx     zZero
@Loop:  phx
        lda     f:BestStatusTbl,x       ; property offset
        clc
        adc     zBProp
        sta     zBTmp
        lda     zBProp+1
        adc     #0
        sta     zBTmp+1
        lda     f:BestStatusTbl+1,x     ; mask
        ldx     zBTmp
        and     f:MonsterProp,x
        beq     @Next
        plx
        phx
        lda     f:BestStatusTbl+2,x     ; status name
        sta     f:hWRMPYA
        lda     #STATUS_NAME::ITEM_SIZE
        sta     f:hWRMPYB
        jsr     BestColumnPos
        longa
        lda     f:hRDMPYL
        clc
        adc     #near BestStatusName
        tay
        shorta
        lda     #STATUS_NAME::ITEM_SIZE
        jsr     BestPutStrYLen
        jsr     BestNextColumn
@Next:  plx
        inx
        inx
        inx
        cpx     #BestStatusTblEnd - BestStatusTbl
        bne     @Loop
        jmp     BestEndColumns

; property offset, mask, status name (the names go from bit 7 to bit 0 of
; status 1, then status 2 and 3)
.mac best_status ofs, bit
        .byte   BEST_PROP::IMMUNE1 + ofs, 1 << bit, ofs * 8 + 7 - bit
.endmac

BestStatusTbl:
        best_status 0, 0                ; dark (blind)
        best_status 0, 2                ; poison
        best_status 0, 5                ; imp
        best_status 0, 6                ; petrify
        best_status 0, 7                ; wound (dead)
        best_status 1, 3                ; mute (silence)
        best_status 1, 4                ; berserk
        best_status 1, 5                ; muddled (confuse)
        best_status 1, 7                ; psyche (sleep)
        best_status 2, 2                ; slow
        best_status 2, 4                ; stop
BestStatusTblEnd:

; ------------------------------------------------------------------------------

; [ two-column lists: label line, columns at x = 4 and x = 16 ]

; draw label y at x = 2 of line zBRowAddr, then go to the next line
BestLineLabel:
        longa
        lda     zBRowAddr
        clc
        adc     #2 * 2
        tax
        shorta
        jsr     BestPutStrY
        jmp     BestNextLine

; x = position of column zBCol on line zBRowAddr
BestColumnPos:
        longa
        lda     zBCol
        and     #$00ff
        beq     :+
        lda     #12 * 2
:       clc
        adc     #4 * 2
        adc     zBRowAddr
        tax
        shorta
        inc     zBDrawn
        rts

; next column (next line after the second)
BestNextColumn:
        lda     zBCol
        eor     #1
        sta     zBCol
        bne     :+
        jmp     BestNextLine
:       rts

; end of a list: "---" if empty
BestEndColumns:
        lda     zBCol
        beq     :+
        jsr     BestNextLine            ; finish the half-used line
:       lda     zBDrawn
        bne     :+
        longa
        lda     zBRowAddr
        clc
        adc     #4 * 2
        tax
        shorta
        ldy     #near BestTxtNone
        jsr     BestPutStrY
        jmp     BestNextLine
:       rts

; zBRowAddr = next line (two tile rows down)
BestNextLine:
        longa
        lda     zBRowAddr
        clc
        adc     #2 * 64
        sta     zBRowAddr
        shorta
        rts

; ------------------------------------------------------------------------------

; [ draw a monster name (zBId) at x ]

BestPutMonsterName:
        phx
        longa
        lda     zBId
        asl
        sta     zBTmp                   ; id * 2
        asl
        asl
        clc
        adc     zBTmp                   ; id * 10
        clc
        adc     #near MonsterName
        sta     zBPtr
        shorta
        lda     #^MonsterName
        adc     #0
        sta     zBPtr+2
        ldy     #MONSTER_NAME::ITEM_SIZE
        sty     zBLen
        plx
        jmp     BestPutStr

; ------------------------------------------------------------------------------

; [ draw an item name (a) at x ]

BestPutItemName:
        phx
        longa
        and     #$00ff
        sta     zBTmp                   ; item
        asl
        asl
        sta     zBDest                  ; item * 4
        asl
        clc
        adc     zBDest
        adc     zBTmp                   ; item * 13
        clc
        adc     #near ItemName
        sta     zBPtr
        shorta
        lda     #^ItemName
        adc     #0
        sta     zBPtr+2
        ldy     #ITEM_NAME::ITEM_SIZE
        sty     zBLen
        plx
        jmp     BestPutStr

; ------------------------------------------------------------------------------

; [ draw text ]

; BestPutStrY: y = text in this bank (zero-terminated), x = bg1 buffer address
; BestPutStrYLen: same, at most a characters
; BestPutStr: [zBPtr] = text, at most zBLen characters

BestPutStrY:
        lda     #$ff
BestPutStrYLen:
        sta     zBLen
        stz     zBLen+1
        sty     zBPtr
        lda     #^BestiaryOrder
        sta     zBPtr+2
BestPutStr:
        lda     f:$7f0000+VWF_BEST      ; a config menu row: GBA font
        beq     :+
        jmp     VwfBestPutStr
:       ldy     zZero
@Loop:  lda     [zBPtr],y
        beq     @Done
        sta     a:0,x
        lda     zTextColor
        sta     a:1,x
        inx2
        iny
        cpy     zBLen
        bne     @Loop
@Done:  rts

; ------------------------------------------------------------------------------

; [ draw a number ]

; zBNum = number, x = bg1 buffer address, y = digits (1-5, right-aligned),
; zBZero = $80 for leading zeros (else spaces)

BestNum:
        phx                             ; the digits go to VWF_BNUM, then
        ldx     zZero                   ; BestPutStr
        stx     zBDest
        tya
        eor     #$ff
        sec
        adc     #5
        sta     zBSkip                  ; 5 - digits
        lda     zBZero
        sta     zBLead
        ldx     zZero                   ; power of 10 (word offset)
@Digit: ldy     zZero
        longa
        lda     zBNum
@Sub:   cmp     f:BestPow10,x
        bcc     :+
        sbc     f:BestPow10,x
        iny
        bra     @Sub
:       sta     zBNum
        shorta
        txa
        lsr
        cmp     zBSkip
        bcc     @Next                   ; not drawn
        tya
        bne     @Draw
        cpx     #8                      ; always draw the last digit
        beq     @Draw
        bit     zBLead
        bmi     @Draw
        lda     #$ff                    ; leading space
        bra     @Put
@Draw:  lda     #$80
        tsb     zBLead
        tya
        clc
        adc     #$b4                    ; "0"
@Put:   phx
        ldx     zBDest
        sta     f:$7f0000+VWF_BNUM,x
        inx
        stx     zBDest
        plx
@Next:  inx2
        cpx     #10
        bne     @Digit
        ldx     zBDest
        lda     #0
        sta     f:$7f0000+VWF_BNUM,x
        ldx     #.loword($7f0000+VWF_BNUM)
        stx     zBPtr
        lda     #$7f
        sta     zBPtr+2
        lda     #$ff
        sta     zBLen
        stz     zBLen+1
        plx
        jmp     BestPutStr

BestPow10:
        .word   10000, 1000, 100, 10, 1

; ------------------------------------------------------------------------------

; [ detail page 1: monster picture ]

; Only the tiles the stencil marks are loaded, to vram $6a00-$77ff (bg1
; tiles $1a0-$27f, unused by the menus that reach the config menu; the
; largest monster, Kaiser Dragon, has 210 of the 224 tiles).  The palette
; goes to bg palette 5 (unused in the menu).  The picture is centred in the
; main window.  Writes vram and cgram directly: only called by BestiaryInit
; (screen off).

BEST_PIC_VRAM = $6a00
BEST_PIC_TILE = (BEST_PIC_VRAM - $5000) / 16
BEST_PIC_MAX = ($7800 - BEST_PIC_VRAM) / 16
BEST_PIC_ATTR = $2000 | (5 << 10)       ; priority, palette 5
BEST_PIC_PAL = 5 * 16                   ; cgram color number

; main window inside (tiles)
BEST_PIC_X = 2
BEST_PIC_Y = 6
BEST_PIC_W = 28
BEST_PIC_H = 20

zPGfx := $ea                            ; +graphics index (bit 15: 3bpp)
zPTile := $ec                           ; +next tilemap entry
zPRow := $ee                            ; +stencil row (bit 15: column 0)
zPOrg := $f0                            ; +bg1 buffer address of tile 0,0
zPStn := $f2                            ; ++stencil ($f2-$f4)
zPSize := $f5                           ; stencil width and height (8 or 16)
zPR := $f6                              ; stencil row
zPC := $f7                              ; stencil column counter
zPOr := $f8                             ; +all rows or'ed
zPMinRow := $fa                         ; first row used
zPMaxRow := $fb                         ; last row used
zPMinCol := $fc                         ; first column used
zPMaxCol := $fd                         ; last column used
; zBPtr ($e7-$e9): graphics

BestDrawPicture:
        longa
        lda     zBId
; the final battle's tier parts ($157-$15f): their tier's art
        cmp     #$0157
        bcc     :+
        cmp     #$0160
        bcs     :+
        jmp     BestDrawTier
:
        jsl     MonsterGfxOfs_ext       ; * 5 (monsters $180+ use entries 416+)
        tax
        lda     f:MonsterGfxProp,x      ; graphics index, bit 15: 3bpp
        sta     zPGfx

; palette (16 colors) to bg palette 5
        lda     f:MonsterGfxProp+2,x    ; palette number (big-endian)
        xba
        and     #$03ff
        asl
        asl
        asl
        asl
        phx
        tax
        shorta
        lda     #BEST_PIC_PAL
        sta     f:hCGADD
        ldy     zZero
@Pal:   lda     f:MonsterPal,x
        sta     near wPalBuf::BGPal5,y  ; data bank $7e
        sta     f:hCGDATA
        inx
        iny
        cpy     #32
        bne     @Pal
        plx

; stencil: 8x8 or 16x16 (bit 7 of byte 2)
        lda     f:MonsterGfxProp+4,x    ; stencil number
        sta     zPStn
        stz     zPStn+1
        lda     #^MonsterStencil
        sta     zPStn+2
        lda     f:MonsterGfxProp+2,x
        bmi     @Large
        lda     #8
        sta     zPSize
        longa
        lda     zPStn
        asl
        asl
        asl
        clc
        adc     f:MonsterStencil        ; small stencils (8 bytes)
        bra     @Stencil
@Large:
        .a8
        lda     #16
        sta     zPSize
        longa
        lda     zPStn
        asl
        asl
        asl
        asl
        asl
        clc
        adc     f:MonsterStencil+2      ; large stencils (32 bytes)
@Stencil:
        sta     zPStn

; graphics: ff6 advance sprites ($7000+) are 32-byte tile numbers in
; MonsterGfxEx, the others 8-byte offsets in MonsterGfx
        lda     zPGfx
        and     #$7fff
        cmp     #$7000
        bcc     @Snes
        and     #$0fff
        asl
        asl
        asl
        asl
        asl
        clc
        adc     #.loword(MonsterGfxEx)
        sta     zBPtr
        shorta
        lda     #^MonsterGfxEx
        sta     zBPtr+2
        bra     @Bounds
@Snes:  shorta
        stz     zBPtr+2
        longa
        .repeat 3
        asl
        shorta
        rol     zBPtr+2
        longa
        .endrep
        clc
        adc     #.loword(MonsterGfx)
        sta     zBPtr
        shorta
        lda     zBPtr+2
        adc     #^MonsterGfx
        sta     zBPtr+2

; rows and columns used
@Bounds:
        longa
        stz     zPOr
        shorta
        lda     #$ff
        sta     zPMinRow
        stz     zPR
@BRow:  jsr     BestStencilRow
        .a16
        beq     @BNext
        ora     zPOr
        sta     zPOr
        shorta
        lda     zPR
        sta     zPMaxRow
        lda     zPMinRow
        bpl     @BNext
        lda     zPR
        sta     zPMinRow
@BNext: shorta
        inc     zPR
        lda     zPR
        cmp     zPSize
        bne     @BRow
        lda     zPMinRow
        bpl     :+
        rts                             ; empty stencil
:       stz     zPMinCol
        lda     #15
        sta     zPMaxCol
        longa
        lda     zPOr
:       asl
        bcs     :+
        inc     zPMinCol
        bra     :-
:       lda     zPOr
:       lsr
        bcs     :+
        dec     zPMaxCol
        bra     :-

; tile 0,0 at x = X + (W - width) / 2 - first column,
;             y = Y + (H - height) / 2 - first row
:       shorta
        lda     zPMinCol
        sec
        sbc     zPMaxCol                ; -(width - 1)
        clc
        adc     #BEST_PIC_W - 1         ; W - width
        lsr
        clc
        adc     #BEST_PIC_X
        sec
        sbc     zPMinCol
        sta     zPOrg                   ; x
        stz     zPOrg+1
        lda     zPMinRow
        sec
        sbc     zPMaxRow
        clc
        adc     #BEST_PIC_H - 1
        lsr
        clc
        adc     #BEST_PIC_Y
        sec
        sbc     zPMinRow                ; y
        longa
        and     #$00ff
        asl
        asl
        asl
        asl
        asl                             ; y * 32
        clc
        adc     zPOrg
        and     #$03ff
        asl
        clc
        adc     #best_pos 0, 0
        sta     zPOrg

; load the tiles the stencil marks, draw them
        lda     #BEST_PIC_VRAM
        sta     f:hVMADDL
        lda     #BEST_PIC_ATTR | BEST_PIC_TILE
        sta     zPTile
        ldy     zZero                   ; graphics offset
        shorta
        stz     zPR
@Row:   jsr     BestStencilRow
        .a16
        sta     zPRow
        lda     zPR                     ; bg1 buffer: tile 0 of this row
        and     #$00ff
        xba
        lsr
        lsr                             ; row * 64
        clc
        adc     zPOrg
        tax
        shorta
        lda     zPSize
        sta     zPC
@Col:   longa
        asl     zPRow
        bcc     @Next
        lda     zPTile
        cmp     #BEST_PIC_ATTR | (BEST_PIC_TILE + BEST_PIC_MAX)
        bcs     @Next                   ; no room left (no monster needs more)
        sta     a:0,x
        inc     zPTile
        jsr     BestPicTile
@Next:  inx
        inx
        shorta
        dec     zPC
        bne     @Col
        inc     zPR
        lda     zPR
        cmp     zPSize
        bne     @Row
        jmp     BestDrawBG

; ------------------------------------------------------------------------------

; [ stencil row zPR: A (16-bit) = tiles used, bit 15 = column 0 ]

; z flag set if the row is empty, returns with a 16-bit accumulator

BestStencilRow:
        phy
        shorta
        lda     zPSize
        cmp     #16
        longa
        lda     zPR
        and     #$00ff
        bcc     @Small
        asl
        tay
        lda     [zPStn],y               ; 2 bytes, left 8 columns first
        xba
        bra     @Done
@Small: tay
        lda     [zPStn],y
        and     #$00ff
        xba
@Done:  ply
        cmp     #0
        rts

; ------------------------------------------------------------------------------

; [ copy one monster tile from [zBPtr],y to vram (y moves past it) ]

; a 3bpp tile is 16 bytes (planes 0-1) and 8 bytes (plane 2)

        .a16
BestPicTile:
        phx
        ldx     #8
@Lo:    lda     [zBPtr],y
        sta     f:hVMDATAL
        iny
        iny
        dex
        bne     @Lo
        ldx     #8
        lda     zPGfx
        bmi     @Bpp3
@Hi:    lda     [zBPtr],y
        sta     f:hVMDATAL
        iny
        iny
        dex
        bne     @Hi
        plx
        rts
@Bpp3:  lda     [zBPtr],y
        and     #$00ff
        sta     f:hVMDATAL
        iny
        dex
        bne     @Bpp3
        plx
        rts
        .a8

; ------------------------------------------------------------------------------

; [ detail page 1 of a final battle tier part ]

; A (16-bit): monster id ($157-$15f).  The tier parts are drawn by the
; battle background and have a placeholder sprite.  As in Advance, the page
; shows the tier's art (its battle background, from the order table) with
; the cursor pointing at the part.

        .a16
BestDrawTier:
        sec
        sbc     #$0157
        asl
        tax
        lda     f:BestTierCursor,x
        shorta
        sta     z55
        stz     z56
        xba
        sta     z57
        stz     z58
        longa
        lda     #BEST_PIC_ATTR | BEST_PIC_TILE ; no monster tiles
        sta     zPTile
        shorta
        jsr     BestDrawBG
        lda     #$80                    ; show the cursor
        sta     zBShowCursor
        rts

; cursor position (x, y) of each part: the hand measured on Advance's
; pictures, in the tier art drawn in the main window (columns line up,
; tier art row 0 is window row 6); the cursor's hand is 1 pixel right
; of and 1 pixel above its position
BestTierCursor:
        .byte   98, 142                 ; $157 short arm
        .byte   56, 162                 ; $158 long arm
        .byte   80, 82                  ; $159 face
        .byte   128, 162                ; $15a tiger
        .byte   104, 118                ; $15b tools
        .byte   48, 110                 ; $15c magic
        .byte   128, 110                ; $15d hit
        .byte   60, 106                 ; $15e girl
        .byte   88, 138                 ; $15f sleep

        .a8

; ------------------------------------------------------------------------------

; [ picture page: the battle background behind the monster ]

; Advance shows each monster on the battle background of a place where it
; is found (assets/data/battle_ex/bestiary_bg.bin, the same ids as the
; SNES).  It goes on bg2 (the window layer) under the monster: its tilemap
; (columns 2-29, the last of its 19 rows repeated) fills the main window,
; its palettes 5-7 go to bg palettes 2-4 (only palette 0 has text on this
; page), and the window gradient (color math on bg2) is off on those lines.
;
; Only the tiles the window shows are loaded (up to 307, Field WoB): first
; to vram $1800-$1fff and $0800-$0fff (bg2 tiles $380-$3ff and $280-$2ff:
; the screens C/D of bg2 and bg1, unused by the config menu and reloaded by
; the menus that use them), then down from the top of the picture's tiles
; (bg2 tile $17f), above the monster's (at most 210 + 51 of the 224).
;
; The graphics and the tilemap are decompressed from the battle data to
; the bg1 and bg2 screen C/D buffers (unused here), cleared afterwards.

BEST_BG_ROWS = 19                       ; tilemap rows shown in battle
BEST_BG_PAL = 2                         ; battle palettes 5-7 -> 2-4
BEST_FRAME_PAL = 6                      ; main window on the picture page
BEST_FRAME_SUB = 1                      ; the header window's gradient (middle)
BEST_BG_BLANK = $17f                    ; tile index never loaded
BEST_BG_GFX = wBG1Tiles::ScreenC        ; decompressed graphics (4 KB)
BEST_BG_MAP = wBG2Tiles::ScreenC        ; decompressed tilemap (2 KB)
BEST_BG_REMAP = wBG2Tiles::ScreenD      ; bg2 tile of each tile index

zGProp := $e0                           ; +offset in BattleBGProp
zGSlot := $e2                           ; +tiles assigned
zGMin := $e4                            ; +first bg2 tile not the monster's
zGBlk := $e6                            ; graphics block (0-2)
zGSrc := $e7                            ; ++tile graphics ($e7-$e9)
zGDst := $ea                            ; +bg2 buffer address
zGRow := $ec                            ; window row
zGCol := $ed                            ; column counter
zGIdx := $ee                            ; +first tile index of the block
zGEnd := $f0                            ; +end tile index of the block
; $f3-$ff: Decompress_ext

        .a8
BestDrawBG:
        longa
        ldx     zBEntry
        lda     f:BestiaryBG,x
        and     #$00ff
        cmp     #BATTLE_BG::COUNT
        bcc     :+
        shorta
        rts
        .a16
:       sta     zGProp
        asl
        adc     zGProp
        asl                             ; * 6
        sta     zGProp
        lda     zPTile                  ; bg1 tile $1a0 is bg2 tile $a0
        and     #$03ff
        sec
        sbc     #$0100
        sta     zGMin
        stz     zGSlot

; tilemap
        ldx     zGProp
        lda     f:BattleBGProp+3,x
        and     #$00ff
        asl
        tax
        lda     f:BattleBGTilesPtrs,x
        sta     $f3
        lda     #near BEST_BG_MAP
        sta     $f6
        shorta
        lda     #^BattleBGTiles
        sta     $f5
        lda     #$7e
        sta     $f8
        jsl     Decompress_ext
        longa
        ldx     zZero
:       stz     near BEST_BG_REMAP,x
        inx
        inx
        cpx     #$0300
        bne     :-
        lda     #near BG_SCREEN::BG2A + BEST_PIC_X * 2 + BEST_PIC_Y * 64
        sta     zGDst
        shorta
        stz     zGRow
@Row:   lda     zGRow
        cmp     #BEST_BG_ROWS
        bcc     :+
        lda     #BEST_BG_ROWS - 1
:       longa
        and     #$00ff
        xba
        lsr
        lsr                             ; row * 64
        clc
        adc     #near BEST_BG_MAP + BEST_PIC_X * 2
        tay
        ldx     zGDst
        shorta
        lda     #BEST_PIC_W
        sta     zGCol
@Col:   longa
        lda     a:$0000,y
        jsr     BestBGEntry
        sta     a:$0000,x
        inx
        inx
        iny
        iny
        shorta
        dec     zGCol
        bne     @Col
        longa
        lda     zGDst
        clc
        adc     #64
        sta     zGDst
        shorta
        inc     zGRow
        lda     zGRow
        cmp     #BEST_PIC_H
        bne     @Row

; clear the tiles (those never loaded stay blank)
        longa
        ldx     zZero
@Zero:  txa
        cmp     zGSlot
        beq     @Blocks
        jsr     BestBGSlotTile
        jsr     BestBGVram
        ldy     #16
        lda     #0
:       sta     f:hVMDATAL
        dey
        bne     :-
        inx
        bra     @Zero

; graphics blocks: tile indexes 0-127 (0-255 if bit 7), 128-255, 256-382
@Blocks:
        shorta
        stz     zGBlk
@Blk:   longa
        lda     zGBlk
        and     #$00ff
        clc
        adc     zGProp
        tax
        lda     f:BattleBGProp,x
        and     #$00ff
        cmp     #$00ff
        bne     :+
        jmp     @NextBlk
:       tay
        lda     zGBlk
        and     #$00ff
        beq     @B0
        cmp     #1
        bne     @B2
        lda     #128
        sta     zGIdx
        lda     #256
        bra     @End
@B2:    lda     #256
        sta     zGIdx
        lda     #256 + 127
        bra     @End
@B0:    stz     zGIdx
        lda     #128
        cpy     #$0080
        bcc     @End
        lda     #256
@End:   sta     zGEnd
        tya
        and     #$007f
        sta     zGSrc
        asl
        adc     zGSrc                   ; * 3
        tax
        lda     f:BattleBGGfxPtrs,x
        sta     zGSrc
        lda     f:BattleBGGfxPtrs+1,x
        sta     zGSrc+1
        and     #$ff00
        cmp     #^BattleBGGfx << 8
        bcc     @Tiles                  ; map graphics: not compressed
        lda     zGSrc
        sta     $f3
        lda     zGSrc+1
        sta     $f4
        lda     #near BEST_BG_GFX
        sta     $f6
        sta     zGSrc
        shorta
        lda     #$7e
        sta     $f8
        sta     zGSrc+2
        jsl     Decompress_ext
        longa
@Tiles: ldy     zZero
        lda     zGIdx
        asl
        tax
@Tile:  lda     near BEST_BG_REMAP,x
        beq     @Skip
        jsr     BestBGVram
        phx
        ldx     #16
:       lda     [zGSrc],y
        sta     f:hVMDATAL
        iny
        iny
        dex
        bne     :-
        plx
        bra     @Adv
@Skip:  tya
        clc
        adc     #32
        tay
@Adv:   inx
        inx
        txa
        lsr
        cmp     zGEnd
        bne     @Tile
@NextBlk:
        shorta
        inc     zGBlk
        lda     zGBlk
        cmp     #3
        beq     :+
        jmp     @Blk

; palettes
:       longa
        ldx     zGProp
        lda     f:BattleBGProp+5,x
        and     #$007f
        sta     zGSrc
        asl
        adc     zGSrc                   ; * 3
        asl
        asl
        asl
        asl
        asl                             ; * 96
        tax
        shorta
        lda     #BEST_BG_PAL * 16
        sta     f:hCGADD
        ldy     zZero
:       lda     f:BattleBGPal,x
        sta     near wPalBuf::BGPal2,y  ; data bank $7e
        sta     f:hCGDATA
        inx
        iny
        cpy     #96
        bne     :-

; the main window's frame: the window palette (7) as dark as the header
; window's gradient makes it (the gba darkening: (colour - fixed) / 2), in
; palette 6 (the gradient is off down there)
        lda     #7 * 16
        sta     f:hCGADD
        ldx     zZero
:       lda     f:hRCGDATA
        sta     near wPalBuf::BGPal6,x
        inx
        cpx     #32
        bne     :-
        longa
        ldx     #2                      ; color 0 stays transparent
@Dark:
        lda     near wPalBuf::BGPal6,x
        and     #$7c00                  ; blue
        sec
        sbc     #BEST_FRAME_SUB << 10
        bcs     :+
        lda     #0
:       lsr
        and     #$7c00
        sta     zGSrc
        lda     near wPalBuf::BGPal6,x
        and     #$03e0                  ; green
        sec
        sbc     #BEST_FRAME_SUB << 5
        bcs     :+
        lda     #0
:       lsr
        and     #$03e0
        tsb     zGSrc
        lda     near wPalBuf::BGPal6,x
        and     #$001f                  ; red
        sec
        sbc     #BEST_FRAME_SUB
        bcs     :+
        lda     #0
:       lsr
        ora     zGSrc
        sta     near wPalBuf::BGPal6,x
        inx
        inx
        cpx     #32
        bne     @Dark
        shorta
        lda     #BEST_FRAME_PAL * 16
        sta     f:hCGADD
        ldx     zZero
:       lda     near wPalBuf::BGPal6,x
        sta     f:hCGDATA
        inx
        cpx     #32
        bne     :-
        longa
        ldx     #near BG_SCREEN::BG2A + (BEST_PIC_Y - 1) * 64
@Frame: lda     a:$0000,x
        and     #$03ff
        cmp     #$0180
        bcc     :+
        cmp     #$019c
        bcs     :+
        lda     a:$0000,x
        and     #$e3ff
        ora     #BEST_FRAME_PAL << 10   ; window tiles use palette 7
        sta     a:$0000,x
:       inx
        inx
        cpx     #near BG_SCREEN::BG2A + (BEST_PIC_Y + BEST_PIC_H + 1) * 64
        bne     @Frame
        shorta

; no window gradient on the background
        longa
        lda     #.loword(BestAddSubHDMATbl)
        sta     f:hDMA4::ADDR
        shorta
        lda     #^BestAddSubHDMATbl
        sta     f:hDMA4::ADDR_B

; clear the buffers
        longa
        ldx     zZero
:       stz     near BEST_BG_GFX,x
        stz     near BEST_BG_MAP,x
        inx
        inx
        cpx     #$1000
        bne     :-
        shorta
        stz     zBShowCursor            ; Decompress_ext used $f3-$ff
        rts

; ------------------------------------------------------------------------------

; [ battle tilemap entry A -> window entry (assigns a bg2 tile) ]

; 16-bit accumulator, X and Y kept

        .a16
BestBGEntry:
        phx
        pha
        and     #$03ff
        cmp     #$0100
        bcc     @Idx                    ; graphics 1 and 2: 0-255
        cmp     #$0380
        bcs     :+
        lda     #BEST_BG_BLANK + $0280  ; not loaded in battle
:       sec
        sbc     #$0280                  ; graphics 3 ($380+): 256-383
@Idx:   asl
        tax
        lda     near BEST_BG_REMAP,x
        bne     :+
        jsr     BestBGSlot
        sta     near BEST_BG_REMAP,x
:       sta     zGSrc                   ; (free while the tilemap is made)
        pla
        and     #$dc00                  ; flips and palette
        sec
        sbc     #(5 - BEST_BG_PAL) << 10
        ora     zGSrc
        plx
        rts

; [ A = bg2 tile of the next slot ]

BestBGSlot:
        lda     zGSlot
        jsr     BestBGSlotTile
        cmp     zGMin
        bcc     :+
        inc     zGSlot
        rts
:       lda     #$0380                  ; no room (no monster needs it)
        rts

; [ slot A -> bg2 tile A ]

BestBGSlotTile:
        cmp     #128
        bcs     :+
        adc     #$0380                  ; vram $1800
        rts
:       cmp     #256
        bcs     :+
        adc     #$0280 - 128            ; vram $0800 (carry clear)
        rts
:       eor     #$ffff
        sec
        adc     #BEST_PIC_TILE - $0100 + BEST_PIC_MAX - 1 + 256 ; down from $17f
        rts

; [ vram address of bg2 tile A ]

BestBGVram:
        asl
        asl
        asl
        asl
        clc
        adc     #$6000
        and     #$7fff
        sta     f:hVMADDL
        rts

        .a8

; window gradient off on the main window (its frame is palette 6, as bright
; as the header window, so the whole frame is one color)
BestAddSubHDMATbl:
        hdma_byte (BEST_PIC_Y - 1) * 8, $e2 ; the gba darkening
        hdma_byte 112 - (BEST_PIC_Y - 1) * 8, $00
        hdma_byte (BEST_PIC_Y + BEST_PIC_H + 1) * 8 - 112, $00
        hdma_byte 224 - (BEST_PIC_Y + BEST_PIC_H + 1) * 8, $00
        hdma_end

; ------------------------------------------------------------------------------

; Advance's order: monster id per entry (generated from the user's GBA ROM)
BestiaryOrder:
        .incbin "assets/data/battle_ex/bestiary.bin"

; battle background of each entry (generated from the user's GBA ROM)
BestiaryBG:
        .incbin "assets/data/battle_ex/bestiary_bg.bin"

; labels only Advance has (generated from the user's GBA ROM)
.include "assets/data/battle_ex/bestiary_text.inc"

; labels with the SNES wording
BestTxtLv:      raw_text BESTIARY_LV
BestTxtHp:      raw_text BESTIARY_HP
BestTxtMp:      raw_text BESTIARY_MP
BestTxtBatPwr:  raw_text BESTIARY_BAT_PWR
BestTxtDefense: raw_text BESTIARY_DEFENSE
BestTxtEvade:   raw_text BESTIARY_EVADE
BestTxtMagPwr:  raw_text BESTIARY_MAG_PWR
BestTxtMagDef:  raw_text BESTIARY_MAG_DEF
BestTxtMBlock:  raw_text BESTIARY_MBLOCK
BestTxtGp:      raw_text BESTIARY_GP
BestTxtExp:     raw_text BESTIARY_EXP
BestTxtNull:    raw_text BESTIARY_NULL
BestTxtWeak:    raw_text BESTIARY_WEAK
BestTxtAbsorb:  raw_text BESTIARY_ABSORB
BestTxtPercent: raw_text BESTIARY_PERCENT
BestTxtSlash:   raw_text BESTIARY_SLASH

; SNES status names (the battle menu's)
BestStatusName:
        .incbin "assets/text/status_name.bin"

.endif  ; LANG_EN
