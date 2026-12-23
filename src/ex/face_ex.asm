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
; slots 0-5, a 6x6 block of tiles in the vehicle graphics (vram $7200-$7fff:
; raft rows $12-$13, chocobo $14-$19, magitek $1a-$1f): the magitek rows
; ($1a0, vram $7a00) unless someone on the screen rides magitek armor, then the
; chocobo rows ($140, vram $7400). The window's close puts the vehicle tiles
; back (VehicleGfx). Sprite palette 7 unless a sprite on the screen uses it
; (vehicles always do), else the highest one no visible sprite uses (objects
; and the sprites on the screen; saved and restored), priority 3. The dialogue window's scanlines show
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
FACE_VBASE      = FACE_BASE + $32           ; word: vram of the 6x6 block
FACE_TBASE      = FACE_BASE + $34           ; its first tile (low byte, tiles $1xx)
FACE_RESTORE    = FACE_BASE + $35           ; nmi: put the vehicle tiles back
FACE_ATTRV      = FACE_BASE + $36           ; the sprites' attribute (its palette)
FACE_USED       = FACE_BASE + $37           ; scratch
FACE_POFS       = FACE_BASE + $38           ; word: its palette * 32
FACE_BANK       = FACE_BASE + $3a           ; the portrait's graphics bank
FACE_IDX        = FACE_BASE + $3c           ; word: index in its table (nmi)
FACE_WEIGHT     = FACE_BASE + $40           ; 8 bytes: how much each palette is used
FACE_LOAD       = FACE_BASE + $48           ; character + 1 being sent to vram (0 none)
FACE_STEP       = FACE_BASE + $49           ; its step: 0-4 tiles, 5 and 6 the blank ones
FACE_WAIT       = FACE_BASE + $4a           ; frames the text has waited for its portrait
FACE_EXTRA      = 19                        ; PortraitGfxEx: 19 Terra (esper),
.ifdef GBA_PORTRAITS                        ; 20 Kefka, 21 Gestahl, 22 Cid
FACE_COUNT      = 23
.else
FACE_COUNT      = 19                        ; the SNES portraits only
.endif
FACE_MAGIC_VALUE = $a5

FACE_WAIT_MAX   = 30                        ; the text waits no longer than this

FACE_SHIFT      = $60                       ; text vram: 3 columns of 16 pixels
FACE_MAX_X      = $e0 - 48                  ; max text x on a portrait page
FACE_X          = 16                        ; portrait position on the screen
FACE_Y          = 12                        ; below the window's first scanline
FACE_TILE_MAGI = $a0                       ; magitek rows: tile $1a0, vram $7a00
FACE_VRAM_MAGI  = $7a00
FACE_TILE_CHOCO = $40                       ; chocobo rows: tile $140, vram $7400
FACE_VRAM_CHOCO = $7400
VEHICLE_VRAM    = $7200                     ; field/obj.asm TfrVehicleGfx

SPRITE_PALS     = $7e7500                   ; sprite palette buffer, sent every frame

.import PortraitGfx, PortraitPal, VehicleGfx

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
        sta     f:FACE_RESTORE
        sta     f:FACE_LOAD
        sta     f:FACE_STEP
        sta     f:FACE_WAIT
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
        cmp     #FACE_COUNT
        jcs     Done
        sta     f:FACE_CHAR
        lda     f:FACE_UP               ; first portrait of the window: its block
        ora     f:FACE_LOAD             ; (not while one is being sent)
        bne     :+
        jsr     FacePickBlock
:       lda     #1
        sta     f:FACE_ON
        lda     #0
        sta     f:FACE_PEND
; the portrait's sprite palette: save it once per window, then its colours
        lda     f:FACE_PALSAVED
        bne     :++
        longa
        lda     f:FACE_POFS
        tax
        shorta
        ldy     #0
:       lda     f:SPRITE_PALS,x
        phx
        tyx
        sta     f:FACE_PAL,x
        plx
        inx
        iny
        cpy     #$20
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
        cmp     #FACE_EXTRA * 32
        bcc     :+
        sbc     #FACE_EXTRA * 32        ; PortraitPalEx
