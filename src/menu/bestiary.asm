; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: menu/bestiary.asm                                                    |
; |                                                                            |
; | description: bestiary (config menu): monster list and detail screens       |
; +----------------------------------------------------------------------------+

; It opens from the config menu (live kill counts) or from the load screen's
; Extra choice (the counts of a chosen save slot, read from its SAVE_EX
; copy without loading the game).  The screens are Advance's, laid out on
; the 256x224 screen as the other menus.
;
; The menu states (bank $c3) handle the input; the drawing code and the data
; are in their own bank (segment bestiary_code), called with jsl.
;
; List: Advance's order (assets/data/battle_ex/bestiary.bin), 9 rows of a
; scrolling list: three stars before a monster slain at least once (their
; colours cycle), its number, name and number slain (BESTIARY_KILLS,
; counted in ex/cactuar_ex.asm).  Up/down move the cursor and scroll by one
; at the ends (wrapping from the first entry to the last), L/R (left/right)
; scroll by 9, A opens a monster slain at least once, B returns.
; Detail: the name and the picture (the monster on its battle background)
; on the left, a panel on the right: A cycles its pages (stats, steal and
; drops; elements; type and status immunity), L/R (left/right) go to the
; previous/next slain monster, B returns to the list.  Changing screens
; fades (the picture and the titles need the screen off).
;
; Graphics (tools/gba_best_gfx.py, from the user's GBA ROM, untracked): the
; stars, L/R tabs, A/B buttons and the scroll arrow are Advance's sprites,
; drawn here as bg tiles (no free sprite tiles on the load screen); the
; titles and the detail name are in Advance's 12-pixel font (best_big.bin),
; drawn into bg1 tiles while the screen is off.

.if LANG_EN

.include "src/text/monster_name.inc"
.include "src/text/item_name.inc"
.import MonsterProp, MonsterItems

BEST_ROWS = 9
BEST_TOP_MAX = BESTIARY_COUNT - BEST_ROWS
BEST_DETAIL_PAGES = 3
BEST_KILLS_MAX = 999                    ; Advance shows up to 999

; menu variables while the bestiary is open
zBestPage := z64                        ; music player: page
zBestMode := z65                        ; 0: list, 1-3: detail page,
                                        ; MUSIC_MODE: music player
; z4e: cursor row

; ram ($7f)
BEST_TOP = $7fa320                      ; +first entry shown
BEST_STARF = $7fa322                    ; star colour frame (0-67)
BEST_ACTIVE = $7fa324                   ; +BEST_MAGIC: the screen setup changed
BEST_SAVED = $7fa326                    ; zEnableHDMA bit 2 and z45 bit 0 before
BEST_TILE = $7fa328                     ; +big text: next bg1 tile
BEST_PEN = $7fa32a                      ; +big text: pen x
BEST_ARROWF = $7fa32c                   ; scroll arrow frame (0-23)
BEST_ARROWT = $7fa32e                   ; its tile bit (0 or 4)
BEST_SONG = $7fa330                     ; a monster's battle music is playing (its song id)
BEST_MAGIC = $b357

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
zBRowAddr := $f6                        ; +current line (bg buffer)
zBRows := $f8                           ; list rows drawn
zBCol := $f9                            ; text column (0 or 1)
zBBits := $fa                           ; element or item bits
zBDir := $fb                            ; 0: next, $ff: previous
zBDrawn := $fb                          ; two-column lists: entries drawn
zBProp := $fc                           ; +offset in MonsterProp (id * 32)
zBShowCursor := $ff                     ; $80: the cursor points at a part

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
        jsl     VwfInvalidate_ext       ; the bestiary uses the text tiles' vram
        lda     #1                      ; text in the GBA font (vwf.asm)
        sta     f:$7f0000+VWF_BEST
        ldy     zBKillOfs
        beq     @Config
        jsr     BestFromLoad            ; set up what the config menu sets up
@Config:
        jsr     DisableWindow2PosHDMA   ; the config menu's text mask
        lda     #$06                    ; no cursor (the tasks were reset)
        trb     z46
        jsr     LoadFontPal
        jsr     BestNormalHDMA          ; window gradient
        ldy     zZero
        sty     zBG1HScroll
        jsr     ClearBG2ScreenA
        lda     zBestMode
        bpl     @Bestiary
        lda     #0
        sta     f:$7f0000+VWF_LIM
        sta     f:$7f0000+VWF_LIM+1
        ldy     #$fffb
        sty     zBG1VScroll
        bit     zBestMode
        bvc     :+
        jmp     AchInitScreen           ; achieve.asm
:       jmp     MusicInitScreen         ; music.asm

; the windows reach the top and bottom rows: window 1 (the black border) off
@Bestiary:
        lda     zBestMode               ; detail: bg1 text out of the
        beq     :+                      ; picture's tiles $1a0-$27f
        lda     #1                      ; (vwf.asm)
:       sta     f:$7f0000+VWF_LIM
        lda     #0
        sta     f:$7f0000+VWF_LIM+1
        jsl     BestSaveSetup_ext
        jsr     DisableWindow1PosHDMA
        lda     zBestMode
        bne     @DWin
        ldy     #near BestTitleWindow
        jsr     DrawWindow
        ldy     #near BestSlainWindow
        jsr     DrawWindow
        ldy     #near BestListWindow
        jsr     DrawWindow
        ldy     #near BestHelpWindow
        bra     @Win
@DWin:  ldy     #near BestNameWindow
        jsr     DrawWindow
        ldy     #near BestPicWindow
        jsr     DrawWindow
        ldy     #near BestKeysWindow
        jsr     DrawWindow
        ldy     #near BestPanelWindow
@Win:   jsr     DrawWindow
        jsr     ClearBG1ScreenA
        jsr     ClearBG1ScreenB
        jsr     ClearBG3ScreenA
        jsr     ClearBG3ScreenB
        jsl     BestInitScreen_ext      ; graphics, palette, registers, titles
        lda     zBestMode
        beq     @List
        jsl     BestDrawDetail_ext      ; carry set: the cursor points at a part
        bcc     @Show
        jsr     BestCursorOn
        bra     @Show
@List:  jsr     BestShowList
        jsr     BestCursorOn
@Show:  jsr     TfrBG2ScreenAB
        jsr     TfrBG1ScreenAB
        jsr     TfrBG3ScreenAB
        lda     #1                      ; bg1 and bg3 tilemaps on alternate
        sta     f:$7f0000+VWF_ALTDMA    ; frames (vblank time)
        lda     #MENU_STATE::FADE_IN
        sta     zMenuState
        lda     #MENU_STATE::BESTIARY_SELECT
        sta     zNextMenuState
        jmp     EnableInterrupts

; ------------------------------------------------------------------------------

; [ menu state $7c: bestiary ]

        array_label MENU_STATE, MENU_STATE::BESTIARY_SELECT
BestiarySelect:
        lda     zBestMode
        bpl     :+
        jsr     InitDMA1BG1ScreenAB
        bit     zBestMode
        bvc     @Music
        jmp     AchInput                ; achieve.asm
@Music: jmp     MusicInput              ; music.asm
:       jsr     InitDMA1BG1ScreenA
        jsr     InitDMA2BG3ScreenA
        lda     zBestMode
        beq     :+
        jmp     BestDetailInput

; list: B returns to the config menu or the load screen
:       jsl     BestStarAnim_ext
        lda     zNewCtrlState_H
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

; up/down, L/R and left/right: cursor and scrolling
:       jsl     BestListInput_ext       ; a = 0: nothing moved
        beq     @A
        jsr     PlayMoveSfx
        ldy     #near BestListCursorPos
        jsr     UpdateCursorPos

; A: detail screen (monsters slain at least once)
@A:     lda     zNewCtrlState_L
        bit     #JOY_A
        beq     @Done
        jsl     BestEntrySlain_ext
        bcc     @Invalid
        jsr     PlaySelectSfx
        lda     #1
        sta     zBestMode
        lda     #$06                    ; hide the cursor
        trb     z46
        bra     BestFadeDetail
@Invalid:
        jmp     PlayInvalidSfx
@Done:  rts

; ------------------------------------------------------------------------------

; [ bestiary detail screen: input ]

BestDetailInput:
        lda     zNewCtrlState_H
        bit     #>JOY_B
        beq     :+
        jsr     PlayCancelSfx
        stz     zBestMode               ; the list
        lda     #$06                    ; hide the cursor
        trb     z46
        bra     BestFadeDetail

; A: next page of the panel
:       lda     zNewCtrlState_L
        bit     #JOY_A
        beq     :+
        jsr     PlayMoveSfx
        lda     zBestMode
        inc
        cmp     #BEST_DETAIL_PAGES + 1
        bne     @Page
        lda     #1
@Page:  sta     zBestMode
        jsl     BestDrawPanel_ext
        rts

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
        lda     #$06                    ; hide the cursor
        trb     z46
        bra     BestFadeDetail
@Done:  rts

; ------------------------------------------------------------------------------

; [ fade out, then BestiaryInit draws the screen (zBestMode) ]

BestFadeDetail:
        lda     #MENU_STATE::BESTIARY_INIT
        sta     zNextMenuState
        stz     zMenuState              ; MENU_STATE::FADE_OUT
        rts

; ------------------------------------------------------------------------------

; [ draw the list and place the cursor ]

BestShowList:
        jsl     BestDrawList_ext
        lda     z4e
        pha
        ldy     #near BestCursorProp
        jsr     LoadCursor
        pla
        sta     z4e
        ldy     #near BestListCursorPos
        jmp     UpdateCursorPos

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

; [ config menu: open the bestiary ]

SelectConfigOptionBestiary:
        jsr     PlaySelectSfx
        ldy     zZero
        sty     zBKillOfs               ; the live kill counts
        jsr     BestReset
        lda     z5f                     ; come back to config page 2
        ora     #$80
        sta     z5f
        lda     #MENU_STATE::BESTIARY_INIT
        sta     zNextMenuState
        stz     zMenuState              ; MENU_STATE::FADE_OUT
        rts

; [ open the list at its first entry ]

BestReset:
        stz     zBestMode
        stz     z4e
        lda     #0
        sta     f:BEST_TOP
        sta     f:BEST_TOP+1
        sta     f:BEST_ACTIVE
        sta     f:BEST_ACTIVE+1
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

; [ config menu / load screen init: undo the bestiary's screen setup ]

BestRestore:
        longa
        lda     f:BEST_ACTIVE
        cmp     #BEST_MAGIC
        shorta
        bne     @Done
        lda     #0
        sta     f:BEST_ACTIVE
        jsr     LoadFontPal             ; bg palette 1 (the icons)
        jsr     InitWindow1PosHDMA
        lda     f:BEST_SAVED
        eor     #BIT_2 | BIT_0
        and     #BIT_2
        trb     zEnableHDMA             ; off again if it was off
        lda     f:BEST_SAVED
        eor     #BIT_0
        and     #BIT_0
        trb     z45                     ; palette dma off if it was off
        lda     #BIT_5                  ; the picture's color window
        trb     zEnableHDMA
        lda     #$3f
        sta     hW12SEL
        lda     #$33
        sta     hW34SEL
        sta     hWOBJSEL
        lda     #$80
        sta     hCGSWSEL
        ldy     zZero
        sty     zBG2VScroll
@Done:  rts

; ------------------------------------------------------------------------------

BestCursorProp:
        cursor_prop {0, 0}, {1, BEST_ROWS}, NO_XY_WRAP

; music player
BestCursorPos:
        .repeat BEST_ROWS, i
        cursor_pos {16, 57 + i * 16}
        .endrep

BestListCursorPos:
        .repeat BEST_ROWS, i
        cursor_pos {42, 57 + i * 16}
        .endrep

BestHeaderWindow:                       window_pos BG2A, {1, 1}, {28, 2}

; list
BestTitleWindow:                        window_pos BG2A, {1, 0}, {28, 1}
BestSlainWindow:                        window_pos BG2A, {1, 3}, {28, 1}
BestListWindow:                         window_pos BG2A, {1, 6}, {28, 17}
BestHelpWindow:                         window_pos BG2A, {1, 25}, {28, 1}

; detail
BestNameWindow:                         window_pos BG2A, {1, 0}, {13, 1}
BestPicWindow:                          window_pos BG2A, {1, 3}, {13, 20}
BestKeysWindow:                         window_pos BG2A, {1, 25}, {13, 1}
BestPanelWindow:                        window_pos BG2A, {16, 0}, {13, 26}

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
        jsr     BestRestore
        lda     #$03
        sta     hBG1SC
        ldy     zZero
        sty     zBG2VScroll
        sty     zBG3VScroll
        rts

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


; ==============================================================================

.segment "bestiary_code"

.a8
.i16

; ------------------------------------------------------------------------------

; bg buffer address of a tile
.define best_pos(xx, yy) near (BG_SCREEN::BG1A + (xx) * 2 + (yy) * 64)
.define best_pos_b(xx, yy) near (BG_SCREEN::BG1B + (xx) * 2 + (yy) * 64)
.define best_pos3(xx, yy) near (BG_SCREEN::BG3A + (xx) * 2 + (yy) * 64)
BEST_BG3_OFS = .loword(BG_SCREEN::BG3A - BG_SCREEN::BG1A)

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

.mac best_label3 label, xx, yy
        ldx     #best_pos3 xx, yy
        ldy     #near label
        jsr     BestPutStrY
.endmac

; draw a byte (3 digits) or word (5 digits) of the monster's properties,
; right-aligned, ending at column 29
.mac best_prop_byte ofs, yy
        ldx     zBProp
        lda     f:MonsterProp+ofs,x
        sta     zBNum
        stz     zBNum+1
        ldx     #best_pos 27, yy
        ldy     #3
        jsr     BestNum
.endmac

.mac best_prop_word ofs, yy
        ldx     zBProp
        longa
        lda     f:MonsterProp+ofs,x
        sta     zBNum
        shorta
        ldx     #best_pos 25, yy
        ldy     #5
        jsr     BestNum
.endmac

; graphics: bg1 tiles (4bpp, bg palette 1), the arrow on bg3 (palette 4)
BEST_ICON_VRAM = $6800                  ; bg1 tiles $180-$19f
BEST_ICON_TILE = $0180
BEST_ATTR = $2400                       ; priority, palette 1
BEST_ARROW_VRAM = $6a00                 ; bg3 tiles $140-$147 (list only)
BEST_ARROW_ATTR = $3140                 ; priority, palette 4
BEST_BIG_TILE = $0380                   ; big text: bg1 tiles $380- (vram
                                        ; $0800-, bg1 screens C/D, unused)
BEST_BIG_BUF = wBG1Tiles::ScreenC       ; big text: 1bpp body and shadow
BEST_BIG_COL = 48                       ; bytes per column (24 rows each)

; icon tiles (best_gfx.bin)
.enum BEST_ICON
        STARS = 0                       ; 4 x 2
        TAB_L = 8                       ; 2 x 2
        TAB_R = 12
        BTN_A = 16                      ; 2 x 3
        BTN_B = 22
        TAB_STARS = 28                  ; L tab over the stars' left column
        BLACK = 30                      ; the screen's left and right columns
.endenum

; tilemap entry of icon tile t
.define best_icon(t) BEST_ATTR | (BEST_ICON_TILE + (t))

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
        best_label_b BestTxtTitle, 4, 3 ; (the GBA list shows no count)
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
        best_label CfgTxtAutoDash, 4, 19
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
        best_label BestTxtOff, 22, 19
        lda     #0
        sta     f:$7f0000+VWF_BEST
        plb
        rtl
@On:    sta     zTextColor
        best_label BestTxtOn, 14, 19
        rts

BestTxtOn:      .byte   $8e,$a7,$00             ; On (the SNES config text)
BestTxtOff:     .byte   $8e,$9f,$9f,$00         ; Off

; ------------------------------------------------------------------------------

; [ BestiaryInit: remember the setup the bestiary changes ]

; zEnableHDMA bit 2 (window 1) and z45 bit 0 (palette dma), once per visit

BestSaveSetup_ext:
        longa
        lda     f:BEST_ACTIVE
        cmp     #BEST_MAGIC
        beq     @Done
        lda     #BEST_MAGIC
        sta     f:BEST_ACTIVE
        shorta
        lda     z45
        and     #BIT_0
        sta     f:BEST_SAVED
        lda     zEnableHDMA
        and     #BIT_2
        ora     f:BEST_SAVED
        sta     f:BEST_SAVED
        lda     #0                      ; the music playing is the menu's
        sta     f:BEST_SONG
; cgram to the palette buffer: palette dma every frame keeps it as it is
        lda     #0
        sta     f:hCGADD
        ldx     zZero
:       lda     f:hRCGDATA
        sta     f:wPalBuf,x
        inx
        cpx     #$0200
        bne     :-
        bra     BestSong
@Done:  shorta
; fallthrough

; [ ff6 advance: a monster's page plays its battle music, the list the music
;   from before (the field's, or the title's from the load screen) ]

BestSong:
        lda     zBestMode
        beq     @List
        jsr     BestGetEntry
        ldx     zBEntry
        lda     f:BestSongTbl,x
        cmp     f:BEST_SONG
        beq     @Rts
        sta     f:BEST_SONG
        bra     @Play
@List:  lda     f:BEST_SONG
        beq     @Rts
        lda     #0
        sta     f:BEST_SONG
        ldy     zBKillOfs               ; 0: opened from the config menu
        bne     @Title
        lda     $1f80                   ; the field's song
        bra     @Play
@Title: lda     #SONG::PRELUDE
@Play:  sta     $1301
        lda     #$10
        sta     $1300
        lda     #$ff                    ; full volume
        sta     $1302
        jsl     ExecSound_ext
@Rts:   rtl

; ------------------------------------------------------------------------------

; [ BestiaryInit: graphics, palette, registers, scrolling, list titles ]

; screen off

BestInitScreen_ext:
        phb
        lda     #$7e
        pha
        plb
        lda     #1                      ; palette dma every frame (star colours)
        tsb     z45
        longa
        lda     #$ffff                  ; one grid for the text, the windows
        sta     zBG1VScroll             ; and the icons
        sta     zBG2VScroll
        sta     zBG3VScroll
        stz     zBG3HScroll
        shorta

; registers: no window masks (window 1 is off), the color window is the
; picture (no window gradient on it)
        lda     #0
        sta     f:hW12SEL
        sta     f:hW34SEL
        lda     #$20                    ; no color math inside the color window
        sta     f:hCGSWSEL
        lda     #$03                    ; list: no color window
        sta     f:hWOBJSEL
        lda     zBestMode
        beq     @Gfx
        lda     #$83                    ; detail: window 2
        sta     f:hWOBJSEL
        lda     #$01                    ; window 2: hdma ch5
        sta     f:hDMA5::CTRL
        lda     #<hWH2
        sta     f:hDMA5::HREG
        longa
        lda     #.loword(BestPicWin2Tbl)
        sta     f:hDMA5::ADDR
        shorta
        lda     #^BestPicWin2Tbl
        sta     f:hDMA5::ADDR_B
        sta     f:hDMA5::HDMA_B
        lda     #BIT_5
        tsb     zEnableHDMA

; icons (bg1 tiles $180-$19f) and the arrow's two frames (bg3 tiles
; $140-$143, $144-$147)
@Gfx:   lda     #$80
        sta     f:hVMAINC
        longa
        lda     #BEST_ICON_VRAM
        sta     f:hVMADDL
        ldx     zZero
:       lda     f:BestGfx,x
        sta     f:hVMDATAL
        inx2
        cpx     #32 * 32
        bne     :-
        lda     #BEST_ARROW_VRAM
        sta     f:hVMADDL
:       lda     f:BestGfx,x
        sta     f:hVMDATAL
        inx2
        cpx     #32 * 32 + 128
        bne     :-

; bg palette 1
        ldx     zZero
:       lda     f:BestPal,x
        sta     f:wPalBuf::BGPal1,x
        inx2
        cpx     #32
        bne     :-
        shorta
        lda     #16
        sta     f:hCGADD
        ldx     zZero
:       lda     f:wPalBuf::BGPal1,x
        sta     f:hCGDATA
        inx
        cpx     #32
        bne     :-
        lda     #17 * 4 - 1             ; the star colours: first step next
        sta     f:BEST_STARF
        lda     #0
        sta     f:BEST_ARROWF
        longa
        lda     #0                      ; (the list is drawn before the first
        sta     f:BEST_ARROWT           ; frame sets it)
        lda     #BEST_BIG_TILE
        sta     f:BEST_TILE
        shorta
        jsr     BestEdges
        lda     zBestMode
        bne     @Done

