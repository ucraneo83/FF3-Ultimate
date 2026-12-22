; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: ex/flash_ex.asm                                                      |
; |                                                                            |
; | description: screen flash on maps with a see-through layer in front        |
; +----------------------------------------------------------------------------+

; Rooms with light shafts draw bg3 in front and add the rest (bg1, bg2, sprites:
; the sub screen) to it. A screen flash uses the fixed color, so the SNES
; empties the sub screen meanwhile: bg3 turns solid and hides the characters
; behind it (the save point in Mt. Kolts). On Advance they stay in view under the
; light. Here the two screens are swapped during the flash: the map and the
; sprites on the main screen, bg3 alone on the sub screen. Adding is the same
; both ways, and where bg3 is empty the fixed color is added: the flash. Where it
; is not, bg3's own colors (cgram 1-31) take the flash instead (kept in
; FLASH_PAL, put back at the end).
;
; Only in the maps of FlashMaps. The others with the same color math (mode 5 of
; MapColorMath) use those 32 colors for bg1 and bg2 too, which would flash twice;
; they, and the averaged layers (mode 1), flash as on the SNES.

.a8
.i16

.segment "ex_code"

FLASH_PAL       = $317880                   ; 64 bytes: the active palette's bg3 colors
FLASH_INC       = $3178c0                   ; 3 words: red, green, blue to add
FLASH_TMP       = $3178c6                   ; word

; [ z set: the screens are swapped now ]

.proc FlashSwapped
        lda     $53
        cmp     #$13
        bne     :+
        lda     $52
        cmp     #$04
:       rts
.endproc

; [ flash begins, sub screen just cleared (field/event.asm EventCmd_55) ]

.proc FlashSwap_ext
        lda     $53
        cmp     #$13
        bne     Done
        lda     $51
        and     #$04
        beq     Done
        lda     $4f
        cmp     #$04
        bne     Done
        phx
        ldx     #0
Find:   lda     f:FlashMaps,x
        cmp     $82                     ; map index
        bne     Next
        lda     f:FlashMaps+1,x
        cmp     $83
        beq     Found
Next:   inx2
        cpx     #FlashMapsEnd - FlashMaps
        bne     Find
        plx
        rtl
Found:  plx
        lda     #$04
        sta     $52                     ; bg3 on the sub screen
        php
        phx
        longa
        ldx     #0
:       lda     f:$7e7400,x
        sta     f:FLASH_PAL,x
        inx2
        cpx     #64
        bne     :-
        lda     #0                      ; (field code counts on b = 0)
        plx
        plp
        .a8
Done:   rtl
.endproc

; caves with light shafts (Mt. Kolts and rooms drawn like it)
FlashMaps:
        .word   $064,$067,$09b,$0b3,$0b4,$0d4,$0da,$114,$115,$117,$118,$173,$177
FlashMapsEnd:

; [ color math of the flash ($4e = $07 so far) ]

.proc FlashMath_ext
        jsr     FlashSwapped
        bne     Done
        lda     #$03                    ; bg1 and bg2
        sta     $4e
Done:   rtl
.endproc

; [ flash over: colors, color math and sub screen as they were ]

.proc FlashEnd_ext
        jsr     FlashSwapped
        bne     Done
        php
        phx
        longa
        ldx     #0
:       lda     f:FLASH_PAL,x
        sta     f:$7e7400,x
        inx2
        cpx     #64
        bne     :-
        lda     #0                      ; (field code counts on b = 0)
        plx
        plp
        .a8
        lda     $51
        jsr     SetMain
        lda     $4f
        sta     $4e
        lda     $53
        sta     $52
Done:   rtl
.endproc

; [ a map loads (its colors come after this): an ordinary flash from here ]

.proc FlashCancel_ext
        jsr     FlashSwapped
        bne     Done
        stz     $52
        lda     #$07
        sta     $4e
Done:   rtl
.endproc

; [ bg3's colors + the flash's color ($54 bgr-----, $4d intensity * 8) ]

.proc FlashTint
        php
        phx
        longa
        lda     #0
        sta     f:FLASH_INC
        sta     f:FLASH_INC+2
        sta     f:FLASH_INC+4
        lda     $4d
        and     #$00f8
        lsr3
        tax                             ; intensity 0-31
        lda     $54
        and     #$0020
        beq     :+
        txa
        sta     f:FLASH_INC
:       lda     $54
        and     #$0040
        beq     :+
        txa
        asl5
        sta     f:FLASH_INC+2
:       lda     $54
        and     #$0080
        beq     :+
        txa
        xba
        asl2
        sta     f:FLASH_INC+4
:       ldx     #2                      ; (color 0 is the backdrop)
Loop:   lda     f:FLASH_PAL,x
        and     #$001f
        clc
        adc     f:FLASH_INC
        cmp     #$0020
        bcc     :+
        lda     #$001f
:       sta     f:FLASH_TMP
        lda     f:FLASH_PAL,x
        and     #$03e0
        clc
        adc     f:FLASH_INC+2
        cmp     #$0400
        bcc     :+
        lda     #$03e0
:       ora     f:FLASH_TMP
        sta     f:FLASH_TMP
        lda     f:FLASH_PAL,x
        and     #$7c00
        clc
        adc     f:FLASH_INC+4
        bpl     :+
        lda     #$7c00
:       ora     f:FLASH_TMP
        sta     f:$7e7400,x
        inx2
        cpx     #64
        bne     Loop
        lda     #0                      ; (field code counts on b = 0)
        plx
        plp
        .a8
        rts
.endproc

; [ main screen designation, every frame of a flash (field/color.asm UpdateFixedColor) ]

.proc FlashMain_ext
        jsr     FlashSwapped
        bne     Done
        jsr     FlashTint
        lda     $51                     ; swapped: no bg3
        and     #$fb
        jsr     SetMain
Done:   rtl
.endproc

.proc SetMain
        .repeat 8, i
        sta     f:$7e8163 + i * 2
        .endrep
        rts
.endproc
