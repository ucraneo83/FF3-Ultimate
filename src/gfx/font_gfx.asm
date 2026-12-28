; ------------------------------------------------------------------------------

.export DebugFontGfx, SmallFontGfx, LargeFontGfx, FontWidth

; ------------------------------------------------------------------------------

.segment "font_gfx"

; c4/7fc0
SmallFontGfx:
.if LANG_EN
; ff6 advance: letters $80-$fe in the GBA menu font, centered in the 8x8 cell
; (tools/gba_dlg_font.py; icons and gauges keep the SNES tiles)
        .incbin "assets/data/vwf/small_font.bin"
.else
        .incbin "assets/gfx/small_font.2bpp"
.endif

; c4/8fc0
FontWidth:
.if LANG_EN
; $0100 values
        .byte   12,12,12,12,12,12,12,12,12,12,12,12,12,12,12,12
        .byte   12,12,12,12,12,12,12,12,12,12,12,12,12,12,12,12
; ff6 advance: letters $20-$7f in the GBA dialogue font (tools/gba_dlg_font.py, from
; the user's GBA ROM, untracked; tools/snes_text_width.py reads it too)
        .incbin "assets/data/vwf/dlg_width.bin"
        .byte   12,12,12,12,12,12,12,12,12,12,12,12,12,12,12,12
        ; ff6 advance: 9e and 9f are the battle text's two spaces (fe, ff): 3 pixels as in
        ; the dialogue (the SNES has 5, long battle lines ran out of the window)
        .byte   12,12,12,12,12,12,12,12,12,12,12,12,12,12,3,3
        .byte   12,12,12,12,12,12,12,12,12,12,12,12,12,12,12,12
        .byte   12,12,12,12,12,12,12,12,12,12,12,12,12,12,12,12
        .byte   12,12,12,12,12,12,12,12,12,12,12,12,12,12,12,12
        .byte   12,12,12,12,12,12,12,12,12,12,12,12,12,12,12,12
        .byte   12,12,12,12,12,12,12,12,12,12,12,12,12,12,12,12
        .byte   12,12,12,12,12,12,12,12,12,12,12,12,12,12,12,6
.else
; $0500 values
        .res $0420, 12
        .res $00b4, 8
        .res $002c, 12
.endif

; c4/90c0
LargeFontGfx:
.if LANG_EN
; ff6 advance: letters $20-$7f in the GBA dialogue font, 11 rows (the battle text;
; field dialogue draws the 12-row copy with its shadow, ex/dlg_font_ex.asm)
        .incbin "assets/data/vwf/dlg_large.bin"
        .incbin "assets/gfx/large_font.1bpp", 96 * 22
.else
        .incbin "assets/gfx/large_font.1bpp"
.endif

; ------------------------------------------------------------------------------

.segment "debug_font_gfx"

; c0/e120
DebugFontGfx:
        .incbin "assets/gfx/debug_font.2bpp"

; ------------------------------------------------------------------------------