; list titles
        jsr     BestBigClear
        ldx     #16
        jsr     BestSetPen
        ldy     #near BestTxtTitle
        jsr     BestBigStr
        lda     #1
        jsr     BestBigFlush
        jsr     BestBigClear
        ldx     #16
        jsr     BestSetPen
        ldy     #near BestTxtSlainAll
        jsr     BestBigStr
        jsr     BestPercent
        lda     #4
        jsr     BestBigFlush
@Done:  plb
        rtl

; [ black tiles in the screen's left and right columns (no window clips them) ]

BestEdges:
        longa
        ldx     #best_pos 0, 0
        lda     #best_icon BEST_ICON::BLACK
:       sta     a:0,x
        sta     a:31*2,x
        pha
        txa
        clc
        adc     #64
        tax
        pla
        cpx     #best_pos 0, 28
        bne     :-
        shorta
        rts

; window 2 = the picture (color window): columns 1-15, rows 3-24
BestPicWin2Tbl:
        hdma_2byte 24, {$ff, $00}
        hdma_2byte 88, {1 * 8, 16 * 8 - 1}
        hdma_2byte 88, {1 * 8, 16 * 8 - 1}
        hdma_2byte 24, {$ff, $00}
        hdma_end

; ------------------------------------------------------------------------------

; [ percentage of entries slain at least once, big font, x 192-239 ]

; digits right-aligned in 12-pixel cells, then %, as Advance

BestPercent:
        jsr     BestCountSlain          ; n * 100 / 384 = n * 25 / 96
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
        ldx     #228
        jsr     BestSetPen
        lda     f:BestTxtPercent
        jsr     BestBigChar
        ldx     #216
        stx     zBDest
@Digit: ldx     zBDest
        jsr     BestSetPen
        longa
        lda     zBNum
        ldx     zZero
:       cmp     #10
        bcc     :+
        sbc     #10
        inx
        bra     :-
:       stx     zBNum
        shorta
        clc
        adc     #$b4                    ; "0"
        jsr     BestBigChar
        longa
        lda     zBDest
        sec
        sbc     #12
        sta     zBDest
        lda     zBNum
        shorta
        bne     @Digit
        rts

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

; carry set on return if it moved (BEST_TOP and z4e updated, the cursor
; keeps its row where it can)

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
        stx     zBEntry
        lda     z4e
        and     #$00ff
        sta     zBTmp
        lda     zBEntry
        sec
        sbc     zBTmp
        bcs     :+
        lda     #0
:       cmp     #BEST_TOP_MAX + 1
        bcc     :+
        lda     #BEST_TOP_MAX
:       sta     f:BEST_TOP
        eor     #$ffff
        sec
        adc     zBEntry                 ; entry - top
        shorta
        sta     z4e
        sec
        rtl

; ------------------------------------------------------------------------------

; [ entry under the cursor: zBEntry, zBId, zBKills ]

BestGetEntry:
        longa
        lda     z4e
        and     #$00ff
        clc
        adc     f:BEST_TOP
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

; [ list: input ]

; up/down move the cursor and scroll by one at the ends (the first entry and
; the last wrap), L/R and left/right scroll by 9 (at the start or the end:
; the other end); the list is redrawn when it scrolls
; a = 0 (z flag set) if nothing moved

BestListInput_ext:
        phb
        lda     #$7e
        pha
        plb
        longa
        lda     f:BEST_TOP
        sta     zBTmp2                  ; top before
        shorta
        lda     z4e
        sta     zBRows                  ; row before
        lda     zRepCtrlState_L
        and     #JOY_L
        bne     @L
        lda     zRepCtrlState_L
        and     #JOY_R
        bne     @R
        lda     zRepCtrlState_H
        bit     #>JOY_LEFT
        bne     @L
        bit     #>JOY_RIGHT
        bne     @R
        bit     #>JOY_UP
        bne     @Up
        bit     #>JOY_DOWN
        bne     @Down
        bra     @Check
@Up:    lda     z4e
        beq     :+
        dec     z4e
        bra     @Check
:       longa
        lda     f:BEST_TOP
        beq     @End                    ; first entry: the last one
        dec
        bra     @SetTop
        .a8
@Down:  lda     z4e
        cmp     #BEST_ROWS - 1
        beq     :+
        inc     z4e
        bra     @Check
:       longa
        lda     f:BEST_TOP
        cmp     #BEST_TOP_MAX
        beq     @Start                  ; last entry: the first one
        inc
        bra     @SetTop
@L:     longa
        lda     f:BEST_TOP
        beq     @End
        sec
        sbc     #BEST_ROWS
        bcs     @SetTop
        lda     #0
        bra     @SetTop
@R:     longa
        lda     f:BEST_TOP
        cmp     #BEST_TOP_MAX
        beq     @Start
        clc
        adc     #BEST_ROWS
        cmp     #BEST_TOP_MAX + 1
        bcc     @SetTop
        lda     #BEST_TOP_MAX
        bra     @SetTop
@End:   lda     #BEST_TOP_MAX
        sta     f:BEST_TOP
        shorta
        lda     #BEST_ROWS - 1
        sta     z4e
        bra     @Check
@Start: lda     #0
        sta     f:BEST_TOP
        shorta
        stz     z4e
        bra     @Check
@SetTop:
        sta     f:BEST_TOP
        shorta
@Check: longa
        lda     f:BEST_TOP
        cmp     zBTmp2
        shorta
        beq     :+
        jsr     BestDrawList
        plb
        lda     #2
        rtl
:       lda     z4e
        cmp     zBRows
        beq     :+
        plb
        lda     #1
        rtl
:       plb
        lda     #0
        rtl

; ------------------------------------------------------------------------------

; [ list: star colours (every frame) ]

; 17 steps of 4 frames: all three stars together, then a wave (left to right)

BestStarAnim_ext:
        lda     f:BEST_STARF
        inc
        cmp     #17 * 4
        bcc     :+
        lda     #0
:       sta     f:BEST_STARF
        bit     #3
        bne     @Done
        longa
        and     #$00fc                  ; step * 4
        tax
        lda     f:BestStarSteps,x
        jsr     BestStarColor
        sta     f:wPalBuf::BGPal1 + 10 * 2 ; outline
        lda     f:BestStarSteps+1,x
        jsr     BestStarColor
        sta     f:wPalBuf::BGPal1 + 11 * 2 ; left star
        lda     f:BestStarSteps+2,x
        jsr     BestStarColor
        sta     f:wPalBuf::BGPal1 + 12 * 2
        lda     f:BestStarSteps+3,x
        jsr     BestStarColor
        sta     f:wPalBuf::BGPal1 + 13 * 2 ; right star
        shorta
@Done:

; scroll arrows: Advance's obj $25 for 16 frames, then obj $26 for 8 (tile
; bit 2 picks the frame; an empty cell stays empty)
        lda     f:BEST_ARROWF
        inc
        cmp     #24
        bcc     :+
        lda     #0
