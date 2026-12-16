; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: ex/genju_anim_ex.asm                                                 |
; |                                                                            |
; | description: summon animations of the Advance espers                       |
; +----------------------------------------------------------------------------+

; FF6 Advance's battle animation engine is the SNES one (recompiled 65816),
; with new script commands for its new espers. Their scripts, frames and
; tiles are copied from the user's GBA ROM at build time
; (tools/gba_summon_anim.py -> assets/data/btlgfx/summon_ex, GBA_SUMMONS); this
; is the code Advance added, rewritten in 65816 from its handlers (RAM there is
; the SNES layout moved down by $2c-$2f; notes: build/p8/esper_anim_notes.md):
;   $80/$8d  layer priorities (b1: 2 bits each for bg1, bg2, bg3, bg4); with
;            bg3 behind bg1, Advance blends bg3 over bg2 and the sprites but
;            under bg1 (Leviathan over the sea). Mode 1 can't put bg3 between
;            bg1 and bg2, so the colour math of the last $d4 (bg3 on the main
;            screen + subscreen layers) is turned around: bg3 alone on the
;            subscreen, added to those layers, bg1 untouched
;   $80/$8e  thread vector value = Rand AND b1
;   $80/$90  reload a layer's graphics from the playing animation (b1: 1 bg1,
;            3 bg3, else the sprite layer)
;   $80/$92  battlefield tilemap size: b1 bit 6: bg3, bit 7: bg1 (Advance writes
;            its own map address | b1; the port keeps its address, b1 bits 0-1)
;   $80/$93  the picture becomes Gilgamesh's companion (Advance's init type $83)
;   $80/$94  Diabolos' art over the bg3 tiles (Leviathan's method), palette 1
;   $80/$95  circle window off ($2123/$2124 = $33, no window updates)
;   $80/$af  the port's own: Advance's $c5 (b1: last index, then b1 + 1
;            addresses; jump by the hit counter, held at the last entry). The
;            SNES $c5 has no count and runs off the table with many threads
;   init type $7f  the Advance espers, by bg1 script (Leviathan: its picture on
;                  bg1, the wave tiles on bg3)
; The summon command reaches animations 256+ through a mark in the graphics
; command (GenjuExAnim_ext sets or clears bit 7 of its 4th byte for every
; summon): MagicAnimBase_ext. Other commands that play magic animations
; (Dance, Rage, Lore, Slot, Magitek) use that byte themselves.

.segment "ex_code"

.a8
.i16

GA_SCRIPT_PTR   = $5b                   ; battle dp: [zAnimScriptPtr]
GA_RAND_INDEX   = $72
GA_CMD_PTR      = $76                   ; graphics command ((z76),y)
GA_THREAD_PTR   = $7af6                 ; bank $7e (db): wAnimThreadPtr
GA_VEC          = $74d8                 ; wAnimThread::w7e74d8 (+ thread ptr)
GA_PROP_SPRITE  = $6273                 ; animation properties being played
GA_PROP_BG1     = $6275
GA_PROP_BG3     = $6277
GA_PROP_SPR_PAL = $6279
GA_GFX_INDEX    = $7aea                 ; w7e7aea (LoadAnimGfxProp)
GA_GFX_SIZE     = $7aee                 ; w7e7aee
GA_SPRITE_SIZE  = $7b35
GA_BG1_SIZE     = $7b31
GA_BG3_SIZE     = $7b33
GA_BG1_MAP      = $8971                 ; battlefield bg1 tilemap ($2107)
GA_BG3_MAP      = $897b                 ; battlefield bg3 tilemap ($2109)
GA_HIT_INDEX    = $60ae                 ; w7e60ae: swdtech hit index ($c5)
GA_MAINSCREEN   = $898d                 ; battlefield main screen ($212c)
GA_SUBSCREEN    = $898e                 ; battlefield subscreen ($212d)
GA_MATH_HDMA    = $8993                 ; colour math hdma data ($212f-$2132)
GA_PAL          = $7e7e00               ; palettes, and their copy
GA_PAL_COPY     = $7e7c00

