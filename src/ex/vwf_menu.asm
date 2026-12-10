; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: ex/vwf_menu.asm                                                      |
; |                                                                            |
; | description: trial: item list names in the GBA menu font (variable width)  |
; +----------------------------------------------------------------------------+

; Built only with VWF_TRIAL=1. The item menu list draws each name into its own
; 12 BG1 tiles (96 pixels) instead of one fixed 8x8 letter per tile. The list's
; tilemap is a ring of 16 rows (row = $e6 / 2), so each ring row owns 12 tiles:
; redrawing a row reuses its tiles. Tiles are rendered in bank $7f and sent by
; the menu NMI in place of that frame's description transfer (resent every
; frame anyway), up to 4 rows per frame.

.a8
.i16

VWF_TXT         = $e7c0                 ; bank $7f: the name being drawn
VWF_X           = $e7e0                 ; pen position (pixels)
VWF_BUF         = $e7e2                 ; this row's tile buffer
VWF_GI          = $e7e4                 ; glyph offset in VwfFont
VWF_W           = $e7e6                 ; glyph width
VWF_SH          = $e7e8                 ; pen position & 7
VWF_DST         = $e7ea                 ; tile under the pen
VWF_ROW         = $e7ec
VWF_SLOT        = $e7ee
VWF_P0          = $e7f0
VWF_TMP         = $e7f2
VWF_PL          = $e7f4
VWF_OFF         = $e7f6
VWF_SPILL       = $e7f8                 ; pen tile < 11: pixels may spill right
VWF_E           = $e7fa                 ; tilemap entry
VWF_MAGIC       = $e7fc                 ; $5657 once the item list used it
VWF_DIRTY       = $e7fe                 ; ring rows waiting for the NMI
VWF_TILES       = $e800                 ; 16 rows x 12 tiles x 32 bytes

VWF_FIRST_TILE  = $01b8                 ; bg1 tiles after the description's
VWF_VRAM        = $6b80                 ; = $5000 + VWF_FIRST_TILE * 16
VWF_WIDTH       = 96
VWF_LONG_SIZE   = 24

MENU_TEXT_COLOR = $29                   ; zTextColor (menu zero page)
MENU_LIST_POS   = $e5                   ; ze5: inventory slot of the row
MENU_LIST_ROW   = $e6                   ; ze6: ring row * 2
MENU_DMA1_SIZE  = $12                   ; zDMA1Size
MENU_DMA2_DEST  = $1b                   ; zDMA2Dest
POS_TEXT        = $7e9e89               ; tilemap address, icon, 12 letters, colon

; ------------------------------------------------------------------------------