:       sta     f:BEST_ARROWF
        cmp     #16                     ; carry: second frame
        longa
        lda     #0
        bcc     :+
        lda     #4
:       sta     f:BEST_ARROWT
        shorta
        jsr     BestArrowFrame
        rtl

; [ scroll arrows: show the current frame ]

BestArrowFrame:
        longa
        ldx     zZero
@Cell:  lda     f:BestArrowCells,x
        phx
        tax
        lda     f:wBG3Tiles::ScreenA,x
        beq     :+
        and     #$fffb
        ora     f:BEST_ARROWT
        sta     f:wBG3Tiles::ScreenA,x
:       plx
        inx2
        cpx     #16
        bne     @Cell
        shorta
        rts

; the arrows' bg3 cells (offsets in the screen)
BestArrowCells:
        .word   24 * 2 + 5 * 64, 25 * 2 + 5 * 64, 24 * 2 + 6 * 64, 25 * 2 + 6 * 64
        .word   24 * 2 + 24 * 64, 25 * 2 + 24 * 64, 24 * 2 + 25 * 64, 25 * 2 + 25 * 64

        .a16
BestStarColor:
        phx
        and     #$00ff
        asl
        tax
        lda     f:BestPal + 32,x        ; orange, yellow, white, black, blue
        plx
        rts
        .a8

