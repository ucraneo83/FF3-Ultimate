; ------------------------------------------------------------------------------
; FF6 Advance espers in battle: summoning Leviathan, Cactuar, Diabolos and
; Gilgamesh (esper indices 27-30, see GENJU_EX).
;
; These espers have no attack id of their own: summoning esper 27-30 runs with
; attack id $51-$54 (= $36 + index, which are ninja tool ids) and the battle
; command SUMMON. While that is the case:
;   - LoadMagicProp loads the attack data from GenjuExProp instead of MagicProp
;     (GenjuExLoadProp_ext), choosing a variant in zb7 (GenjuExChoose_ext;
;     Gilgamesh picks one of four sword attacks at random)
;   - the animation command gets Advance's own summon animation (256+, when
;     the build has the GBA data: GBA_SUMMONS, ex/genju_anim_ex.asm) or a
;     borrowed SNES attack animation (GenjuExAnim_ext)
;   - the attack name is the esper's summon name (GenjuAttackName 27-30)
; The attack data comes from the GBA magic table (entries 283-289).
; ------------------------------------------------------------------------------

GENJU_EX_NUM = GENJU_EX::COUNT - ATTACK::NUM_GENJU     ; 4
GENJU_EX_ZB5 = $b5      ; battle direct page: command for the graphics script
GENJU_EX_ZB6 = $b6      ;                     attack for the graphics script
.include "src/text/genju_attack_name.inc"
GENJU_EX_ZB7 = $b7      ;                     parameter 4 (used for the variant)
GENJU_EX_GFX_ATTACK = $7e3a2a   ; w7e3a2a: attack byte of the graphics command

; ------------------------------------------------------------------------------

; mp cost and targetting of each esper (used by the menus and the battle list)
GenjuExMP:
        .byte   70, 50, 90, 99          ; leviathan, cactuar, diabolos, gilgamesh
GenjuExTarget:
        .byte   $6e, $6e, $6e, $6e      ; one side, init half, multi, enemy

; variant of each esper's attack, picked with a random byte r as on Advance
; (GBA 0x90a3a): pairs "r below" (0 = any r), variant
GenjuExPick:
        .byte   GenjuExPickLev - GenjuExPickList, GenjuExPickCac - GenjuExPickList
        .byte   GenjuExPickDia - GenjuExPickList, GenjuExPickGil - GenjuExPickList
GenjuExPickList:
GenjuExPickLev: .byte   0, 0                    ; leviathan: tidal wave
GenjuExPickCac: .byte   $ab, 1, 0, 7            ; cactuar: 1000 needles 171, 10,000 needles 85
GenjuExPickDia: .byte   0, 2                    ; diabolos: dark messenger
GenjuExPickGil: .byte   $49, 3, $92, 6, $db, 5, 0, 4   ; gilgamesh: 73/73/73/37 in 256

; attack data of each variant (14 bytes, same layout as MagicProp)
;   targetting, element, flags (3), mp, power, misc, hit rate,
;   special effect, status 1-2, status 3-4
GenjuExProp:
; 0: leviathan, tidal wave (water)
        .byte   $6e, $80, $80, $02, $20, 70, 130, $00, $00, $ff, $00, $00, $00, $00
; 1: cactuar, 1000 needles (blow fish effect: 1000 damage)
        .byte   $6e, $00, $80, $02, $20, 50, 1, $00, $00, ATTACK_SPECIAL_EFFECT::BLOW_FISH, $00, $00, $00, $00
; 2: diabolos, dark messenger (hp fraction, stamina defends; sap)
        .byte   $6e, $00, $c0, $02, $b0, 90, 15, $00, $00, $ff, $00, $40, $00, $00
; 3: gilgamesh, holy sword
        .byte   $6e, $20, $80, $02, $20, 99, 120, $00, $00, $ff, $00, $00, $00, $00
