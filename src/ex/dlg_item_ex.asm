; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: ex/dlg_item_ex.asm                                                   |
; |                                                                            |
; | description: full item names in field dialogue                             |
; +----------------------------------------------------------------------------+

; The field dialogue's item name (letter $1a: "Obtained Thief's Knife!" for
; every treasure chest) came from the SNES item table, shortened to its
; 12-letter field ("Thief'sKnife"). The full GBA name is looked up in the
; menus' table of shortened names (VwfLong, menu/vwf.asm; keyed by the name
; with its symbol, spaces $fe as $ff, blanks around it left out) and written
; instead; names that are not shortened are copied as before.

.segment "ex_code"

.a8
.i16

DI_BUF          = $9183                 ; bank $7e: the name, dialogue codes, $00 end
DI_KEY          = $91a0                 ; bank $7e: the SNES entry, $fe as $ff

; locals (direct page = a frame on the stack)
DI_S            = $01                   ; first byte of the key in DI_KEY
DI_LEN          = $03                   ; key length
DI_FP           = $05                   ; fingerprint
DI_ENT          = $07                   ; table entry
DI_ITEM         = $09                   ; the item's offset in ItemName
DI_FRAME        = $0c

; ------------------------------------------------------------------------------

; [ item name for the dialogue ]

; x = the item's offset in ItemName (DlgItemHiX applied); out: DI_BUF; a = 0

.proc DlgItemName_ext
        php
        phb
        phx
        phy
        phd
        rep     #$30
        .a16
        .i16
        tsc                             ; locals below the stack
        sec
        sbc     #DI_FRAME
        tcs
        tcd
        pea     $7e7e
        plb
        plb
        stx     DI_ITEM

; the key: the SNES entry with $fe as $ff
        ldy     #0
@Copy:  lda     f:ItemName,x
        and     #$00ff
        cmp     #$00fe
        bne     :+
        lda     #$00ff
:       sep     #$20
        .a8
        sta     DI_KEY,y
        rep     #$20
        .a16
        inx
        iny
        cpy     #ITEM_NAME::ITEM_SIZE
        bne     @Copy

; blanks around it left out
        ldy     #0
@First: lda     DI_KEY,y
        and     #$00ff
        cmp     #$00ff
        bne     :+
        iny
        cpy     #ITEM_NAME::ITEM_SIZE
        bne     @First
        jmp     @Short                  ; no name
:       sty     DI_S
        ldy     #ITEM_NAME::ITEM_SIZE
@Last:  dey
        lda     DI_KEY,y
        and     #$00ff
        cmp     #$00ff
        beq     @Last
        iny
        tya
        sec
        sbc     DI_S
        sta     DI_LEN

; fingerprint * 33 + character (as VwfLongName)
        stz     DI_FP
        ldy     DI_S
        ldx     DI_LEN
@Fp:    lda     DI_FP
        asl
        asl
        asl
        asl
        asl
        clc
        adc     DI_FP
        sta     DI_FP
        lda     DI_KEY,y
        and     #$00ff
        clc
        adc     DI_FP
        sta     DI_FP
        iny
        dex
        bne     @Fp

; its bucket: entries next, fingerprint, short length, short, full length,
; full width, full
        and     #$003f
        asl
        tax
        lda     f:VwfLong,x
@Entry: bne     :+
        jmp     @Short
:       sta     DI_ENT
        tax
        lda     f:VwfLong+2,x
        cmp     DI_FP
        bne     @Next
        lda     f:VwfLong+4,x
        and     #$00ff
        cmp     DI_LEN
        bne     @Next
        ldy     DI_S
@Cmp:   lda     f:VwfLong+5,x
        eor     DI_KEY,y
        and     #$00ff
        bne     @Next
        inx
        iny
        dec     DI_LEN
        bne     @Cmp
        bra     @Found
@Next:  ldx     DI_ENT
        lda     f:VwfLong,x
        bra     @Entry

; x = entry + short length: full length at VwfLong+5,x, the name at +7,x
@Found: lda     f:VwfLong+5,x
        and     #$00ff
        sta     DI_LEN
        lda     DI_S                    ; the key starts with the symbol: skip it
        bne     :+
        inx
        dec     DI_LEN
:       ldy     #0
@Full:  lda     f:VwfLong+7,x
        and     #$00ff
        cmp     #$00ff                  ; a space: the one inside names
        bne     :+
        lda     #$00fe
:       sec
        sbc     #$0060                  ; menu code -> dialogue code
        sep     #$20
        .a8
        sta     DI_BUF,y
        rep     #$20
        .a16
        inx
        iny
        dec     DI_LEN
        bne     @Full
        bra     @End

; not shortened: the SNES name without its symbol, as before
@Short: ldx     DI_ITEM
        ldy     #0
@Snes:  lda     f:ItemName+1,x
        and     #$00ff
        sec
        sbc     #$0060
        cmp     #$009f                  ; a blank: the end
        beq     @End
        sep     #$20
        .a8
        sta     DI_BUF,y
        rep     #$20
        .a16
        inx
        iny
        cpy     #ITEM_NAME::ITEM_SIZE - 1
        bne     @Snes
@End:   sep     #$20
        .a8
        lda     #0
        sta     DI_BUF,y
        rep     #$20
        .a16
        tsc
        clc
        adc     #DI_FRAME
        tcs
        pld
        ply
        plx
        plb
        lda     #0
        plp
        rtl
.endproc
