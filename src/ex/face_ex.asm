; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: ex/face_ex.asm                                                       |
; |                                                                            |
; | description: speaker portraits in the field dialogue window                |
; +----------------------------------------------------------------------------+

; FF6 Advance draws the speaker's portrait at the left of the dialogue window
; (its script code $110 + character before the speaker's name, one per page).
; Here the dialogue code $17 n (tools/gba_text_import.py: {face:n}) asks for
; character n's portrait on the page it starts; the text of that page starts
; FACE_TEXT_X pixels in. The page break code $13 lets the next page decide:
; it keeps the portrait if it starts with $17, else the portrait goes.
;
; The portrait is the SNES menu portrait (5x5 tiles, field/obj.asm
; InitPortrait's layout) drawn as sprites: one 32x32 and five 16x16 in OAM
; slots 0-5, tiles $180-$1d5 (vram $7800, unused by the field), sprite palette
; 7 (saved and restored), priority 3. The dialogue window's scanlines show
; only bg1 (the window) and bg3 (the text): while a portrait is up they show
; sprites too (main screen hdma data at $7e8183).
;
; State in sram bank $31 above the saved blocks (not part of any save file).

.a8
.i16

FACE_BASE       = $317800
FACE_MAGIC      = FACE_BASE + 0             ; FACE_MAGIC_VALUE once initialized
FACE_ON         = FACE_BASE + 1             ; a portrait is asked for
FACE_CHAR       = FACE_BASE + 2             ; its character (0-15)
FACE_UP         = FACE_BASE + 3             ; character + 1 whose tiles are in vram
FACE_PEND       = FACE_BASE + 4             ; page break seen: the next page decides
FACE_PALSAVED   = FACE_BASE + 5             ; sprite palette 7 saved in FACE_PAL
FACE_TMON       = FACE_BASE + 6             ; window scanlines show sprites
FACE_LINE       = FACE_BASE + 7             ; the open window's first hdma line
FACE_PAL        = FACE_BASE + 8             ; 32 bytes
FACE_SRC        = FACE_BASE + $30           ; word: the portrait's first byte
FACE_MAGIC_VALUE = $a5

FACE_SHIFT      = $60                       ; text vram: 3 columns of 16 pixels
FACE_MAX_X      = $e0 - 48                  ; max text x on a portrait page
FACE_X          = 16                        ; portrait position on the screen
FACE_Y          = 12                        ; below the window's first scanline
FACE_ATTR       = $3f                       ; priority 3, palette 7, tiles $1xx
FACE_TILE       = $80                       ; first tile ($180, vram $7800)
FACE_VRAM       = $7800

SPRITE_PAL7     = $7e75e0                   ; palette buffer, sent every frame

.import PortraitGfx, PortraitPal

.segment "ex_code"

; ------------------------------------------------------------------------------

; [ first use: clear the state (sram holds anything at power on) ]

.proc FaceCheck
        lda     f:FACE_MAGIC
        cmp     #FACE_MAGIC_VALUE
        beq     :+
        lda     #0
        sta     f:FACE_ON
        sta     f:FACE_UP
        sta     f:FACE_PEND
        sta     f:FACE_PALSAVED
        sta     f:FACE_TMON
        lda     #FACE_MAGIC_VALUE
        sta     f:FACE_MAGIC
:       rts
.endproc

; ------------------------------------------------------------------------------

; [ dialogue code $17: portrait of character a (field/text.asm) ]

.proc FaceSet_ext
        php
        shorta
        longi
        phx
        phy
        pha
        jsr     FaceCheck
        pla
        cmp     #16
        bcs     Done
        sta     f:FACE_CHAR
        lda     #1
        sta     f:FACE_ON
        lda     #0
        sta     f:FACE_PEND
; sprite palette 7: save it once per window, then the portrait's colours
        lda     f:FACE_PALSAVED
        bne     :++
        ldx     #0
:       lda     f:SPRITE_PAL7,x
        sta     f:FACE_PAL,x
        inx
        cpx     #$20
        bne     :-
        lda     #1
        sta     f:FACE_PALSAVED
:       lda     f:FACE_CHAR
        longa
        and     #$00ff
        asl
        asl
        asl
        asl
        asl
        tax
        shorta
        ldy     #0
:       lda     f:PortraitPal,x
        phx
        tyx
        sta     f:SPRITE_PAL7,x
        plx
        inx
        iny
        cpy     #$20
        bne     :-
; the page's text: right of the portrait (FaceVram_ext), 48 pixels shorter
        lda     #FACE_MAX_X
        sta     f:$0000c8
Done:   ply
        plx
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ text graphics to vram (field/text.asm TfrDlgTextGfx) ]

; in: a (16-bit) = the tile's vram offset, carry clear; out: + $3800, and
; 3 columns right while a portrait is up
.proc FaceVram_ext
        .a16
        adc     #$3800
        pha
        lda     f:FACE_ON
        and     #$00ff
        beq     :+
        lda     f:FACE_MAGIC
        and     #$00ff
        cmp     #FACE_MAGIC_VALUE
        bne     :+
        pla
        clc
        adc     #FACE_SHIFT
        rtl
:       pla
        rtl
        .a8
.endproc

; ------------------------------------------------------------------------------

; [ page break (code $13): the next page keeps the portrait only with $17 ]

.proc FacePageBreak_ext
        php
        shorta
        jsr     FaceCheck
        lda     f:FACE_ON
        beq     :+
        lda     #1
        sta     f:FACE_PEND
:       plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ read the next dialogue byte (field/text.asm UpdateDlgTextOneLine) ]

