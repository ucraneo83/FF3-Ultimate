; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: menu/button_gba.asm                                                  |
; |                                                                            |
; | description: the L, R, A and B buttons of the menus (English)              |
; +----------------------------------------------------------------------------+

; Advance's own pictures (tools/gba_best_gfx.py, from the user's GBA ROM), as
; 16x16 sprites drawn after every task's, so the hand is in front of them.
; A screen that shows buttons puts a mark (a blank bg3 character) for each one
; in the bg3 a buffer, with its texts. A button is drawn as long as its mark is
; there: it goes when the screen's texts are cleared or scrolled away.
; Tiles: free ones of the character sprites' area (LoadCharGfx fills columns
; 0-3 and 8-11). Colours 1-10 of the hand's palette (it uses 12-15); the party
; menu has a character palette there, loaded again by PARTY_STATUS_RETURN.

.if LANG_EN

.segment "bestiary_code"

BUTTON_MARK_TILE        = $eb           ; $eb-$ee: L, R, A, B (blank)
STAR_ICON_TILE          = $ef           ; a cleared file (save_gba.asm)
BUTTON_VRAM             = $3640         ; sprite tiles $164-$167, $174-$177
BUTTON_VRAM2            = $3840         ; $184-$187, $194-$197

.enum BUTTON
        PIC_L
        PIC_R
        PIC_A
        PIC_B
.endenum

; ------------------------------------------------------------------------------

; [ upload the marks' and the star's tiles after the bg3 font ]

; VwfReset_ext; a16, i16

ButtonIconUpload:
        .a16
        .i16
        lda     #$6000 + BUTTON_MARK_TILE * 8
        sta     f:hVMADDL
        ldx     #4 * 8
        lda     #0
:       sta     f:hVMDATAL
        dex
        bne     :-
:       lda     f:StarIconGfx,x         ; (x = 0)
        sta     f:hVMDATAL
        inx
        inx
        cpx     #StarIconGfx_end - StarIconGfx
        bne     :-
        rts
        .a8

StarIconGfx:
        .byte   $10, $10, $10, $10, $fe, $fe, $7c, $7c, $38, $38, $6c, $6c, $44, $44, $00, $00
StarIconGfx_end:

; ------------------------------------------------------------------------------

; [ upload the buttons' sprite tiles (end of LoadCharGfx, screen off) ]

        .a8
        .i16
.proc ButtonGfx_ext
        php
        longa
        ldx     #0
        lda     #BUTTON_VRAM            ; L, R, then A, B: two rows of 4 tiles
        jsr     Row
        lda     #BUTTON_VRAM + $0100
        jsr     Row
        lda     #BUTTON_VRAM2
        jsr     Row
        lda     #BUTTON_VRAM2 + $0100
        jsr     Row
        plp
        rtl

        .a16
Row:    sta     f:hVMADDL
        ldy     #4 * 16
:       lda     f:ButtonGfx,x
        sta     f:hVMDATAL
        inx
        inx
        dey
        bne     :-
        rts
        .a8
.endproc

; ------------------------------------------------------------------------------

; [ put the marks of a screen in the bg3 a buffer, load the colours ]

; a = BUTTONS (menu_const.inc); keeps x, y

        .a8
        .i16
.proc ButtonMarks_ext
        php
        phx
        phy
        longa
        and     #$00ff
        asl
        tax
        lda     f:ButtonGroupTbl+2,x    ; the next group's offset
        pha
        lda     f:ButtonGroupTbl,x
        tax
Loop:   phx
        lda     f:ButtonTbl,x
        pha
        lda     f:ButtonTbl+2,x
        plx
        sta     f:$7e0000,x
        pla
        clc
        adc     #8
        tax
        cmp     1,s
        bne     Loop
        pla

        ldx     #0
Pal:    lda     f:ButtonPal,x
        sta     f:wPalBuf::SpritePal7+2,x
        inx
        inx
        cpx     #10 * 2
        bne     Pal
        ply
        plx
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ draw the buttons marked in the bg3 a buffer (end of ExecTasks) ]

        .a8
        .i16
.proc ButtonSprites_ext
        lda     f:r0200                 ; menus without a bg3 a text buffer or
        cmp     #MENU_TYPE::NAME_CHANGE ; without these tiles
        beq     Skip
        cmp     #MENU_TYPE::SHOP
        beq     Skip
        cmp     #MENU_TYPE::BUSHIDO_NAME
        bne     :+
