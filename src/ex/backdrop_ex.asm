; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: ex/backdrop_ex.asm                                                   |
; |                                                                            |
; | description: field backdrop colour, as Advance                            |
; +----------------------------------------------------------------------------+

; The SNES keeps the field backdrop (colour 0) black. Advance colours it on
; every field map load (GBA 0x08143270): the first pixel of bg character 1
; in the palette of the first bg1/bg2 tile formation entry that uses
; character 1 (palette 0 if none does); every frame (GBA 0x081432CC) it
; copies that colour of the active palette to the backdrop. So where both
; bg layers are see-through (the edges of the Dragons' Den decks) Advance
; shows the map's dark colour and the SNES showed black.

MAP_BACKDROP = SAVE_EX_LIVE + $0e       ; +offset of the colour in the
                                        ; palette (a free word of the extra
                                        ; save block, set on every map load;
                                        ; $1ebe holds event switches $1f0-$1ff,
                                        ; used by Advance's Kaiser floor)

.a8
.i16

; [ map load: pick the backdrop colour ]

; called from LoadMap in forced blank, after the tile formation ($7f:c000)
; and the bg graphics are loaded

.proc MapBackdrop_ext
        .a8
        php
        longai
        phx
        phy
        ldx     #0
Scan:   lda     f:$7fc000,x             ; bg1 then bg2 tile formation
        and     #$03ff
        cmp     #1
        beq     Found
        inx2
        cpx     #$1000
        bne     Scan
        lda     #0                      ; none: palette 0
        bra     Pal
Found:  lda     f:$7fc000,x
        xba
        lsr2
        and     #$0007                  ; palette
        asl4
Pal:    pha                             ; first colour of that palette
; first pixel of character 1 (vram $0010, 4bpp): bit 7 of planes 0-3
        shorta
        lda     #$80
        sta     f:hVMAINC
        longa
        lda     #$0010
        sta     f:hVMADDL
        lda     f:hRVMDATAL
        sta     $1a                     ; $1a: plane 0, $1b: plane 1
        lda     #$0018
        sta     f:hVMADDL
        lda     f:hRVMDATAL
        sta     $1c                     ; $1c: plane 2, $1d: plane 3
        shorta
        lda     #0
        asl     $1d
        rol
        asl     $1c
        rol
        asl     $1b
        rol
        asl     $1a
        rol                             ; colour number 0-15
        longa
        and     #$000f
        clc
        adc     1,s
        asl                             ; offset in the palette
        sta     f:MAP_BACKDROP
        tax                             ; colour 0 of the unmodified and the
        lda     f:$7e7200,x             ; active palette, so fades and tints
        sta     f:$7e7200               ; change it as the other colours
        lda     f:$7e7400,x
        sta     f:$7e7400
        pla
        lda     #0
        ply
        plx
        plp
        rtl
.endproc  ; MapBackdrop_ext

; [ every frame (UpdatePalAnim): follow the colour's palette animation ]

.proc MapBackdropColor_ext
        php
        longai
        phx
        lda     f:MAP_BACKDROP
        and     #$00fe                  ; bg palettes 0-7
        tax
        lda     f:$7e7400,x
        sta     f:$7e7400
        lda     #0                      ; the field code keeps the high byte
        plx                             ; of the accumulator clear
        plp
        rtl
.endproc  ; MapBackdropColor_ext
