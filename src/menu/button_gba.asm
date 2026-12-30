; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: menu/button_gba.asm                                                  |
; |                                                                            |
; | description: the buttons and control pads of the menus (English)           |
; +----------------------------------------------------------------------------+

; Advance's own pictures (tools/gba_best_gfx.py, from the user's GBA ROM), as
; 16x16 sprites drawn after every task's, so the hand is in front of them.
; A screen that shows buttons puts a mark (a blank bg3 character) for each one
; in the bg3 a buffer, with its texts. A button is drawn as long as its mark is
; there: it goes when the screen's texts are cleared or scrolled away.
; Tiles: free ones of the character sprites' area (LoadCharGfx fills columns
; 0-3 and 8-11). Colours 1-10 of the hand's palette (it uses 12-15); the party
; menu has a character palette there, loaded again by PARTY_STATUS_RETURN.
; The control pads have an arrow that slides out of them (36 frames), as on
; Advance's colour screens; the shop's pad has the four of them (Advance's has
; none). In the shop the pad's tiles are over the portraits' and its colours in
; sprite palette 0 (the portraits' too: none is shown there).

.if LANG_EN

.segment "bestiary_code"

BUTTON_MARK_TILE        = $eb           ; $eb-$ee: L, R, A, B (blank)
STAR_ICON_TILE          = $ef           ; a cleared file (save_gba.asm)
BUTTON_VRAM             = $3640         ; sprite tiles $164-$167, $174-$177
BUTTON_VRAM2            = $3840         ; $184-$187, $194-$197
PAD_TILE                = $16c          ; $16c, $16d, $17c, $17d
PAD_ARROW_TILE          = $1ac          ; $1ac-$1ae (right), $1af, $1cc, $1cd (up)
PAD_SELECT_TILE         = $1a4          ; $1a4-$1a7, $1b4
SHOP_PAD_TILE           = $060          ; $060, $061, $070, $071
SHOP_ARROW_TILE         = $062          ; $062-$064 (right), $065-$067 (up)
PAD_ARROWF              = $7fa318       ; the arrows' frame (0-35)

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
        ldx     #0                      ; control pad, arrows, SELECT
        lda     #$2000 + PAD_TILE * 16
        jsr     PadTiles2
        lda     #$2000 + (PAD_TILE + $10) * 16
        jsr     PadTiles2
        lda     #$2000 + PAD_ARROW_TILE * 16
        jsr     PadTiles4
        lda     #$2000 + (PAD_ARROW_TILE + $20) * 16
        jsr     PadTiles2
        lda     #$2000 + PAD_SELECT_TILE * 16
        jsr     PadTiles4
        lda     #$2000 + (PAD_SELECT_TILE + $10) * 16
        jsr     PadTiles1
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

; [ the shop's control pad: tiles and colours (screen off) ]

        .a8
        .i16
.proc ShopPadGfx_ext
        php
        lda     #128 + 1
        sta     f:hCGADD
        longa
        ldx     #0
        lda     #$2000 + SHOP_PAD_TILE * 16
        jsr     PadTiles2
        lda     #$2000 + (SHOP_PAD_TILE + $10) * 16
        jsr     PadTiles2
        lda     #$2000 + SHOP_ARROW_TILE * 16
        jsr     PadTiles4
        lda     #$2000 + (SHOP_ARROW_TILE + 4) * 16
        jsr     PadTiles2
        shorta
        ldx     #0
:       lda     f:ButtonPal,x
        sta     f:hCGDATA
        sta     f:$7e0000 + .loword(wPalBuf::SpritePal0) + 2,x
        inx
        cpx     #10 * 2
        bne     :-
        plp
        rtl
.endproc

; [ copy 4, 2 or 1 tiles of PadGfx to vram address a; x = offset (moves on) ]

        .a16
        .i16
PadTiles4:
        ldy     #4 * 16
        bra     PadTiles
PadTiles2:
        ldy     #2 * 16
        bra     PadTiles
PadTiles1:
        ldy     #16
PadTiles:
        sta     f:hVMADDL
:       lda     f:PadGfx,x
        sta     f:hVMDATAL
        inx
        inx
        dey
        bne     :-
        rts
        .a8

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
        adc     #BUTTON_SIZE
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

; with the screen off to the ppu too: the palette dma may be off before the
; next vblank (the abilities menu: the first visit showed white boxes)
        shorta
        lda     f:$7f0000+VWF_DIRECT
        beq     Done
        lda     #128 + 7 * 16 + 1
        sta     f:hCGADD
        ldx     #0
:       lda     f:ButtonPal,x
        sta     f:hCGDATA
        inx
        cpx     #10 * 2
        bne     :-
Done:   longa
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
        cmp     #MENU_TYPE::BUSHIDO_NAME
        bne     :+
Skip:   rtl
:       lda     f:PAD_ARROWF            ; the arrows' next frame (any value
        inc                             ; above 35, as before the first use,
        cmp     #36                     ; starts them again)
        bcc     :+
        lda     #0
:       sta     f:PAD_ARROWF
        php
        phb
        lda     #$7e
        pha
        plb
        longa
        lda     f:r0200                 ; this menu's part of the table
        and     #$00ff
        ldx     #0
        ldy     #ButtonTblShop - ButtonTbl
        cmp     #MENU_TYPE::SHOP
        bne     :+
        tyx
        ldy     #ButtonTbl_end - ButtonTbl
:       phy
        lda     z:zBG3HScroll           ; the bg3 a screen is not shown (the
        bne     Done                    ; lists of the abilities menu)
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
        jsr     Draw
Next:   txa
        clc
        adc     #BUTTON_SIZE
        tax
        cmp     1,s
        bne     Loop
Done:   ply
        plb
        plp
        rtl

; one sprite; keeps x

        .a16
Draw:   lda     f:ButtonTbl+8,x
        cmp     #BUTTON_ARROW
        bcs     Arrow
        lda     f:ButtonTbl+4,x
        sta     (zSpritePtr)
        inc     z:zSpritePtr
        inc     z:zSpritePtr
        lda     f:ButtonTbl+6,x
        bra     Tile
Arrow:  and     #$00ff                  ; its row of the arrow tables
        pha
        lda     f:PAD_ARROWF
        and     #$00fc                  ; 4 frames a step
        lsr
        clc
        adc     1,s
        sta     1,s
        phx
        tax
        lda     f:PadArrowPosTbl,x
        plx
        clc
        adc     f:ButtonTbl+4,x
        sta     (zSpritePtr)
        inc     z:zSpritePtr
        inc     z:zSpritePtr
        pla
        phx
        tax
        lda     f:PadArrowTileTbl,x
        plx
        clc
        adc     f:ButtonTbl+6,x
Tile:   sta     (zSpritePtr)
        inc     z:zSpritePtr
        inc     z:zSpritePtr
        phx
        lda     f:ButtonTbl+8,x
        pha
        lda     z:zSpriteHiCounter
        and     #$00ff
        tax
        pla
        shorta
        beq     :+
        lda     #0                      ; a small sprite
        bra     :++
:       lda     f:LargeSpriteTbl,x
:       ora     z:zSpriteHiVal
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
        rts
        .a8
.endproc

; ------------------------------------------------------------------------------

; the marks: bg3 a cell, character, sprite position, tile and attributes, kind

BUTTON_SIZE     = 10
BUTTON_LARGE    = 0                     ; 16x16
BUTTON_SMALL    = $0100                 ; 8x8
BUTTON_ARROW    = $0200                 ; 8x8, sliding: + the arrow tables' row

.mac button_mark xx, yy, id
        .word   .loword(BG_SCREEN::BG3A + (xx) * 2 + (yy) * 64)
        .byte   BUTTON_MARK_TILE + BUTTON::id, BG3_TEXT_COLOR::DEFAULT
.endmac

.mac button_sprite xx, yy, id, sx, sy
        button_mark xx, yy, id
        .byte   sx, sy
        .word   $3f64 + (BUTTON::id & 1) * 2 + (BUTTON::id >> 1) * $20, BUTTON_LARGE
.endmac

; one of a pad's arrows (dir 0-3: right, left, up, down) and the pad; attr = $3e
; (palette 7) or $30 (palette 0); the arrow starts over the pad's edge

.mac pad_arrow xx, yy, dir, sx, sy, tile, attr
        button_mark xx, yy, PIC_L
    .if dir = 0
        .byte   sx + 6, sy + 4
        .word   (tile) | (attr) << 8
    .elseif dir = 1
        .byte   sx + 1, sy + 4
        .word   (tile) | ((attr) | $40) << 8
    .elseif dir = 2
        .byte   sx + 4, sy + 1
        .word   ((tile) + 3) | (attr) << 8
    .else
        .byte   sx + 4, sy + 6
        .word   ((tile) + 3) | ((attr) | $80) << 8
    .endif
        .word   BUTTON_ARROW + (dir) * 18
.endmac

.mac pad_sprite xx, yy, sx, sy, tile, attr
        button_mark xx, yy, PIC_L
        .byte   sx, sy
        .word   (tile) | (attr) << 8, BUTTON_LARGE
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
ButtonTblPads:                          ; both colour screens
        pad_arrow 23, 8, 0, 183, 64, PAD_ARROW_TILE, $3e
        pad_sprite 23, 8, 183, 64, PAD_TILE, $3e
        pad_arrow 23, 11, 1, 183, 88, PAD_ARROW_TILE, $3e
        pad_sprite 23, 11, 183, 88, PAD_TILE, $3e
    .repeat 5, i
        button_mark 23, 14, PIC_L
        .byte   180 + i * 8, 116
        .word   (PAD_SELECT_TILE + (i .mod 4) + (i / 4) * $10) | $3e00, BUTTON_SMALL
    .endrep
ButtonTblFile:
        button_sprite 21, 9, PIC_A, 168, 73
        button_sprite 21, 11, PIC_B, 168, 89
ButtonTblShop:                          ; only in the shop (drawn by shop.asm)
        pad_sprite 2, 11, 17, 79, SHOP_PAD_TILE, $30    ; (in front of its arrows)
    .repeat 4, i
        pad_arrow 2, 11, i, 17, 79, SHOP_ARROW_TILE, $30
    .endrep
ButtonTbl_end:

; a sliding arrow: 1 pixel every 4 frames, then two smaller pictures (Advance's)
PadArrowPosTbl:
    .repeat 4, d
      .repeat 9, i
        .word   (.min(i, 6) * (1 - (d & 1) * 2) * (1 + (d / 2) * $ff) * (1 - (d / 2) * 2)) & $ffff
      .endrep
    .endrep
PadArrowTileTbl:
    .repeat 4
        .word   0, 0, 0, 0, 0, 0, 0, 1, 2
    .endrep

ButtonGroupTbl:
        .word   ButtonTblSkills - ButtonTbl
        .word   ButtonTblEquip - ButtonTbl
        .word   ButtonTblStatus - ButtonTbl
        .word   ButtonTblTarget - ButtonTbl
        .word   ButtonTblConfig - ButtonTbl
        .word   ButtonTblColors - ButtonTbl
        .word   ButtonTblPads - ButtonTbl
        .word   ButtonTblFile - ButtonTbl
        .word   ButtonTblShop - ButtonTbl

ButtonGfx:
        .incbin "assets/data/vwf/btn_gfx.bin"
PadGfx:
        .incbin "assets/data/vwf/btn_pad.bin"
ButtonPal:
        .incbin "assets/data/vwf/btn_pal.bin"

.segment "menu_code"

.endif
