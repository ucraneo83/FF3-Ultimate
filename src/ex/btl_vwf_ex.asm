; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: ex/btl_vwf_ex.asm                                                    |
; |                                                                            |
; | description: battle menu text drawn proportionally in the GBA menu font    |
; +----------------------------------------------------------------------------+

; Every battle menu letter goes through DrawMenuKana (btlgfx/menu.asm), which
; writes the letter's code into a bg3 tilemap buffer (8x8 font, vram $5800).
; BtlVwfLetter_ext writes it as before and records the cell; at the end of
; DrawMenuText, BtlVwfFlush_ext cuts the recorded letters into pieces (letters
; of one colour in a row, single spaces inside; digits, symbols without a GBA
; glyph and double spaces end a piece, so numbers stay on the 8x8 grid), draws
; each piece of two or more letters in the GBA menu font into a run of pool
; tiles and writes the run's tile codes into the piece's cells (the cells past
; the run get the blank $ff).
; Pool: bg3 tiles $101-$17f (font codes $01-$7f, blank in the English font),
; a copy of them in bank $7f (BV_SHADOW). A tile belongs to the cell it was
; drawn for (BV_OWN); once that cell shows another code the tile may be taken.
; A piece drawn again at the same cell with the same text (BV_FP) reuses its
; run, so text redrawn every frame sends nothing.
; The battle nmi sends the tiles drawn since the last frame before the
; tilemaps (BtlVwfNmi_ext), except while a battle dialogue uses vram $5800;
; when the dialogue closes and the font is reloaded, the whole pool is sent
; again (BtlVwfReload_ext).
; Glyphs: assets/data/vwf/menu_font.bin (tools/gba_menu_font.py, from the
; user's GBA ROM, untracked).

.a8
.i16

BV_SHADOW       = $9000                 ; bank $7f: tile c at $9000 + c * 16
BV_OWN          = $9800                 ; per tile: its cell ($7e address), 0 = free
BV_RUN          = $9900                 ; per tile: first tile of a run: its tiles
BV_FP           = $9a00                 ; per tile: first tile of a run: fingerprint
BV_REC          = $9b00                 ; letters since the last flush, 6 bytes each:
                                        ; cell, letter, previous letter, flags
BV_REC_MAX      = 40
BV_PIECE        = $9c00                 ; pieces, 12 bytes each: first record,
                                        ; characters, tiles (0 = done), fingerprint,
                                        ; pen start (pixels from the first cell)
BV_PIECE_MAX    = 24
BV_PSIZE        = 12
BV_RECN         = $9e00                 ; records * 6
BV_DLO          = $9e02                 ; tiles BV_DLO to BV_DHI - 1 wait for the nmi
BV_DHI          = $9e04
BV_NEXT         = $9e06                 ; next tile to try
BV_NP           = $9e08                 ; pieces * BV_PSIZE
BV_K            = $9e0a
BV_T0           = $9e0c                 ; first tile of the run
BV_A            = $9e0e                 ; first cell of the piece
BV_N            = $9e10                 ; tiles
BV_F            = $9e12                 ; fingerprint
BV_C            = $9e14                 ; characters (cells)
BV_PEN          = $9e16
BV_I            = $9e18                 ; first record of the piece
BV_J            = $9e1a
BV_W            = $9e1c                 ; width of the character
BV_LAST         = $9e1e                 ; last letter's record
BV_LPEN         = $9e20                 ; pen after the last letter
BV_LF           = $9e22                 ; fingerprint at the last letter
BV_CNT          = $9e24
BV_SP           = $9e26                 ; last character was a space
BV_TMP          = $9e28
BV_V            = $9e2a                 ; glyph byte, shifted
BV_SH           = $9e2c
BV_CTR          = $9e2e
BV_DST          = $9e30
BV_SPILL        = $9e32                 ; 0: the next tile is in the run
BV_STEPS        = $9e34
BV_X0           = $9e36                 ; pen start (pixels from the first cell)
BV_SKIP         = $9e38                 ; cells before the run (blank)
BV_A0           = $9e3a                 ; cell of the run's first tile
BV_DIG          = $9e3c                 ; piece of digits
BV_LW           = $9e3e                 ; width of the last character

BV_TILES        = 128                   ; codes 1-127
BV_VRAM         = $5800                 ; bg3 tile $100
BV_NMI_MAX      = 64                    ; tiles per vblank
BV_DLG_FLAG     = $7e64d5               ; battle dialogue open (w7e64d5)

; ------------------------------------------------------------------------------

; [ write a menu letter (from btlgfx/menu.asm DrawMenuKana) ]

; a = letter, y = buffer offset, ($4c) = letter row, ($4a) = row above,
; $4e = tile flags; out: as DrawMenuKana (y += 2, a = flags)

.proc BtlVwfLetter_ext
        .a8
        .i16
        phx
        pha
        rep     #$20
        .a16
        lda     f:$7f0000+BV_RECN
        cmp     #BV_REC_MAX * 6
        bcs     @Skip
        tax
        tya
        clc
        adc     z:$4c
        sta     f:$7f0000+BV_REC,x      ; cell
        sep     #$20
        .a8
        lda     1,s
        sta     f:$7f0000+BV_REC+2,x    ; letter
        lda     ($4c),y
        sta     f:$7f0000+BV_REC+3,x    ; what the cell showed
        lda     z:$4e
        sta     f:$7f0000+BV_REC+4,x    ; flags
        rep     #$20
        .a16
        txa
        clc
        adc     #6
        sta     f:$7f0000+BV_RECN
@Skip:  sep     #$20
        .a8
        pla
        sta     ($4c),y
        lda     #$ff
        sta     ($4a),y
        iny
        lda     z:$4e
        sta     ($4c),y
        sta     ($4a),y
        iny
        plx
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ draw the recorded letters proportionally (end of DrawMenuText) ]