; outline, left, middle, right star (0 orange, 1 yellow, 2 white, 3 black,
; 4 blue): Advance's sprite frames (white/yellow/orange stars with a black
; outline, white with a blue one)
BestStarSteps:
        .byte   3, 1, 1, 1
        .byte   3, 2, 2, 2
        .byte   4, 2, 2, 2
        .byte   4, 2, 2, 2
        .byte   3, 2, 2, 2
        .byte   3, 1, 1, 1
        .repeat 5
        .byte   3, 0, 0, 0
        .endrep
        .byte   3, 1, 0, 0
        .byte   3, 2, 1, 0
        .byte   3, 1, 2, 1
        .byte   3, 0, 1, 2
        .byte   3, 0, 0, 1
        .byte   3, 0, 0, 0

; ------------------------------------------------------------------------------

; [ draw the list ]

BestDrawList_ext:
        phb
        lda     #$7e                    ; data bank: the bg buffers
        pha
        plb
        jsr     BestDrawList
        plb
        rtl

BestDrawList:
        lda     #BG1_TEXT_COLOR::DEFAULT
        sta     zTextColor

; bg1 rows 6-27 (the titles are above)
        longa
        ldx     #best_pos 0, 6
:       stz     a:0,x
        inx2
        cpx     #best_pos 0, 28
        bne     :-

; scroll arrows (bg3): up above the list, down on its bottom border
        ldy     zZero
        lda     f:BEST_TOP
        beq     :+
        ldy     #BEST_ARROW_ATTR
:       tya
        sta     a:best_pos3 24, 5
        beq     :+
        inc
:       sta     a:best_pos3 25, 5
        beq     :+
        inc
:       sta     a:best_pos3 24, 6
        beq     :+
        inc
:       sta     a:best_pos3 25, 6
        ldy     zZero
        lda     f:BEST_TOP
        cmp     #BEST_TOP_MAX
        beq     :+
        ldy     #BEST_ARROW_ATTR | $8000 ; v-flip: the rows swap
:       tya
        sta     a:best_pos3 24, 25
        beq     :+
        inc
:       sta     a:best_pos3 25, 25
        beq     :+
        inc
:       sta     a:best_pos3 24, 24
        beq     :+
        inc
:       sta     a:best_pos3 25, 24
        shorta
        jsr     BestArrowFrame
        longa

; rows
        lda     f:BEST_TOP
        sta     zBEntry
        lda     #best_pos 0, 7
        sta     zBRowAddr
        shorta
        stz     zBRows
@Row:   jsr     BestDrawListRow
        longa
        inc     zBEntry
        lda     zBRowAddr
        clc
        adc     #2 * 64                 ; two lines down
        sta     zBRowAddr
        shorta
        inc     zBRows
        lda     zBRows
        cmp     #BEST_ROWS
        bne     @Row

; tabs, buttons and the screen edges
        longa
        ldx     #BestListTiles - BestTiles
        jsr     BestPutTiles
        lda     f:BEST_TOP              ; the L tab in front of the first
        asl                             ; row's stars
        tax
        jsr     BestReadKills
        beq     :+
        lda     #best_icon BEST_ICON::TAB_STARS
        sta     a:best_pos 2, 6
        inc
        sta     a:best_pos 2, 7
:       shorta
        jsr     BestEdges
        best_label BestTxtSelect, 4, 26
        best_label BestTxtBack, 26, 26
        rts

; ------------------------------------------------------------------------------

; [ draw one row of the list (entry zBEntry at line zBRowAddr) ]

BestDrawListRow:
        jsr     BestLoadEntry
        jsr     BestDrawEntryNum
        longa
        lda     zBRowAddr
        clc
        adc     #11 * 2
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
        adc     #21 * 2
        tax
        shorta
        ldy     #3
        jsr     BestNum

