; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: menu/vwf.asm                                                         |
; |                                                                            |
; | description: proportional menu text in the GBA menu font                   |
; +----------------------------------------------------------------------------+

; DrawPosTextFar (every positioned string of the menus) comes here.  A string
; for the bg1 or bg3 buffer is cut into pieces at double spaces (a double
; space keeps the 8x8 grid, so padded columns stay lined up), and each piece
; is drawn in the GBA menu font into its own run of tiles from a pool:
;   slots   0-119  bg1 tiles $008-$07f (vram $5080-$57ff, blank in the EN font)
;   slots 120-287  bg1 tiles $1d8-$27f (vram $6d80-$77ff, unused by the menus;
;                  the item menu's element symbols are tiles $1c0-$1d6)
;   slots 288-413  bg3 tiles $002-$07f (vram $6010-$63ff, blank in the EN font)
;   slots 414-429  bg3 tiles $170-$17f (vram $6b80-$6bff, after the big text
;                  gfx $6800-$6b7f; not on the bestiary picture page (VWF_LIM)
;                  or in the colosseum menu, whose gfx go to $6800-$77ff)
; A slot belongs to the buffer cell it was drawn for (VWF_OWN: the cell's
; VWF_CELLMAP offset + $4000, as bg3 cells go past $8000).  When that
; cell is redrawn or shows something else the slot keeps its tiles but may be
; taken (VWF_OWN bit 15); the same piece drawn again at the same cell before
; that reuses them (VWF_CELLMAP: last run drawn at each cell), so screens that
; clear and redraw their text every frame send no tiles.
; With the screen off (DisableInterrupts until WaitVblank) the tiles go to vram
; at once; otherwise they are queued and the menu nmi sends them before the
; tilemaps (which wait a frame when the queue doesn't fit in one vblank; the
; menu code waits too, so the same tilemap transfers go out next frame).
; In list rows that set VWF_COLS (item list, esper magic) a colon is a piece of
; its own, so it stays on its column; elsewhere it stays with its label.  The
; ellipsis is always a piece of its own (esper list: name...MP).  A
; piece of one
; character uses the 8x8 font (its GBA shape, centered: VwfPatchFont), and a
; piece of digits only is right-aligned at its last character, the last digit
; where the 8x8 font puts it, so numbers drawn either way line up; but a
; string's first piece of digits is left-aligned at the string's first cell
; when the cell before the string shows '/' or ':' (63/63, 0:00).
; Digits with one space between them are pieces of their own (1 2 3 4 5 6).
; A positioned string may start with VWF_FIT, n (tools/encode_menu_text.py,
; for the GBA menu labels): it covers n cells, which may be fewer than its
; characters (Magic Defense in 8 cells) or more (a message blanking the
; rest of its line); the cells past the text are blanked.
; A piece equal to a name shortened for its SNES field (Blzard) is drawn as
; the full GBA name (Blizzard) when that fits before the next piece
; (VwfLongName; assets/data/vwf/long_names.bin from tools/gba_text_import.py).
; DrawNumText comes here too (VwfDrawNum_ext), and the config menu's rows
; drawn by the bestiary code (VwfBestPutStr, with VWF_BEST set), and the
; bestiary and music player screens (BestiaryInit sets VWF_BEST; on the
; picture page VWF_LIM keeps bg1 text out of tiles $1c0-$27f).
; Glyphs: assets/data/vwf/menu_font.bin (tools/gba_menu_font.py, from the
; user's GBA ROM, untracked); codes without a GBA glyph (icons, gauges) use
; the SNES glyph, 8 pixels wide.

.segment "bestiary_code"

.a8
.i16

VWF_SLOTS       = 430
VWF_A_END       = 120                   ; bg1 slots 0-119
VWF_B_END       = 288                   ; bg1 slots 120-287
VWF_C_END       = 414                   ; bg3 slots 288-413, then 414-429
VWF_B_TILE      = $01d8                 ; bg1 tile of slot 120
VWF_C_TILE      = $0170                 ; bg3 tile of slot 414
VWF_MAX_LEN     = 63
VWF_MAX_SEG     = 24
VWF_DMA_LIMIT   = $1300                 ; bytes per vblank, all transfers
VWF_ENTRY_COST  = $90                   ; a queued entry's cpu time, in bytes
VWF_MERGE_MAX   = $800                  ; largest entry made by joining runs

SEG_CS          = 0                     ; first character
SEG_CE          = 2                     ; after the last non-space character
SEG_N           = 4                     ; tiles
SEG_FP          = 6                     ; fingerprint
SEG_HIT         = 8                     ; slot of an unchanged run, $ffff: new,
                                        ; $fffe: one character, 8x8 font
SEG_C0          = 10                    ; first cell of the run (character)
SEG_X0          = 12                    ; pen start (pixels)
SEG_SRC         = 14                    ; full name: its VwfLong offset, or 0

; ------------------------------------------------------------------------------

; [ draw positioned text (from DrawPosTextFar) ]

;  ++$e7 = text: 2-byte bg buffer address (+$7e0000), characters, $00
;    $29 = text color (high byte of the bg entries)
; out: as DrawPosTextFar: +$eb = buffer address, $ed = $7e, ++$e7 past the
;      address, x = 2 * length, y = length, a = 0

.proc VwfDrawPos_ext
        php
        phb
        rep     #$30
        .a16
        .i16
        lda     [ze7]
        sta     zeb
        inc     ze7
        inc     ze7
        sep     #$20
        .a8
        lda     #$7e
        sta     zed
        pea     $7f7f
        plb
        plb
        stz     VWF_LC
        stz     VWF_LC+1
        ldy     #0
        lda     [ze7]
        cmp     #VWF_FIT
        bne     @Copy
        iny
        lda     [ze7],y                 ; cells
        sta     VWF_LC
        rep     #$20
        inc     ze7
        inc     ze7
        sep     #$20
        ldy     #0
@Copy:  lda     [ze7],y
        beq     @Len
        cmp     #$fe                    ; the space inside item names
        bne     :+
        lda     #$ff
:       sta     VWF_TXT,y
        iny
        cpy     #VWF_MAX_LEN
        bne     @Copy
@Len:   lda     #0
        sta     VWF_TXT,y
        rep     #$20
        .a16
        sty     VWF_L
        jsr     VwfDrawText
        lda     VWF_L
        tay
        asl
        tax
        plb
        plp
        .a8
        lda     #0
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ draw number text (from DrawNumText) ]

;      +x = bg buffer address (+$7e0000)
;      +y = first character in $f7-$ff
;    +$e0 = after the last character
;     $29 = text color
; out: as DrawNumText: +$eb = buffer address, $ed = $7e, x = +$e0,
;      y = 2 * length, a = text color

        .a8
.proc VwfDrawNum_ext
        php
        phb
        sep     #$20
        rep     #$10
        stx     zeb
        lda     #$7e
        sta     zed
        pea     $7f7f
        plb
        plb
        tyx
        ldy     #0
@Copy:  cpx     ze0
        bcs     @Len
        lda     zf7,x
        sta     VWF_TXT,y
        inx
        iny
        cpy     #VWF_MAX_LEN
        bne     @Copy
@Len:   lda     #0
        sta     VWF_TXT,y
        rep     #$20
        .a16
        sty     VWF_L
        jsr     VwfDrawText
        lda     VWF_L
        asl
        tay
        ldx     ze0
        plb
        plp
        .a8
        lda     zTextColor
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ draw VWF_TXT (VWF_L characters) at +$eb ]

        .a16
.proc VwfDrawText
        lda     VWF_LC                  ; cells covered: VWF_FIT's, or the length
        stz     VWF_LC
        and     #$00ff
        bne     :+
        lda     VWF_L