.proc BtlVwfFlush_ext
        php
        phb
        rep     #$30
        .a16
        .i16
        pha
        phx
        phy
        pea     $7f7f
        plb
        plb
        lda     BV_RECN
        beq     @Done
        jsr     BtlVwfPieces
        jsr     BtlVwfHits
        jsr     BtlVwfNew
        stz     BV_RECN
@Done:  ply
        plx
        pla
        plb
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ character class ]

; x = record; out: a = 0 letter of the GBA font, 1 space, 2 other (symbols
; without a GBA glyph, a cell drawn over since), 3 digit; BV_W = width; x kept

        .a16
.proc BtlVwfClass
        phx
        lda     BV_REC+2,x
        and     #$00ff
        sta     BV_TMP
        lda     BV_REC,x
        tax
        lda     f:$7e0000,x
        and     #$00ff
        plx
        cmp     BV_TMP
        bne     @Other                  ; drawn over since
        cmp     #$0080
        bcc     @Other
        phx
        jsr     BtlVwfGlyph
        tax
        lda     f:BtlVwfFont,x
        plx
        and     #$00ff
        beq     @Other
        sta     BV_W
        lda     BV_TMP
        cmp     #$00ff
        beq     @Space
        cmp     #$00b4
        bcc     :+
        cmp     #$00be
        bcc     @Digit
:       lda     #0
        rts
@Space: lda     #1
        rts
@Other: lda     #2
        rts
@Digit: lda     #3
        rts
.endproc

; ------------------------------------------------------------------------------

; [ glyph offset ]

; a = code ($80-$ff); out: a = offset in BtlVwfFont (17 bytes each)

        .a16
.proc BtlVwfGlyph
        sec
        sbc     #$0080
        sta     BV_CTR
        asl
        asl
        asl
        asl
        clc
        adc     BV_CTR
        rts
.endproc

; ------------------------------------------------------------------------------

; [ cut the records into pieces ]

; a piece is either letters of the GBA font with single spaces inside, drawn
; from its first cell, or digits only, right-aligned: the last digit where the
; 8x8 font draws it (centered in its cell), so numbers keep their columns

        .a16
.proc BtlVwfPieces
        stz     BV_NP
        ldx     #0
@Find:  cpx     BV_RECN
        bcc     :+
        rts
:       jsr     BtlVwfClass
        cmp     #0
        beq     @Start
        cmp     #3
        beq     @Start
@Skip:  txa
        clc
        adc     #6
        tax
        bra     @Find
@Start: sta     BV_DIG
        stx     BV_I
        stx     BV_LAST
        lda     BV_REC+2,x
        and     #$00ff
        sta     BV_F
        sta     BV_LF
        lda     BV_W
        sta     BV_PEN
        sta     BV_LPEN
        sta     BV_LW
        lda     #1
        sta     BV_CNT
        sta     BV_C
        stz     BV_SP
@Ext:   txa
        clc
        adc     #6
        cmp     BV_RECN
        bcs     @End
        tay
        lda     BV_REC,x                ; next cell, same flags
        inc
        inc
        cmp     BV_REC,y
        bne     @End
        lda     BV_REC+4,x
        eor     BV_REC+4,y
        and     #$00ff
        bne     @End
        tyx
        jsr     BtlVwfClass
        ldy     BV_DIG
        bne     @InDig
        cmp     #1
        bcc     @Letter
        bne     @End
        lda     BV_SP                   ; double space: end
        bne     @End
        inc     BV_SP
        bra     @Add
