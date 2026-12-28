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
; Lists (items, magic, lore, rages, tools...) are drawn a row at a time
; (DrawListText, letters through DrawListKana: BtlVwfListLetter_ext) into one
; two-row buffer (w7e5e4d) that the nmi sends to one of the list's vram rows
; (w7e7baa), so their tiles cannot belong to buffer cells: a list piece's
; tiles are keyed by its column ($8000 + cell offset in the buffer), wait as
; pending (BV_PEND) until the nmi sends the row, then belong to that vram row
; (BV_LROW) until the row is sent again with other text. A row drawn again
; before it was sent drops its pending tiles.
; Glyphs: assets/data/vwf/menu_font.bin (tools/gba_menu_font.py, from the
; user's GBA ROM, untracked).
; Names shortened for the SNES fields are drawn in full where the full GBA
; name fits in the piece's cells and the blank cells after it (BtlVwfLong; the
; field menus' table VwfLong, menu/vwf.asm).

.global VwfLong: far
.import SmallFontGfx

.a8
.i16

BV_SHADOW       = $9000                 ; bank $7f: tile c at $9000 + c * 16
BV_OWN          = $9800                 ; per tile: its cell ($7e address), 0 = free
BV_RUN          = $9900                 ; per tile: first tile of a run: its tiles
BV_FP           = $9a00                 ; per tile: first tile of a run: fingerprint
BV_REC          = $8d70                 ; letters since the last flush, 6 bytes each:
                                        ; cell, letter, previous letter, flags
BV_REC_MAX      = 54                    ; four monster names of 12 cells, and more
BV_PIECE        = $9c00                 ; pieces, 12 bytes each: first record,
                                        ; (+10: full name, BV_SRC)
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
BV_PEND         = $9d20                 ; per tile (byte): list tile waiting for the nmi
BV_LROW         = $9e40                 ; per tile: list tile: its vram row, 0 = none
BV_COMMIT       = $9f40                 ; vram row the nmi sent the list buffer to
BV_HASPEND      = $9f42                 ; list tiles pending
BV_LIST         = $9f44                 ; this piece is in the list buffer
BV_TMP2         = $9f46
BV_TL           = $9f48                 ; the run's tiles (bytes, 0 after the last)
BV_K2           = $9f6a
BV_GO           = $9f6c                 ; glyph offset
BV_RECM         = $8eb8                 ; main thread letters (as BV_REC), joined
BV_RECMN        = $9f78                 ; to BV_REC by its flush; * 6
BV_PLAIN        = $9f70                 ; byte: numbers and gauges only (no records)
BV_LINK         = $9f80                 ; per tile (byte): next tile of its run
BV_SRC          = $9f7a                 ; full name: its VwfLong offset, or 0
BV_LE           = $9f7c                 ; VwfLong entry
BV_LFP          = $9f7e                 ; fingerprint for VwfLong
BV_ROOM         = $9f6e                 ; cells free for a full name
BV_ICON         = $9da0                 ; 1: an icon before the name
BV_FI           = $9da2                 ; first record of the short name
BV_NMISTATE     = $7e0046               ; btlgfx zNMIState (0: main thread)
BV_LEND         = $9f72                 ; list window open: hidden texts lend tiles
BV_PASS         = $9f74                 ; alloc pass 2: lent tiles too
BV_SAVE         = $8000                 ; lent tile c: its graphics at $8000 + c * 16
BV_SMETA        = $8800                 ; lent tile c: own, run, fp, link at + c * 8
BV_LENT         = $8c00                 ; per tile (byte): saved, to give back
BV_DEFER        = $8c80                 ; records of texts that found no room
BV_DEFER_MAX    = 40                    ; while a list borrowed tiles
BV_DEFN         = $9f76                 ; deferred records * 6
BV_LEND_LO      = $5855                 ; cells of the texts a list window hides:
BV_LEND_HI      = $5ca5                 ; commands, monster names, names, hp
BV_MP_LO        = $5ca5                 ; cells of the mp texts (w7e5ca5, 4 x 28),
BV_MP_HI        = $5d15                 ; sent to bg1 as fixed tiles: not drawn

BV_TILES        = 128                   ; codes 1-127
BV_VRAM         = $5800                 ; bg3 tile $100
BV_NMI_MAX      = 64                    ; tiles per vblank
BV_DLG_FLAG     = $7e64d5               ; battle dialogue open (w7e64d5)
BV_ROWBUF       = $5e4d                 ; list row buffer (w7e5e4d), 2 rows
BV_ROWSIZE      = $80
BV_ROWKEY       = $8000                 ; list tiles: $8000 + cell offset
BV_TFR_ROW      = $7e7ba9               ; wEnableTfrMenuTextTiles
BV_TFR_VRAM     = $7e7baa               ; w7e7baa: the row's vram address

; ------------------------------------------------------------------------------

; [ write a menu letter (from btlgfx/menu.asm DrawMenuKana) ]

; a = letter, y = buffer offset, ($4c) = letter row, ($4a) = row above,
; $4e = tile flags; out: as DrawMenuKana (y += 2, a = flags)
; The HP and gauges, drawn again every frame (UpdateCharText), are always the
; 8x8 font: BV_PLAIN makes them skip the records, except over a cell that shows
; a pool tile (its owner must be told). Without this the battle was slower than
; on the SNES: heavy animations lost frames.

.proc BtlVwfLetter_ext
        .a8
        .i16
        pha
        lda     f:$7f0000+BV_PLAIN
        beq     @Text
        lda     z:<BV_NMISTATE          ; (the nmi's own texts: as usual)
        bne     @Text
        lda     ($4c),y
        bpl     @Text
        pla
        sta     ($4c),y
        lda     #$ff
        sta     ($4a),y
        iny
        lda     z:$4e
        sta     ($4c),y
        sta     ($4a),y
        iny
        rtl
@Text:  pla
        phx
        pha
        rep     #$20
        .a16
        tya                             ; mp texts stay 8x8: the nmi copies
        clc                             ; them to bg1 (font code + $54)
        adc     z:$4c
        cmp     #BV_MP_LO
        bcc     @Rec
        cmp     #BV_MP_HI
        bcs     @Rec
        bra     @Skip
@Rec:   lda     f:BV_NMISTATE           ; main thread: its own records
        and     #$00ff
        bne     :+
        lda     f:$7f0000+BV_RECMN
        cmp     #BV_REC_MAX * 6
        bcs     @Skip
        clc
        adc     #BV_RECM - BV_REC
        bra     :++
:       lda     f:$7f0000+BV_RECN
        cmp     #BV_REC_MAX * 6
        bcs     @Skip
:       tax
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
        cmp     #BV_RECM - BV_REC
        bcs     :+
        sta     f:$7f0000+BV_RECN
        bra     @Skip
:       sec
        sbc     #BV_RECM - BV_REC
        sta     f:$7f0000+BV_RECMN
@Skip:  lda     #0                      ; b = 0 for the callers (the record counters
        sep     #$20                    ; go past $ff: MenuTextCmd jumped off its table)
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

; [ write a list letter (from btlgfx/menu.asm DrawListKana) ]

; a = letter, b = tile flags, y = buffer offset, ($53) = letter row,
; ($51) = row above, $55 = its entry; out: as DrawListKana (y += 2)

.proc BtlVwfListLetter_ext
        .a8
        .i16
        cmp     #$80                    ; codes $00-$7f (kana left in some
        bcs     :+                      ; texts, blank in the English font)
        lda     #$ff                    ; are pool tiles here: a blank
:       phx
        rep     #$20
        .a16
        pha                             ; flags, letter
        lda     f:BV_NMISTATE           ; main thread: its own records
        and     #$00ff
        bne     :+
        lda     f:$7f0000+BV_RECMN
        cmp     #BV_REC_MAX * 6
        bcs     @Skip
        clc
        adc     #BV_RECM - BV_REC
        bra     :++
:       lda     f:$7f0000+BV_RECN
        cmp     #BV_REC_MAX * 6
        bcs     @Skip
:       tax
        tya
        clc
        adc     z:$53
        sta     f:$7f0000+BV_REC,x      ; cell
        sep     #$20
        .a8
        lda     1,s
        sta     f:$7f0000+BV_REC+2,x    ; letter
        lda     2,s
        sta     f:$7f0000+BV_REC+4,x    ; flags
        lda     ($53),y
        sta     f:$7f0000+BV_REC+3,x    ; what the cell showed
        rep     #$20
        .a16
        txa
        clc
        adc     #6
        cmp     #BV_RECM - BV_REC
        bcs     :+
        sta     f:$7f0000+BV_RECN
        bra     @Skip
:       sec
        sbc     #BV_RECM - BV_REC
        sta     f:$7f0000+BV_RECMN
@Skip:  pla
        sta     ($53),y
        lda     z:$55
        sta     ($51),y
        sep     #$20
        .a8
        iny
        iny
        plx
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ draw the recorded letters proportionally (end of DrawMenuText) ]