; 4: gilgamesh, 1 damage (excalipoor)
        .byte   $6e, $00, $80, $02, $20, 99, 1, $00, $00, ATTACK_SPECIAL_EFFECT::EXCALIPOOR, $00, $00, $00, $00
; 5: gilgamesh, power 99, ignores defense
        .byte   $6e, $00, $a0, $02, $20, 99, 99, $00, $00, $ff, $00, $00, $00, $00
; 6: gilgamesh, power 200, ignores defense
        .byte   $6e, $00, $a0, $02, $20, 99, 200, $00, $00, $ff, $00, $00, $00, $00
; 7: cactuar, 10,000 needles (9999 damage; gba magic 290)
        .byte   $6e, $00, $80, $02, $20, 50, 1, $00, $00, ATTACK_SPECIAL_EFFECT::NEEDLES_10000, $00, $00, $00, $00
GenjuExPropEnd:

; borrowed animation (attack id) of each variant
GenjuExAnim:
        .byte   ATTACK::EL_NINO         ; leviathan
        .byte   ATTACK::BLOW_FISH       ; cactuar
        .byte   ATTACK::QUARTR          ; diabolos
        .byte   ATTACK::RAIDEN          ; gilgamesh: holy sword
        .byte   ATTACK::ODIN            ;            1 damage
        .byte   ATTACK::ODIN            ;            power 99
        .byte   ATTACK::RAIDEN          ;            power 200
        .byte   ATTACK::BLOW_FISH       ; cactuar: 10,000 needles
; (only magic/summon animations work here: swdtech animations such as
; dispatch or cleave move the caster's sprite around and can hang the game)
GenjuExAnimEnd:

; Advance's own summon animations (animation 256 + n; 0: the borrowed one)
GenjuExOwnAnim:
        .byte   150, 151, 152        ; leviathan (406), cactuar (407), diabolos (408)
        .byte   153, 154, 155, 156   ; gilgamesh's four attacks (409-412)
        .byte   157                      ; cactuar 10,000 needles (413)

.assert (GenjuExPropEnd - GenjuExProp) = (GenjuExAnimEnd - GenjuExAnim) * 14, error, "GenjuExProp / GenjuExAnim mismatch"

; ------------------------------------------------------------------------------

; [ battle list: targetting and mp cost of an advance esper ]

;  A: esper index (27-30), 8-bit
; returns A: targetting, B: mp cost (like LoadMagicTargetFlags)

.proc GenjuExTargetMP_ext
        .a8
        php
        rep     #$10
        .i16
        phx
        sec
        sbc     #ATTACK::NUM_GENJU
        rep     #$20
        .a16
        and     #$00ff
        tax
        sep     #$20
        .a8
        lda     f:GenjuExMP,x
        xba
        lda     f:GenjuExTarget,x
        plx
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ summon command: choose the variant of an advance esper's attack ]

;  A: random number (8-bit); zb6: attack id $51-$54
; sets zb7 = variant (index into GenjuExProp / GenjuExAnim)

; [ attack name: the name of an advance esper's attack variant ]

;  A: esper attack name index (8-bit); zb7 = variant. Returns A.

.proc GenjuExNameIdx_ext
        .a8
        cmp     #GENJU_EX::LEVIATHAN
        bcc     :+
        lda     GENJU_EX_ZB7
        clc
        adc     #GENJU_ATTACK_NAME::ATTACK_LEVIATHAN
:       rtl
.endproc

; ------------------------------------------------------------------------------

.proc GenjuExChoose_ext
        .a8
        php
        rep     #$10
        .i16
        phx
        pha
        lda     GENJU_EX_ZB6
        sec
        sbc     #ATTACK::FIRST_NINJA
        rep     #$20
        .a16
        and     #$00ff
        tax
        sep     #$20
        .a8
        lda     f:GenjuExPick,x
        rep     #$20
        .a16
        and     #$00ff
        tax
        sep     #$20
        .a8
@Loop:  lda     f:GenjuExPickList,x     ; r below this (0 = any)?
        beq     @Take
        cmp     1,s                     ; the random byte
        beq     @Next
        bcs     @Take
@Next:  inx2
        bra     @Loop
@Take:  lda     f:GenjuExPickList+1,x
        sta     GENJU_EX_ZB7
        pla
        plx
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ load attack data of the chosen variant (zb7) to $7e11a0 ]

; replaces the MagicProp copy in LoadMagicProp (DB = $7e afterwards, as there)

.proc GenjuExLoadProp_ext
        php
        rep     #$30
        .a16
        .i16
        phx
        phy
        lda     GENJU_EX_ZB7
        and     #$00ff
        asl                             ; variant * 14 = * 16 - * 2
        pha
        asl3
        sec
        sbc     1,s
        tax
        pla
        txa
        clc
        adc     #.loword(GenjuExProp)
        tax
        ldy     #$11a0
        lda     #13
        mvn     #^GenjuExProp, #$7e
        ply
        plx
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ graphics command: use the borrowed animation for an advance esper ]

