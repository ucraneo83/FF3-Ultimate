; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: menu/music.asm                                                       |
; |                                                                            |
; | description: music player (load screen, Extra)                             |
; +----------------------------------------------------------------------------+

; It shares the bestiary's menu states: zBestMode = MUSIC_MODE selects it
; (menu/bestiary.asm).  Up/down move the cursor, L/R and left/right turn the
; page, A plays the song, B returns to the load screen (the title music
; starts again if a song was chosen).  Drawing and data share the bestiary's
; bank.

.if LANG_EN

MUSIC_MODE = $80                        ; zBestMode
MUSIC_ROWS = 6

; ==============================================================================

.segment "menu_code"

.a8
.i16

; ------------------------------------------------------------------------------

; [ load screen, extra menu: open the music player ]

MusicOpen:
        jsr     PlaySelectSfx
        ldy     #$ffff                  ; opened from the load screen
        sty     zBKillOfs
        lda     #MUSIC_MODE
        sta     zBestMode
        stz     zBestPage
        stz     z4e
        stz     zSong                   ; the title music is playing
        lda     #MENU_STATE::BESTIARY_INIT
        sta     zNextMenuState
        lda     #MENU_STATE::SAVE_FADE_OUT
        sta     zMenuState
        rts

; ------------------------------------------------------------------------------

; [ the rest of BestiaryInit ]

MusicInitScreen:
        ldy     #near BestHeaderWindow
        jsr     DrawWindow
        ldy     #near MusicListWindow
        jsr     DrawWindow
        ldy     #near MusicNowWindow
        jsr     DrawWindow
        jsr     TfrBG2ScreenAB
        jsr     ClearBG1ScreenB
        jsr     ClearBG3ScreenA
        jsr     ClearBG3ScreenB
        jsr     TfrBG3ScreenAB
        jsr     MusicShowList
        jsr     BestCursorOn
        jsr     TfrBG1ScreenAB
        lda     #MENU_STATE::FADE_IN
        sta     zMenuState
        lda     #MENU_STATE::BESTIARY_SELECT
        sta     zNextMenuState
        jmp     EnableInterrupts

; ------------------------------------------------------------------------------

; [ input ]

MusicInput:
        lda     zNewCtrlState_H
        bit     #>JOY_B
        beq     @NotBack
        jsr     PlayCancelSfx
        lda     zSong
        beq     @Leave
        lda     #SONG::PRELUDE          ; the title music again
        sta     $1301
        lda     #$10
        sta     $1300
        lda     #$80
        sta     $1302
        jsl     ExecSound_ext
@Leave: lda     #MENU_STATE::LOAD_INIT
        sta     zNextMenuState
        stz     zMenuState              ; MENU_STATE::FADE_OUT
        rts

; L/R or left/right: previous/next page
@NotBack:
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
        jsr     MusicPrevPage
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
        jsr     MusicNextPage
        stz     z4e
        bra     @Cursor
@Prev:  jsr     MusicPrevPage
        bra     @Cursor
@Next:  jsr     MusicNextPage
        bra     @Cursor
@Move:  jsr     MoveCursor
@Cursor:
        ldy     #near BestCursorPos
        jsr     UpdateCursorPos

; A: play the song under the cursor
        lda     zNewCtrlState_L
        bit     #JOY_A
        beq     @Done
        jsl     MusicCursorSong_ext     ; A: song id
        sta     zSong
        sta     $1301
        lda     #$10
        sta     $1300
        lda     #$ff                    ; full volume
        sta     $1302
        jsl     ExecSound_ext
        jmp     MusicShowList
@Done:  rts

; ------------------------------------------------------------------------------

MusicPrevPage:
        jsr     PlayMoveSfx
        lda     zBestPage
        bne     :+
        lda     #MUSIC_PAGES
:       dec
        sta     zBestPage
        jmp     MusicShowList

MusicNextPage:
        jsr     PlayMoveSfx
        lda     zBestPage
        inc
        cmp     #MUSIC_PAGES
        bne     :+
        clr_a
:       sta     zBestPage
        jmp     MusicShowList

; ------------------------------------------------------------------------------

; [ draw the screen and keep the cursor on the page ]

MusicShowList:
        jsr     ClearBG1ScreenA
        jsl     MusicDraw_ext           ; A: rows on this page
        pha
        lda     z4e
        pha
        ldy     #near MusicCursorProp
        jsr     LoadCursor
        pla
        sta     z4e
        pla
        sta     z54
        cmp     z4e
        beq     @Clamp
        bcs     @Place
@Clamp: dec
        sta     z4e
@Place: ldy     #near BestCursorPos
        jmp     UpdateCursorPos

; ------------------------------------------------------------------------------