:       sta     VWF_LB
        lda     VWF_COLS                ; colons as columns: this string only
        and     #$00ff
        sta     VWF_COLNOW
        stz     VWF_COLS
        lda     zeb
        sta     VWF_DEST
        lda     zTextColor
        and     #$00ff
        xba
        sta     VWF_ATTR
        lda     VWF_ON
        cmp     #VWF_ON_MAGIC
        bne     @Fixed
        lda     VWF_ATTR
        and     #$0300                  ; tile bits 8-9: not font letters
        bne     @Fixed
        ldx     #0
        lda     VWF_DEST
        cmp     #.loword(wBG1Tiles)
        bcc     @Fixed
        cmp     #.loword(wBG2Tiles)
        bcc     @Buf
        ldx     #2
        cmp     #.loword(wBG3Tiles)
        bcc     @Fixed
        cmp     #.loword(wBG3Tiles) + $2000
        bcs     @Fixed
@Buf:   stx     VWF_BG
        jmp     VwfString
@Fixed: jmp     VwfFixed
.endproc

; ------------------------------------------------------------------------------

; [ draw the text in the 8x8 font (as the original) ]

        .a16
.proc VwfFixed
        ldx     VWF_DEST
        ldy     #0
@Loop:  cpy     VWF_L
        beq     @Done
        lda     VWF_TXT,y
        and     #$00ff
        ora     VWF_ATTR
        sta     f:$7e0000,x
        inx
        inx
        iny
        bra     @Loop
@Done:  rts
.endproc

; ------------------------------------------------------------------------------

; [ draw the text in the GBA font ]

        .a16
.proc VwfString
        stz     VWF_SEP                 ; '/' or ':' just before the string?
        ldx     VWF_DEST
        lda     f:$7e0000-2,x
        and     #$03ff
        cmp     #$00c0
        beq     :+
        cmp     #$00c1
        bne     :++
:       inc     VWF_SEP
:

; pieces of text: up to a double space or the end, without spaces at the ends
        stz     VWF_NSEG
        ldy     #0
@Skip:  cpy     VWF_L
        bcc     :+
        jmp     Pass2
:       lda     VWF_TXT,y
        and     #$00ff
        cmp     #$00ff
        bne     @Start
        iny
        bra     @Skip
@Start: lda     VWF_NSEG
        cmp     #VWF_MAX_SEG
        bcc     :+
        jmp     VwfFixed                ; too many pieces: as the original
:       asl
        asl
        asl
        asl
        tax
        stz     VWF_SEG+SEG_SRC,x
        tya
        sta     VWF_SEG+SEG_CS,x
        sta     VWF_CS
        inc
        sta     VWF_SEG+SEG_CE,x
        stz     VWF_PEN
        stz     VWF_FPV
        lda     #1
        sta     VWF_NUM
@Scan:  lda     VWF_TXT,y
        and     #$00ff
        cmp     #$00ff
        beq     @Space
        cmp     #$00c7                  ; the ellipsis: a piece of its own
        beq     :+
        cmp     VWF_COLNOW              ; a column's colon: a piece of its own
        bne     @Char
:       cpy     VWF_CS
        bne     @End
        iny
        tya
        sta     VWF_SEG+SEG_CE,x
        bra     @End
@Char:  sta     VWF_T0
        cmp     #$00c1                  ; ':' counts as a digit (a time, 0:00)
        beq     :++
        cmp     #$00b4                  ; digits only?
        bcc     :+
        cmp     #$00be
        bcc     :++
:       stz     VWF_NUM
:       tya
        inc
        sta     VWF_SEG+SEG_CE,x
        lda     VWF_T0
        bra     @Add
@Space: lda     VWF_TXT+1,y
        and     #$00ff
        beq     @End                    ; space at the end
        cmp     #$00ff
        beq     @End                    ; double space: next column
        cmp     #$00c7                  ; the column's own character: the space
        beq     @End                    ; isn't the name's (Transfusn...)
        cmp     VWF_COLNOW
        beq     @End
        jsr     VwfIsDigit
        bcc     @InSp
        lda     VWF_TXT-1,y
        and     #$00ff
        jsr     VwfIsDigit
        bcs     @End                    ; digit space digit: columns
@InSp:  stz     VWF_NUM
        lda     #$00ff
@Add:   sta     VWF_T0
        jsr     VwfWidth
        clc
        adc     VWF_PEN
        sta     VWF_PEN
        lda     VWF_FPV                 ; fingerprint = fingerprint * 33 + char
        asl                             ; (rol + char made "8800" and "9600"
        asl                             ; alike: a changed number not redrawn)
        asl
        asl
        asl
        clc
        adc     VWF_FPV
        clc
        adc     VWF_T0
        sta     VWF_FPV
        iny
        cpy     VWF_L
        bcs     @End
        jmp     @Scan
@End:   lda     VWF_SEG+SEG_CS,x
        sta     VWF_SEG+SEG_C0,x
        stz     VWF_SEG+SEG_X0,x
        lda     VWF_SEG+SEG_CE,x
        sec
        sbc     VWF_SEG+SEG_CS,x
        sta     VWF_T1                  ; characters
        cmp     #2
        bcs     @Multi
        lda     #1                      ; one: the 8x8 font
        sta     VWF_SEG+SEG_N,x
        lda     #$fffe
        sta     VWF_SEG+SEG_HIT,x
        bra     @Count
@Multi: lda     VWF_NUM
        bne     :+
        jsr     VwfLongName             ; a shortened name: the full one?
        bra     @Left
:
        lda     VWF_SEP                 ; after a separator, the first piece:
        beq     @Right                  ; left-aligned at the string's start
        lda     VWF_NSEG
        bne     @Right
        stz     VWF_SEG+SEG_C0,x
        lda     VWF_FPV
        eor     #$8000
        sta     VWF_FPV
        bra     @Left
@Right: lda     VWF_PEN                 ; digits: right-aligned, the last one
        clc                             ; 2 pixels into its cell
        adc     #8
        lsr
        lsr
        lsr
        sta     VWF_SEG+SEG_N,x
        asl
        asl
        asl
        sec
        sbc     VWF_PEN
        dec
        sta     VWF_SEG+SEG_X0,x
        lda     VWF_SEG+SEG_CE,x
        sec
        sbc     VWF_SEG+SEG_N,x
        sta     VWF_SEG+SEG_C0,x
        bra     @Fp
@Left:  lda     VWF_PEN
        clc
        adc     #7
        lsr
        lsr
        lsr
        sta     VWF_SEG+SEG_N,x
@Fp:    lda     VWF_T1
        xba
        asl
        asl
        asl
        eor     VWF_FPV
        sta     VWF_SEG+SEG_FP,x
        jsr     VwfCacheCheck
@Count: inc     VWF_NSEG
        lda     VWF_SEG+SEG_CE,x
        tay
        jmp     @Skip

; cells kept: those of unchanged runs
Pass2:  ldx     #0
        ldy     VWF_LB
        beq     @Mark
:       stz     VWF_KEEP,x
        inx
        inx
        dey
        bne     :-
@Mark:  stz     VWF_K
@Mk:    lda     VWF_K
        cmp     VWF_NSEG
        bcs     @Blank
        asl
        asl
        asl
        asl
        tax
        lda     VWF_SEG+SEG_HIT,x
        bmi     @MkNext
        lda     VWF_SEG+SEG_N,x
        sta     VWF_J
        lda     VWF_SEG+SEG_C0,x
        asl
        tay
        lda     #1
:       sta     VWF_KEEP,y
        iny
        iny
        dec     VWF_J
        bne     :-
@MkNext:
        inc     VWF_K
        bra     @Mk

; other cells: release their pool tiles, blank
@Blank: ldy     #0
@Bl:    tya
        lsr
        cmp     VWF_LB
        bcs     Pass3
        lda     VWF_KEEP,y
        bne     @BlNext
        tya
        clc
        adc     VWF_DEST
        sta     VWF_CELL
        phy
        jsr     VwfFreeCell
        ply
        ldx     VWF_CELL
        lda     #$00ff
        ora     VWF_ATTR
        sta     f:$7e0000,x