; out: a = the byte at [$c9], y = 0
.proc FaceParse_ext
        .a8
        ldy     #0
        lda     [$c9],y
        pha
        lda     f:FACE_MAGIC
        cmp     #FACE_MAGIC_VALUE
        bne     Done
        lda     f:FACE_PEND
        beq     Done
        lda     1,s
        cmp     #$17                    ; a new portrait: FaceSet_ext
        beq     Done
        lda     #0                      ; no portrait on this page
        sta     f:FACE_PEND
        sta     f:FACE_ON
        lda     #$e0                    ; full width again
        sta     f:$0000c8
Done:   pla
        ldy     #0
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ every frame, after the sprites are made (field/reset.asm) ]

; The window covers 9 hdma lines of 8 scanlines from line $bc (1 top, 18
; bottom; main/sub table $7e7dbd, 3 bytes per line). The 7 lines from $bc + 1
; point at FACE_HDMA (bg1, bg3 and sprites) while the portrait is up; other
; sprites on those scanlines are moved off the screen (the window hides them).
.proc FaceFrame_ext
        php
        phb
        shorta
        longi
        lda     #$00
        pha
        plb
        jsr     FaceCheck
        lda     $ba                     ; dialogue window: 0 none, bit 7 closing
        jeq     Closed
        jmi     Closing
        lda     $bb                     ; 5: open
        cmp     #5
        jne     Done
        lda     f:FACE_ON
        jeq     Hide
        lda     f:FACE_CHAR
        inc
        cmp     f:FACE_UP               ; tiles not in vram yet (next nmi)
        jne     Hide
        jsr     FaceFindLine
        jcs     Done
        lda     $0564                   ; text only: sprites show there anyway
        bne     :+
        jsr     FaceHideOthers
        lda     #$15                    ; bg1, bg3, sprites
        jsr     FacePointers
        lda     #1
        sta     f:FACE_TMON
:       jsr     FaceOAM
        bra     Done

; the window closed: back to how it was
Closed: lda     f:FACE_ON
        beq     :+
        lda     #$e0                    ; full width again
        sta     f:$0000c8
:       lda     #0
        sta     f:FACE_ON
        sta     f:FACE_PEND
        sta     f:FACE_UP
        sta     f:FACE_TMON
        lda     f:FACE_PALSAVED
        beq     Done
        ldx     #0
:       lda     f:FACE_PAL,x
        sta     f:SPRITE_PAL7,x
        inx
        cpx     #$20
        bne     :-
        lda     #0
        sta     f:FACE_PALSAVED
        bra     Done