.proc BtlVwfFlush_ext
        lda     f:$7f0000+BV_PLAIN      ; numbers and gauges: nothing recorded
        beq     @Full                   ; and nothing waiting
        lda     f:BV_NMISTATE
        bne     @Zero
        rep     #$20
        .a16
        lda     f:$7f0000+BV_RECN
        ora     f:$7f0000+BV_RECMN
        ora     f:$7f0000+BV_DEFN
        ora     f:$7f0000+BV_COMMIT
        beq     :+
        lda     #0                      ; (callers expect b = 0)
        sep     #$20
        .a8
@Zero:  lda     #0
@Full:  php
        bra     @Draw
:       sep     #$20
        rtl
@Draw:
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
        lda     f:BV_NMISTATE           ; owner flag on the stack: an nmi (or a
        and     #$00ff                  ; nested flush) can't clear the main
        beq     @Own                    ; thread's, so zNMIState is always given back
        pea     0                       ; nmi or nested call: not the owner
        bra     @Nmi
@Own:   pea     1                       ; main thread: the battle nmi waits
        sep     #$20
        .a8
        lda     #1
        sta     f:BV_NMISTATE
        rep     #$20
        .a16
        ldx     #0                      ; its letters join the batch
        ldy     BV_RECN
@MLoop: cpx     BV_RECMN
        bcs     @MEnd
        cpy     #BV_REC_MAX * 6
        bcs     @MEnd
        lda     BV_RECM,x
        sta     BV_REC,y
        lda     BV_RECM+2,x
        sta     BV_REC+2,y
        lda     BV_RECM+4,x
        sta     BV_REC+4,y
        txa
        clc
        adc     #6
        tax
        tya
        clc
        adc     #6
        tay
        bra     @MLoop
@MEnd:  sty     BV_RECN
        stz     BV_RECMN
@Nmi:   lda     BV_DEFN                 ; tiles given back: deferred texts
        beq     @NoDef
        lda     BV_LEND
        bne     @NoDef
        ldx     #0
        ldy     BV_RECN
@DLoop: cpx     BV_DEFN
        bcs     @DEnd
        cpy     #BV_REC_MAX * 6
        bcs     @DEnd
        lda     BV_DEFER,x
        sta     BV_REC,y
        lda     BV_DEFER+2,x
        sta     BV_REC+2,y
        lda     BV_DEFER+4,x
        sta     BV_REC+4,y
        txa
        clc
        adc     #6
        tax
        tya
        clc
        adc     #6
        tay
        bra     @DLoop
@DEnd:  sty     BV_RECN
        stz     BV_DEFN
@NoDef: lda     BV_COMMIT               ; the nmi sent the list buffer
        beq     :+
        jsr     BtlVwfCommit
:       lda     BV_RECN
        beq     @Done
        lda     BV_HASPEND              ; list row drawn again, not sent:
        beq     :+                      ; its pending tiles are free
        lda     BV_REC
        sec
        sbc     #BV_ROWBUF
        cmp     #BV_ROWSIZE
        bcs     :+
        jsr     BtlVwfClrPend
:       jsr     BtlVwfPieces
        jsr     BtlVwfHits
        jsr     BtlVwfNew
        stz     BV_RECN
@Done:  pla                             ; owner flag
        beq     :+
        sep     #$20
        .a8
        lda     #0
        sta     f:BV_NMISTATE           ; battle nmi runs again
        rep     #$20
        .a16
:       ply
        plx
        pla
        plb
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ list buffer sent to vram row BV_COMMIT: pending tiles belong to it, its
;   old tiles are free ]

        .a16