MusicCursorProp:
        cursor_prop {0, 0}, {1, MUSIC_ROWS}, NO_XY_WRAP

MusicListWindow:                        window_pos BG2A, {1, 5}, {28, 14}
MusicNowWindow:                         window_pos BG2A, {1, 21}, {28, 4}

; ==============================================================================

.segment "bestiary_code"

.a8
.i16

; ------------------------------------------------------------------------------

; [ song id under the cursor (A) ]

MusicCursorSong_ext:
        jsr     MusicFirstEntry
        clc
        adc     z4e
        longa
        and     #$00ff
        tax
        shorta
        lda     f:MusicSongTbl,x
        rtl

; A = first entry of the page
MusicFirstEntry:
        lda     zBestPage
        asl
        clc
        adc     zBestPage               ; page * 3
        asl                             ; page * 6
        rts
.assert MUSIC_ROWS = 6, error, "MusicFirstEntry"

; ------------------------------------------------------------------------------

; [ draw the music player (bg1 buffer); returns the rows listed in A ]

MusicDraw_ext:
        phb
        lda     #$7e
        pha
        plb
        lda     #BG1_TEXT_COLOR::TEAL
        sta     zTextColor
        best_label MusicTxtTitle, 2, 2
        best_label MusicTxtNow, 3, 22
        lda     #BG1_TEXT_COLOR::DEFAULT
        sta     zTextColor

; page number
        stz     zBZero
        stz     zBNum+1
        lda     zBestPage
        inc
        sta     zBNum
        ldx     #best_pos 24, 2
        ldy     #2
        jsr     BestNum
        best_label MusicTxtSlash, 26, 2
        lda     #MUSIC_PAGES
        sta     zBNum
        stz     zBNum+1
        ldx     #best_pos 27, 2
        ldy     #2
        jsr     BestNum

; rows
        jsr     MusicFirstEntry
        longa
        and     #$00ff
        sta     zBEntry
        lda     #best_pos 0, 7
        sta     zBRowAddr
        shorta
        stz     zBRows
@Loop:  lda     zBEntry
        cmp     #MUSIC_COUNT
        bcs     @Rows
        lda     #BG1_TEXT_COLOR::DEFAULT
        ldx     zBEntry
        pha
        lda     f:MusicSongTbl,x
        cmp     zSong                   ; the song playing is teal
        bne     :+
        pla
        lda     #BG1_TEXT_COLOR::TEAL
        pha
:       pla
        sta     zTextColor
        longa
        lda     zBEntry
        inc
        sta     zBNum
        lda     zBRowAddr
        clc
        adc     #4 * 2
        tax
        shorta
        lda     #$80                    ; "01"
        sta     zBZero
        ldy     #2
        jsr     BestNum
        longa
        lda     zBRowAddr
        clc
        adc     #7 * 2
        tax
        shorta
        lda     zBEntry
        jsr     MusicPutTitle
        longa
        inc     zBEntry
        lda     zBRowAddr
        clc
        adc     #2 * 64                 ; two lines down
        sta     zBRowAddr
        shorta
        inc     zBRows
        lda     zBRows
        cmp     #MUSIC_ROWS
        bne     @Loop

; now playing
@Rows:  lda     #BG1_TEXT_COLOR::DEFAULT
        sta     zTextColor
        lda     zSong
        beq     @None
        ldx     zZero
@Find:  lda     f:MusicSongTbl,x
        cmp     zSong
        beq     @Found
        inx
        cpx     #MUSIC_COUNT
        bne     @Find
        bra     @None
@Found: txa
        ldx     #best_pos 3, 24
        jsr     MusicPutTitle
        bra     @Done
@None:  best_label MusicTxtNone, 3, 24
@Done:  plb
        lda     zBRows
        rtl

; ------------------------------------------------------------------------------

; [ draw the title of entry A at x (bg1 buffer) ]

MusicPutTitle:
        phx
        sta     f:hWRMPYA
        lda     #MUSIC_TITLE_SIZE
        sta     f:hWRMPYB
        nop                             ; wait 8 cycles
        nop
        nop
        longa
        lda     f:hRDMPYL
        clc
        adc     #near MusicTitleTbl
        tay
        shorta
        plx
        jmp     BestPutStrY

; ------------------------------------------------------------------------------

.include "assets/data/battle_ex/music_text.inc"

MUSIC_PAGES = (MUSIC_COUNT + MUSIC_ROWS - 1) / MUSIC_ROWS

MusicTxtTitle:  raw_text MUSIC_TITLE
MusicTxtNow:    raw_text MUSIC_NOW
MusicTxtNone:   raw_text MUSIC_NONE
MusicTxtSlash:  raw_text MUSIC_SLASH

.endif  ; LANG_EN