@InDig: cmp     #3                      ; digits: digits only
        bne     @End
@Letter:
        stz     BV_SP
@Add:   lda     BV_PEN
        clc
        adc     BV_W
        sta     BV_PEN
        lda     BV_REC+2,x
        and     #$00ff
        sta     BV_TMP
        lda     BV_F
        asl
        adc     BV_TMP
        sta     BV_F
        inc     BV_CNT
        lda     BV_SP
        beq     :+
        jmp     @Ext
:       stx     BV_LAST
        lda     BV_PEN
        sta     BV_LPEN
        lda     BV_W
        sta     BV_LW
        lda     BV_F
        sta     BV_LF
        lda     BV_CNT
        sta     BV_C
        jmp     @Ext
@End:   lda     BV_C                    ; one character: the 8x8 font
        cmp     #2
        bcs     :+
        jmp     @Next
:
        stz     BV_X0
        lda     BV_DIG
        beq     @Fit
        lda     #9                      ; x0 = 8 * (c - 1) + (9 - w) / 2 - (pen - w)
        sec
        sbc     BV_LW
        lsr
        clc
        adc     BV_LW
        sec
        sbc     BV_LPEN
        sta     BV_X0
        lda     BV_C
        dec
        asl
        asl
        asl
        clc
        adc     BV_X0
        bmi     @Next
        sta     BV_X0
@Fit:   lda     BV_X0
        clc
        adc     BV_LPEN
        adc     #7
        lsr
        lsr
        lsr
        cmp     BV_C
        beq     :+
        bcs     @Next                   ; wider than its cells
:       sta     BV_N
        lda     BV_X0
        lsr
        lsr
        lsr
        sta     BV_TMP
        lda     BV_N
        sec
        sbc     BV_TMP
        sta     BV_N                    ; tiles
        ldy     BV_NP
        cpy     #BV_PIECE_MAX * BV_PSIZE
        bcs     @Next
        lda     BV_I
        sta     BV_PIECE,y
        lda     BV_C
        sta     BV_PIECE+2,y
        lda     BV_N
        sta     BV_PIECE+4,y
        lda     BV_LF
        sta     BV_PIECE+6,y
        lda     BV_X0
        sta     BV_PIECE+8,y
        tya
        clc
        adc     #BV_PSIZE
        sta     BV_NP
@Next:  ldx     BV_LAST
        jmp     @Skip
.endproc

; ------------------------------------------------------------------------------

; [ load piece x ]

        .a16
.proc BtlVwfLoadPiece
        lda     BV_PIECE,x
        sta     BV_I
        tay
        lda     BV_REC,y
        sta     BV_A
        lda     BV_PIECE+2,x
        sta     BV_C
        lda     BV_PIECE+4,x
        sta     BV_N
        lda     BV_PIECE+6,x
        sta     BV_F
        lda     BV_PIECE+8,x
        sta     BV_X0
        lsr
        lsr
        lsr
        sta     BV_SKIP
        asl
        clc
        adc     BV_A
        sta     BV_A0
        rts
.endproc

; ------------------------------------------------------------------------------

; [ pieces drawn before at the same cells: reuse their runs ]

        .a16
.proc BtlVwfHits
        ldx     #0
@Loop:  cpx     BV_NP
        bcc     :+
        rts
:       stx     BV_K
        jsr     BtlVwfLoadPiece
        lda     BV_SKIP                 ; the code the run's first cell showed
        asl
        clc
        adc     BV_SKIP
        asl
        clc
        adc     BV_I
        tay
        lda     BV_REC+3,y
        and     #$00ff
        beq     @Scan
        cmp     #BV_TILES
        bcs     @Scan
        sta     BV_T0
        jsr     BtlVwfCheck
        bcc     @Hit
@Scan:  lda     #1
        sta     BV_T0
@Try:   asl
        tax
        lda     BV_RUN,x
        cmp     BV_N
        bne     :+
        jsr     BtlVwfCheck
        bcc     @Hit
:       inc     BV_T0
        lda     BV_T0
        cmp     #BV_TILES
        bcc     @Try
        bra     @Next
@Hit:   jsr     BtlVwfWrite
        ldx     BV_K
        stz     BV_PIECE+4,x
@Next:  lda     BV_K
        clc
        adc     #BV_PSIZE
        tax
        bra     @Loop
.endproc

; ------------------------------------------------------------------------------

; [ is BV_T0 the run of this piece? ]

; out: carry clear = yes

        .a16