.proc BtlVwfCommit
        ldx     #2
        ldy     #1
@Loop:  lda     BV_OWN,x
        cmp     #BV_ROWKEY
        bcc     @Next
        cmp     #BV_ROWKEY + BV_ROWSIZE
        bcs     @Next
        lda     BV_PEND,y
        and     #$00ff
        beq     @Old
        lda     BV_COMMIT
        sta     BV_LROW,x
        bra     @Next
@Old:   lda     BV_LROW,x
        cmp     BV_COMMIT
        bne     @Next
        stz     BV_LROW,x
@Next:  inx
        inx
        iny
        cpy     #BV_TILES
        bne     @Loop
        stz     BV_COMMIT
; fallthrough
.endproc

; [ no list tiles pending ]

        .a16
.proc BtlVwfClrPend
        ldx     #0
:       stz     BV_PEND,x
        inx
        inx
        cpx     #BV_TILES
        bne     :-
        stz     BV_HASPEND
        rts
.endproc

; ------------------------------------------------------------------------------

; [ list piece: its tiles wait for the nmi ]

        .a16
.proc BtlVwfMarkPend
        lda     BV_LIST
        beq     @Done
        ldy     #0
:       lda     BV_TL,y
        and     #$00ff
        tax
        sep     #$20
        .a8
        lda     #1
        sta     BV_PEND,x
        rep     #$20
        .a16
        iny
        cpy     BV_N
        bne     :-
        sta     BV_HASPEND
@Done:  rts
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
        cmp     #$00fe                  ; the space inside item names
        beq     @Space
        cmp     #$00ff
        beq     @Space
        cmp     #$00c1                  ; a colon stays on its column (lists)
        beq     @Other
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

; [ digits that start a piece ]