:       tay                             ; y: PortraitPal(Ex) offset
        lda     f:FACE_POFS
        tax                             ; x: palette buffer offset
        shorta
        lda     #$20
        sta     f:FACE_USED             ; (scratch: count)
:       phx
        tyx
        lda     f:FACE_CHAR
        cmp     #FACE_EXTRA
        bcs     @Ex
        lda     f:PortraitPal,x
        bra     @Got
@Ex:
.ifdef GBA_PORTRAITS
        lda     f:PortraitPalEx,x
.endif
@Got:   plx
        sta     f:SPRITE_PALS,x
        inx
        iny
        lda     f:FACE_USED
        dec
        sta     f:FACE_USED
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

; [ dialogue code $17: ask for the portrait and wait for it (field/text.asm) ]

; carry set: its tiles are not in vram yet, read the code again next frame. On
; Advance the portrait is there before the first letter
.proc FaceSetWait_ext
        .a8
        jsl     FaceSet_ext
        lda     f:FACE_ON
        beq     Ready
        lda     f:FACE_CHAR
        inc
        cmp     f:FACE_UP
        beq     Ready
        lda     f:FACE_WAIT
        inc
        cmp     #FACE_WAIT_MAX
        bcs     Ready
        sta     f:FACE_WAIT
        sec
        rtl
Ready:  lda     #0
        sta     f:FACE_WAIT
        clc
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ a message starts (field/text.asm GetDlgPtr): its portrait, if it begins
;   with one, loads while the window opens ]

.proc FaceStart_ext
        php
        shorta
        longi
        phy
        jsr     FaceCheck
        lda     #0
        sta     f:FACE_WAIT
        ldy     #0
        lda     [$c9],y
        cmp     #$17
        bne     Other
        iny
        lda     [$c9],y
        jsl     FaceSet_ext
        bra     Done
Other:  lda     f:FACE_ON               ; the last window's portrait still up: the
        sta     f:FACE_PEND             ; first letter takes it away (FaceParse_ext)
Done:   ply
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ the portrait's tile block: the magitek rows unless a visible object rides
;   magitek armor (field/obj.asm: $0867 bit 7 visible, $0868 & $60 = $40) ]

FACE_OBJECTS    = 48                        ; objects scanned ($29 bytes apart)

.proc FacePickBlock
        php
        shorta
; a weight per palette: 16 for each visible object (and its vehicle, palette
; 7), 1 for each sprite on the screen (OAM slots 6-127: the object list misses
; some, such as the chocobos of event scenes and effects). The portrait takes
; the lightest one, the highest on ties: a free one (0) if there is one
        ldx     #0
        lda     #0
:       sta     f:FACE_WEIGHT,x
        inx
        cpx     #8
        bne     :-
        ldx     #0
        ldy     #FACE_OBJECTS
Pals:   lda     f:$7e0867,x             ; visible
        bpl     NextPal
        lda     f:$7e0880,x             ; palette * 2
        and     #$0e
        lsr
        jsr     Heavy
        lda     f:$7e0868,x
        and     #$e0
        cmp     #$80                    ; special graphics: no vehicle
        beq     NextPal
        and     #$60
        beq     NextPal
        lda     #7
        jsr     Heavy
NextPal:
        longa
        txa
        clc
        adc     #$29
        tax
        shorta
        dey
        bne     Pals
        ldx     #6 * 4
Oam:    lda     f:$7e0301,x             ; y ($e0 and up: off the screen)
        cmp     #$e0
        bcs     :+
        lda     f:$7e0303,x             ; attribute: palette in bits 1-3
        lsr
        and     #$07
        phx
        longa
        and     #$00ff
        tax
        shorta
        lda     f:FACE_WEIGHT,x
        inc
        beq     @Full                   ; (255 at most)
        sta     f:FACE_WEIGHT,x
@Full:  plx
:       inx
        inx
        inx
        inx
        cpx     #128 * 4
        bne     Oam
        lda     #7                      ; the lightest, from 7 down
        sta     f:FACE_USED             ; (scratch: the best so far)
        ldx     #6
Try:    lda     f:FACE_WEIGHT,x
        phx
        pha
        lda     f:FACE_USED
        longa
        and     #$00ff
        tax
        shorta
        pla
        cmp     f:FACE_WEIGHT,x
        plx
        bcs     :+
        txa
        sta     f:FACE_USED