@BlNext:
        iny
        iny
        bra     @Bl

; draw the pieces
Pass3:  stz     VWF_K
@Seg:   lda     VWF_K
        cmp     VWF_NSEG
        bcc     :+
        rts
:       asl
        asl
        asl
        asl
        tax
        lda     VWF_SEG+SEG_CS,x
        sta     VWF_CS
        lda     VWF_SEG+SEG_C0,x
        asl
        clc
        adc     VWF_DEST
        sta     VWF_CELL
        lda     VWF_SEG+SEG_X0,x
        sta     VWF_X0
        lda     VWF_SEG+SEG_CE,x
        sta     VWF_CE
        lda     VWF_SEG+SEG_N,x
        sta     VWF_N
        lda     VWF_SEG+SEG_FP,x
        sta     VWF_FPV
        lda     VWF_SEG+SEG_HIT,x
        cmp     #$fffe
        beq     @Fix
        tay
        bmi     @New
        sta     VWF_SLOT
        jsr     VwfPutCells             ; unchanged: same tiles, this color
        bra     @Next
@New:   stz     VWF_EVICT               ; free slots first
        jsr     VwfAlloc
        bcc     @Got
        lda     #1                      ; then slots with old tiles
        sta     VWF_EVICT
        jsr     VwfAlloc
        bcc     @Got
        jsr     VwfGC                   ; then those of cells written over
        jsr     VwfAlloc
        bcc     @Got
        jsr     VwfSplit                ; then in several runs
        bcs     @Fail
        jmp     @Next
@Got:   sta     VWF_SLOT
        jsr     VwfRenderPiece
        jsr     VwfUpload
        bcs     @Fail
        jsr     VwfSetOwners
        jsr     VwfPutCells
        bra     @Next
@Fail:  lda     VWF_RETRY               ; drawn again: blank until then
        beq     @Fix
        lda     VWF_N
        sta     VWF_J
        ldx     VWF_CELL
        lda     #$00ff
        ora     VWF_ATTR
:       sta     f:$7e0000,x
        inx
        inx
        dec     VWF_J
        bne     :-
        bra     @Next
@Fix:   lda     VWF_CS                  ; no room: this piece in the 8x8 font
        tay
        asl
        clc
        adc     VWF_DEST
        tax
:       cpy     VWF_CE
        bcs     @Next
        lda     VWF_TXT,y
        and     #$00ff
        ora     VWF_ATTR
        sta     f:$7e0000,x
        inx
        inx
        iny
        bra     :-
@Next:  inc     VWF_K
        jmp     @Seg
.endproc

; ------------------------------------------------------------------------------

; [ draw piece VWF_K in several runs of slots (no run of VWF_N is free) ]

; out: carry set = no room for that either (VWF_N, VWF_CELL as before)

        .a16
.proc VwfSplit
        jsr     VwfRenderPiece          ; all its tiles
        lda     VWF_CELL
        pha
        lda     VWF_N
        pha
        pha                             ; 1,s = tiles left, 3,s = VWF_N, 5,s = cell
@Run:   jsr     VwfAlloc                ; the longest run there is
        bcc     @Got
        dec     VWF_N
        bne     @Run
@No:    pla
        pla
        sta     VWF_N
        pla
        sta     VWF_CELL
        sec
        rts
@Got:   sta     VWF_SLOT
        jsr     VwfUpload
        bcs     @No
        jsr     VwfSetOwners
        jsr     VwfPutCells
        lda     1,s
        sec
        sbc     VWF_N
        beq     @Done
        sta     1,s
        lda     VWF_N                   ; the other tiles to the front
        asl
        pha
        clc
        adc     VWF_CELL
        sta     VWF_CELL
        pla
        asl
        asl
        asl
        tax
        lda     1,s
        sta     VWF_N
        asl
        asl
        asl
        sta     VWF_J                   ; words
        ldy     #0
:       lda     VWF_SCR,x
        sta     VWF_SCR,y
        inx
        inx
        iny
        iny
        dec     VWF_J
        bne     :-
        bra     @Run
@Done:  pla
        pla
        pla
        clc
        rts
.endproc

; ------------------------------------------------------------------------------

; [ carry set if a is a digit character ]

        .a16
.proc VwfIsDigit
        cmp     #$00b4
        bcc     @No
        cmp     #$00be
        bcs     @No
        sec
        rts
@No:    clc
        rts
.endproc

; ------------------------------------------------------------------------------