; x = record of a digit; out: carry clear = the digits run into a letter
; ("1000Needls": a name, BV_W = the first digit's width again), set = a
; number on its own (HP, MP, item counts: the bold GBA digits of the 8x8
; font); x kept

.ifdef GBA_BTL_DIGITS
        .a16
.proc BtlVwfDigitStart
        phx
@Next:  txa
        clc
        adc     #6
        cmp     BV_RECN
        bcs     @Bold
        tay
        lda     BV_REC,x                ; the next cell, same colour
        inc
        inc
        cmp     BV_REC,y
        bne     @Bold
        lda     BV_REC+4,x
        eor     BV_REC+4,y
        and     #$00ff
        bne     @Bold
        tyx
        jsr     BtlVwfClass
        cmp     #3
        beq     @Next
        cmp     #0
        bne     @Bold
        plx
        jsr     BtlVwfClass
        clc
        rts
@Bold:  plx
        sec
        rts
.endproc

; ------------------------------------------------------------------------------

; [ bold GBA battle digits ]

; The battle's 8x8 font (bg3, vram $5800) gets the GBA battle digits in place
; of codes $b4-$bd: at battle start (screen off, BtlDigitsNow), after a
; battle dialogue reloads the font (BtlVwfReload_ext), and in the bg1 copies
; for the MP box (BtlFontTileSrc_ext). Numbers on their own are no longer
; drawn proportionally (BtlVwfDigitStart), so they show these tiles.

BTL_DIGITS_SIZE = 10 * 16               ; digits 0-9, 2bpp
BTL_DIGITS_VRAM = $5800 + $b4 * 8       ; font codes $b4-$bd

.proc BtlDigitsNow
        php
        phb
        sep     #$20
        rep     #$10
        .a8
        .i16
        lda     #0
        pha
        plb
        ldx     #BTL_DIGITS_VRAM
        stx     $2116
        ldx     #.loword(BtlDigitGfx)
        stx     $4372
        lda     #^BtlDigitGfx
        sta     $4374
        lda     #$01
        sta     $4370
        lda     #$18
        sta     $4371
        ldx     #BTL_DIGITS_SIZE
        stx     $4375
        lda     #$80
        sta     $420b
        plb
        plp
        rts
.endproc

; a = font code (a8, b = 0); out: x = its 2bpp tile (the bold digits for
; $b4-$bd, the bold M, H, P for $01-$03), a = bank, $36 = $0010 (bg1 text
; tiles, battle init)

        .a8
.proc BtlFontTileSrc_ext
        cmp     #$04
        bcs     :+
        adc     #10-1                   ; carry clear: tiles 10-12
        bra     @Bold
:       cmp     #$b4
        bcc     @Font
        cmp     #$be
        bcs     @Font
        sbc     #$b4-1                  ; carry clear
@Bold:  rep     #$21
        .a16
        asl4
        adc     #.loword(BtlDigitGfx)
        tax
        lda     #$0010
        sta     $36
        sep     #$20
        .a8
        lda     #^BtlDigitGfx
        rtl
@Font:  rep     #$21
        .a16
        asl4
        adc     #.loword(SmallFontGfx)
        tax
        lda     #$0010
        sta     $36
        sep     #$20
        .a8
        lda     #^SmallFontGfx
        rtl
.endproc
.endif

; ------------------------------------------------------------------------------

; [ glyph offset ]

; a = code ($80-$ff); out: a = offset in BtlVwfFont (17 bytes each)

        .a16
.proc BtlVwfGlyph
        cmp     #$00fe                  ; the space inside item names: a space
        bne     :+
        lda     #$00ff
:       sec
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

BV_FP_NUMBER    = $b7a5                 ; the fingerprint of the word 'Number'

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
.ifdef GBA_BTL_DIGITS
        bne     @Skip
        jsr     BtlVwfDigitStart        ; digits before a letter: a name
        bcs     @Skip                   ; ("1000Needls"); else a number: the
        lda     #0                      ; bold 8x8 GBA digits, no piece
        bra     @Start
.else
        beq     @Start
.endif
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
        jcs     @End
        tay
        lda     BV_REC,x                ; next cell, same flags
        inc
        inc
        cmp     BV_REC,y
        jne     @End
        lda     BV_REC+4,x
        eor     BV_REC+4,y
        and     #$00ff
        jne     @End
        tyx
        jsr     BtlVwfClass
        ldy     BV_DIG
        bne     @InDig
.ifdef GBA_BTL_DIGITS
        cmp     #3                      ; a digit right after a letter: part
        bne     :+                      ; of the name ("L.5 Doom")
        ldy     BV_SP
        beq     @Letter
        ldy     BV_LF                   ; and after 'Number ': Number 024 and
        cpy     #BV_FP_NUMBER           ; Number 128 are names, not a count
        beq     @Letter
        jmp     @End
:
.endif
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
        lda     BV_F                    ; fingerprint * 33 + character
        asl
        asl
        asl
        asl
        asl
        clc
        adc     BV_F
        clc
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
        stz     BV_SRC
        lda     BV_DIG
        bne     :+
        jsr     BtlVwfLong              ; a shortened name: the full one?
        bra     @Fit
:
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
        lda     BV_SRC
        sta     BV_PIECE+10,y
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
        lda     BV_PIECE+10,x
        sta     BV_SRC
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
        stz     BV_LIST
        sec                             ; list buffer: key by column
        sbc     #BV_ROWBUF
        cmp     #BV_ROWSIZE
        bcs     :+
        ora     #BV_ROWKEY
        sta     BV_A0
        inc     BV_LIST
:       rts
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
@Hit:   jsr     BtlVwfMarkPend
        jsr     BtlVwfWrite
        ldx     BV_K
        stz     BV_PIECE+4,x
@Next:  lda     BV_K
        clc
        adc     #BV_PSIZE
        tax
        bra     @Loop
.endproc

; ------------------------------------------------------------------------------

; [ is the run starting at BV_T0 this piece's? ]

; out: carry clear = yes, its tiles in BV_TL

        .a16
.proc BtlVwfCheck
        lda     BV_T0
        asl
        tax
        lda     BV_RUN,x
        cmp     BV_N
        bne     @No
        lda     BV_FP,x
        cmp     BV_F
        bne     @No
        lda     BV_A0
        sta     BV_V
        ldy     #0
        lda     BV_T0
@Walk:  sta     BV_TMP
        beq     @No                     ; the run ends too soon
        cmp     #BV_TILES
        bcs     @No
        sep     #$20
        .a8
        sta     BV_TL,y
        rep     #$20
        .a16
        asl
        tax
        lda     BV_OWN,x
        cmp     BV_V
        bne     @No
        inc
        inc
        sta     BV_V
        ldx     BV_TMP
        lda     BV_LINK,x
        and     #$00ff
        iny
        cpy     BV_N
        bne     @Walk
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
        lda     BV_LEND                 ; list window open: a text it hides
        beq     @Try                    ; waits, the list keeps the tiles
        lda     BV_LIST
        bne     @Try
        lda     BV_A
        cmp     #BV_LEND_LO
        bcc     @Try
        cmp     #BV_LEND_HI
        bcs     @Try
        jsr     BtlVwfDefer
        bra     @Next
@Try:   jsr     BtlVwfAlloc
        bcc     :+
        jsr     BtlVwfDefer             ; no room: the 8x8 font for now
        bra     @Next
:
        jsr     BtlVwfMarkPend
        jsr     BtlVwfRender
        ldy     #0                      ; for the nmi
@Dirty: lda     BV_TL,y
        and     #$00ff
        cmp     BV_DLO
        bcs     :+
        sta     BV_DLO
:       inc
        cmp     BV_DHI
        bcc     :+
        sta     BV_DHI
:       iny
        cpy     BV_N
        bne     @Dirty
        jsr     BtlVwfWrite
@Next:  lda     BV_K
        clc
        adc     #BV_PSIZE
        tax
        bra     @Loop
.endproc

; ------------------------------------------------------------------------------

; [ a text found no room (or waits for a list window): draw it again later ]

; retried by the next flush with no list window open; records whose cell
; shows something else by then are dropped

        .a16
.proc BtlVwfDefer
        lda     BV_LIST
        bne     @Done
        lda     BV_C
        sta     BV_CTR
        ldx     BV_I
@Loop:  ldy     #0                      ; the same cell again: replace it
@Find:  cpy     BV_DEFN
        bcs     @New
        lda     BV_DEFER,y
        cmp     BV_REC,x
        beq     @Put
        tya
        clc
        adc     #6
        tay
        bra     @Find
@New:   cpy     #BV_DEFER_MAX * 6
        bcs     @Done
        tya
        clc
        adc     #6
        sta     BV_DEFN
@Put:   lda     BV_REC,x
        sta     BV_DEFER,y
        lda     BV_REC+2,x
        sta     BV_DEFER+2,y
        lda     BV_REC+4,x
        sta     BV_DEFER+4,y
        txa
        clc
        adc     #6
        tax
        dec     BV_CTR
        bne     @Loop
@Done:  rts
.endproc

; ------------------------------------------------------------------------------

; [ find BV_N free tiles ]

; out: carry clear = the tiles in BV_TL, linked (BV_LINK), now belonging to
; the piece's cells; BV_T0 = the first. A list piece that finds too few free
; tiles while the list window is open borrows tiles of the texts it hides
; (saved, given back when the window closes: BtlVwfUnlend_ext)

        .a16
.proc BtlVwfAlloc
        stz     BV_PASS
@Pass:  stz     BV_CNT
        lda     BV_NEXT
        sta     BV_J
        lda     #BV_TILES - 1
        sta     BV_STEPS
@Loop:  lda     BV_J
        cmp     #BV_TILES
        bcc     :+
        lda     #1
        sta     BV_J
:       lda     BV_J
        asl
        tax
        lda     BV_OWN,x
        beq     @Free
        cmp     #BV_ROWKEY
        bcc     @Cell
        cmp     #BV_ROWKEY + BV_ROWSIZE
        bcs     @Cell
        lda     BV_LROW,x               ; list tile: on no vram row, not pending
        bne     @Step
        ldy     BV_J
        lda     BV_PEND,y
        and     #$00ff
        beq     @Free
        bra     @Step
@Cell:  tax
        lda     f:$7e0000,x             ; its cell shows another code: free
        and     #$00ff
        cmp     BV_J
        bne     @Free
        lda     BV_PASS                 ; a hidden text's tile: lend it
        beq     @Step
        cpx     #BV_LEND_LO
        bcc     @Step
        cpx     #BV_LEND_HI
        bcs     @Step
@Free:  ldy     BV_CNT
        sep     #$20
        .a8
        lda     BV_J
        sta     BV_TL,y
        rep     #$20
        .a16
        iny
        sty     BV_CNT
        cpy     BV_N
        beq     @Got
@Step:  inc     BV_J
        dec     BV_STEPS
        bne     @Loop
        lda     BV_PASS
        bne     @Fail
        lda     BV_LIST
        beq     @Fail
        lda     BV_LEND
        beq     @Fail
        inc     BV_PASS
        jmp     @Pass
@Fail:  sec
        rts
@Got:   lda     BV_J
        inc
        sta     BV_NEXT
        sep     #$20
        .a8
        lda     #0
        sta     BV_TL,y                 ; end of the run
        rep     #$20
        .a16
        lda     BV_A0
        sta     BV_V
        ldy     #0
@Own:   lda     BV_TL,y
        and     #$00ff
        sta     BV_TMP
        asl
        tax
        lda     BV_PASS                 ; a text's tile: save it once
        beq     @Take
        lda     BV_OWN,x
        beq     @Take
        cmp     #BV_ROWKEY
        bcc     :+
        cmp     #BV_ROWKEY + BV_ROWSIZE
        bcc     @Take
:       ldx     BV_TMP
        lda     BV_LENT,x
        and     #$00ff
        bne     :+
        jsr     BtlVwfSave
:       lda     BV_TMP
        asl
        tax
@Take:  lda     BV_V
        sta     BV_OWN,x
        inc
        inc
        sta     BV_V
        stz     BV_RUN,x
        stz     BV_LROW,x
        ldx     BV_TMP
        sep     #$20
        .a8
        lda     BV_TL+1,y
        sta     BV_LINK,x
        rep     #$20
        .a16
        iny
        cpy     BV_N
        bne     @Own
        lda     BV_TL
        and     #$00ff
        sta     BV_T0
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

; [ save tile BV_TMP before a list borrows it ]

; y kept

        .a16
.proc BtlVwfSave
        phy
        ldx     BV_TMP
        sep     #$20
        .a8
        lda     #1
        sta     BV_LENT,x
        rep     #$20
        .a16
        lda     BV_LINK,x
        and     #$00ff
        pha
        txa
        asl
        asl
        asl
        tay                             ; its record
        txa
        asl
        tax
        lda     BV_OWN,x
        sta     BV_SMETA,y
        lda     BV_RUN,x
        sta     BV_SMETA+2,y
        lda     BV_FP,x
        sta     BV_SMETA+4,y
        pla
        sta     BV_SMETA+6,y
        lda     BV_TMP                  ; its graphics
        asl
        asl
        asl
        asl
        tax
        ldy     #8
:       lda     BV_SHADOW,x
        sta     BV_SAVE,x
        inx
        inx
        dey
        bne     :-
        ply
        rts
.endproc

; ------------------------------------------------------------------------------

; [ tile k of the run (BV_TL) -> its address in BV_SHADOW ]

        .a16
.proc BtlVwfTileAddr
        tay
        lda     BV_TL,y
        and     #$00ff
        asl
        asl
        asl
        asl
        clc
        adc     #BV_SHADOW
        rts
.endproc

; ------------------------------------------------------------------------------

; [ draw the piece into its tiles (BV_TL) ]

        .a16
.proc BtlVwfRender
        stz     BV_K2
@Clr:   lda     BV_K2
        jsr     BtlVwfTileAddr
        tax
        ldy     #8
:       stz     a:0,x
        inx
        inx
        dey
        bne     :-
        inc     BV_K2
        lda     BV_K2
        cmp     BV_N
        bne     @Clr
        lda     BV_X0                   ; pen in the run's first tile
        and     #7
        sta     BV_PEN
        lda     BV_C
        sta     BV_CNT
        ldx     BV_I
        lda     BV_SRC                  ; full name: its characters
        beq     @Char
        and     #$7fff
        tax
        lda     f:VwfLong,x
        and     #$00ff
        sta     BV_CNT
        inx
        inx
        lda     BV_SRC                  ; without the icon
        bpl     @Char
        inx
        dec     BV_CNT
@Char:  phx
        lda     BV_SRC
        beq     :+
        lda     f:VwfLong,x
        bra     :++
:       lda     BV_REC+2,x
:       and     #$00ff
        cmp     #$0080
        bcs     :+
        lda     #$00ff
:       jsr     BtlVwfGlyph
        sta     BV_GO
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
        sta     BV_K2
        jsr     BtlVwfTileAddr          ; tile under the pen
        sta     BV_DST
        lda     #1
        sta     BV_SPILL
        lda     BV_K2
        inc
        cmp     BV_N
        bcs     :+                      ; no next tile in the run
        jsr     BtlVwfTileAddr
        sta     BV_TMP2
        stz     BV_SPILL
:       ldx     BV_GO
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
        adc     BV_DST
        tax
        sep     #$20
        .a8
        lda     BV_V+1
        ora     a:0,x
        sta     a:0,x
        rep     #$20
        .a16
        lda     BV_SPILL                ; the part past the tile
        bne     :+
        lda     BV_V
        and     #$00ff
        beq     :+
        tya
        clc
        adc     BV_TMP2
        tax
        sep     #$20
        .a8
        lda     BV_V
        ora     a:0,x
        sta     a:0,x
        rep     #$20
        .a16
:       plx
@NextB: inx
        iny
        cpy     #16
        bne     @Byte
        lda     BV_PEN
        clc
        adc     BV_W
        sta     BV_PEN
        plx
        lda     BV_SRC
        beq     :+
        inx
        bra     :++
:       txa
        clc
        adc     #6
        tax
:       dec     BV_CNT
        beq     :+
        jmp     @Char
:       rts
.endproc

; ------------------------------------------------------------------------------

; [ a shortened name: the full one? ]

; letter piece BV_I (BV_C characters, BV_LAST its last letter); if it is a
; name shortened for the SNES fields and the full GBA name fits in its cells
; and the blank cells after it: BV_SRC = the full name (VwfLong offset of its
; length; bit 15: its first character is the item/magic icon, which stays in
; its own 8x8 cell before the piece), BV_LPEN = its width, BV_C = the cells,
; BV_LF changed (other tiles)

        .a16
.proc BtlVwfLong
        stz     BV_ICON                 ; the icon before it ($d8-$ea): the
        ldx     BV_I                    ; table's names include it
        stx     BV_FI
        cpx     #6
        bcc     @NoIc
        txa
        sec
        sbc     #6
        tay
        lda     BV_REC,y
        inc
        inc
        cmp     BV_REC,x
        bne     @NoIc
        lda     BV_REC+4,y
        eor     BV_REC+4,x
        and     #$00ff
        bne     @NoIc
        lda     BV_REC+2,y
        and     #$00ff
        cmp     #$00d8
        bcc     @NoIc
        cmp     #$00eb
        bcs     @NoIc
        sty     BV_FI
        inc     BV_ICON
@NoIc:  stz     BV_LFP                  ; fingerprint as VwfString (field),
        ldx     BV_FI                   ; the space inside names as $ff
        lda     BV_C
        clc
        adc     BV_ICON
        sta     BV_CTR
@Fp:    jsr     @Code
        sta     BV_TMP
        lda     BV_LFP                  ; * 33 + character, as VwfString
        asl
        asl
        asl
        asl
        asl
        clc
        adc     BV_LFP
        clc
        adc     BV_TMP
        sta     BV_LFP
        txa
        clc
        adc     #6
        tax
        dec     BV_CTR
        bne     @Fp
        lda     BV_LFP
        and     #$003f
        asl
        tax
        lda     f:VwfLong,x             ; first entry of the bucket
        bra     @Entry
@Next:  ldx     BV_LE
        lda     f:VwfLong,x             ; next entry
@Entry: bne     :+
        rts
:       sta     BV_LE
        tax
        lda     f:VwfLong+2,x           ; fingerprint
        cmp     BV_LFP
        bne     @Next
        lda     f:VwfLong+4,x           ; short length
        and     #$00ff
        sec
        sbc     BV_ICON
        cmp     BV_C
        bne     @Next
        clc
        adc     BV_ICON
        sta     BV_CTR
        ldy     BV_FI
@Cmp:   phx
        tyx
        jsr     @Code
        plx
        sta     BV_TMP
        lda     f:VwfLong+5,x
        and     #$00ff
        cmp     BV_TMP
        bne     @Next
        inx
        tya
        clc
        adc     #6
        tay
        dec     BV_CTR
        bne     @Cmp
        txa                             ; the full name's length
        clc
        adc     #5
        sta     BV_TMP2
        lda     BV_C                    ; room: blank cells after the piece
        sta     BV_ROOM
        ldx     BV_LAST
@Room:  txa
        clc
        adc     #6
        cmp     BV_RECN
        bcs     @Fit
        tay
        lda     BV_REC,x                ; next cell, same flags
        inc
        inc
        cmp     BV_REC,y
        bne     @Fit
        lda     BV_REC+4,x
        eor     BV_REC+4,y
        and     #$00ff
        bne     @Fit
        tyx
        jsr     BtlVwfClass
        cmp     #1
        bne     @Fit
        inc     BV_ROOM
        bra     @Room
@Fit:   lda     BV_ROOM
        asl
        asl
        asl
        dec                             ; a pixel apart
        sta     BV_TMP
        ldx     BV_TMP2
        lda     BV_ICON                 ; the icon's width is not the piece's
        beq     @W
        lda     f:VwfLong+2,x
        and     #$00ff
        jsr     BtlVwfGlyph
        tax
        lda     f:BtlVwfFont,x
        and     #$00ff
        bne     :+
        lda     #8
:       sta     BV_CTR
        ldx     BV_TMP2
        lda     f:VwfLong+1,x           ; full width
        and     #$00ff
        sec
        sbc     BV_CTR
        bra     @W2
@W:     lda     f:VwfLong+1,x           ; full width
        and     #$00ff
@W2:    cmp     BV_TMP
        beq     :+
        bcs     @No
:       sta     BV_LPEN
        txa
        ldy     BV_ICON
        beq     :+
        ora     #$8000
:       sta     BV_SRC
        lda     BV_ROOM
        sta     BV_C
        lda     BV_LF
        eor     #$2a55
        sta     BV_LF
@No:    rts

; record x's letter, the space inside names as $ff
@Code:  lda     BV_REC+2,x
        and     #$00ff
        cmp     #$00fe
        bne     :+
        lda     #$00ff
:       rts
.endproc

; ------------------------------------------------------------------------------

; [ write the run's codes (BV_TL) into the piece's cells, blanks around it ]

        .a16
.proc BtlVwfWrite
        lda     BV_SKIP
        clc
        adc     BV_N
        sta     BV_CTR                  ; cells before the run's end
        ldx     BV_A
        ldy     #0
@Loop:  cpy     BV_SKIP
        bcc     @Blank
        cpy     BV_CTR
        bcs     @Blank
        phx
        tya
        sec
        sbc     BV_SKIP
        tax
        lda     BV_TL,x
        plx
        bra     @Put
@Blank: lda     #$00ff
@Put:   sep     #$20
        .a8
        sta     f:$7e0000,x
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
        lda     f:BV_TFR_ROW            ; list buffer sent this frame: to which row
        beq     :+
        rep     #$20
        .a16
        lda     f:BV_TFR_VRAM
        sta     f:$7f0000+BV_COMMIT
        sep     #$20
        .a8
:       lda     f:BV_DLG_FLAG           ; dialogue in vram $5800: wait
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

; [ list window opens: the texts it hides may lend tiles (btlgfx/menu.asm) ]

.proc BtlVwfLend_ext
        php
        rep     #$20
        .a16
        pha
        lda     #1
        sta     f:$7f0000+BV_LEND
        pla
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ list window closes: free the list's tiles, give lent tiles back ]

.proc BtlVwfUnlend_ext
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
        stz     BV_LEND
        lda     #1
        sta     BV_J
@Loop:  lda     BV_J
        asl
        tax
        lda     BV_OWN,x                ; list tiles: free
        cmp     #BV_ROWKEY
        bcc     :+
        cmp     #BV_ROWKEY + BV_ROWSIZE
        bcs     :+
        stz     BV_OWN,x
        stz     BV_RUN,x
        stz     BV_LROW,x
:       ldx     BV_J
        lda     BV_LENT,x
        and     #$00ff
        beq     @Next
        sep     #$20
        .a8
        stz     BV_LENT,x
        rep     #$20
        .a16
        txa                             ; a newer text shows it: keep that
        asl
        tax
        lda     BV_OWN,x
        beq     @Back
        cmp     #BV_ROWKEY
        bcc     :+
        cmp     #BV_ROWKEY + BV_ROWSIZE
        bcc     @Back
:       tax
        lda     f:$7e0000,x
        and     #$00ff
        cmp     BV_J
        beq     @Next
@Back:  lda     BV_J
        asl
        asl
        asl
        tay
        lda     BV_J
        asl
        tax
        lda     BV_SMETA,y
        sta     BV_OWN,x
        lda     BV_SMETA+2,y
        sta     BV_RUN,x
        lda     BV_SMETA+4,y
        sta     BV_FP,x
        lda     BV_SMETA+6,y
        ldx     BV_J
        sep     #$20
        .a8
        sta     BV_LINK,x
        rep     #$20
        .a16
        lda     BV_J
        asl
        asl
        asl
        asl
        tax
        ldy     #8
:       lda     BV_SAVE,x
        sta     BV_SHADOW,x
        inx
        inx
        dey
        bne     :-
        lda     BV_J                    ; for the nmi
        cmp     BV_DLO
        bcs     :+
        sta     BV_DLO
:       inc
        cmp     BV_DHI
        bcc     @Next
        sta     BV_DHI
@Next:  inc     BV_J
        lda     BV_J
        cmp     #BV_TILES
        bcs     :+
        jmp     @Loop
:       jsr     BtlVwfClrPend
        stz     BV_COMMIT
        jsl     BtlVwfFlush_ext         ; texts that waited for tiles
        ply
        plx
        pla
        plb
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ battle start: empty pool (btlgfx/menu.asm LoadMenuGfx) ]

.proc BtlVwfInit_ext
.ifdef GBA_BTL_DIGITS
        jsr     BtlDigitsNow
.endif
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
        stz     BV_LROW,x
        inx
        inx
        cpx     #BV_TILES * 2
        bne     :-
        jsr     BtlVwfClrPend
        stz     BV_COMMIT
        stz     BV_PLAIN
        stz     BV_RECN
        stz     BV_RECMN
        stz     BV_LEND
        stz     BV_DEFN
        ldx     #0
:       stz     BV_LENT,x
        inx
        inx
        cpx     #BV_TILES
        bne     :-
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
.ifdef GBA_BTL_DIGITS
        php                             ; the font was just queued: the bold
        sep     #$20                    ; digits over it once it is sent
        rep     #$10
        .a8
        .i16
        ldx     #BTL_DIGITS_SIZE
        stx     $10
        ldx     #.loword(BtlDigitGfx)
        ldy     #BTL_DIGITS_VRAM
        lda     #^BtlDigitGfx
        jsl     WaitTfrVRAM_far
        plp
.endif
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

; [ monster window: how many of each name are left (from DrawMonsterNames) ]

; As FF6 Advance (and the Japanese SNES version, menu text command $0c): a
; digit in the window's last cell when two or more monsters share the name,
; none in the Chadarnook battle. The names are already drawn (proportionally,
; so they leave that cell blank); a name that still fills it gets no digit.

BV_MON_TEXT     = $7e5ad5               ; monster names text: 4 lines of
BV_MON_LINE     = 48                    ; 2 rows x 12 cells (top, letters)
BV_MON_CELL     = 9 * 2                 ; last cell inside the window
BV_MON_COUNT    = $7e2015               ; monsters left per name (word each)

.proc BtlMonCount_ext
        php
        rep     #$30
        .a16
        .i16
        phx
        phy
        lda     f:$7e11e0
        cmp     #$01c8                  ; chadarnook: none
        beq     @Done
        ldx     #0                      ; x = line offset, y = name * 2
        ldy     #0
@Line:  phx
        tyx
        lda     f:BV_MON_COUNT,x
        plx
        and     #$00ff
        cmp     #$0080
        bcs     @Next
        cmp     #2
        bcc     @Next
        clc
        adc     #$00b4                  ; ZERO_CHAR (English)
        pha
        lda     f:BV_MON_TEXT+24+BV_MON_CELL,x
        and     #$00ff
        cmp     #$00ff
        bne     @Skip                   ; the name fills the cell
        lda     f:BV_MON_TEXT+24+BV_MON_CELL-1,x
        xba                             ; the name's flags
        and     #$ff00
        ora     1,s
        sta     f:BV_MON_TEXT+24+BV_MON_CELL,x
        and     #$ff00
        ora     #$00ff
        sta     f:BV_MON_TEXT+BV_MON_CELL,x
@Skip:  pla
@Next:  iny
        iny
        txa
        clc
        adc     #BV_MON_LINE
        tax
        cpx     #BV_MON_LINE * 4
        bcc     @Line
@Done:  lda     #0                      ; b = 0 for the callers: the next LoadMenuText
        ply                             ; doubles a (chadarnook left $01c8: garbage text
        plx                             ; over the battle's memory and vram)
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ attack name window: the full GBA name (btlgfx/menu.asm large names) ]

; The window at the top of the screen draws attack, esper, spell and item
; names in the large font from their tables (shortened for the SNES fields).
; These copy the name to BTL_BIG_NAME, the full GBA name if the field menus'
; table has one (VwfLong), and the drawing loop reads it from there.
; In: x = the name's offset in its table (spells and items: of the icon byte)
; Out: x = 0, w7e616d = $ff (the loop ends at the $ff after the name)

        .include "src/text/attack_name.inc"
        .include "src/text/genju_name.inc"
        .include "src/text/genju_attack_name.inc"
        .include "src/text/magic_name.inc"
        .include "src/text/item_name.inc"
        .include "src/text/monster_special_name.inc"

BB_KEY          = $9da4                 ; bank $7f: the name as stored (16)
BB_L            = $9ddc                 ; its length
BB_S            = $9dde                 ; first character of the key
BB_E            = $9de0                 ; after its last
BB_FP           = $9de2
BB_ICON         = $9de4                 ; 1: the table has an icon byte
BB_T            = $9de6
BB_OUT          = .loword(BTL_BIG_NAME)

.macro bb_entry table, size, icon
        php
        phb
        pea     $7f7f
        plb
        plb
        sep     #$20
        .a8
        ldy     #0
:       lda     f:table,x
        sta     BB_KEY,y
        inx
        iny
        cpy     #size
        bne     :-
        rep     #$20
        .a16
        lda     #size
        sta     BB_L
        lda     #icon
        sta     BB_ICON
        jmp     BtlBigName
.endmac

.proc BtlBigAtk_ext
        .i16
        bb_entry AttackName, ATTACK_NAME::ITEM_SIZE, 0
.endproc

.proc BtlBigGenju_ext
        .i16
        bb_entry GenjuName, GENJU_NAME::ITEM_SIZE, 0
.endproc

.proc BtlBigGenjuAtk_ext
        .i16
        bb_entry GenjuAttackName, GENJU_ATTACK_NAME::ITEM_SIZE, 0
.endproc

.proc BtlBigMagic_ext
        .i16
        bb_entry MagicName, MAGIC_NAME::ITEM_SIZE, 1
.endproc

.proc BtlBigItem_ext
        .i16
        bb_entry ItemName, ITEM_NAME::ITEM_SIZE, 1
.endproc

.proc BtlBigSpecial_ext
        .i16
        bb_entry MonsterSpecialName, MONSTER_SPECIAL_NAME::ITEM_SIZE, 0
.endproc

; a16, i16, db = $7f; BB_KEY, BB_L, BB_ICON set; php, phb on the stack

        .a16
        .i16
.proc BtlBigName
        ldx     BB_ICON                 ; the short name as drawn: from after
        ldy     #0                      ; the icon to the first $ff
@Copy:  cpx     BB_L
        bcs     @CEnd
        lda     BB_KEY,x
        and     #$00ff
        cmp     #$00ff
        beq     @CEnd
        sep     #$20
        .a8
        sta     BB_OUT,y
        rep     #$20
        .a16
        inx
        iny
        bra     @Copy
@CEnd:  lda     #$00ff
        sep     #$20
        .a8
        sta     BB_OUT,y
        rep     #$20
        .a16
        ldx     #0                      ; key: the space inside names as $ff,
@Map:   lda     BB_KEY,x                ; without the blanks around it
        and     #$00ff
        cmp     #$00fe
        bne     :+
        sep     #$20
        .a8
        lda     #$ff
        sta     BB_KEY,x
        rep     #$20
        .a16
:       inx
        cpx     BB_L
        bne     @Map
        ldx     #0
@Lead:  cpx     BB_L
        bcs     @No
        lda     BB_KEY,x
        and     #$00ff
        cmp     #$00ff
        bne     :+
        inx
        bra     @Lead
:       stx     BB_S
        ldx     BB_L
@Trail: lda     BB_KEY-1,x
        and     #$00ff
        cmp     #$00ff
        bne     :+
        dex
        bra     @Trail
:       stx     BB_E
        stz     BB_FP                   ; fingerprint as VwfString (field):
        ldx     BB_S                    ; * 33 + character
@Fp:    lda     BB_KEY,x
        and     #$00ff
        sta     BB_T
        lda     BB_FP
        asl
        asl
        asl
        asl
        asl
        clc
        adc     BB_FP
        clc
        adc     BB_T
        sta     BB_FP
        inx
        cpx     BB_E
        bne     @Fp
        and     #$003f
        asl
        tax
        lda     f:VwfLong,x             ; first entry of the bucket
        bra     @Entry
@No:    ldx     #0
        sep     #$20
        .a8
        lda     #$ff
        sta     f:$7e616d               ; loop counter: up to the $ff
        rep     #$20
        .a16
        plb
        plp
        rtl
@Next:  ldx     BB_T
        lda     f:VwfLong,x             ; next entry
@Entry: beq     @No
        sta     BB_T
        tax
        lda     f:VwfLong+2,x           ; fingerprint
        cmp     BB_FP
        bne     @Next
        lda     BB_E
        sec
        sbc     BB_S
        sta     BB_L                    ; (the key's length from here on)
        lda     f:VwfLong+4,x           ; short length
        and     #$00ff
        cmp     BB_L
        bne     @Next
        ldy     BB_S
@Cmp:   lda     f:VwfLong+5,x
        eor     BB_KEY,y
        and     #$00ff
        bne     @Next
        inx
        iny
        cpy     BB_E
        bne     @Cmp
        lda     f:VwfLong+5,x           ; full length
        and     #$00ff
        sta     BB_L
        inx                             ; x + 7: the full name
        inx
        lda     BB_ICON                 ; the icon was part of the key:
        beq     :+                      ; not drawn
        lda     BB_S
        bne     :+
        inx
        dec     BB_L
:       ldy     #0
@Full:  lda     f:VwfLong+5,x
        and     #$00ff
        cmp     #$00ff                  ; the space inside names
        bne     :+
        lda     #$00fe
:       sep     #$20
        .a8
        sta     BB_OUT,y
        rep     #$20
        .a16
        inx
        iny
        cpy     BB_L
        bne     @Full
        lda     #$00ff
        sep     #$20
        .a8
        sta     BB_OUT,y
        rep     #$20
        .a16
        jmp     @No
.endproc

; ------------------------------------------------------------------------------

; GBA menu font for the SNES menu codes $80-$ff: width, then the 8x8 2bpp tile
; (tools/gba_menu_font.py, from the user's GBA ROM; untracked)
BtlVwfFont:
        .incbin "assets/data/vwf/menu_font.bin"

.ifdef GBA_BTL_DIGITS
; the GBA battle digits 0-9 (bold, 8x8, SNES 2bpp), then M, H, P
; (tools/gba_menu_font.py, from the user's GBA ROM, untracked)
BtlDigitGfx:
        .incbin "assets/data/vwf/btl_digits.bin"
.endif

.a8
.i16
