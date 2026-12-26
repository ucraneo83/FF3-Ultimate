; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: menu/shop_gba.asm                                                    |
; |                                                                            |
; | description: shop menu, GBA layout (english)                               |
; +----------------------------------------------------------------------------+

; The GBA shop: the message on the top left and the shop name on the top
; right; Buy, and Sell over Exit, with the gil (number over "Gil") beside them.
; Buy: the list ("name : price") and a window with the gil, Stocked and
; Equipped. The quantity: "name : n", the price, a d-pad with the steps (Up:
; +10, Down: -10, Right: +1, Left: -1) and the description under it. Sell: two
; columns of 8 rows and the description at the bottom. The party window shows
; every recruited character (as on the SNES, two rows of seven). Those who can
; equip the item wave their arms, with a marker beside them for equipment: a
; green up arrow (better than theirs), a red down arrow (worse), = or E; none
; for relics. All as on the SNES but for the look of the arrows and =
; (checked in the Advance game itself, 2026-12-21; an earlier version had taken
; the small red arrow for a heart).
;
; The options row has two lines 8 pixels apart (Sell over Exit), so the
; options / sell screen has its own bg3 scroll table (ShopScrollHDMATblA in
; shop.asm); buy and quantity keep the SNES table (12-pixel rows).
; The arrows and = are menu sprite tiles SHOP_DOWN_TILE to SHOP_EQ_TILE (blank
; in the menu sprite graphics) in OBJ palette 6, colors 13-15 (the status icon
; colors, not shown in the shop); the d-pad is a sprite (button_gba.asm).

.if LANG_EN

SHOP_DOWN_TILE          = $1c           ; menu sprite tiles
SHOP_UP_TILE            = $1d
SHOP_EQ_TILE            = $1e

.segment "bestiary_code"

; ------------------------------------------------------------------------------

; [ shop init (screen off): arrow and control pad graphics ]

.proc ShopInitGfx_ext
        .a8
        .i16
        php
        phb
        lda     #$00
        pha
        plb
        longa
        lda     #$2000 + SHOP_DOWN_TILE * 16
        sta     hVMADDL
        ldx     #0
:       lda     f:ShopArrowGfx,x
        sta     hVMDATAL
        inx2
        cpx     #96
        bne     :-
        shorta
        lda     #128 + 6 * 16 + 13      ; obj palette 6, colors 13-15
        sta     hCGADD
        ldx     #0
:       lda     f:ShopArrowPal,x
        sta     hCGDATA
        sta     f:$7e0000 + .loword(wPalBuf::SpritePal6) + 13 * 2,x
        inx
        cpx     #6
        bne     :-
        jsl     ShopPadGfx_ext          ; the control pad (button_gba.asm)
        plb
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; down arrow, up arrow, = (4bpp, colors 13 red, 14 white, 15 green)
ShopArrowGfx:
        .byte   $00, $fe, $7c, $82, $7c, $82, $38, $44, $10, $28, $00, $10, $00, $00, $00, $00
        .byte   $fe, $fe, $fe, $fe, $fe, $fe, $7c, $7c, $38, $38, $10, $10, $00, $00, $00, $00
        .byte   $00, $10, $10, $38, $38, $7c, $7c, $fe, $7c, $fe, $00, $fe, $00, $00, $00, $00
        .byte   $10, $10, $38, $38, $7c, $7c, $fe, $fe, $fe, $fe, $fe, $fe, $00, $00, $00, $00
        .byte   $00, $fe, $00, $fe, $00, $00, $00, $fe, $00, $fe, $00, $00, $00, $00, $00, $00
        .byte   $fe, $fe, $fe, $fe, $00, $00, $fe, $fe, $fe, $fe, $00, $00, $00, $00, $00, $00

ShopArrowPal:
        .word   $18df, $7fff, $27e9

.segment "menu_code"

.endif