; called after zb4-zb7 are copied to w7e3a28-w7e3a2b

.proc GenjuExAnim_ext
        php
        rep     #$10
        .i16
        sep     #$20
        .a8
        phx
        lda     GENJU_EX_ZB5            ; magic, x-magic, summon: no mark unless
        cmp     #BATTLE_CMD::MAGIC      ; set below (the 4th byte is whatever the
        beq     :+                      ; last action left there; the graphics
        cmp     #BATTLE_CMD::X_MAGIC    ; code reads it for none of the three)
        beq     :+
        cmp     #BATTLE_CMD::SUMMON
        bne     :++
:       lda     f:GENJU_EX_GFX_ATTACK+1
        and     #$7f
        sta     f:GENJU_EX_GFX_ATTACK+1
:       jsr     SpellExIsCast           ; advance spell (src/ex/spells.asm)?
        bcs     spell_ex
        lda     GENJU_EX_ZB5
        cmp     #BATTLE_CMD::SUMMON
        bne     done
        lda     GENJU_EX_ZB6
        sec
        sbc     #ATTACK::FIRST_NINJA
        cmp     #GENJU_EX_NUM
        bcs     done
        rep     #$20
        .a16
        lda     GENJU_EX_ZB7
        and     #$00ff
        tax
        sep     #$20
        .a8
        lda     f:GenjuExAnim,x
        sta     f:GENJU_EX_GFX_ATTACK
.ifdef GBA_SUMMONS
        lda     f:GenjuExOwnAnim,x      ; Advance's own animation (256+)?
        beq     done
        sta     f:GENJU_EX_GFX_ATTACK
        lda     f:GENJU_EX_GFX_ATTACK+1 ; mark: MagicAnimBase_ext
        ora     #$80
        sta     f:GENJU_EX_GFX_ATTACK+1
.endif
done:   plx
        plp
        rtl

spell_ex:
        rep     #$20
        .a16
        lda     GENJU_EX_ZB6
        and     #$00ff
        sec
        sbc     #MAGIC_EX::FLOOD
        tax
        sep     #$20
        .a8
        lda     f:SpellExAnim,x
        sta     f:GENJU_EX_GFX_ATTACK
.ifdef GBA_SUMMONS
; Advance's own animation (414-416). The attack byte is first read for the
; caster's glow (vanilla: by attack range; Advance: Flood and Gravija black,
; Valor white/effect), so it gets a spell of that kind; the 4th byte carries
; the mark and which spell: MagicAnimBase_ext puts the animation in after
        lda     f:SpellExGlow,x
        sta     f:GENJU_EX_GFX_ATTACK
        txa
        ora     #$80
        sta     f:GENJU_EX_GFX_ATTACK+1
.endif
        bra     done
.endproc

.ifdef GBA_SUMMONS
; a spell with the caster's glow Advance gives each (black, black, white)
SpellExGlow:
        .byte   ATTACK::FIRE, ATTACK::FIRE, ATTACK::CURE
.endif

; ------------------------------------------------------------------------------
