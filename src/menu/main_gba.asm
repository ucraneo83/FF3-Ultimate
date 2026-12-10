; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: menu/main_gba.asm                                                    |
; |                                                                            |
; | description: main menu in the GBA layout (English)                         |
; +----------------------------------------------------------------------------+

; The GBA main menu: each character's class next to the name (where the status
; icons go, as in the Japanese SNES menu), and a column on the right with the
; commands, the location name and time / steps / gil.
; Bank $c3 is full: the code below (jsl, rtl) and its data are in the bestiary
; bank. It writes to the menu text buffer (hWMDATA, after InitTextBuf) and the
; caller draws it (DrawPosTextBuf).
; The class names come from the GBA menu text (assets/text_gba/menu_text.en.txt)
; and the location names from assets/data/vwf/locations.bin (both made by
; tools/gba_text_import.py from the GBA ROM, never committed).

.if LANG_EN

.segment "bestiary_code"

; ------------------------------------------------------------------------------

; [ L/R button icons (skills menu) ]

; the GBA shows small L and R buttons on the corners of the skills menu's
; option and character windows (L/R: previous/next character).  Drawn here as
; two 8x8 tiles each (9 lines; the skills menu's bg3 scroll is 2 lines), in
; codes the english small font leaves blank (no character uses them).

BUTTON_ICON_TILE        = $eb           ; L top, L bottom, R top, R bottom
STAR_ICON_TILE          = $ef           ; a cleared file (save_gba.asm)

; upload the icon tiles after the bg3 font (VwfReset_ext; a16, i16)
ButtonIconUpload:
        .a16
        .i16
        lda     #$6000 + BUTTON_ICON_TILE * 8
        sta     f:hVMADDL
        ldx     #0
:       lda     f:ButtonIconGfx,x
        sta     f:hVMDATAL
        inx
        inx
        cpx     #ButtonIconGfx_end - ButtonIconGfx
        bne     :-
        rts
        .a8

; 2bpp: a light box (colour 3) with a dark letter (colour 1)
ButtonIconGfx:
        .byte   $00, $00, $00, $00, $7e, $7e, $ff, $df, $ff, $df, $ff, $df, $ff, $df, $ff, $df  ; L top
        .byte   $ff, $c3, $ff, $ff, $7e, $7e, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00  ; L bottom
        .byte   $00, $00, $00, $00, $7e, $7e, $ff, $c7, $ff, $db, $ff, $db, $ff, $c7, $ff, $d7  ; R top
        .byte   $ff, $db, $ff, $ff, $7e, $7e, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00  ; R bottom
        .byte   $10, $10, $10, $10, $fe, $fe, $7c, $7c, $38, $38, $6c, $6c, $44, $44, $00, $00  ; star
ButtonIconGfx_end:

; draw the icons in the bg3 a buffer (skills menu, DrawSkillsWindow)
.proc SkillsLRIcons_ext
        php
        rep     #$20
        .a16
        lda     #BG3_TEXT_COLOR::DEFAULT << 8 | BUTTON_ICON_TILE
        sta     f:$7e0000 | .loword(BG_SCREEN::BG3A + 1 * 2 + 1 * 64)
        inc
        sta     f:$7e0000 | .loword(BG_SCREEN::BG3A + 1 * 2 + 2 * 64)
        inc
        sta     f:$7e0000 | .loword(BG_SCREEN::BG3A + 30 * 2 + 1 * 64)
        inc
        sta     f:$7e0000 | .loword(BG_SCREEN::BG3A + 30 * 2 + 2 * 64)
        plp
        rtl
        .a8
.endproc

; ------------------------------------------------------------------------------

LOC_MAPS                = $01af         ; maps 0-$19e and the 16 new ones
LOC_CELLS               = 9             ; the location window's width (72 px)
CLASS_CELLS             = 7

; ------------------------------------------------------------------------------

; [ text buffer: the character's class ]

;    y = character properties
; text: VWF_FIT, cells, class, $00 (an empty one clears the cells)

.proc CharClassBuf_ext
        .a8
        .i16
        tdc
        lda     $0000,y                 ; actor
        cmp     #CharClassIndexEnd - CharClassIndex
        bcs     None
        tax
        lda     f:CharClassIndex,x
        bmi     None
        asl
        tax
        longa
        lda     f:CharClassPtrs,x
        tax
        shorta
Loop:   lda     f:CharClassText,x
        sta     hWMDATA
        beq     Done
        inx
        bra     Loop
None:   lda     #VWF_FIT
        sta     hWMDATA
        lda     #CLASS_CELLS
        sta     hWMDATA
        stz     hWMDATA
Done:   rtl
.endproc

; GBA menu text 649-666 by actor ($ff: none)
CharClassIndex:
        .byte   0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13   ; party
        .byte   14, 15                  ; banon, leo
        .byte   16, 16                  ; ghosts
        .byte   10, 10, 10, 10, 10, 10, 10, 10, 10, 10        ; moogles (kupek-kamog)
        .byte   10                      ; mog (scenario select)
        .byte   0                       ; terra (intro)
        .byte   $ff                     ; maduin
        .byte   3                       ; shadow (colosseum)
        .byte   17, 17                  ; wedge, vicks
CharClassIndexEnd:
.assert CharClassIndexEnd - CharClassIndex = CHAR_PROP::VICKS + 1, error, "class table must cover every actor up to vicks"

CharClassPtrs:
        .repeat 18, i
        .addr   .ident(.sprintf("CharClass%dText", i)) - CharClassText
        .endrep

CharClassText:
CharClass0Text:         raw_text CHAR_CLASS_0
CharClass1Text:         raw_text CHAR_CLASS_1
CharClass2Text:         raw_text CHAR_CLASS_2
CharClass3Text:         raw_text CHAR_CLASS_3
CharClass4Text:         raw_text CHAR_CLASS_4
CharClass5Text:         raw_text CHAR_CLASS_5
CharClass6Text:         raw_text CHAR_CLASS_6
CharClass7Text:         raw_text CHAR_CLASS_7
CharClass8Text:         raw_text CHAR_CLASS_8
CharClass9Text:         raw_text CHAR_CLASS_9
CharClass10Text:        raw_text CHAR_CLASS_10
CharClass11Text:        raw_text CHAR_CLASS_11
CharClass12Text:        raw_text CHAR_CLASS_12
CharClass13Text:        raw_text CHAR_CLASS_13
CharClass14Text:        raw_text CHAR_CLASS_14
CharClass15Text:        raw_text CHAR_CLASS_15
CharClass16Text:        raw_text CHAR_CLASS_16
CharClass17Text:        raw_text CHAR_CLASS_17

; ------------------------------------------------------------------------------

; [ text buffer: a line of the location name ]

;    a = line (0 or 1)
; text: VWF_FIT, cells, line, $00 (an empty one clears the cells)

.proc LocLineBuf_ext
        .a8
        .i16
        pha
        jsr     LocRecord
        bcc     None
        pla
        beq     Copy
Skip:   lda     f:Locations,x           ; skip the first line
        inx
        cmp     #0
        bne     Skip
Copy:   lda     f:Locations,x
        sta     hWMDATA
        beq     Done
        inx
        bra     Copy
None:   pla
        lda     #VWF_FIT
        sta     hWMDATA
        lda     #LOC_CELLS
        sta     hWMDATA
        stz     hWMDATA
Done:   rtl
.endproc

; [ the current map's location record ]

; out: carry set: x = record (from Locations); clear: no name

.proc LocRecord
        longa
        lda     $1f64                   ; map index
        and     #$01ff
        cmp     #LOC_MAPS
        bcs     None
        asl
        tax
        lda     f:Locations,x
        beq     None
        tax
        shorta
        sec
        rts
None:   shorta
        clc
        rts
.endproc

; ------------------------------------------------------------------------------

; [ init bg3 vscroll hdma (main menu) ]

; the commands 13 pixels apart; a location name of one line 4 pixels down, in
; the middle of its window (main menu only: save / load keep the SNES table)

.proc InitMainMenuBG3VScrollHDMA_ext
        .a8
        .i16
        lda     #$02
        sta     hDMA5::CTRL
        lda     #<hBG3VOFS
        sta     hDMA5::HREG
        ldy     #.loword(MainMenuVScrollTbl)
        jsr     LocRecord
        bcc     Set                     ; no name
Skip:   lda     f:Locations,x           ; past the first line
        inx
        cmp     #0
        bne     Skip
        lda     f:Locations+2,x         ; the second line's first character
        bne     Set
        ldy     #.loword(MainMenuVScrollTbl1)
Set:    sty     hDMA5::ADDR
        lda     #^MainMenuVScrollTbl
        sta     hDMA5::ADDR_B
        sta     hDMA5::HDMA_B
        lda     #BIT_5
        tsb     zEnableHDMA
        rtl
.endproc

; the file screens: their texts and cursors are laid out for 13 pixels
.proc InitFileBG3VScrollHDMA_ext
        .a8
        .i16
        lda     #$02
        sta     hDMA5::CTRL
        lda     #<hBG3VOFS
        sta     hDMA5::HREG
        ldy     #.loword(FileVScrollTbl)
        jsr     LocRecord
        bcc     Set                     ; no name
Skip:   lda     f:Locations,x           ; past the first line
        inx
        cmp     #0
        bne     Skip
        lda     f:Locations+2,x         ; the second line's first character
        bne     Set
        ldy     #.loword(FileVScrollTbl1)
Set:    sty     hDMA5::ADDR
        lda     #^FileVScrollTbl
        sta     hDMA5::ADDR_B
        sta     hDMA5::HDMA_B
        lda     #BIT_5
        tsb     zEnableHDMA
        rtl
.endproc

; 9 commands 11 pixels apart from scanline 19: the first 8 on bg3 rows 1, 3
; .. 15 (blank rows between them; scroll 5k - 11), Save on row 29
.macro main_menu_cmds
        hdma_word 28, -11
        hdma_word 11, -6
        hdma_word 11, -1
        hdma_word 11, 4
        hdma_word 11, 9
        hdma_word 11, 14
        hdma_word 11, 19
        hdma_word 11, 24
        hdma_word 11, 232 - 107         ; Save (row 29) at scanline 107
        hdma_word 19, 208 - 116         ; blank bg3 rows 26-28
.endmac

MainMenuVScrollTbl:
        main_menu_cmds
        hdma_word 1, 0
        hdma_end

MainMenuVScrollTbl1:
        main_menu_cmds
        hdma_word 24, -4                ; bg3 rows 17-19: the location
        hdma_word 1, 0
        hdma_end

; file screens (save_gba.asm): 8 lines 13 pixels apart from scanline 21
; (scroll 3k - 13), as the main menu had before Achievements
FileVScrollTbl:
        hdma_word 31, -13
        hdma_word 13, -10
        hdma_word 13, -7
        hdma_word 13, -4
        hdma_word 13, -1
        hdma_word 13, 2
        hdma_word 13, 5
        hdma_word 13, 8
        hdma_word 13, 30                ; blank bg3 rows 19-20
        hdma_word 1, 0
        hdma_end

FileVScrollTbl1:
        hdma_word 31, -13
        hdma_word 13, -10
        hdma_word 13, -7
        hdma_word 13, -4
        hdma_word 13, -1
        hdma_word 13, 2
        hdma_word 13, 5
        hdma_word 13, 8
        hdma_word 13, 30                ; blank bg3 rows 19-20
        hdma_word 24, -4                ; bg3 rows 17-19: the location
        hdma_word 1, 0
        hdma_end

; ------------------------------------------------------------------------------

; per map: a word, the record's offset from Locations ($0000: no name); a
; record: two lines, each VWF_FIT, cells, text, $00 (the second may be empty)
Locations:
        .incbin "assets/data/vwf/locations.bin"

.segment "menu_code"

.endif