; [ bestiary code's text, config menu rows (BestPutStr with VWF_BEST set) ]

;      +x = bg buffer address (+$7e0000)
; ++[$e7] = text, at most +$f0 characters
; out: x = after the text, y = length

        .a8
.proc VwfBestPutStr
        phb
        lda     zed                     ; kept: the bestiary's zBNum is $ea-$eb
        pha
        rep     #$20
        .a16
        lda     zeb
        pha
        sep     #$20
        .a8
        stx     zeb
        lda     #$7e
        sta     zed
        pea     $7f7f
        plb
        plb
        ldy     #0
@Copy:  cpy     $f0
        bcs     @Len
        lda     [ze7],y
        beq     @Len
        cmp     #$fe                    ; the space inside names
        bne     :+
        lda     #$ff
:       sta     VWF_TXT,y
        iny
        cpy     #VWF_MAX_LEN
        bne     @Copy
@Len:   lda     #0
        sta     VWF_TXT,y
        rep     #$20
        .a16
        sty     VWF_L
        jsr     VwfDrawText
        lda     VWF_L
        asl
        clc
        adc     zeb
        tax
        ldy     VWF_L
        pla
        sta     zeb
        sep     #$20
        .a8
        pla
        sta     zed
        plb
        rts
.endproc

; ------------------------------------------------------------------------------

; [ pixel width of a character ]

; a = character, out: a = width (x, y kept)

        .a16
.proc VwfWidth
        cmp     #$0080
        bcc     @W8
        phx
        jsr     VwfGlyphOfs
        tax
        lda     f:VwfFont,x
        plx
        and     #$00ff
        beq     @W8
        rts
@W8:    lda     #8
        rts
.endproc

; a = character ($80-$ff), out: a = offset in VwfFont (17 bytes each)

.proc VwfGlyphOfs
        sec
        sbc     #$0080
        sta     VWF_T2
        asl
        asl
        asl
        asl
        clc
        adc     VWF_T2
        rts
.endproc

; ------------------------------------------------------------------------------

; [ full name of a shortened name ]

; x = piece (VWF_SEG offset), VWF_CS = its first character, VWF_T1 = its
; length, VWF_FPV = its fingerprint; if the piece is a shortened name and the
; full name fits before the next piece: VWF_PEN = its width, the piece's
; SEG_SRC = its offset, VWF_FPV changed (other tiles); x and y kept

        .a16
.proc VwfLongName
        stx     VWF_LSEG
        phy
        lda     VWF_FPV
        and     #$003f
        asl
        tax
        lda     f:VwfLong,x             ; first entry of the bucket
@Entry: bne     :+
        jmp     @No
:       sta     VWF_LENT
        tax
        lda     f:VwfLong+2,x           ; fingerprint
        cmp     VWF_FPV
        bne     @Next
        lda     f:VwfLong+4,x           ; short length
        and     #$00ff
        cmp     VWF_T1
        bne     @Next
        sta     VWF_T3
        ldy     VWF_CS
@Cmp:   lda     f:VwfLong+5,x
        eor     VWF_TXT,y
        and     #$00ff
        bne     @Next
        inx
        iny
        dec     VWF_T3
        bne     @Cmp
        stx     VWF_T2                  ; offset of the full name - 5
@Sp:    cpy     VWF_L                   ; room: up to the next piece
        bcs     @Room
        lda     VWF_TXT,y
        and     #$00ff
        cmp     #$00ff
        bne     @Room
        iny
        bra     @Sp
@Room:  tya
        sec
        sbc     VWF_CS
        asl
        asl
        asl
        dec                             ; a pixel apart
        sta     VWF_T3
        lda     VWF_LCAP                ; a cap (equip list: before the colon)
        beq     :+
        cmp     VWF_T3
        bcs     :+
        sta     VWF_T3
:       ldx     VWF_T2
        lda     f:VwfLong+6,x           ; full width
        and     #$00ff
        cmp     VWF_T3
        beq     :+
        bcs     @No                     ; doesn't fit: the short name
:       sta     VWF_PEN
        txa
        clc
        adc     #5                      ; full length, width, full name
        ldx     VWF_LSEG
        sta     VWF_SEG+SEG_SRC,x
        lda     VWF_FPV
        eor     #$2a55
        sta     VWF_FPV
        bra     @No
@Next:  ldx     VWF_LENT
        lda     f:VwfLong,x             ; next entry
        jmp     @Entry
@No:    ply
        ldx     VWF_LSEG
        rts
.endproc

; [ render piece VWF_K (its full name if SEG_SRC is set) ]

        .a16
.proc VwfRenderPiece
        lda     VWF_K
        asl
        asl
        asl
        asl
        tax
        lda     VWF_SEG+SEG_SRC,x
        bne     @Full
        jmp     VwfRender
@Full:  tax
        lda     f:VwfLong,x             ; full length
        and     #$00ff
        sta     VWF_T3
        inx
        inx
        ldy     #0
:       lda     f:VwfLong,x
        sta     VWF_ALT,y
        inx
        iny
        cpy     VWF_T3
        bne     :-
        lda     #VWF_ALT - VWF_TXT      ; VwfRender reads VWF_TXT + VWF_CS..
        sta     VWF_CS
        clc
        adc     VWF_T3
        sta     VWF_CE
        jsr     VwfRender
        lda     VWF_K                   ; the piece's characters again (the
        asl                             ; 8x8 font if it can't be sent)
        asl
        asl
        asl
        tax
        lda     VWF_SEG+SEG_CS,x
        sta     VWF_CS
        lda     VWF_SEG+SEG_CE,x
        sta     VWF_CE
        rts
.endproc

; ------------------------------------------------------------------------------

; [ check for an unchanged run ]

; x = piece (VWF_SEG offset), kept; sets its SEG_HIT

        .a16
.proc VwfCacheCheck
        lda     #$ffff
        sta     VWF_SEG+SEG_HIT,x
        phx
        phy
        lda     VWF_SEG+SEG_C0,x
        asl
        clc
        adc     VWF_DEST
        sta     VWF_CELL
        lda     VWF_SEG+SEG_N,x
        sta     VWF_N
        lda     VWF_SEG+SEG_FP,x
        sta     VWF_T3
        jsr     VwfMapOfs
        tax
        lda     VWF_CELLMAP,x           ; last run drawn here (not cleared:
        cmp     #VWF_SLOTS              ; checked against the slots)
        bcs     @No
        sta     VWF_SLOT
        clc
        adc     VWF_N
        cmp     #VWF_SLOTS + 1
        bcs     @No
        lda     VWF_SLOT
        asl
        tay
        jsr     VwfOwnKey
        sta     VWF_T0
        lda     VWF_N
        sta     VWF_J
@Rest:  lda     VWF_OWN,y               ; each slot: still this run's, same text
        and     #$7fff
        cmp     VWF_T0
        bne     @No
        lda     VWF_RUN,y
        cmp     VWF_SLOT
        bne     @No
        lda     VWF_FP,y
        cmp     VWF_T3
        bne     @No
        iny
        iny
        inc     VWF_T0
        inc     VWF_T0
        dec     VWF_J
        bne     @Rest
        lda     VWF_SLOT                ; hit: in use again
        asl
        tay
        jsr     VwfOwnKey
        ldx     VWF_N
:       sta     VWF_OWN,y
        inc
        inc
        iny
        iny
        dex
        bne     :-
        ply
        plx
        lda     VWF_SLOT
        sta     VWF_SEG+SEG_HIT,x
        rts
@No:    ply
        plx
        rts
.endproc

; [ VWF_CELLMAP offset of VWF_CELL ]

.proc VwfMapOfs
        lda     VWF_BG
        bne     :+
        lda     VWF_CELL
        sec
        sbc     #.loword(wBG1Tiles)
        rts
:       lda     VWF_CELL
        sec
        sbc     #.loword(wBG3Tiles) - $2000
        rts
.endproc

; [ VWF_OWN value of VWF_CELL: its map offset + $4000 (bit 15 clear) ]

.proc VwfOwnKey
        jsr     VwfMapOfs
        ora     #$4000
        rts
.endproc

; [ buffer cell of a VWF_OWN value (bit 15 clear) ]

.proc VwfKeyCell
        cmp     #$6000
        bcs     @BG3
        clc
        adc     #.loword(wBG1Tiles - $4000)
        rts
@BG3:   clc
        adc     #.loword(wBG3Tiles - $6000)
        rts
.endproc

; ------------------------------------------------------------------------------

; [ pool slot of a bg entry ]

; a = bg entry (VWF_BG: 0 = bg1, 2 = bg3), out: a = slot, carry set = none

        .a16
.proc VwfTileSlot
        and     #$03ff
        pha
        lda     VWF_BG
        bne     @BG3
        pla
        cmp     #$0008
        bcc     @None
        cmp     #$0080
        bcs     :+
        sbc     #$0008 - 1              ; carry clear
        clc
        rts
:       cmp     #VWF_B_TILE
        bcc     @None
        cmp     #$0280
        bcs     @None
        sbc     #VWF_B_TILE - VWF_A_END - 1 ; carry clear
        clc
        rts
@BG3:   pla
        cmp     #$0002
        bcc     @None
        cmp     #$0080
        bcs     :+
        adc     #VWF_B_END - 2          ; carry clear
        clc
        rts
:       cmp     #VWF_C_TILE
        bcc     @None
        cmp     #VWF_C_TILE + VWF_SLOTS - VWF_C_END
        bcs     @None
        adc     #VWF_C_END - VWF_C_TILE ; carry clear
        clc
        rts
@None:  sec
        rts
.endproc

; [ tile number of a slot ]

; a = slot, out: a = tile

.proc VwfSlotTile
        cmp     #VWF_A_END
        bcs     :+
        adc     #$0008                  ; carry clear
        rts
:       cmp     #VWF_B_END
        bcs     :+
        adc     #VWF_B_TILE - VWF_A_END ; carry clear
        rts
:       cmp     #VWF_C_END
        bcs     :+
        sbc     #VWF_B_END - 2 - 1      ; carry clear
        rts
:       sbc     #VWF_C_END - VWF_C_TILE ; carry set
        rts
.endproc

; [ vram address of a slot ]

.proc VwfSlotVram
        cmp     #VWF_B_END
        bcs     @BG3
        jsr     VwfSlotTile
        asl
        asl
        asl
        asl
        clc
        adc     #$5000
        rts
@BG3:   jsr     VwfSlotTile
        asl
        asl
        asl
        clc
        adc     #$6000
        rts
.endproc

; ------------------------------------------------------------------------------

; [ release the pool tile a cell shows (VWF_CELL) ]

        .a16
.proc VwfFreeCell
        ldx     VWF_CELL
        lda     f:$7e0000,x
        jsr     VwfTileSlot
        bcs     @Done
        asl
        tax
        jsr     VwfOwnKey
        cmp     VWF_OWN,x
        bne     @Done
        ora     #$8000                  ; may be taken, tiles kept
        sta     VWF_OWN,x
@Done:  rts
.endproc

; ------------------------------------------------------------------------------

; [ blank the rows of a scrolling list that are out of sight ]

; a = the first of the list's 16 rows (16 pixels each, a ring) that may be
; seen; z5a rows and the one scrolling in or out stay. The others' tiles are
; needed: names of a full bag in all 16 rows don't fit in the pool, and the
; new ones came in the 8x8 font, cut by the colon. The item lists (items,
; sell, colosseum: bg1a columns 2-30) and the equip list (columns 2-13)

        .a8
        .i16
.proc ListClearStale_ext
        php
        phx
        phy
        rep     #$30
        .a16
        and     #$000f
        sec                             ; first row out of sight: + z5a + 1
        adc     z:z5a
        and     #$000f
        pha
        ldy     #29
        lda     z:zListType
        and     #$00ff
        cmp     #LIST_TYPE::ITEM
        beq     :+
        ldy     #12
        cmp     #LIST_TYPE::EQUIP
        bne     @Skip
:       phy
        lda     z:z5a
        and     #$00ff
        sec
        sbc     #15
        bcs     @Pop
        eor     #$ffff
        inc                             ; 15 - z5a rows
@Row:   pha                             ; rows left, cells, row
        lda     5,s
        xba
        lsr
        clc
        adc     #64 + 2 * 2             ; the text is in the lower half
        tax
        lda     3,s
        tay
        lda     #0
:       sta     f:wBG1Tiles::ScreenA,x
        inx
        inx
        dey
        bne     :-
        lda     5,s
        inc
        and     #$000f
        sta     5,s
        pla
        dec
        bne     @Row
@Pop:   ply
@Skip:  pla
        ply
        plx
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ page turned in an item list (items, sell, colosseum) ]

; All the text on bg1 screen a is the list's (16 rows, a ring) and is drawn
; again: its slots are free at once.  (Each name searched the whole pool for
; slots the old names had left: a page took 50 frames with a full bag.)  The
; nmi blanks the list on the screen until the new names are sent, or the old
; page would show the new one's tiles.

        .a8
        .i16
.proc ListPageTurn_ext
        php
        phb
        rep     #$30
        .a16
        pha
        phx
        pea     $7f7f
        plb
        plb
        lda     VWF_ON
        cmp     #VWF_ON_MAGIC
        bne     @Done
        ldx     #(VWF_B_END - 1) * 2
@Loop:  lda     VWF_OWN,x
        and     #$7fff
        cmp     #$4800                  ; a cell of screen a?
        bcs     :+
        stz     VWF_OWN,x
:       dex
        dex
        bpl     @Loop
        stz     VWF_NF_RB
        stz     VWF_NF_RB+2
        lda     #1
        sta     VWF_PAGE
@Done:  plx
        pla
        plb
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ item details: "<full name> can be used by:" ]