.proc BtlVwfCheck
        lda     BV_T0
        clc
        adc     BV_N
        cmp     #BV_TILES + 1
        bcs     @No
        lda     BV_T0
        asl
        tax
        lda     BV_RUN,x
        cmp     BV_N
        bne     @No
        lda     BV_FP,x
        cmp     BV_F
        bne     @No
        ldy     BV_N
        lda     BV_A0
@Own:   cmp     BV_OWN,x
        bne     @No
        inc
        inc
        inx
        inx
        dey
        bne     @Own
        clc
        rts
@No:    sec
        rts
.endproc

; ------------------------------------------------------------------------------

; [ new pieces: draw them into free tiles ]

        .a16
.proc BtlVwfNew
        ldx     #0
@Loop:  cpx     BV_NP
        bcc     :+
        rts
:       stx     BV_K
        lda     BV_PIECE+4,x
        beq     @Next
        jsr     BtlVwfLoadPiece
        jsr     BtlVwfAlloc
        bcs     @Next                   ; no room: the 8x8 font
        jsr     BtlVwfRender
        lda     BV_T0                   ; for the nmi
        cmp     BV_DLO
        bcs     :+
        sta     BV_DLO
:       lda     BV_T0
        clc
        adc     BV_N
        cmp     BV_DHI
        bcc     :+
        sta     BV_DHI
:       jsr     BtlVwfWrite
@Next:  lda     BV_K
        clc
        adc     #BV_PSIZE
        tax
        bra     @Loop
.endproc

; ------------------------------------------------------------------------------

; [ find BV_N free tiles in a row ]

; out: carry clear = BV_T0, the tiles now belong to the piece's cells

        .a16
.proc BtlVwfAlloc
        stz     BV_CNT
        lda     BV_NEXT
        sta     BV_J
        lda     #BV_TILES
        clc
        adc     BV_N
        sta     BV_STEPS
@Loop:  lda     BV_J
        cmp     #BV_TILES
        bcc     :+
        lda     #1                      ; wrap: tiles in a row start again
        sta     BV_J
        stz     BV_CNT
:       lda     BV_J
        asl
        tax
        lda     BV_OWN,x
        beq     @Free
        tax
        lda     f:$7e0000,x             ; its cell shows another code: free
        and     #$00ff
        cmp     BV_J
        bne     @Free
        stz     BV_CNT
        bra     @Step
@Free:  inc     BV_CNT
        lda     BV_CNT
        cmp     BV_N
        beq     @Got
@Step:  inc     BV_J
        dec     BV_STEPS
        bne     @Loop
        sec
        rts
@Got:   lda     BV_J
        inc
        sta     BV_NEXT
        sec
        sbc     BV_N
        sta     BV_T0
        asl
        tax
        ldy     BV_N
        lda     BV_A0
@Own:   sta     BV_OWN,x
        stz     BV_RUN,x
        inc
        inc
        inx
        inx
        dey
        bne     @Own
        lda     BV_T0
        asl
        tax
        lda     BV_N
        sta     BV_RUN,x
        lda     BV_F
        sta     BV_FP,x
        clc
        rts
.endproc

; ------------------------------------------------------------------------------

; [ draw the piece into tiles BV_T0 to BV_T0 + BV_N - 1 ]

        .a16
.proc BtlVwfRender
        lda     BV_T0
        asl
        asl
        asl
        asl
        clc
        adc     #BV_SHADOW
        sta     BV_DST
        tax
        lda     BV_N
        asl
        asl
        asl
        tay
:       stz     a:0,x
        inx
        inx
        dey
        bne     :-
        lda     BV_X0                   ; pen in the run's first tile
        and     #7
        sta     BV_PEN
        lda     BV_C
        sta     BV_CNT
        ldx     BV_I
@Char:  phx
        lda     BV_REC+2,x
        and     #$00ff
        jsr     BtlVwfGlyph
        tax
        lda     f:BtlVwfFont,x
        and     #$00ff
        sta     BV_W
        lda     BV_PEN
        and     #7
        sta     BV_SH
        lda     BV_PEN
        lsr
        lsr
        lsr
        sta     BV_TMP
        inc
        cmp     BV_N                    ; carry clear: the next tile is in the run
        lda     #0
        rol
        sta     BV_SPILL
        lda     BV_TMP                  ; tile under the pen
        asl
        asl
        asl
        asl
        clc
        adc     BV_DST
        sta     BV_TMP
        ldy     #0
@Byte:  lda     f:BtlVwfFont+1,x
        and     #$00ff
        beq     @NextB
        xba
        sta     BV_V
        lda     BV_SH
        beq     :++
        sta     BV_CTR