:       dex
        bpl     Try
        lda     f:FACE_USED
        pha
Found:  pla
        asl
        pha
        ora     #$31                    ; priority 3, tiles $1xx
        sta     f:FACE_ATTRV
        pla                             ; palette * 2
        longa
        and     #$00ff
        asl
        asl
        asl
        asl                             ; palette * 32
        sta     f:FACE_POFS
        ldx     #0
        ldy     #FACE_OBJECTS
Loop:   lda     f:$7e0867,x             ; visible (bit 7), vehicle (high byte)
        bit     #$0080
        beq     Next
        xba
        and     #$00e0
        cmp     #$0040                  ; magitek armor
        beq     Choco
Next:   txa
        clc
        adc     #$29
        tax
        dey
        bne     Loop
        lda     #FACE_VRAM_MAGI
        sta     f:FACE_VBASE
        shorta
        lda     #FACE_TILE_MAGI
        bra     Set
        .a16
Choco:  lda     #FACE_VRAM_CHOCO
        sta     f:FACE_VBASE
        shorta
        lda     #FACE_TILE_CHOCO
Set:    sta     f:FACE_TBASE
        plp
        rts

; a = palette 0-7: an object uses it (+16, 255 at most; x kept)
Heavy:  phx
        longa
        and     #$0007
        tax
        shorta
        lda     f:FACE_WEIGHT,x
        clc
        adc     #16
        bcc     :+
        lda     #$ff
:       sta     f:FACE_WEIGHT,x
        plx
        rts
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
; a page break whose key has been pressed ($d3 = 0): the next page's portrait
; loads while the old page is cleared, so the page does not wait for it (the old
; portrait goes at once, as on Advance)
        lda     f:FACE_PEND
        beq     :+
        lda     $d3
        bne     :+
        ldy     #0
        lda     [$c9],y
        cmp     #$17
        bne     :+
        iny
        lda     [$c9],y
        jsl     FaceSet_ext
:       lda     f:FACE_ON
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
:       lda     f:FACE_UP               ; portrait tiles in the vehicle rows:
        ora     f:FACE_LOAD             ; the next nmis put them back
        beq     :+
        lda     #1
        sta     f:FACE_RESTORE
:       lda     #0
        sta     f:FACE_ON
        sta     f:FACE_PEND
        sta     f:FACE_UP
        sta     f:FACE_LOAD
        sta     f:FACE_STEP
        sta     f:FACE_TMON
        lda     f:FACE_PALSAVED
        beq     Done
        longa
        lda     f:FACE_POFS
        tax
        shorta
        ldy     #0
:       phx
        tyx
        lda     f:FACE_PAL,x
        plx
        sta     f:SPRITE_PALS,x
        inx
        iny
        cpy     #$20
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