; $7e9e89 = position, the item's name in the list's form (icon, 12 characters,
; $ff after it); zTextColor = its color

        .a8
        .i16
.proc ItemUsageLine_ext
        php
        phb
        lda     #$7f
        pha
        plb
        rep     #$30
        .a16
        ldx     #0                      ; the name (from the icon on) as drawn
        stz     VWF_FPV
@Name:  lda     f:$7e9e8b,x
        and     #$00ff
        cmp     #$00ff
        bne     :+
        cpx     #0                      ; no icon: skipped
        bne     @Full
:       cmp     #$00fe
        bne     :+
        lda     #$00ff
:       cpx     #0
        bne     :+
        cmp     #$00ff
        beq     @Skip
:       sta     VWF_T0
        lda     VWF_FPV
        asl
        asl
        asl
        asl
        asl
        clc
        adc     VWF_FPV
        clc
        adc     VWF_T0
        sta     VWF_FPV
@Skip:  sep     #$20
        .a8
        lda     f:$7e9e8b,x
        cmp     #$fe
        bne     :+
        lda     #$ff
:       sta     VWF_TXT,x
        rep     #$20
        .a16
        inx
        cpx     #ITEM_NAME::ITEM_SIZE
        bne     @Name
@Full:  stx     VWF_L
        stz     VWF_CS
        lda     VWF_TXT
        and     #$00ff
        cmp     #$00ff
        bne     :+
        inc     VWF_CS
:       lda     VWF_L
        sec
        sbc     VWF_CS
        sta     VWF_T1
        lda     #40 * 8                 ; room enough
        sta     VWF_LCAP
        ldx     #0
        stz     VWF_SEG+SEG_SRC
        jsr     VwfLongName
        stz     VWF_LCAP

; out: the position, 28 cells, the name, " can be used by:"
        lda     f:$7e9e89
        sta     f:EQUIP_DESC_BUF
        lda     #VWF_FIT | 28 << 8
        sta     f:EQUIP_DESC_BUF+2
        ldy     #4
        lda     VWF_SEG+SEG_SRC
        beq     @Short
        tax                             ; full length, width, full name
        lda     f:VwfLong,x
        and     #$00ff
        sta     VWF_T0
        inx
        inx
        sep     #$20
        .a8
:       lda     f:VwfLong,x
        sta     .loword(EQUIP_DESC_BUF),y
        inx
        iny
        dec     VWF_T0
        bne     :-
        bra     @Usage
        .a16
@Short: ldx     VWF_CS
        sep     #$20
        .a8
:       lda     VWF_TXT,x
        sta     .loword(EQUIP_DESC_BUF),y
        iny
        inx
        cpx     VWF_L
        bne     :-
@Usage: ldx     #0
:       lda     f:ItemUsageText,x
        sta     .loword(EQUIP_DESC_BUF),y
        iny
        inx
        cpx     #sizeof_ItemUsageText
        bne     :-
        rep     #$20
        .a16
        lda     #.loword(EQUIP_DESC_BUF)
        sta     z:ze7
        sep     #$20
        .a8
        lda     #^EQUIP_DESC_BUF
        sta     z:ze9
        jsl     VwfDrawPos_ext
        plb
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ release every slot whose cell shows something else ]

        .a16
.proc VwfGC
        ldx     #0
        stz     VWF_S
@Loop:  lda     VWF_OWN,x
        beq     @Next
        bmi     @Next
        phx
        jsr     VwfKeyCell
        tax
        lda     f:$7e0000,x
        and     #$03ff
        sta     VWF_T0
        lda     VWF_S
        jsr     VwfSlotTile
        plx
        cmp     VWF_T0
        beq     @Next
        lda     VWF_OWN,x               ; its cell shows something else
        ora     #$8000
        sta     VWF_OWN,x
@Next:  inx
        inx
        inc     VWF_S
        lda     VWF_S
        cmp     #VWF_SLOTS
        bne     @Loop
        rts
.endproc

; ------------------------------------------------------------------------------

; [ find VWF_N free slots in a row ]

; out: a = first slot, carry set = none

        .a16
.proc VwfAlloc
        lda     VWF_BG
        bne     @BG3
        lda     VWF_LIM
        bne     @A
        lda     VWF_DRES                ; a description line of the equip menu:
        beq     @List                   ; its own slots
        sta     VWF_RA
        clc
        adc     #VWF_DESC_N
        sta     VWF_RB
        ldx     #8
        jsr     VwfAllocRegion
        bcc     @Done
@List:  lda     #VWF_A_END
        sta     VWF_RA
        ldy     #VWF_B_END
        lda     VWF_ALTDMA
        cmp     #VWF_ALT_EQUIP
        bne     :+
        ldy     #VWF_DESC1
:       sty     VWF_RB
        ldx     #2
        jsr     VwfAllocRegion
        bcc     @Done
@A:     stz     VWF_RA
        lda     #VWF_A_END
        sta     VWF_RB
        ldx     #0
        jsr     VwfAllocRegion
