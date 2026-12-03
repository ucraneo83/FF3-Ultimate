; ------------------------------------------------------------------------------
; Extended save block (SAVE_EX): saved data that doesn't fit in $1600-$1fff.
;
; SRAM is 16 KB. The second 8 KB page ($31:6000-$7fff) holds a 1 KB live
; block at SAVE_EX_LIVE, used directly by the game (long addressing), and a
; copy for each save slot at SAVE_EX_LIVE + slot * SAVE_EX_SIZE (slots 1-3).
;   new game: clear the live block
;   load:     copy the slot to the live block (cleared if the slot has no
;             marker, e.g. a save made before this block existed)
;   save:     copy the live block to the slot
; Layout: see SAVE_EX_* in const.inc.
; ------------------------------------------------------------------------------

; [ new game: clear the live block ]

.proc SaveExNewGame_ext
        php
        rep     #$30
        .a16
        .i16
        jsr     SaveExClear
.if ::DEMO
        ldx     #16 * 3 - 2             ; demo: all new spells learned
        lda     #$ffff
:       sta     f:SPELL_EX_LEARN,x
        dex2
        bpl     :-
.endif
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ saved game loaded: copy its block to the live block ]

;  A: save slot (1-3), 8-bit

.proc SaveExLoad_ext
        .a8
        php
        phb
        rep     #$30
        .a16
        .i16
        phx
        phy
        and     #$0003
        xba                             ; slot * $400 (SAVE_EX_SIZE)
        asl
        asl
        clc
        adc     #.loword(SAVE_EX_LIVE)
        tax                             ; source: slot copy
        ldy     #.loword(SAVE_EX_LIVE)  ; destination: live block
        lda     #SAVE_EX_SIZE - 1
        mvn     #^SAVE_EX_LIVE, #^SAVE_EX_LIVE
        lda     f:SAVE_EX_MAGIC
        cmp     #SAVE_EX_MAGIC_VALUE
        beq     :+
        jsr     SaveExClear             ; old save: start with a clean block
:       ply
        plx
        plb
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ game saved: copy the live block to the slot ]

; the slot (1-3) is read from $307ff0, set by the save code

.proc SaveExSave_ext
        php
        phb
        rep     #$30
        .a16
        .i16
        pha
        phx
        phy
        lda     f:$307ff0
        and     #$0003
        xba
        asl
        asl
        clc
        adc     #.loword(SAVE_EX_LIVE)
        tay                             ; destination: slot copy
        ldx     #.loword(SAVE_EX_LIVE)  ; source: live block
        lda     #SAVE_EX_SIZE - 1
        mvn     #^SAVE_EX_LIVE, #^SAVE_EX_LIVE
        ply
        plx
        pla
        plb
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ clear the live block and mark it valid ]

.a16
.i16
.proc SaveExClear
        phx
        lda     #0
        ldx     #SAVE_EX_SIZE - 2
:       sta     f:SAVE_EX_LIVE,x
        dex
        dex
        bpl     :-
        lda     #SAVE_EX_MAGIC_VALUE
        sta     f:SAVE_EX_MAGIC
        plx
        rts
.endproc

; ------------------------------------------------------------------------------