; closing: the window code puts the map's hdma lines back
Closing:
        lda     #0
        sta     f:FACE_TMON
        bra     Done

; a page without a portrait: the window's own lines again
Hide:   lda     f:FACE_TMON
        beq     Done
        lda     #0
        jsr     FacePointers
        lda     #0
        sta     f:FACE_TMON
Done:   plb
        plp
        rtl
.endproc

FACE_HDMA       = $7e81f3               ; 8 x (main, sub): an unused block of
                                        ; the field's hdma data
FACE_HDMA_PTR   = .loword(FACE_HDMA)
MAIN_SUB_TBL    = $7e7dbe               ; pointer of hdma line n at + 3n

; [ the open window's first hdma line: its main/sub pointer is the window's
;   data ($8183, or $8193 text only); carry set if there is none ]

; (the dialogue code's $bc is the next window's position: a message opened
; while the window is up keeps the old one)
.proc FaceFindLine
        longa
        ldx     #0
        ldy     #0
:       lda     f:MAIN_SUB_TBL,x
        cmp     #$8183
        beq     @Found
        cmp     #$8193
        beq     @Found
        inx
        inx
        inx
        iny
        cpy     #27
        bne     :-
        shorta
        sec
        rts
@Found: shorta
        tya
        sta     f:FACE_LINE
        clc
        rts
.endproc

; a = $15: lines $bc+1 to $bc+7 show sprites; 0: the window's lines again
.proc FacePointers
        pha
        ldx     #0
:       sta     f:FACE_HDMA,x           ; main screen
        pha
        lda     #0
        sta     f:FACE_HDMA+1,x         ; sub screen
        pla
        inx
        inx
        cpx     #16
        bne     :-
        pla
        longa
        beq     :+
        lda     #FACE_HDMA_PTR
        bra     :++
:       lda     #$8183                  ; the window's data (InitMaskHDMAData)
:       sta     $1e
        lda     f:FACE_LINE
        and     #$00ff
        inc
        sta     $20                     ; x = (line) * 3
        asl
        clc
        adc     $20
        tax
        ldy     #7
:       lda     $1e
        sta     f:MAIN_SUB_TBL,x
        inx
        inx
        inx
        dey
        bne     :-
        shorta
        rts
.endproc

; scanlines of the portrait's hdma lines: 8 * $bc + 7 to 8 * $bc + 62
.proc FaceHideOthers
        lda     f:FACE_LINE
        asl
        asl
        asl
        clc
        adc     #7
        sta     $1e                     ; first scanline
        clc
        adc     #56
        sta     $1f                     ; one past the last
        ldx     #6 * 4                  ; OAM slots 6-127
Loop:   lda     $0301,x                 ; y
        cmp     #224
        bcs     Next                    ; off the screen
        cmp     $1f
        bcs     Next                    ; starts below
        clc
        adc     #32                     ; (16 or 32 tall: 32 to be safe)
        cmp     $1e
        bcc     Next                    ; ends above
        beq     Next
        lda     #$f0
        sta     $0301,x
Next:   inx
        inx
        inx
        inx
        cpx     #128 * 4
        bne     Loop
        rts
.endproc