GA_LEVIATHAN_PIC = $01c7                ; monster graphics 455 (gba_monster_gfx.py)
GA_CACTUAR_PIC  = $01c9                 ; 457 (the big Cactuar, Advance's 417)
GA_GILGAMESH_PIC = $01ca                ; 458 (Advance's 418)
GA_DIABOLOS_PIC = $01c8                 ; 456 (Advance's 416)
GA_WINDOW_UPDATE = $6197                ; w7e6197: copy the window positions in nmi
GA_PORTAL       = $961b                 ; unused on the SNES (Advance's $95f0): Diabolos'
                                        ; portal open; bit 7: bg1 moved to the subscreen
GA_ENKIDU_PIC   = $01cb                 ; 459 (Advance's 419, Gilgamesh's companion)

.import RNGTbl

; ------------------------------------------------------------------------------

; [ battle animation command $80/$8d+ (AnimCmd00Ex in btlgfx/anim_cmd.asm) ]

; a = sub-command; back to AnimCmd00Ret (ldx wAnimThreadPtr, rts)

.proc AnimCmd00Ex_ext
.ifdef GBA_SUMMONS
        cmp     #$8d
        jeq     Prio
        cmp     #$8e
        beq     Vec
        cmp     #$90
        beq     Reload
        cmp     #$92
        jeq     Tilemap
        cmp     #$93
        jeq     Picture2
        cmp     #$94
        jeq     DiabolosBG3
        cmp     #$95
        jeq     WindowsOff
        cmp     #$af
        jeq     JumpN
.endif
        jml     AnimCmd00Ret            ; not used by the ported scripts

.ifdef GBA_SUMMONS
; $80/$8e: vector value = random AND b1
Vec:    ldx     GA_THREAD_PTR
        phx
        lda     GA_RAND_INDEX
        tax
        inc     GA_RAND_INDEX
        lda     f:RNGTbl,x
        plx
        ldy     #1
        and     [GA_SCRIPT_PTR],y
        sta     GA_VEC,x
        stz     GA_VEC+1,x
        jmp     Next

; $80/$90: reload a layer's graphics
Reload: ldy     #1
        lda     [GA_SCRIPT_PTR],y
        cmp     #1
        beq     ReloadBG1
        cmp     #3
        beq     ReloadBG3
        ldx     GA_PROP_SPRITE
        cpx     #$ffff
        jeq     Next
        c1call  LoadAnimGfxProp
        ldx     GA_GFX_SIZE
        stx     GA_SPRITE_SIZE
        ldx     GA_GFX_INDEX
        c1call  LoadSpriteAnimGfx
        lda     #0
        xba
        lda     GA_PROP_SPR_PAL
        c1call  LoadSpriteAnimPal
        jmp     Next
ReloadBG1:   ldx     GA_PROP_BG1
        cpx     #$ffff
        jeq     Next
        c1call  LoadAnimGfxProp
        ldx     GA_GFX_SIZE
        stx     GA_BG1_SIZE
        ldx     GA_GFX_INDEX
        c1call  LoadBG1AnimGfx
        jmp     Next
ReloadBG3:   ldx     GA_PROP_BG3
        cpx     #$ffff
        jeq     Next
        c1call  LoadAnimGfxProp
        ldx     GA_GFX_SIZE
        stx     GA_BG3_SIZE
        ldx     GA_GFX_INDEX
        c1call  LoadBG3AnimGfx
        c1call  LoadBG3AnimFrames
        c1call  _c19e80
        jmp     Next

; $80/$92: battlefield tilemap size
Tilemap:
        ldy     #1
        lda     [GA_SCRIPT_PTR],y
        bit     #$40
        beq     :+
        and     #$03
        sta     $10
        lda     GA_BG3_MAP
        and     #$fc
        ora     $10
        sta     GA_BG3_MAP
        jmp     Next
:       bit     #$80
        jeq     Next
        and     #$03
        sta     $10
        lda     GA_BG1_MAP
        and     #$fc
        ora     $10
        sta     GA_BG1_MAP

; $80/$93: change the picture to Gilgamesh's companion (Advance runs its
; init type $83 here: picture 419 and its palette); no argument
Picture2:
        ldx     #GA_ENKIDU_PIC
        jsl     LoadSummonGfxBG1_far
        c2call  LoadSummonPalBG1
        jml     AnimCmd00Ret

; $80/$94: Diabolos' art over the bg3 tiles (the sphere) and its palette
DiabolosBG3:
        ldx     #.loword(DiabolosBG3Gfx)
        lda     #^DiabolosBG3Gfx
        ldy     #.loword(DiabolosBG3Pal)
        jsr     LoadBG3Art
        jml     AnimCmd00Ret

; $80/$95: the circle window off (both window selects $33, no more window
; position updates)
WindowsOff:
        lda     #$33
        sta     f:hW12SEL
        sta     f:hW34SEL
        stz     GA_WINDOW_UPDATE
        lda     GA_PORTAL               ; bg1 back on the main screen, no colour
        bpl     :+                      ; math (as the summon intro left it)
        lda     GA_MAINSCREEN
        ora     #$01
        sta     GA_MAINSCREEN
        lda     #$02
        sta     $10
        stz     $11
        lda     #0
        jsl     SetColorMathHDMA_far
:       stz     GA_PORTAL
        jml     AnimCmd00Ret

; $80/$af: jump by the hit counter (Advance's $c5)
JumpN:  ldy     #1
        lda     [GA_SCRIPT_PTR],y       ; last index
        cmp     GA_HIT_INDEX
        bcc     :+                      ; counter past the table: last entry
        lda     GA_HIT_INDEX
:       inc     GA_HIT_INDEX
        rep     #$20
        .a16
        and     #$00ff
        asl
        inc2                            ; table at +2
        tay
        lda     [GA_SCRIPT_PTR],y
        dec                             ; the script loop steps over one byte
        sta     GA_SCRIPT_PTR
        lda     #0                      ; the engine keeps the high byte of A clear
        sep     #$20
        .a8
        jml     AnimCmd00Ret

; $80/$8d: layer priorities
Prio:   ldy     #1
        lda     [GA_SCRIPT_PTR],y
        lsr2
        and     #$03
        sta     $12                     ; bg3 priority
        lda     [GA_SCRIPT_PTR],y
        lsr6                            ; bg1 priority
        cmp     $12
        jcc     Next                    ; bg1 in front: nothing to do
        lda     GA_MATH_HDMA+2          ; colour math layers ($2131)
        bit     #$04
        jeq     PrioPortal              ; bg3 not blended
        and     #$c0                    ; keep add/sub and half
        sta     $11
        lda     GA_SUBSCREEN
        and     #$1f
        ora     $11
        sta     $11                     ; math on the old subscreen layers
        lda     GA_MATH_HDMA+1
        sta     $10                     ; $2130 as it was
        lda     GA_MAINSCREEN           ; bg3 off the main screen
        and     #<~$04
        sta     GA_MAINSCREEN
        lda     #$04                    ; bg3 alone on the subscreen
        jsl     SetColorMathHDMA_far
        jmp     Next

; no colour math: inside Diabolos' portal (circle window 2 on bg1 and bg3)
; Advance draws bg1 over the bg3 starfield. Mode 1 can't put bg3 under bg1
; and over bg2, and the window selects also cover the menu, so: bg3 stays on
; top, bg1 goes to the subscreen and is added to bg3 (the starfield is black
; with stars: Diabolos shows through it, inside the circle only)
PrioPortal:
        lda     GA_PORTAL
        jeq     Next                    ; no portal: bg3 stays on top
        ora     #$80                    ; (WindowsOff undoes it)
        sta     GA_PORTAL
        lda     GA_MAINSCREEN           ; bg1 off the main screen
        and     #<~$01
        sta     GA_MAINSCREEN
        lda     #$02                    ; add the subscreen
        sta     $10
        lda     #$04                    ; to bg3
        sta     $11
        lda     #$01                    ; bg1 alone on the subscreen
        jsl     SetColorMathHDMA_far
        jmp     Next

; skip the argument
Next:   ldy     GA_SCRIPT_PTR
        iny
        sty     GA_SCRIPT_PTR
        jml     AnimCmd00Ret
.endif
.endproc

; ------------------------------------------------------------------------------

; [ summon animation: base of the animation properties (MagicCmdAnim) ]

; y = 0; sets $1e (0, or 256 animations on when the command is marked)

.proc MagicAnimBase_ext
        php
        sep     #$20
        rep     #$10
        .a8
        .i16
        ldy     #1                      ; only the summon command carries the
        lda     (GA_CMD_PTR),y          ; mark: Dance and Rage come through here
        cmp     #BATTLE_CMD::SUMMON     ; with their own 4th byte (Dance: $ff)
        bne     @Base
        ldy     #3
        lda     (GA_CMD_PTR),y
        bpl     @Base
        and     #$7f
        sta     (GA_CMD_PTR),y
        ldy     #256 * 14
        bra     :+
@Base:  ldy     #0
:       sty     $1e
        ldy     #0
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ battle animation init type $7f: the Advance espers ]

; Advance gives each esper an init type of its own ($80-$85); the port's
; table ends at $7f, so $7f picks the esper by the bg1 script being played

.proc AnimTypeEx_ext
.ifdef GBA_SUMMONS
        lda     #0                      ; no portal unless Diabolos opens one
        sta     f:$7e0000+GA_PORTAL
        ldx     GA_PROP_BG1
        cpx     #$028a
        jeq     AnimTypeLeviathan
        cpx     #$028d
        jeq     AnimTypeCactuar
        cpx     #$028f
        jeq     AnimTypeCactuarBig
        cpx     #$0292
        jeq     AnimTypeDiabolos
        cpx     #$0295
        jeq     AnimTypeGilgamesh
        cpx     #$0299
        jeq     AnimTypeGilgamesh
.endif
        rtl
.endproc

; [ Cactuar, 10,000 Needles (Advance's init type $81) ]

; the big Cactuar's picture, and the needles as sprite tiles $80-$ff (vram
; $2800, 16 colours in palette 11), as Advance copies them over the sprite
; animation tiles

.proc AnimTypeCactuarBig
.ifdef GBA_SUMMONS
        lda     #3
        sta     $26
        lda     #7
        c2call  CopyThread
        lda     #8
        c2call  SetNumThreads
        ldx     #GA_CACTUAR_PIC
        jsl     LoadSummonGfxBG1_far
        c2call  LoadSummonPalBG1
        ldx     #.loword(CactuarBigObjGfx)
        lda     #^CactuarBigObjGfx
        ldy     #.loword(CactuarBigObjPal)
        jmp     LoadObjArt
.else
        rtl
.endif
.endproc

; [ Diabolos (Advance's init type $84) ]

; his picture seen through the vanilla circle window (window 2, inverted, on
; bg1 and bg3; bg2 keeps window 1), his art as sprite tiles $80-$ff

.proc AnimTypeDiabolos
.ifdef GBA_SUMMONS
        lda     #8
        sta     $26
        lda     #5
        c2call  CopyThread
        lda     #6
        c2call  SetNumThreads
        ldx     #GA_DIABOLOS_PIC
        jsl     LoadSummonGfxBG1_far
        c2call  LoadSummonPalBG1
        c2call  InitCircle
        lda     #$3c                    ; bg1: window 2 inverted, bg2: window 1
        sta     f:hW12SEL
        lda     #$cc                    ; bg3 (and bg4): window 2 inverted
        sta     f:hW34SEL
        lda     #2                      ; portal open (Advance: $95f0 = 2)
        sta     f:$7e0000+GA_PORTAL
        ldx     #.loword(DiabolosObjGfx)
        lda     #^DiabolosObjGfx
        ldy     #.loword(DiabolosObjPal)
        jmp     LoadObjArt
.else
        rtl
.endif
.endproc

; [ Gilgamesh (Advance's init type $82) ]

; his picture, and the swords as sprite tiles $80-$ff (palette 11)

.proc AnimTypeGilgamesh
.ifdef GBA_SUMMONS
        lda     #8
        sta     $26
        lda     #5
        c2call  CopyThread
        lda     #6
        c2call  SetNumThreads
        ldx     #GA_GILGAMESH_PIC
        jsl     LoadSummonGfxBG1_far
        c2call  LoadSummonPalBG1
        ldx     #.loword(GilgameshObjGfx)
        lda     #^GilgameshObjGfx
        ldy     #.loword(GilgameshObjPal)
        jmp     LoadObjArt
.else
        rtl
.endif
.endproc

.ifdef GBA_SUMMONS
; [ esper art as sprite tiles $80-$ff and its palette as palette 11 ]

; x = art (4 KB, SNES 4bpp), a = its bank, y = palette (16 colours, same bank);
; ends with rtl (for the init routines)

.proc LoadObjArt
        phy
        pha
        ldy     #$1000
        sty     $10
        ldy     #$2800
        jsl     WaitTfrVRAM_far
        pla
        sta     $12                     ; palette: [$10] (bank, address)
        ply
        sty     $10
        ldy     #0
:       lda     [$10],y
        tyx
        sta     f:GA_PAL+$160,x         ; palette 11 (sprite palette 3)
        sta     f:GA_PAL_COPY+$160,x
        iny
        cpy     #32
        bne     :-
        rtl
.endproc
.endif

; [ Cactuar, 1000 Needles (Advance's init type $80) ]

; the picture is the vanilla Cactrot sprite (monster graphics $4c)

.proc AnimTypeCactuar
.ifdef GBA_SUMMONS
        lda     #6
        sta     $26
        lda     #6
        c2call  CopyThread
        lda     #7
        c2call  SetNumThreads
        ldx     #$004c
        jsl     LoadSummonGfxBG1_far
        c2call  LoadSummonPalBG1
.endif
        rtl
.endproc

; [ Leviathan (Advance's init type $85) ]

.proc AnimTypeLeviathan
.ifdef GBA_SUMMONS
        lda     #3
        sta     $26
        lda     #7
        c2call  CopyThread
        lda     #8
        c2call  SetNumThreads
        ldx     #GA_LEVIATHAN_PIC       ; the picture (bg1) and its palette
        jsl     LoadSummonGfxBG1_far
        c2call  LoadSummonPalBG1
        ldx     #.loword(LeviathanBG3Gfx)   ; the wave: bg3 animation tiles
        lda     #^LeviathanBG3Gfx
        ldy     #.loword(LeviathanBG3Pal)
        jsr     LoadBG3Art
.endif
        rtl
.endproc

.ifdef GBA_SUMMONS
; [ esper art as bg3 animation tiles (vram $5000, 128 2bpp tiles) ]

; x = art (2 KB, SNES 2bpp), a = its bank, y = palette (16 colours, same
; bank) -> palette 1 (bg3 palette 4 = its colours 0-3)

.proc LoadBG3Art
        phy
        pha
        ldy     #$0800
        sty     $10
        ldy     #$5000
        jsl     WaitTfrVRAM_far
        ldx     #32                     ; the last 16 bg3 tilemap entries ($57f0)
        stx     $10                     ; are not in the bg3 transfer and stay
        ldx     #.loword(BG3MapBlank)   ; $0000: tile 0 is now the esper's art
        ldy     #$57f0
        lda     #^BG3MapBlank
        jsl     WaitTfrVRAM_far
        pla
        sta     $12
        ply
        sty     $10
        ldy     #0
:       lda     [$10],y
        tyx
        sta     f:GA_PAL+$20,x
        sta     f:GA_PAL_COPY+$20,x
        iny
        cpy     #32
        bne     :-
        rts
.endproc
.endif

.ifdef GBA_SUMMONS
.segment "summon_ex_gfx"                ; aligned to $1000: the 4 KB art first so
CactuarBigObjGfx:                       ; that no single transfer crosses a bank
        .incbin "assets/data/btlgfx/summon_ex/obj_cactuar_big.4bpp"
GilgameshObjGfx:                        ; (4 KB each: each in its own 4 KB block)
        .incbin "assets/data/btlgfx/summon_ex/obj_gilgamesh.4bpp"
DiabolosObjGfx:
        .incbin "assets/data/btlgfx/summon_ex/obj_diabolos.4bpp"
DiabolosBG3Gfx:                         ; (2 KB each, two in a 4 KB block)
        .incbin "assets/data/btlgfx/summon_ex/bg3_diabolos.2bpp"
LeviathanBG3Gfx:
        .incbin "assets/data/btlgfx/summon_ex/bg3_leviathan.2bpp"
CactuarBigObjPal:
        .incbin "assets/data/btlgfx/summon_ex/obj_cactuar_big.pal"
GilgameshObjPal:
        .incbin "assets/data/btlgfx/summon_ex/obj_gilgamesh.pal"
DiabolosObjPal:
        .incbin "assets/data/btlgfx/summon_ex/obj_diabolos.pal"
DiabolosBG3Pal:
        .incbin "assets/data/btlgfx/summon_ex/bg3_diabolos.pal"
BG3MapBlank:
        .repeat 16
        .word   $01ee
        .endrep
LeviathanBG3Pal:
        .incbin "assets/data/btlgfx/summon_ex/bg3_leviathan.pal"
.endif