Skip:   rtl
:       php
        phb
        lda     #$7e
        pha
        plb
        longa
        lda     z:zBG3HScroll           ; the bg3 a screen is not shown (the
        bne     Done                    ; lists of the abilities menu)
        tax
Loop:   lda     f:ButtonTbl,x
        tay
        lda     a:$0000,y
        cmp     f:ButtonTbl+2,x
        bne     Next
        lda     z:zMenuState            ; the item list: L/R are its pages
        and     #$00ff
        cmp     #MENU_STATE::EQUIP_ITEM_SELECT
        beq     Next
        cmp     #MENU_STATE::RELIC_ITEM_SELECT
        beq     Next
        lda     z:zNumUnusedSprites
        beq     Done
        dec     z:zNumUnusedSprites
        lda     f:ButtonTbl+4,x
        sta     (zSpritePtr)
        inc     z:zSpritePtr
        inc     z:zSpritePtr
        lda     f:ButtonTbl+6,x
        sta     (zSpritePtr)
        inc     z:zSpritePtr
        inc     z:zSpritePtr
        phx
        lda     z:zSpriteHiCounter
        and     #$00ff
        tax
        shorta
        lda     f:LargeSpriteTbl,x
        ora     z:zSpriteHiVal
        sta     z:zSpriteHiVal
        sta     (zSpriteHiPtr)
        dec     z:zSpriteHiCounter
        bpl     :+
        lda     #3
        sta     z:zSpriteHiCounter
        stz     z:zSpriteHiVal
        longa
        inc     z:zSpriteHiPtr
:       longa
        plx
Next:   txa
        clc
        adc     #8
        tax
        cpx     #ButtonTbl_end - ButtonTbl
        bne     Loop
Done:   plb
        plp
        rtl
        .a8
.endproc

; ------------------------------------------------------------------------------

; the marks: bg3 a cell, character, sprite position, tile and attributes

.mac button_sprite xx, yy, id, sx, sy
        .word   .loword(BG_SCREEN::BG3A + (xx) * 2 + (yy) * 64)
        .byte   BUTTON_MARK_TILE + BUTTON::id, BG3_TEXT_COLOR::DEFAULT
        .byte   sx, sy
        .word   $3f64 + (BUTTON::id & 1) * 2 + (BUTTON::id >> 1) * $20
.endmac

ButtonTbl:
ButtonTblSkills:
        button_sprite 1, 1, PIC_L, 8, 7
        button_sprite 30, 1, PIC_R, 232, 7
ButtonTblEquip:                         ; its windows are 32 columns wide
        button_sprite 0, 0, PIC_L, 0, 7
        button_sprite 31, 0, PIC_R, 240, 7
ButtonTblStatus:                        ; (both pages)
        button_sprite 1, 0, PIC_L, 8, 7
        button_sprite 30, 0, PIC_R, 232, 7
        button_sprite 2, 0, PIC_A, 184, 197
ButtonTblTarget:                        ; the rest: before the button's text
        button_sprite 21, 23, PIC_A, 168, 181
        button_sprite 21, 25, PIC_B, 168, 197
ButtonTblConfig:
        button_sprite 23, 22, PIC_A, 184, 176
        button_sprite 23, 26, PIC_B, 184, 192
ButtonTblColors:
        button_sprite 23, 5, PIC_L, 184, 36
        button_sprite 24, 5, PIC_R, 184, 48
ButtonTblFile:
        button_sprite 21, 9, PIC_A, 168, 73
        button_sprite 21, 11, PIC_B, 168, 89
ButtonTbl_end:

ButtonGroupTbl:
        .word   ButtonTblSkills - ButtonTbl
        .word   ButtonTblEquip - ButtonTbl
        .word   ButtonTblStatus - ButtonTbl
        .word   ButtonTblTarget - ButtonTbl
        .word   ButtonTblConfig - ButtonTbl
        .word   ButtonTblColors - ButtonTbl
        .word   ButtonTblFile - ButtonTbl
        .word   ButtonTbl_end - ButtonTbl

ButtonGfx:
        .incbin "assets/data/vwf/btn_gfx.bin"
ButtonPal:
        .incbin "assets/data/vwf/btn_pal.bin"

.segment "menu_code"

.endif