; scanlines of the portrait's hdma lines: 8 * $bc + 7 to 8 * $bc + 62. Sprites
; all inside them go off the screen; one that is partly outside (a guard behind
; the window's edge) stays, as on the SNES: the window's tiles are opaque and
; high priority, so they cover its other part if its priority is 2 at most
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
        adc     #32                     ; (carry clear) 32 tall at most
        cmp     $1e
        bcc     Next                    ; ends above
        beq     Next
        jsr     SprSize
        clc
        adc     $0301,x                 ; one past its last scanline
        cmp     $1e
        bcc     Next                    ; ends above
        beq     Next
        dec
        cmp     $1f
        bcs     Partly                  ; ends below
        lda     $0301,x
        cmp     $1e
        bcc     Partly                  ; starts above
        lda     #$f0
        sta     $0301,x
        bra     Next
Partly: lda     $0303,x
        and     #$30
        cmp     #$30
        bne     Next
        lda     $0303,x                 ; priority 3: 2
        and     #$ef
        sta     $0303,x
Next:   inx
        inx
        inx
        inx
        cpx     #128 * 4
        bne     Loop
        rts

; a = height of the sprite at OAM offset x (high table: 2 bits per slot, the
; upper one is its size: 16 or 32)
SprSize:
        phx
        longa
        txa
        lsr
        lsr
        pha
        lsr
        lsr
        tay
        pla
        and     #$0003
        tax
        shorta
        lda     f:SizeBit,x
        and     $0500,y
        plx
        cmp     #0
        beq     :+
        lda     #32
        rts
:       lda     #16
        rts
SizeBit:
        .byte   $02,$08,$20,$80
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
        clc
        adc     f:FACE_TBASE
        sta     $0302,x
        lda     f:FACE_ATTRV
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
FaceSprTile:    .byte   $00,0,0,0, $04,0,0,0
                .byte   $24,0,0,0, $40,0,0,0
                .byte   $42,0,0,0, $44

; ------------------------------------------------------------------------------

; [ nmi, after the field's map and text transfers (field/reset.asm): the portrait's tiles ]

; a 6x6 block of tiles at FACE_VRAM: the 5x5 portrait (InitPortrait's layout),
; the sixth row and column blank. In seven steps (5 tiles each, then
; the blank row, then the blank column; as many steps in one frame as there is
; time for) so that the field's map and text transfers still fit in vblank; and
; a frame is skipped when vblank is nearly over (the field enables hdma after this: past line 261 the frame had no
; window and an unscrolled map, the dialogue text outside the opening window
; - seen in the South Figaro pub). FACE_UP once all is there.
FACE_NMI_LAST   = 242                       ; start no transfer from this line on
.proc FaceNmi_ext
        php
        phb
        shorta
        longi
        lda     #$00                    ; the registers below by absolute address
        pha                             ; (the text transfers before leave db $7e)
        plb
        lda     f:FACE_MAGIC
        cmp     #FACE_MAGIC_VALUE
        jne     Done
        lda     f:FACE_RESTORE
        beq     :+
        jsr     FaceRestoreVehicle
        jmp     Done
:       lda     f:FACE_ON
        jeq     Done
        lda     f:FACE_CHAR
        inc
        cmp     f:FACE_UP
        jeq     Done                    ; in vram
        cmp     f:FACE_LOAD
        beq     :+                      ; going on with this one
        sta     f:FACE_LOAD             ; (another one: from the start)
        lda     #0
        sta     f:FACE_STEP
        jsr     FaceSource
:
Time:   lda     hSLHV                   ; the scanline now: is there time?
        lda     hSTAT78                 ; (resets the counter's byte order)
        lda     hOPVCT
        xba
        lda     hOPVCT
        and     #$01
        xba
        longa
        cmp     #225                    ; past vblank already, or nearly
        bcc     @Late
        cmp     #FACE_NMI_LAST
        bcc     :+
@Late:  shorta
        jmp     Done                    ; (go on next frame)
:       shorta
        stz     hMDMAEN
        lda     #$80
        sta     hVMAINC
        lda     #<hVMDATAL
        sta     hDMA0::HREG
        lda     f:FACE_STEP
        cmp     #5
        bcs     @Blank
        pha                             ; tiles 5 * step to 5 * step + 4
        asl
        asl
        clc
        adc     1,s
        xba
        lda     #0
        xba
        tax
        pla
        ldy     #5
        jsr     FaceTiles
@Next:  lda     f:FACE_STEP
        inc
        sta     f:FACE_STEP
        jmp     Time                    ; another one if there is time
; the sixth row (6 tiles) and column (5 tiles): blank (fixed source, a zero)
@Blank: pha
        lda     #$09
        sta     hDMA0::CTRL
        pla
        cmp     #5
        bne     @Col
        longa
        lda     f:FACE_VBASE
        clc
        adc     #5 * $100               ; row 5
        sta     hVMADDL
        lda     #6 * 32
        jsr     FaceZeroDMA
        bra     @Next
@Col:   ldy     #0
:       longa
        tya
        xba                             ; row * $100 words
        clc
        adc     f:FACE_VBASE
        adc     #5 * 16                 ; column 5
        sta     hVMADDL
        lda     #32
        jsr     FaceZeroDMA
        iny
        cpy     #5
        bne     :-
        shorta                          ; (FaceZeroDMA returns with a 8-bit)
        lda     f:FACE_LOAD             ; all there
        sta     f:FACE_UP
        lda     #0
        sta     f:FACE_LOAD
        sta     f:FACE_STEP
Done:   plb
        plp
        rtl
.endproc

; a (16-bit) = bytes of zeros to vram (address and dma mode set); a8 after
.proc FaceZeroDMA
        .a16
        sta     hDMA0::SIZE
        lda     #.loword(FaceZero)
        sta     hDMA0::ADDR
        shorta
        lda     #^FaceZero
        sta     hDMA0::ADDR_B
        lda     #BIT_0
        sta     hMDMAEN
        rts
.endproc

; FACE_SRC, FACE_BANK: the portrait's first byte (PortraitGfx(Ex) + index * $320)
.proc FaceSource
        longa
        lda     f:FACE_CHAR
        and     #$00ff
        cmp     #FACE_EXTRA
        bcc     :+
        sbc     #FACE_EXTRA             ; PortraitGfxEx
:       sta     f:FACE_IDX
        xba                             ; * $100
        sta     f:FACE_SRC
        asl                             ; * $200
        clc
        adc     f:FACE_SRC              ; * $300
        sta     f:FACE_SRC
        lda     f:FACE_IDX
        and     #$00ff
        asl
        asl
        asl
        asl
        asl                             ; * $20
        clc
        adc     f:FACE_SRC
        sta     f:FACE_SRC
        shorta
        lda     #^PortraitGfx
        sta     f:FACE_BANK
        longa
        lda     #.loword(PortraitGfx)
        pha
        lda     f:FACE_CHAR
        and     #$00ff
        cmp     #FACE_EXTRA
        bcc     :+
.ifdef GBA_PORTRAITS
        pla
        lda     #.loword(PortraitGfxEx)
        pha
        shorta
        lda     #^PortraitGfxEx
        sta     f:FACE_BANK
        longa
.endif
:       pla
        clc
        adc     f:FACE_SRC
        sta     f:FACE_SRC
        shorta
        rts
.endproc

; x = first of the 25 tiles, y = how many: one dma each (32 bytes)
.proc FaceTiles
        lda     #$01
        sta     hDMA0::CTRL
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
        adc     f:FACE_VBASE
        sta     hVMADDL
        lda     #32
        sta     hDMA0::SIZE
        shorta
        lda     f:FACE_BANK
        sta     hDMA0::ADDR_B
        lda     #BIT_0
        sta     hMDMAEN
        inx
        dey
        bne     @Tile
        rts
.endproc

FaceZero:       .word   0

.ifdef GBA_PORTRAITS
; Advance's new faces (tools/gba_portraits.py): 19 Terra (esper), 20 Kefka,
; 21 Gestahl, 22 Cid, SNES portrait layout
PortraitGfxEx:
        .incbin "assets/gfx/portrait_gba/portrait_ex.4bpp"
PortraitPalEx:
        .incbin "assets/gfx/portrait_gba/portrait_ex.pal"
.endif

; [ nmi: the vehicle tiles under the portrait's block back from VehicleGfx ]

; 6 rows of 6 tiles (192 bytes) at FACE_VBASE + row * $100 words, from
; VehicleGfx + (vram - $7200) * 2: rows 0-2 (FACE_RESTORE 1), then 3-5 (2)
.proc FaceRestoreVehicle
        .a8
        .i16
        stz     hMDMAEN
        lda     #$80
        sta     hVMAINC
        lda     #$01
        sta     hDMA0::CTRL
        lda     #<hVMDATAL
        sta     hDMA0::HREG
        ldy     #0
        lda     f:FACE_RESTORE
        cmp     #2
        bne     Row
        ldy     #3
Row:    longa
        tya
        xba                             ; row * $100 words
        clc
        adc     f:FACE_VBASE
        sta     hVMADDL
        sec
        sbc     #VEHICLE_VRAM
        asl                             ; bytes into VehicleGfx
        clc
        adc     #.loword(VehicleGfx)
        sta     hDMA0::ADDR
        lda     #6 * 32
        sta     hDMA0::SIZE
        shorta
        lda     #^VehicleGfx
        sta     hDMA0::ADDR_B
        lda     #BIT_0
        sta     hMDMAEN
        iny
        cpy     #3
        beq     :+
        cpy     #6
        bne     Row
        lda     #0                      ; all back
        sta     f:FACE_RESTORE
        rts
:       lda     #2                      ; rows 3-5 next frame
        sta     f:FACE_RESTORE
        rts
.endproc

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