; the six sprites (OAM slots 0-5, the high table's slots 0-5)
.proc FaceOAM
        lda     f:FACE_LINE
        asl
        asl
        asl
        clc
        adc     #FACE_Y
        sta     $1e
        ldx     #0
Loop:   lda     f:FaceSprX,x
        clc
        adc     #FACE_X
        sta     $0300,x
        lda     f:FaceSprY,x
        clc
        adc     $1e
        sta     $0301,x
        lda     f:FaceSprTile,x
        sta     $0302,x
        lda     #FACE_ATTR
        sta     $0303,x
        inx
        inx
        inx
        inx
        cpx     #24
        bne     Loop
        lda     #%00000010              ; slot 0 large, 1-3 small, x < 256
        sta     $0500
        lda     $0501                   ; slots 4-5 small, 6-7 as they are
        and     #$f0
        sta     $0501
        rts
.endproc

; per sprite (4 bytes apart): x, y, tile
FaceSprX:       .byte   0,0,0,0, 32,0,0,0, 32,0,0,0, 0,0,0,0, 16,0,0,0, 32
FaceSprY:       .byte   0,0,0,0, 0,0,0,0, 16,0,0,0, 32,0,0,0, 32,0,0,0, 32
FaceSprTile:    .byte   FACE_TILE+$00,0,0,0, FACE_TILE+$04,0,0,0
                .byte   FACE_TILE+$24,0,0,0, FACE_TILE+$40,0,0,0
                .byte   FACE_TILE+$42,0,0,0, FACE_TILE+$44

; ------------------------------------------------------------------------------

; [ nmi, after the sprite transfer (field/reset.asm): the portrait's tiles ]

; a 6x6 block of tiles at FACE_VRAM: the 5x5 portrait (InitPortrait's
; layout), the sixth row and column blank
.proc FaceNmi_ext
        php
        shorta
        longi
        lda     f:FACE_MAGIC
        cmp     #FACE_MAGIC_VALUE
        jne     Done
        lda     f:FACE_ON
        jeq     Done
        lda     f:FACE_CHAR
        inc
        cmp     f:FACE_UP
        jeq     Done
        sta     f:FACE_UP
        stz     hMDMAEN
        lda     #$80
        sta     hVMAINC
; clear the block: 6 rows of 6 tiles (fixed source, a zero word)
        lda     #$09
        sta     hDMA0::CTRL
        lda     #<hVMDATAL
        sta     hDMA0::HREG
        ldy     #0
@Clear: longa
        tya
        xba                             ; row * $100 words (16 tiles)
        clc
        adc     #FACE_VRAM
        sta     hVMADDL
        lda     #.loword(FaceZero)
        sta     hDMA0::ADDR
        lda     #6 * 32
        sta     hDMA0::SIZE
        shorta
        lda     #^FaceZero
        sta     hDMA0::ADDR_B
        lda     #BIT_0
        sta     hMDMAEN
        iny
        cpy     #6
        bne     @Clear
; the 25 portrait tiles, one at a time (PortraitGfx + character * $320)
        lda     #$01
        sta     hDMA0::CTRL
        longa
        lda     f:FACE_CHAR
        and     #$00ff
        xba                             ; * $100
        sta     f:FACE_SRC
        asl                             ; * $200
        clc
        adc     f:FACE_SRC              ; * $300
        sta     f:FACE_SRC
        lda     f:FACE_CHAR
        and     #$00ff
        asl
        asl
        asl
        asl
        asl                             ; * $20
        clc
        adc     f:FACE_SRC
        clc
        adc     #.loword(PortraitGfx)
        sta     f:FACE_SRC
        shorta
        ldx     #0
@Tile:  longa
        lda     f:FaceGfxTiles,x        ; source tile * 32
        and     #$00ff
        asl
        asl
        asl
        asl
        asl
        clc
        adc     f:FACE_SRC
        sta     hDMA0::ADDR
        lda     f:FaceVramTiles,x       ; row * 16 + column, * 16 words
        and     #$00ff
        asl
        asl
        asl
        asl
        clc
        adc     #FACE_VRAM
        sta     hVMADDL
        lda     #32
        sta     hDMA0::SIZE
        shorta
        lda     #^PortraitGfx
        sta     hDMA0::ADDR_B
        lda     #BIT_0
        sta     hMDMAEN
        inx
        cpx     #25
        bne     @Tile
Done:   plp
        rtl
.endproc

FaceZero:       .word   0

; field/obj.asm PortraitTiles and PortraitVRAMTbl
FaceGfxTiles:
        .byte   $00,$01,$02,$03,$08
        .byte   $10,$11,$12,$13,$09
        .byte   $04,$05,$06,$07,$0a
        .byte   $14,$15,$16,$17,$0b
        .byte   $0d,$0e,$0f,$18,$0c
FaceVramTiles:
        .byte   $00,$01,$02,$03,$04
        .byte   $10,$11,$12,$13,$14
        .byte   $20,$21,$22,$23,$24
        .byte   $30,$31,$32,$33,$34
        .byte   $40,$41,$42,$43,$44