@Done:  rts
@BG3:   lda     #VWF_B_END
        sta     VWF_RA
        lda     #VWF_C_END
        sta     VWF_RB
        ldx     #4
        jsr     VwfAllocRegion
        bcc     @Done
        lda     VWF_LIM                 ; tiles $170-$17f: not on the
        bne     @No                     ; bestiary picture page,
        lda     f:r0200
        and     #$00ff
        cmp     #MENU_TYPE::COLOSSEUM   ; nor in the colosseum menu
        beq     @No
        lda     #VWF_C_END
        sta     VWF_RA
        lda     #VWF_SLOTS
        sta     VWF_RB
        ldx     #6
        jmp     VwfAllocRegion
@No:    sec
        rts
.endproc

; next fit from the region's rover (x = region * 2), then from its start

.proc VwfAllocRegion
        stx     VWF_RX
        cpx     #8                      ; a description line: from its start
        bcs     @Start
        lda     VWF_EVICT               ; a run this long wasn't free before:
        bne     :+                      ; no search (slots never become free
        lda     VWF_NF_RB,x             ; again but by VwfClear and
        cmp     VWF_RB                  ; ListPageTurn_ext)
        bne     :+
        lda     VWF_N
        cmp     VWF_NF_N,x
        bcs     @Fail
:       lda     VWF_ROVER,x
        cmp     VWF_RA
        bcc     @Start
        cmp     VWF_RB
        bcc     :+
@Start: lda     VWF_RA
:       jsr     VwfFindRun
        bcc     @Got
        lda     VWF_RA
        jsr     VwfFindRun
        bcs     @None
@Got:   pha
        clc
        adc     VWF_N
        ldx     VWF_RX
        cpx     #8
        bcs     :+
        sta     VWF_ROVER,x
:
        pla
        clc
@Fail:  rts
@None:  ldx     VWF_RX
        cpx     #8
        bcs     @Fail
        lda     VWF_EVICT
        bne     :+
        lda     VWF_RB
        sta     VWF_NF_RB,x
        lda     VWF_N
        sta     VWF_NF_N,x
:       sec
        rts
.endproc

; a = first slot to try

.proc VwfFindRun
@Try:   sta     VWF_S
        clc
        adc     VWF_N
        cmp     VWF_RB
        beq     :+
        bcs     @Fail
:       ldy     #0
@Check: tya
        cmp     VWF_N
        bcs     @Found
        clc
        adc     VWF_S
        asl
        tax
        lda     VWF_OWN,x
        beq     @Free
        bpl     @Busy
        ldx     VWF_EVICT               ; kept tiles: only when evicting
        beq     @Busy
@Free:  iny
        bra     @Check
@Busy:  tya
        sec
        adc     VWF_S                   ; past the busy slot
        bra     @Try
@Found: lda     VWF_S
        clc
        rts
@Fail:  sec
        rts
.endproc

; ------------------------------------------------------------------------------