; three stars (the line above and this one, columns 2-5)
        longa
        lda     zBRowAddr
        sec
        sbc     #64 - 2 * 2
        tax
        lda     #best_icon BEST_ICON::STARS
        ldy     #4
:       sta     a:0,x
        clc
        adc     #4
        sta     a:64,x
        sec
        sbc     #3
        inx2
        dey
        bne     :-
        shorta
        rts

; ------------------------------------------------------------------------------

; [ draw the entry number (zBEntry + 1): one digit per column, 7-9 ]

BestDrawEntryNum:
        longa
        lda     zBEntry
        inc
        ldx     #4                      ; BestPow10: 100, 10, 1
@Digit: ldy     zZero
:       cmp     f:BestPow10,x
        bcc     :+
        sbc     f:BestPow10,x
        iny
        bra     :-
:       pha                             ; the rest
        phx
        sty     zBNum
        txa
        clc
        adc     zBRowAddr
        adc     #(7 - 2) * 2            ; 100: column 7
        tax
        shorta
        lda     #$80
        sta     zBZero
        ldy     #1
        jsr     BestNum
        longa
        plx
        pla
        inx2
        cpx     #10
        bne     @Digit
        shorta
        rts

; ------------------------------------------------------------------------------

; [ icon tiles: x = offset in BestTiles (16-bit accumulator) ]

        .a16
BestPutTiles:
@Loop:  lda     f:BestTiles,x
        beq     @Done
        tay
        lda     f:BestTiles+2,x
        sta     a:0,y
        inx4
        bra     @Loop
@Done:  rts
        .a8

.mac best_tile xx, yy, tt
        .addr   best_pos xx, yy
        .word   best_icon tt
.endmac

.mac best_block2 xx, yy, tt
        best_tile xx, yy, tt
        best_tile xx + 1, yy, tt + 1
        best_tile xx, yy + 1, tt + 2
        best_tile xx + 1, yy + 1, tt + 3
.endmac

.mac best_block3 xx, yy, tt
        best_block2 xx, yy, tt
        best_tile xx, yy + 2, tt + 4
        best_tile xx + 1, yy + 2, tt + 5
.endmac

BestTiles:
BestListTiles:
        best_block2 1, 6, BEST_ICON::TAB_L
        best_block2 29, 6, BEST_ICON::TAB_R
        best_block3 2, 25, BEST_ICON::BTN_A
        best_block3 24, 25, BEST_ICON::BTN_B
        .word   0
BestDetailTiles:
        best_block2 1, 3, BEST_ICON::TAB_L
        best_block2 14, 3, BEST_ICON::TAB_R
        best_block3 2, 25, BEST_ICON::BTN_A
        best_block3 10, 25, BEST_ICON::BTN_B
        .word   0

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

; [ draw the detail screen ]

; screen off; carry set on return: show the cursor at z55/z57 (tier parts)

BestDrawDetail_ext:
        phb
        lda     #$7e                    ; data bank: the bg buffers
        pha
        plb
        stz     zBShowCursor
        jsr     BestGetEntry
        jsr     BestDrawName
        longa
        ldx     #BestDetailTiles - BestTiles
        jsr     BestPutTiles
        shorta
        lda     #BG1_TEXT_COLOR::DEFAULT
        sta     zTextColor
        best_label BestTxtMore, 4, 26
        best_label BestTxtBack, 12, 26
        jsr     BestDrawPanel
        jsr     BestDrawPicture
        longa                           ; the L/R tabs lie over the picture
        ldx     #BestDetailTiles - BestTiles
        jsr     BestPutTiles
        shorta
        plb
        lda     zBShowCursor
        asl
        rtl

; [ A: the next page of the panel ]

BestDrawPanel_ext:
        phb
        lda     #$7e
        pha
        plb
        jsr     BestGetEntry
        jsr     BestDrawPanel
        plb
        rtl

; ------------------------------------------------------------------------------