:       lsr     BV_V
        dec     BV_CTR
        bne     :-
:       phx
        tya
        clc
        adc     BV_TMP
        tax
        sep     #$20
        .a8
        lda     BV_V+1
        ora     a:0,x
        sta     a:0,x
        lda     BV_SPILL                ; the part past the tile
        bne     :+
        lda     BV_V
        beq     :+
        ora     a:16,x
        sta     a:16,x
:       rep     #$20
        .a16
        plx
@NextB: inx
        iny
        cpy     #16
        bne     @Byte
        lda     BV_PEN
        clc
        adc     BV_W
        sta     BV_PEN
        plx
        txa
        clc
        adc     #6
        tax
        dec     BV_CNT
        beq     :+
        jmp     @Char
:       rts
.endproc

; ------------------------------------------------------------------------------

; [ write the run's codes into the piece's cells, blanks around it ]

        .a16
.proc BtlVwfWrite
        lda     BV_SKIP
        clc
        adc     BV_N
        sta     BV_CTR                  ; cells before the run's end
        lda     BV_T0
        sec
        sbc     BV_SKIP
        sta     BV_J                    ; code of cell 0
        ldx     BV_A
        ldy     #0
@Loop:  sep     #$20
        .a8
        cpy     BV_SKIP
        bcc     @Blank
        cpy     BV_CTR
        bcs     @Blank
        tya
        clc
        adc     BV_J
        bra     @Put
@Blank: lda     #$ff
@Put:   sta     f:$7e0000,x
        rep     #$20
        .a16
        inx
        inx
        iny
        cpy     BV_C
        bne     @Loop
        rts
.endproc

; ------------------------------------------------------------------------------

; [ send drawn tiles to vram (battle nmi, before the tilemaps) ]

.proc BtlVwfNmi_ext
        php
        sep     #$20
        .a8
        lda     f:BV_DLG_FLAG           ; dialogue in vram $5800: wait
        bne     @Done
        rep     #$30
        .a16
        .i16
        lda     f:$7f0000+BV_DLO
        cmp     f:$7f0000+BV_DHI
        bcs     @Done
        lda     f:$7f0000+BV_DHI
        sec
        sbc     f:$7f0000+BV_DLO
        cmp     #BV_NMI_MAX
        bcc     :+
        lda     #BV_NMI_MAX
:       pha                             ; tiles
        asl
        asl
        asl
        asl
        sta     f:hDMA7::SIZE
        lda     f:$7f0000+BV_DLO
        asl
        asl
        asl
        clc
        adc     #BV_VRAM
        sta     f:hVMADDL
        lda     f:$7f0000+BV_DLO
        asl
        asl
        asl
        asl
        clc
        adc     #BV_SHADOW
        sta     f:hDMA7::ADDR
        sep     #$20
        .a8
        lda     #$7f
        sta     f:hDMA7::ADDR_B
        lda     #$01
        sta     f:hDMA7::CTRL
        lda     #$18
        sta     f:hDMA7::HREG
        lda     #$80
        sta     f:hVMAINC
        sta     f:hMDMAEN
        rep     #$20
        .a16
        pla
        clc
        adc     f:$7f0000+BV_DLO
        cmp     f:$7f0000+BV_DHI
        bcc     :+
        lda     #0                      ; all sent
        sta     f:$7f0000+BV_DHI
        lda     #BV_TILES
:       sta     f:$7f0000+BV_DLO
@Done:  plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ battle start: empty pool (btlgfx/menu.asm LoadMenuGfx) ]

.proc BtlVwfInit_ext
        php
        phb
        rep     #$30
        .a16
        .i16
        pha
        phx
        pea     $7f7f
        plb
        plb
        ldx     #0
:       stz     BV_OWN,x
        stz     BV_RUN,x
        stz     BV_FP,x
        inx
        inx
        cpx     #BV_TILES * 2
        bne     :-
        stz     BV_RECN
        stz     BV_DHI
        lda     #BV_TILES
        sta     BV_DLO
        lda     #1
        sta     BV_NEXT
        plx
        pla
        plb
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ small font reloaded after a dialogue: send the whole pool again ]

.proc BtlVwfReload_ext
        php
        rep     #$20
        .a16
        lda     #1
        sta     f:$7f0000+BV_DLO
        lda     #BV_TILES
        sta     f:$7f0000+BV_DHI
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; GBA menu font for the SNES menu codes $80-$ff: width, then the 8x8 2bpp tile
; (tools/gba_menu_font.py, from the user's GBA ROM; untracked)
BtlVwfFont:
        .incbin "assets/data/vwf/menu_font.bin"

.a8
.i16