; [ draw an item list row's name (after LoadListItemName) ]

.proc VwfItemRow_ext
        php
        phb
        rep     #$30
        .a16
        .i16
        phx
        phy
        pea     $7f7f
        plb
        plb

; ring row and its buffer (row * 384)
        lda     z:MENU_LIST_ROW
        and     #$001e
        lsr
        sta     VWF_SLOT
        xba
        sta     VWF_P0
        lda     VWF_SLOT
        asl
        asl
        asl
        asl
        asl
        asl
        asl
        clc
        adc     VWF_P0
        adc     #VWF_TILES
        sta     VWF_BUF
        tax
        ldy     #VWF_WIDTH / 8 * 16     ; 384 bytes
:       stz     a:$0000,x
        inx
        inx
        dey
        bne     :-

; the name: the full GBA name for items $100+, else the SNES name
        lda     z:MENU_LIST_POS
        and     #$00ff
        tay
        sep     #$20
        .a8
        jsl     InvItemHi_ext
        cmp     #1
        bne     Snes
        tyx
        lda     f:$7e1869,x             ; low byte of the item id
        rep     #$20
        .a16
        and     #$00ff
        asl
        asl
        asl
        sta     VWF_P0
        asl
        clc
        adc     VWF_P0                  ; * 24
        tax
        sep     #$20
        .a8
        ldy     #0
:       lda     f:VwfItemLong,x
        sta     VWF_TXT,y
        beq     Render
        inx
        iny
        cpy     #VWF_LONG_SIZE
        bne     :-
        lda     #0
        sta     VWF_TXT,y
        bra     Render
Snes:   ldx     #0
:       lda     f:POS_TEXT+3,x
        sta     VWF_TXT,x
        inx
        cpx     #12
        bne     :-
        lda     #0
        sta     VWF_TXT,x

; draw the letters
Render: rep     #$30
        .a16
        stz     VWF_X
        ldy     #0
CharLoop:
        lda     VWF_TXT,y
        and     #$00ff
        beq     Tilemap
        cmp     #$0080
        bcc     NextChar
        sec
        sbc     #$0080
        sta     VWF_P0
        asl
        asl
        asl
        asl
        clc
        adc     VWF_P0                  ; * 17
        sta     VWF_GI
        tax
        lda     f:VwfFont,x
        and     #$00ff
        sta     VWF_W
        clc
        adc     VWF_X
        cmp     #VWF_WIDTH + 1
        bcs     Tilemap                 ; no room left: cut here
        lda     VWF_X
        and     #7
        sta     VWF_SH
        lda     VWF_X
        lsr
        lsr
        lsr
        cmp     #VWF_WIDTH / 8 - 1
        lda     #0
        bcs     :+
        inc
:       sta     VWF_SPILL
        lda     VWF_X
        lsr
        lsr
        lsr
        asl
        asl
        asl
        asl
        asl
        clc
        adc     VWF_BUF
        sta     VWF_DST
        phy
        stz     VWF_ROW
RowLoop:
        lda     VWF_ROW
        asl
        sta     VWF_OFF
        clc
        adc     VWF_GI
        tax
        lda     f:VwfFont+1,x           ; plane 0 (low), plane 1 (high)
        sta     VWF_PL
        and     #$00ff
        xba
        jsr     ShiftPlane
        ldx     VWF_OFF
        jsr     OrPlane
        lda     VWF_PL
        and     #$ff00
        jsr     ShiftPlane
        ldx     VWF_OFF
        inx
        jsr     OrPlane
        inc     VWF_ROW
        lda     VWF_ROW
        cmp     #8
        bne     RowLoop
        ply
        lda     VWF_X
        clc
        adc     VWF_W
        sta     VWF_X
NextChar:
        iny
        bra     CharLoop

; tilemap: icon, the row's 12 tiles, colon
Tilemap:
        lda     f:POS_TEXT
        tax
        sep     #$20
        .a8
        lda     f:POS_TEXT+2            ; icon
        sta     f:$7e0000,x
        lda     z:MENU_TEXT_COLOR
        sta     f:$7e0001,x
        rep     #$20
        .a16
        lda     VWF_SLOT
        asl
        asl
        sta     VWF_P0
        asl
        clc
        adc     VWF_P0                  ; * 12
        adc     #VWF_FIRST_TILE
        sta     VWF_E
        lda     z:MENU_TEXT_COLOR
        and     #$00ff
        xba
        ora     VWF_E
        sta     VWF_E
        ldy     #12
:       inx
        inx
        lda     VWF_E
        sta     f:$7e0000,x
        inc     VWF_E
        dey
        bne     :-
        inx
        inx
        sep     #$20
        .a8
        lda     f:POS_TEXT+15           ; colon
        sta     f:$7e0000,x
        lda     z:MENU_TEXT_COLOR
        sta     f:$7e0001,x

; queue the row for the nmi
        rep     #$20
        .a16
        lda     VWF_SLOT
        asl
        tax
        lda     f:VwfSlotBit,x
        ora     VWF_DIRTY
        sta     VWF_DIRTY
        lda     #$5657
        sta     VWF_MAGIC
        ply
        plx
        plb
        plp
        rtl

; a = plane byte << 8: shift right by the pen's pixel offset
ShiftPlane:
        .a16
        ldy     VWF_SH
        beq     :++
:       lsr
        dey
        bne     :-
:       rts

; or a shifted plane into the tile under the pen (high byte) and the next (low)
; x = row * 2 + plane
OrPlane:
        .a16
        sta     VWF_TMP
        txa
        clc
        adc     VWF_DST
        tax
        sep     #$20
        .a8
        lda     VWF_TMP+1
        ora     a:$0000,x
        sta     a:$0000,x
        lda     VWF_TMP
        beq     :+
        lda     VWF_SPILL
        beq     :+
        lda     VWF_TMP
        ora     a:$0020,x
        sta     a:$0020,x
:       rep     #$20
        .a16
        rts
.endproc

; ------------------------------------------------------------------------------

; [ menu nmi: send queued rows instead of the description transfer ]

; In: a8, i16, dp 0, db 0. Out: carry set = rows sent, skip the 2nd transfer.

.proc VwfTfr_ext
        .a8
        php
        rep     #$20
        .a16
        lda     f:$7f0000+VWF_MAGIC
        cmp     #$5657
        bne     No
        lda     f:$7f0000+VWF_DIRTY
        beq     No
        lda     z:MENU_DMA2_DEST
        beq     :+
        cmp     #$6800                  ; the item description transfer
        bne     No
:       lda     z:MENU_DMA1_SIZE
        cmp     #$0801
        bcs     No
        phx
        phy
        ldy     #0                      ; rows sent
        ldx     #0                      ; ring row * 2
Loop:   lda     f:VwfSlotBit,x
        and     f:$7f0000+VWF_DIRTY
        beq     Next
        lda     f:VwfSlotBit,x
        eor     #$ffff
        and     f:$7f0000+VWF_DIRTY
        sta     f:$7f0000+VWF_DIRTY
        lda     f:VwfSlotVram,x
        sta     a:$2116
        lda     f:VwfSlotSrc,x
        sta     a:$4302
        lda     #VWF_WIDTH / 8 * 32
        sta     a:$4305
        sep     #$20
        .a8
        lda     #$80
        sta     a:$2115
        lda     #$01
        sta     a:$4300
        lda     #$18
        sta     a:$4301
        lda     #$7f
        sta     a:$4304
        lda     #$01
        sta     a:$420b
        rep     #$20
        .a16
        iny
        cpy     #4
        beq     Sent
Next:   inx
        inx
        cpx     #32
        bne     Loop
        cpy     #0
        bne     Sent
        ply
        plx
No:     plp
        clc
        rtl
Sent:   ply
        plx
        plp
        sec
        rtl
.endproc

VwfSlotBit:
        .repeat 16, i
        .word   1 << i
        .endrep

VwfSlotVram:
        .repeat 16, i
        .word   VWF_VRAM + i * (VWF_WIDTH / 8 * 16)
        .endrep

VwfSlotSrc:
        .repeat 16, i
        .word   VWF_TILES + i * (VWF_WIDTH / 8 * 32)
        .endrep

; GBA menu font for SNES menu codes $80-$ff, and the full names of items
; $100-$10e (tools/gba_menu_font.py, from the user's GBA ROM; untracked)
VwfFont:
        .incbin "assets/data/vwf/menu_font.bin"
VwfItemLong:
        .incbin "assets/data/vwf/item_long.bin"

.a8
.i16