; [ detail: the monster's name, big font, centred in the name window ]

zKOfs := $ee                            ; +glyph offset
zKShift := $f2                          ; +pen x & 7
zKCell := $f4                           ; +bitmap offset of the pen's column
zKLow := $f6                            ; +bits shifted out (third column)
zKPlane := $f8                          ; +body (0) or shadow (24) rows
zKRow := $fa                            ; +bitmap row of glyph row 0 (y)

BestDrawName:
        jsr     BestBigClear
        ldy     #6                      ; 6 pixels down (as Advance)
        sty     zKRow
        jsr     BestNamePtr
        jsr     BestBigWidth            ; x = width
        longa
        txa
        lsr
        eor     #$ffff
        sec
        adc     #68                     ; window centre (columns 1-15)
        tax
        shorta
        jsr     BestSetPen
        jsr     BestBigPtr
        lda     #0
        jmp     BestBigFlush

; [ [zBPtr], zBLen = the monster's name, Advance's full name if it has one ]

BestNamePtr:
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

; length without the trailing spaces, fingerprint (as vwf.asm)
        longa
        stz     zBLen
        ldy     #MONSTER_NAME::ITEM_SIZE
:       dey
        bpl     :+
        jmp     @Short                  ; (no name)
:       lda     [zBPtr],y
        and     #$00ff
        cmp     #$00fe
        bcs     :--
        iny
        sty     zBLen
        stz     zBTmp
        ldy     zZero
@Fp:    lda     [zBPtr],y
        and     #$00ff
        cmp     #$00fe                  ; the space inside names
        bne     :+
        lda     #$00ff
:       sta     zBTmp2
        lda     zBTmp
        asl
        adc     #0
        clc
        adc     zBTmp2
        sta     zBTmp
        iny
        cpy     zBLen
        bne     @Fp

; full name: VwfLong (vwf.asm; bucket = fingerprint & $3f)
        and     #$003f
        asl
        tax
        lda     f:VwfLong,x
@Entry: beq     @Short
        tax
        lda     f:VwfLong+2,x           ; fingerprint
        cmp     zBTmp
        bne     @Next
        lda     f:VwfLong+4,x           ; short length
        and     #$00ff
        cmp     zBLen
        bne     @Next
        phx
        ldy     zZero
@Cmp:   lda     [zBPtr],y
        and     #$00ff
        cmp     #$00fe
        bne     :+
        lda     #$00ff
:       sta     zBTmp2
        lda     f:VwfLong+5,x
        and     #$00ff
        cmp     zBTmp2
        bne     @No
        inx
        iny
        cpy     zBLen
        bne     @Cmp
        pla
        lda     f:VwfLong+5,x           ; full length
        and     #$00ff
        sta     zBLen
        txa
        clc
        adc     #.loword(VwfLong) + 7
        sta     zBPtr
        shorta
        lda     #^VwfLong
        sta     zBPtr+2
        rts
        .a16
@No:    plx
@Next:  lda     f:VwfLong,x             ; next entry
        bra     @Entry
@Short: shorta
        rts

; ------------------------------------------------------------------------------

; [ detail: draw the panel page (zBestMode 1-3) ]

BestDrawPanel:
        longa
        lda     zBId
        asl
        asl
        asl
        asl
        asl
        sta     zBProp                  ; offset of the monster's properties

; clear the panel (bg1 and bg3, columns 17-29, rows 1-26)
        ldx     #best_pos 17, 1
@Clr:   ldy     #13
:       stz     a:0,x
        stz     a:BEST_BG3_OFS,x
        inx2
        dey
        bne     :-
        txa
        clc
        adc     #64 - 26
        tax
        cpx     #best_pos 17, 27
        bne     @Clr
        shorta
        lda     zBestMode
        cmp     #2
        bcc     BestDrawStatPage
        bne     :+
        jmp     BestDrawElemPage
:       jmp     BestDrawTypePage

; ------------------------------------------------------------------------------

; [ panel page 1: stats, steal and drops ]

; labels yellow on bg3 (column 17), values on bg1 (right-aligned at 29)

BestDrawStatPage:
        lda     #BG3_TEXT_COLOR::YELLOW
        sta     zTextColor
        best_label3 BestTxtSlain, 17, 1
        best_label3 BestTxtLevel, 17, 3
        best_label3 BestTxtHp, 17, 4
        best_label3 BestTxtMp, 17, 5
        best_label3 BestTxtAttack, 17, 6
        best_label3 BestTxtDefense, 17, 7
        best_label3 BestTxtEvasion, 17, 8
        best_label3 BestTxtMagic, 17, 9
        best_label3 BestTxtMagDef, 17, 10
        best_label3 BestTxtMagEva, 17, 11
        best_label3 BestTxtGil, 17, 12
        best_label3 BestTxtExp, 17, 13
        best_label3 BestTxtSteal, 17, 15
        best_label3 BestTxtDrops, 17, 18
        lda     #BG1_TEXT_COLOR::DEFAULT
        sta     zTextColor
        jsr     BestKillsNum
        ldx     #best_pos 27, 1
        ldy     #3
        jsr     BestNum
        ldx     zBEntry
        lda     f:BestiaryBG,x
        bpl     @Values
        ldx     #best_pos 27, 3         ; Advance hides them (Kefka)
@Hide:  phx
        ldy     #near BestTxtHidden
        jsr     BestPutStrY
        longa
        pla
        clc
        adc     #64
        tax
        shorta
        cpx     #best_pos 27, 14
        bne     @Hide
        ldx     #best_pos 19, 16
        ldy     #near BestTxtHidden
        jsr     BestPutStrY
        ldx     #best_pos 19, 19
        ldy     #near BestTxtHidden
        jmp     BestPutStrY
@Values:
        best_prop_byte BEST_PROP::LEVEL, 3
        best_prop_word BEST_PROP::HP, 4
        best_prop_word BEST_PROP::MP, 5
        best_prop_byte BEST_PROP::ATTACK, 6
        best_prop_byte BEST_PROP::DEFENSE, 7
        best_prop_byte BEST_PROP::EVADE, 8
        best_prop_byte BEST_PROP::MAG_PWR, 9
        best_prop_byte BEST_PROP::MAG_DEF, 10
        best_prop_byte BEST_PROP::MBLOCK, 11
        best_prop_word BEST_PROP::GIL, 12
        best_prop_word BEST_PROP::EXP, 13

; steal (rare, common) and drops (rare, common), names at column 19
        longa
        lda     zBId
        asl
        asl
        sta     zBTmp2                  ; offset in MonsterItems
        lda     #best_pos 19, 16
        sta     zBRowAddr
        shorta
        jsr     BestDrawItems
        ldx     zBTmp2
        inx2
        stx     zBTmp2
        ldy     #best_pos 19, 19
        sty     zBRowAddr
        jmp     BestDrawItems

; ------------------------------------------------------------------------------

; [ draw two items (MonsterItems + zBTmp2), one per line from zBRowAddr ]

BestDrawItems:
        stz     zBCol                   ; items drawn
        ldx     zBTmp2
        lda     f:MonsterItems,x
        jsr     BestDrawItem
        ldx     zBTmp2
        lda     f:MonsterItems+1,x
        cmp     f:MonsterItems,x        ; the same item twice: once (as
        beq     :+                      ; Advance)
        jsr     BestDrawItem
:       lda     zBCol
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

; [ panel page 2: elements ]

BestDrawElemPage:
        lda     #BG3_TEXT_COLOR::DEFAULT
        sta     zTextColor
        best_label3 BestTxtElem, 18, 1
        ldy     #best_pos 0, 3
        sty     zBRowAddr
        ldx     zBProp
        lda     f:MonsterProp+BEST_PROP::ELEM_NULL,x
        ldy     #near BestTxtImmune
        jsr     BestDrawElemList
        ldy     #best_pos 0, 9
        sty     zBRowAddr
        ldx     zBProp
        lda     f:MonsterProp+BEST_PROP::ELEM_WEAK,x
        ldy     #near BestTxtWeak
        jsr     BestDrawElemList
        ldy     #best_pos 0, 15
        sty     zBRowAddr
        ldx     zBProp
        lda     f:MonsterProp+BEST_PROP::ELEM_ABSORB,x
        ldy     #near BestTxtAbsorb
        jmp     BestDrawElemList

; ------------------------------------------------------------------------------

; [ draw a label (y) and the elements in a (bits 0-7), two per line ]

BestDrawElemList:
        sta     zBBits
        jsr     BestLineLabel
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

; [ panel page 3: type and status immunity ]

BestDrawTypePage:
        ldy     #best_pos 0, 1
        sty     zBRowAddr
        ldy     #near BestTxtType
        jsr     BestLineLabel
        ldx     zBProp
        lda     f:MonsterProp+BEST_PROP::FLAGS,x
        sta     zBBits
        and     #MONSTER_FLAG::HUMAN | MONSTER_FLAG::UNDEAD
        bne     :+
        ldx     #best_pos 18, 2
        ldy     #near BestTxtNone
        jsr     BestPutStrY
        bra     @Status
:       lda     zBBits
        and     #MONSTER_FLAG::HUMAN
        beq     :+
        longa
        lda     zBRowAddr
        clc
        adc     #18 * 2
        tax
        shorta
        ldy     #near BestTxtHuman
        jsr     BestPutStrY
        jsr     BestNextLine
:       lda     zBBits
        and     #MONSTER_FLAG::UNDEAD
        beq     @Status
        longa
        lda     zBRowAddr
        clc
        adc     #18 * 2
        tax
        shorta
        ldy     #near BestTxtUndead
        jsr     BestPutStrY

; status immunity: the statuses Advance lists
@Status:
        ldy     #best_pos 0, 5
        sty     zBRowAddr
        ldy     #near BestTxtStatus
        jsr     BestLineLabel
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
        lda     1,s                     ; status name (entry x / 2)
        lsr
        sta     f:hWRMPYA
        lda     #BESTIARY_STATUS_SIZE
        sta     f:hWRMPYB
        jsr     BestColumnPos
        longa
        lda     f:hRDMPYL
        clc
        adc     #near BestTxtStatusTbl
        tay
        shorta
        jsr     BestPutStrY
        jsr     BestNextColumn
@Next:  plx
        inx
        inx
        cpx     #BestStatusTblEnd - BestStatusTbl
        bne     @Loop
        jmp     BestEndColumns

; property offset, mask (BestTxtStatusTbl's order)
.mac best_status ofs, bit
        .byte   BEST_PROP::IMMUNE1 + ofs, 1 << bit
.endmac

BestStatusTbl:
        best_status 0, 0                ; darkness
        best_status 0, 2                ; poison
        best_status 0, 5                ; imp
        best_status 0, 6                ; petrify
        best_status 0, 7                ; death
        best_status 1, 3                ; silence
        best_status 1, 4                ; berserk
        best_status 1, 5                ; confusion
        best_status 1, 7                ; sleep
        best_status 2, 2                ; slow
        best_status 2, 4                ; stop
BestStatusTblEnd:

; ------------------------------------------------------------------------------

; [ two-column lists: label line, columns 18 and 24, 8-pixel lines ]

; draw label y (yellow, bg3) at column 17 of line zBRowAddr, next line,
; white bg1 text from there
BestLineLabel:
        lda     #BG3_TEXT_COLOR::YELLOW
        sta     zTextColor
        longa
        lda     zBRowAddr
        clc
        adc     #17 * 2 + BEST_BG3_OFS
        tax
        shorta
        jsr     BestPutStrY
        lda     #BG1_TEXT_COLOR::DEFAULT
        sta     zTextColor
        jmp     BestNextLine

; x = position of column zBCol on line zBRowAddr
BestColumnPos:
        longa
        lda     zBCol
        and     #$00ff
        beq     :+
        lda     #6 * 2
:       clc
        adc     #18 * 2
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
        lda     zBDrawn
        bne     :+
        longa
        lda     zBRowAddr
        clc
        adc     #18 * 2
        tax
        shorta
        ldy     #near BestTxtNone
        jmp     BestPutStrY
:       rts

; zBRowAddr = next line
BestNextLine:
        longa
        lda     zBRowAddr
        clc
        adc     #64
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

; [ draw an item name (a) at x, without its icon (as Advance) ]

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
        lda     [zBPtr]
        cmp     #$ff
        beq     :+
        dex2                            ; icon at the column before the name
        jmp     BestPutStr
:       longa                           ; no icon
        inc     zBPtr
        shorta
        dec     zBLen
        jmp     BestPutStr

; ------------------------------------------------------------------------------

; [ draw text ]

; BestPutStrY: y = text in this bank (zero-terminated), x = bg buffer address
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
        lda     f:$7f0000+VWF_BEST      ; the GBA font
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

; [ big text: Advance's 12-pixel font (best_big.bin) ]

; Glyphs are or'ed into a 1bpp body and shadow bitmap (BEST_BIG_BUF: per
; screen column 24 rows of body, then 24 of shadow), then BestBigFlush
; makes bg1 tiles of the non-empty 8x8 cells (body colour 14, shadow 15 of
; palette 1), writes them to vram (screen off) and puts them in the bg1
; buffer.


; [ clear the bitmap ]

BestBigClear:
        longa
        ldx     zZero
:       stz     near BEST_BIG_BUF,x
        inx2
        cpx     #32 * BEST_BIG_COL
        bne     :-
        stz     zKRow
        shorta
        rts

; [ pen x = x ]

BestSetPen:
        longa
        txa
        sta     f:BEST_PEN
        shorta
        rts

; [ draw text y (this bank, zero-terminated) ]

BestBigStr:
        sty     zBPtr
        lda     #^BestiaryOrder
        sta     zBPtr+2
        ldy     #$00ff
        sty     zBLen

; [ draw [zBPtr], at most zBLen characters ]

BestBigPtr:
        ldy     zZero
@Loop:  lda     [zBPtr],y
        beq     @Done
        phy
        jsr     BestBigChar
        ply
        iny
        cpy     zBLen
        bne     @Loop
@Done:  rts

; [ x = width of [zBPtr], at most zBLen characters ]

BestBigWidth:
        stz     zBTmp2
        stz     zBTmp2+1
        ldy     zZero
        ldx     zZero
@Loop:  lda     [zBPtr],y
        beq     @Done
        phy
        jsr     BestBigGlyph
        lda     f:BestBigFont,x         ; width
        ply
        longa
        and     #$00ff
        clc
        adc     zBTmp2
        sta     zBTmp2
        shorta
        iny
        cpy     zBLen
        bne     @Loop
@Done:  ldx     zBTmp2
        rts

; [ x = offset of glyph a in BestBigFont (49 bytes each), zBTmp2 kept ]

BestBigGlyph:
        cmp     #$80
        bcs     :+
        lda     #$ff                    ; (no glyph: a space)
:       longa
        and     #$00ff
        sec
        sbc     #$0080
        sta     zKOfs
        asl
        asl
        asl
        asl
        pha                             ; * 16
        asl
        clc
        adc     1,s                     ; * 48
        adc     zKOfs                   ; * 49
        tax
        pla
        shorta
        rts

; [ draw character a at the pen, move the pen ]

BestBigChar:
        jsr     BestBigGlyph
        longa
        lda     f:BEST_PEN
        and     #7
        sta     zKShift
        lda     f:BEST_PEN
        lsr
        lsr
        lsr
        and     #$001f
        sta     zKCell
        asl
        adc     zKCell                  ; * 3
        asl
        asl
        asl
        asl                             ; * 48
        sta     zKCell
        lda     f:BestBigFont,x         ; width
        and     #$00ff
        clc
        adc     f:BEST_PEN
        sta     f:BEST_PEN
        inx                             ; body rows
        ldy     zZero
@Row:   stz     zKPlane
        lda     f:BestBigFont,x
        jsr     BestBigRow
        lda     #24
        sta     zKPlane
        lda     f:BestBigFont+24,x      ; shadow rows
        jsr     BestBigRow
        inx2
        iny
        cpy     #12
        bne     @Row
        shorta
        rts

; [ or row a (16 pixels, bit 15 left) into the bitmap: row y, zKPlane ]

        .a16
BestBigRow:
        phx
        stz     zKLow
        ldx     zKShift
        beq     @Put
:       lsr
        ror     zKLow
        dex
        bne     :-
@Put:   pha
        tya
        clc
        adc     zKCell
        adc     zKRow
        adc     zKPlane
        tax
        pla
        shorta
        xba                             ; the pen's column
        ora     near BEST_BIG_BUF,x
        sta     near BEST_BIG_BUF,x
        xba                             ; next column
        ora     near BEST_BIG_BUF+BEST_BIG_COL,x
        sta     near BEST_BIG_BUF+BEST_BIG_COL,x
        lda     zKLow+1                 ; the one after
        ora     near BEST_BIG_BUF+BEST_BIG_COL*2,x
        sta     near BEST_BIG_BUF+BEST_BIG_COL*2,x
        longa
        plx
        rts
        .a8

; [ make the tiles: a = bg1 row of bitmap row 0 (3 rows) ]

BestBigFlush:
        longa
        and     #$00ff
        xba
        lsr
        lsr                             ; row * 64
        clc
        adc     #near BG_SCREEN::BG1A
        sta     zKLow                   ; tilemap: column 0, top row
        ldx     zZero                   ; bitmap: column 0
@Col:   stz     zKPlane                 ; tile row 0-2
@Tile:  lda     zKPlane
        asl
        asl
        asl
        sta     zKShift
        txa
        clc
        adc     zKShift
        tay                             ; bitmap offset of the tile
        lda     near BEST_BIG_BUF,y
        ora     near BEST_BIG_BUF+2,y
        ora     near BEST_BIG_BUF+4,y
        ora     near BEST_BIG_BUF+6,y
        ora     near BEST_BIG_BUF+24,y
        ora     near BEST_BIG_BUF+26,y
        ora     near BEST_BIG_BUF+28,y
        ora     near BEST_BIG_BUF+30,y
        bne     :+
        jmp     @Next
:       lda     f:BEST_TILE             ; vram
        asl
        asl
        asl
        asl
        clc
        adc     #$5000
        and     #$7fff
        sta     f:hVMADDL
        phx
        ldx     #8                      ; planes 0-1
@P01:   shorta
        lda     near BEST_BIG_BUF+24,y ; shadow
        ora     near BEST_BIG_BUF,y    ; or body
        sta     zKCell+1
        lda     near BEST_BIG_BUF,y
        eor     #$ff
        and     near BEST_BIG_BUF+24,y ; shadow, not body
        sta     zKCell
        longa
        lda     zKCell
        sta     f:hVMDATAL
        iny
        dex
        bne     @P01
        tya
        sec
        sbc     #8
        tay
        ldx     #8                      ; planes 2-3
@P23:   shorta
        lda     near BEST_BIG_BUF+24,y
        ora     near BEST_BIG_BUF,y
        sta     zKCell
        sta     zKCell+1
        longa
        lda     zKCell
        sta     f:hVMDATAL
        iny
        dex
        bne     @P23
        plx
        lda     zKPlane                 ; tilemap entry
        xba
        lsr
        lsr
        clc
        adc     zKLow
        tay
        lda     f:BEST_TILE
        ora     #BEST_ATTR
        sta     a:0,y
        lda     f:BEST_TILE
        inc
        sta     f:BEST_TILE
@Next:  inc     zKPlane
        lda     zKPlane
        cmp     #3
        beq     :+
        jmp     @Tile
:       inc     zKLow
        inc     zKLow
        txa
        clc
        adc     #BEST_BIG_COL
        tax
        cpx     #32 * BEST_BIG_COL
        beq     :+
        jmp     @Col
:       shorta
        rts

; ------------------------------------------------------------------------------

; [ detail: monster picture ]

; Only the tiles the stencil marks are loaded, to vram $6a00-$77ff (bg1
; tiles $1a0-$27f, unused by the menus that reach the config menu; the
; largest monster, Kaiser Dragon, has 210 of the 224 tiles).  The palette
; goes to bg palette 5 (unused in the menu).  The picture is centred in the
; picture window, cut to its inside.  Writes vram and cgram directly (screen
; off).

BEST_PIC_VRAM = $6a00
BEST_PIC_TILE = (BEST_PIC_VRAM - $5000) / 16
BEST_PIC_MAX = ($7800 - BEST_PIC_VRAM) / 16
BEST_PIC_ATTR = $2000 | (5 << 10)       ; priority, palette 5
BEST_PIC_PAL = 5 * 16                   ; cgram color number

; picture area (tiles): as in Advance the picture has no frame, it fills
; the picture window frame and all (columns 1-15, rows 3-24)
BEST_PIC_X = 1
BEST_PIC_Y = 3
BEST_PIC_W = 15
BEST_PIC_H = 22

zPGfx := $ea                            ; +graphics index (bit 15: 3bpp)
zPTile := $ec                           ; +next tilemap entry
zPRow := $ee                            ; +stencil row (bit 15: column 0)
zPOrgX := $f0                           ; +screen column of stencil column 0
zPStn := $f2                            ; ++stencil ($f2-$f4)
zPSize := $f5                           ; stencil width and height (8 or 16)
zPR := $f6                              ; stencil row
zPC := $f7                              ; stencil column counter
zPOr := $f8                             ; +all rows or'ed
zPMinRow := $fa                         ; first row used
zPMaxRow := $fb                         ; last row used
zPMinCol := $fc                         ; first column used
zPMaxCol := $fd                         ; last column used
zPOrgY := $fe                           ; screen row of stencil row 0 (signed)
zPX := $e2                              ; +screen column (zBId: read first)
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
        jmp     BestDrawBG              ; empty stencil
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

; stencil column 0 at x = X + (W - width) / 2 - first column (signed),
;                row 0 at y = Y + (H - height) / 2 - first row
:       shorta
        lda     zPMinCol
        sec
        sbc     zPMaxCol                ; -(width - 1)
        clc
        adc     #BEST_PIC_W - 1         ; W - width
        cmp     #$80                    ; / 2, signed
        ror
        clc
        adc     #BEST_PIC_X
        sec
        sbc     zPMinCol
        sta     zPOrgX
        stz     zPOrgX+1
        bpl     :+
        dec     zPOrgX+1
:       lda     zPMinRow
        sec
        sbc     zPMaxRow
        clc
        adc     #BEST_PIC_H - 1
        cmp     #$80
        ror
        clc
        adc     #BEST_PIC_Y
        sec
        sbc     zPMinRow
        sta     zPOrgY

; load the tiles the stencil marks inside the window, draw them
        longa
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
        lda     zPOrgX
        sta     zPX
        shorta
        lda     zPR                     ; screen row inside the window?
        clc
        adc     zPOrgY
        sec
        sbc     #BEST_PIC_Y
        cmp     #BEST_PIC_H
        bcc     :+
        lda     #$ff                    ; no
:       sta     zPMinRow                ; (row - Y, or $ff)
        lda     zPSize
        sta     zPC
@Col:   longa
        asl     zPRow
        bcc     @Next
        lda     zPMinRow
        and     #$00ff
        cmp     #$00ff
        beq     @Skip
        lda     zPX
        sec
        sbc     #BEST_PIC_X
        cmp     #BEST_PIC_W
        bcs     @Skip
        lda     zPMinRow                ; bg1 buffer address
        and     #$00ff
        clc
        adc     #BEST_PIC_Y
        asl
        asl
        asl
        asl
        asl
        clc
        adc     zPX
        asl
        clc
        adc     #near BG_SCREEN::BG1A
        tax
        lda     zPTile
        cmp     #BEST_PIC_ATTR | (BEST_PIC_TILE + BEST_PIC_MAX)
        bcc     :+
@Full:
        bra     @Skip                   ; no room left (no monster needs more)
:       sta     a:0,x
        inc     zPTile
        jsr     BestPicTile
        bra     @Next
@Skip:  jsr     BestPicSkip
@Next:  inc     zPX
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

; [ a tile outside the window: y moves past it ]

BestPicSkip:
        tya
        clc
        adc     #24
        bit     zPGfx
        bmi     :+
        adc     #8
:       tay
        rts
        .a8

; ------------------------------------------------------------------------------

; [ detail picture of a final battle tier part ]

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
; pictures, in the tier art (columns line up, tier art row 0 is screen
; row 3); the cursor's hand is 1 pixel right of and 1 pixel above its
; position
BestTierCursor:
        .byte   98, 142 - 23            ; $157 short arm
        .byte   56, 162 - 23            ; $158 long arm
        .byte   80, 82 - 23             ; $159 face
        .byte   128, 162 - 23           ; $15a tiger
        .byte   104, 118 - 23           ; $15b tools
        .byte   48, 110 - 23            ; $15c magic
        .byte   128, 110 - 23           ; $15d hit
        .byte   60, 106 - 23            ; $15e girl
        .byte   88, 138 - 23            ; $15f sleep

        .a8

; ------------------------------------------------------------------------------

; [ detail picture: the battle background behind the monster ]

; Advance shows each monster on the battle background of a place where it
; is found (assets/data/battle_ex/bestiary_bg.bin, the same ids as the
; SNES).  It goes on bg2 (the window layer) under the monster: its tilemap
; (the last of its 19 rows repeated) fills the picture window's inside, its
; palettes 5-7 go to bg palettes 2-4 (only palette 0 has text here); the
; window gradient (color math on bg2) is off inside the window (color
; window 2).
;
; Only the tiles the window shows are loaded: first to vram $1800-$1fff and
; $0c00-$0fff (bg2 tiles $380-$3ff and $2c0-$2ff: the screens C/D of bg2 and
; bg1, unused by the config menu and reloaded by the menus that use them;
; $0800-$0bff has the name), then down from the top of the picture's tiles
; (bg2 tile $17f), above the monster's.
;
; The graphics and the tilemap are decompressed from the battle data to
; the bg1 and bg2 screen C/D buffers (unused here), cleared afterwards.

BEST_BG_ROWS = 19                       ; tilemap rows shown in battle
BEST_BG_PAL = 2                         ; battle palettes 5-7 -> 2-4
BEST_BG_BLANK = $17f                    ; tile index never loaded
BEST_BG_GFX = wBG1Tiles::ScreenC        ; decompressed graphics (4 KB)
BEST_BG_MAP = wBG2Tiles::ScreenC        ; decompressed tilemap (2 KB)
BEST_BG_REMAP = wBG2Tiles::ScreenD      ; bg2 tile of each tile index
BEST_BG_COL = BEST_PIC_X                ; tilemap column of the window's first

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
        and     #$007f                  ; (bit 7: stats hidden)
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
        adc     #near BEST_BG_MAP + BEST_BG_COL * 2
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

BEST_BG_SLOTS_B = 64                    ; vram $0c00-$0fff

BestBGSlotTile:
        cmp     #128
        bcs     :+
        adc     #$0380                  ; vram $1800
        rts
:       cmp     #128 + BEST_BG_SLOTS_B
        bcs     :+
        adc     #$0300 - 128 - BEST_BG_SLOTS_B ; vram $0c00 (carry clear)
        rts
:       eor     #$ffff
        sec
        adc     #BEST_PIC_TILE - $0100 + BEST_PIC_MAX - 1 + 128 + BEST_BG_SLOTS_B
        rts                             ; down from $17f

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

; ------------------------------------------------------------------------------

; Advance's order: monster id per entry (generated from the user's GBA ROM)
BestiaryOrder:
        .incbin "assets/data/battle_ex/bestiary.bin"

; battle background of each entry (generated from the user's GBA ROM)
BestiaryBG:
        .incbin "assets/data/battle_ex/bestiary_bg.bin"

; battle music of each entry (tools/gen_advance_events.py, untracked)
BestSongTbl:
        .incbin "assets/data/battle_ex/bestiary_song.bin"

; Advance's labels (generated from the user's GBA ROM)
.include "assets/data/battle_ex/bestiary_text.inc"

; the config menu's row
BestTxtPercent: raw_text BESTIARY_PERCENT
BestTxtSlash:   raw_text BESTIARY_SLASH
BestTxtHidden:  raw_text BESTIARY_HIDDEN

; graphics, palette, 12-pixel font (tools/gba_best_gfx.py, from the user's
; GBA ROM)
BestGfx:
        .incbin "assets/data/vwf/best_gfx.bin"
BestPal:
        .incbin "assets/data/vwf/best_pal.bin"
BestBigFont:
        .incbin "assets/data/vwf/best_big.bin"

.endif  ; LANG_EN