; [ mark the run's slots as shown by its cells ]

        .a16
.proc VwfSetOwners
        jsr     VwfMapOfs
        tax
        ora     #$4000
        sta     VWF_T0
        lda     VWF_SLOT
        sta     VWF_CELLMAP,x
        asl
        tax
        lda     VWF_N
        sta     VWF_J
:       lda     VWF_T0
        sta     VWF_OWN,x
        lda     VWF_FPV
        sta     VWF_FP,x
        lda     VWF_SLOT
        sta     VWF_RUN,x
        inc     VWF_T0
        inc     VWF_T0
        inx
        inx
        dec     VWF_J
        bne     :-
        rts
.endproc

; [ write the run's tiles to its cells ]

.proc VwfPutCells
        stz     VWF_J
@Loop:  lda     VWF_J
        cmp     VWF_N
        bcs     @Done
        clc
        adc     VWF_SLOT
        jsr     VwfSlotTile
        ora     VWF_ATTR
        pha
        lda     VWF_J
        asl
        clc
        adc     VWF_CELL
        tax
        pla
        sta     f:$7e0000,x
        inc     VWF_J
        bra     @Loop
@Done:  rts
.endproc

; ------------------------------------------------------------------------------

; [ draw characters VWF_CS to VWF_CE into VWF_N 2bpp tiles (VWF_SCR) ]

        .a16
.proc VwfRender
        lda     VWF_N
        inc
        asl
        asl
        asl
        asl
        tax
:       dex
        dex
        stz     VWF_SCR,x
        bne     :-
        lda     VWF_X0
        sta     VWF_PEN
        lda     VWF_CS
        sta     VWF_I
@Char:  lda     VWF_I
        cmp     VWF_CE
        bcc     :+
        rts
:       tay
        lda     VWF_TXT,y
        and     #$00ff
        cmp     #$0080
        bcs     :+
        lda     #8                      ; not a font character
        jmp     @Adv
:       sta     VWF_T0
        jsr     VwfGlyphOfs
        tax
        lda     f:VwfFont,x
        and     #$00ff
        beq     @Snes
        sta     VWF_W
        ldy     #0
:       lda     f:VwfFont+1,x
        sta     VWF_GLY,y
        inx
        inx
        iny
        iny
        cpy     #16
        bne     :-
        bra     @Draw
@Snes:  lda     #8                      ; no GBA glyph: the SNES one
        sta     VWF_W
        lda     VWF_T0
        asl
        asl
        asl
        asl
        tax
        ldy     #0
:       lda     f:SmallFontGfx,x
        sta     VWF_GLY,y
        inx
        inx
        iny
        iny
        cpy     #16
        bne     :-
@Draw:  lda     VWF_PEN
        and     #7
        sta     VWF_SH
        lda     VWF_PEN
        lsr
        lsr
        lsr
        asl
        asl
        asl
        asl
        sta     VWF_DST
        ldy     #0
@Byte:  lda     VWF_GLY,y
        and     #$00ff
        beq     @NextB
        xba
        ldx     VWF_SH
        beq     :++
:       lsr
        dex
        bne     :-
:       sta     VWF_T1
        tya
        clc
        adc     VWF_DST
        tax
        sep     #$20
        .a8
        lda     VWF_T1+1
        ora     VWF_SCR,x
        sta     VWF_SCR,x
        lda     VWF_T1
        beq     :+
        ora     VWF_SCR+16,x
        sta     VWF_SCR+16,x
:       rep     #$20
        .a16
@NextB: iny
        cpy     #16
        bne     @Byte
        lda     VWF_W
@Adv:   clc
        adc     VWF_PEN
        sta     VWF_PEN
        inc     VWF_I
        jmp     @Char
.endproc

; ------------------------------------------------------------------------------

; [ send the run's tiles to vram (screen off) or queue them ]

; out: carry set = no room in the queue

        .a16
.proc VwfUpload
        lda     VWF_SLOT
        jsr     VwfSlotVram
        sta     VWF_VADDR
        lda     VWF_N
        asl
        asl
        asl
        asl
        ldx     VWF_BG
        bne     :+
        asl                             ; bg1: 4bpp
:       sta     VWF_SIZE
        lda     VWF_DIRECT
        and     #$00ff
        beq     :+
        jmp     @Direct
:       lda     VWF_QTAIL
        clc
        adc     #4
        adc     VWF_SIZE
        cmp     #VWF_QSIZE + 1
        bcc     :+
        lda     VWF_LISTDRAW            ; full: the list draws it again
        sta     VWF_RETRY
        sec
        rts
:       lda     VWF_QTAIL               ; join the last entry: not sent yet,
        cmp     VWF_QHEAD               ; this run right after it in vram
        beq     @New
        ldx     VWF_QLAST
        cpx     VWF_QHEAD
        bcc     @New
        lda     VWF_QBUF+2,x
        clc
        adc     VWF_SIZE
        cmp     #VWF_MERGE_MAX + 1
        bcs     @New
        sta     VWF_T1
        lda     VWF_QBUF+2,x
        lsr
        clc
        adc     VWF_QBUF,x
        cmp     VWF_VADDR
        bne     @New
        lda     VWF_T1
        sta     VWF_QBUF+2,x
        ldx     VWF_QTAIL
        bra     @Data
@New:   ldx     VWF_QTAIL
        stx     VWF_QLAST
        lda     VWF_VADDR
        sta     VWF_QBUF,x
        lda     VWF_SIZE
        sta     VWF_QBUF+2,x
        inx
        inx
        inx
        inx
@Data:  ldy     #0
        lda     VWF_N
        sta     VWF_J
@QTile: lda     #8
        sta     VWF_T0
:       lda     VWF_SCR,y
        sta     VWF_QBUF,x
        iny
        iny
        inx
        inx
        dec     VWF_T0
        bne     :-
        lda     VWF_BG
        bne     :++
        lda     #8
        sta     VWF_T0
:       stz     VWF_QBUF,x
        inx
        inx
        dec     VWF_T0
        bne     :-
:       dec     VWF_J
        bne     @QTile
        stx     VWF_QTAIL
        clc
        rts

@Direct:
        sep     #$20
        .a8
        lda     #$80
        sta     f:hVMAINC
        rep     #$20
        .a16
        lda     VWF_VADDR
        sta     f:hVMADDL
        ldy     #0
        lda     VWF_N
        sta     VWF_J
@DTile: ldx     #8
:       lda     VWF_SCR,y
        sta     f:hVMDATAL
        iny
        iny
        dex
        bne     :-
        lda     VWF_BG
        bne     :++
        ldx     #8
        lda     #0
:       sta     f:hVMDATAL
        dex
        bne     :-
:       dec     VWF_J
        bne     @DTile
        clc
        rts
.endproc

; ------------------------------------------------------------------------------

; [ send the next queued entry ]

        .a16
.proc VwfSendEntry
        ldx     VWF_QHEAD
        sep     #$20
        .a8
        lda     #$80
        sta     f:hVMAINC
        lda     #$01
        sta     f:hDMA0::CTRL
        lda     #<hVMDATAL
        sta     f:hDMA0::HREG
        lda     #$7f
        sta     f:hDMA0::ADDR_B
        rep     #$20
        .a16
        lda     VWF_QBUF,x
        sta     f:hVMADDL
        lda     VWF_QBUF+2,x
        sta     f:hDMA0::SIZE
        clc
        adc     #VWF_ENTRY_COST
        adc     VWF_USED
        sta     VWF_USED
        txa
        clc
        adc     #VWF_QBUF + 4
        sta     f:hDMA0::ADDR
        sep     #$20
        .a8
        lda     #1
        sta     f:hMDMAEN
        rep     #$20
        .a16
        lda     VWF_QBUF+2,x
        clc
        adc     #4
        adc     VWF_QHEAD
        sta     VWF_QHEAD
        rts
.endproc

; [ send queued entries while the total stays within a (bytes) ]

.proc VwfSendUpTo
        sta     VWF_T3
@Loop:  lda     VWF_QHEAD
        cmp     VWF_QTAIL
        beq     @Done
        tax
        lda     VWF_QBUF+2,x
        clc
        adc     #VWF_ENTRY_COST
        adc     VWF_USED
        cmp     VWF_T3
        beq     :+
        bcs     @Done
:       jsr     VwfSendEntry
        bra     @Loop
@Done:  rts
.endproc

; [ blank bg1 screen a in vram ]

.proc VwfBlankList
        sep     #$20
        .a8
        lda     #$80
        sta     f:hVMAINC
        lda     #$09                    ; fixed source
        sta     f:hDMA0::CTRL
        lda     #<hVMDATAL
        sta     f:hDMA0::HREG
        lda     #^BlankTile
        sta     f:hDMA0::ADDR_B
        rep     #$20
        .a16
        lda     #0
        sta     f:hVMADDL
        lda     #.loword(BlankTile)
        sta     f:hDMA0::ADDR
        lda     #$0800
        sta     f:hDMA0::SIZE
        clc
        adc     #VWF_ENTRY_COST
        adc     VWF_USED
        sta     VWF_USED
        sep     #$20
        .a8
        lda     #1
        sta     f:hMDMAEN
        rep     #$20
        .a16
        rts
BlankTile:
        .word   0
.endproc

; [ carry set: vram address a is a bg tilemap ]

.proc VwfIsMap
        cmp     #$2000
        bcc     @Yes
        cmp     #$4000
        bcc     @No
        cmp     #$5000
        bcc     @Yes
@No:    clc
        rts
@Yes:   sec
        rts
.endproc

; ------------------------------------------------------------------------------

; [ menu nmi: send queued tiles ]

; in: a8, i16, dp 0 (UpdatePPU, after the sprites and the palette)
; out: a = bit 0: skip dma 1, bit 1: skip dma 2 (tilemaps that would show
;      tiles not sent yet, or the other tilemap's frame; the menu sends them
;      again next frame), bits 2-3: the same, waiting for tiles only

        .a8
.proc VwfTfr_ext
        php
        phb
        rep     #$30
        .a16
        .i16
        pea     $7f7f
        plb
        plb
        stz     VWF_SKIP
        stz     VWF_ALTM
        lda     VWF_ALTDMA              ; one tilemap per frame (equip menu:
        beq     :+                      ; both are too much for one vblank)
        lda     z:zFrameCounter
        and     #1
        inc
        sta     VWF_ALTM
:       lda     VWF_ON
        cmp     #VWF_ON_MAGIC
        bne     @Exit
        lda     VWF_QHEAD
        cmp     VWF_QTAIL
        bne     @Work
@Exit:  stz     VWF_SKIPPED
        stz     VWF_PAGE
        jmp     @Done
@Work:  stz     VWF_MAPS
        stz     VWF_USED
        lda     #$0220                  ; sprites
        sta     VWF_T0
        lda     z:z45
        and     #$0001
        beq     :+
        lda     #$0420                  ; and the palette
        sta     VWF_T0
:       stz     VWF_T1                  ; tilemap bytes
        lda     VWF_ALTM
        lsr
        bcs     @Dma2                   ; not this frame
        lda     z:zDMA1Dest
        jsr     VwfIsMap
        lda     z:zDMA1Size
        bcs     @Map1
        clc
        adc     VWF_T0
        sta     VWF_T0
        bra     @Dma2
@Map1:  sta     VWF_T1
        lda     #1
        tsb     VWF_MAPS
@Dma2:  lda     VWF_ALTM
        and     #2
        bne     @Budget                 ; not this frame
        lda     z:zDMA2Dest
        beq     @Budget
        jsr     VwfIsMap
        lda     z:zDMA2Size
        bcs     @Map2
        clc
        adc     VWF_T0
        sta     VWF_T0
        bra     @Budget
@Map2:  clc
        adc     VWF_T1
        sta     VWF_T1
        lda     #2
        tsb     VWF_MAPS
@Budget:
        lda     #VWF_DMA_LIMIT
        sec
        sbc     VWF_T0
        bcs     :+
        lda     #0
:       sta     VWF_T2                  ; room without the tilemaps
        lda     VWF_PAGE                ; a page turned: the list goes blank
        cmp     #1
        bne     :+
        inc     VWF_PAGE
        lda     z:zDMA1Dest             ; (bg1 screen a)
        bne     :+
        jsr     VwfBlankList
:       lda     VWF_T2
        sec
        sbc     VWF_T1
        bcs     :+
        lda     #0
:       jsr     VwfSendUpTo             ; with them
        lda     VWF_QHEAD
        cmp     VWF_QTAIL
        beq     @Empty
        lda     VWF_PAGE                ; (a page turned: until all is sent)
        bne     :+
        lda     VWF_SKIPPED             ; tilemaps waited last frame:
        beq     :+                      ; send them now anyway
        stz     VWF_SKIPPED
        bra     @Done
:       lda     VWF_T2                  ; more waiting: tilemaps next frame
        jsr     VwfSendUpTo
        lda     VWF_USED
        bne     :+
        jsr     VwfSendEntry            ; nothing fit: send one anyway
:       lda     VWF_MAPS
        sta     VWF_SKIP
        sta     VWF_SKIPPED             ; (kept if the queue empties now)
        lda     VWF_QHEAD
        cmp     VWF_QTAIL
        bne     @Done
        stz     VWF_QHEAD
        stz     VWF_QTAIL
        bra     @Done
@Empty: stz     VWF_QHEAD
        stz     VWF_QTAIL
        stz     VWF_SKIPPED
        stz     VWF_PAGE
@Done:  lda     VWF_SKIP                ; bits 2-3: tilemaps waiting for tiles
        asl
        asl
        ora     VWF_SKIP
        ora     VWF_ALTM
        plb
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ screen off (DisableInterrupts): send the queue, then write vram directly ]

        .a8
.proc VwfScreenOff_ext
        php
        phb
        rep     #$30
        .a16
        .i16
        phx
        pea     $7f7f
        plb
        plb
        stz     VWF_ALTDMA              ; a new screen
        lda     VWF_ON
        cmp     #VWF_ON_MAGIC
        bne     @Done
        sep     #$20
        .a8
        lda     #1
        sta     VWF_DIRECT
        rep     #$20
        .a16
        stz     VWF_USED
@Flush: lda     VWF_QHEAD
        cmp     VWF_QTAIL
        beq     @Empty
        jsr     VwfSendEntry
        bra     @Flush
@Empty: stz     VWF_QHEAD
        stz     VWF_QTAIL
@Done:  plx
        plb
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ menu graphics loaded (end of LoadFontGfx4bpp, screen off) ]

; empty pool, GBA glyph shapes for the 8x8 font too (numbers, letters drawn
; one by one); off for the name entry screens (their letter grids)

        .a8
.proc VwfReset_ext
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
        stz     VWF_ON
        lda     f:r0200
        and     #$00ff
        cmp     #MENU_TYPE::BUSHIDO_NAME
        beq     @Done                   ; no bg3 font loaded
        jsr     VwfPatchFont
        jsr     ButtonIconUpload        ; L/R icons (main_gba.asm)
        lda     f:r0200
        and     #$00ff
        cmp     #MENU_TYPE::NAME_CHANGE
        beq     @Done
        jsr     VwfClear
        stz     VWF_LIM
        stz     VWF_LC
        lda     #VWF_ON_MAGIC
        sta     VWF_ON
@Done:  ply
        plx
        plb
        plp
        rtl
.endproc

; [ name entry: draw the text at ++$e7 in the GBA font (screen off) ]

; the screen's letters and the name stay in the 8x8 font

        .a8
        .i16
.proc NameChangeMsg_ext
        php
        phb
        rep     #$20
        .a16
        pea     $7f7f
        plb
        plb
        jsr     VwfClear
        stz     VWF_LC
        lda     #1                      ; bg1 tiles $008-$07f only
        sta     VWF_LIM
        lda     #VWF_ON_MAGIC
        sta     VWF_ON
        sep     #$20
        .a8
        jsl     VwfDrawPos_ext
        rep     #$20
        .a16
        stz     VWF_ON
        stz     VWF_LIM
        plb
        plp
        rtl
.endproc

; [ forget the pool (its vram was used for something else) ]

        .a8
.proc VwfInvalidate_ext
        php
        phb
        rep     #$30
        .a16
        .i16
        phx
        pea     $7f7f
        plb
        plb
        lda     VWF_ON
        cmp     #VWF_ON_MAGIC
        bne     :+
        jsr     VwfClear
:       plx
        plb
        plp
        rtl
.endproc

; [ colosseum challenger screen (LoadColosseumGfx, screen off) ]

; its own vram layout: monster and background graphics over the bg1 slots and
; bg3 tiles $170-$17f, but its text is all bg3 (item, monster and character
; names, the message), and the bg3 font is at $6000 as in the other menus,
; so the bg3 slots 288-413 are free: an empty pool, on

        .a8
.proc VwfColosseum_ext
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
        jsr     VwfClear
        stz     VWF_LIM
        stz     VWF_LC
        lda     #VWF_ON_MAGIC
        sta     VWF_ON
        ply
        plx
        plb
        plp
        rtl
.endproc

; [ menu closed or a screen with its own graphics: off ]

        .a8
.proc VwfOff_ext
        php
        rep     #$20
        .a16
        lda     #0
        sta     f:$7f0000+VWF_ON
        plp
        rtl
.endproc

        .a16
.proc VwfClear
        ldx     #0
:       stz     VWF_OWN,x
        inx
        inx
        cpx     #VWF_SLOTS * 2
        bne     :-
        stz     VWF_ROVER
        lda     #VWF_A_END
        sta     VWF_ROVER+2
        lda     #VWF_B_END
        sta     VWF_ROVER+4
        lda     #VWF_C_END
        sta     VWF_ROVER+6
        stz     VWF_QHEAD
        stz     VWF_QTAIL
        stz     VWF_COLS
        stz     VWF_BEST
        stz     VWF_LCAP
        stz     VWF_DRES
        stz     VWF_RETRY
        stz     VWF_LISTDRAW
        stz     VWF_PAGE
        stz     VWF_NF_RB
        stz     VWF_NF_RB+2
        stz     VWF_NF_RB+4
        stz     VWF_NF_RB+6
        sep     #$20
        .a8
        lda     #1
        sta     VWF_DIRECT
        rep     #$20
        .a16
        rts
.endproc

; ------------------------------------------------------------------------------

; [ GBA glyph shapes in the 8x8 font (bg1 and bg3), centered in the cell ]

        .a16
.proc VwfPatchFont
        sep     #$20
        .a8
        lda     #$80
        sta     f:hVMAINC
        rep     #$20
        .a16
        lda     #$0080
        sta     VWF_I
@Char:  lda     VWF_I
        jsr     VwfGlyphOfs
        tax
        lda     f:VwfFont,x
        and     #$00ff
        beq     @Next
        dec                             ; drawn columns
        eor     #$ffff
        sec
        adc     #8                      ; 8 - columns
        lsr
        sta     VWF_SH
        ldy     #0
@Row:   lda     f:VwfFont+1,x
        and     #$00ff
        phx
        ldx     VWF_SH
        beq     :++
:       lsr
        dex
        bne     :-
:       plx
        sep     #$20
        .a8
        sta     VWF_GLY,y
        rep     #$20
        .a16
        inx
        iny
        cpy     #16
        bne     @Row
        lda     VWF_I                   ; bg1: $5000 + char * 16
        asl
        asl
        asl
        asl
        clc
        adc     #$5000
        jsr     @Put
        lda     VWF_I                   ; bg3: $6000 + char * 8
        asl
        asl
        asl
        clc
        adc     #$6000
        jsr     @Put
@Next:  inc     VWF_I
        lda     VWF_I
        cmp     #$00ff
        bne     @Char
        rts

@Put:   sta     f:hVMADDL
        ldy     #0
:       lda     VWF_GLY,y
        sta     f:hVMDATAL
        iny
        iny
        cpy     #16
        bne     :-
        rts
.endproc

; ------------------------------------------------------------------------------

; GBA menu font for the SNES menu codes $80-$ff: width, 8 rows x 2 planes
VwfFont:
        .incbin "assets/data/vwf/menu_font.bin"

; full GBA names of the names shortened for the SNES fields: 64 bucket heads
; (by fingerprint), then entries: next, fingerprint, short length, short,
; full length, full width (pixels), full
VwfLong:
        .incbin "assets/data/vwf/long_names.bin"

        .a8
        .i16

; ------------------------------------------------------------------------------
