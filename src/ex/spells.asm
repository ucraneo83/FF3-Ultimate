; ------------------------------------------------------------------------------
; FF6 Advance spells: Flood, Gravija, Valor (magic ids $36-$38, see MAGIC_EX).
;
; They share their ids with the ramuh / ifrit / shiva summon attacks. The
; context tells them apart:
;   - battle: command MAGIC / X_MAGIC is the spell, SUMMON is the esper
;   - menus: the magic list is the spell, the esper list is the esper
; Their data is SpellExProp, in bank c4 next to MagicProp: code that reads
; MagicProp+n,x reads it with x = id * 14 + SPELL_EX_PROP_OFS.
; Their learn % is in the extended save block: SPELL_EX_LEARN, 3 bytes per
; character (0-11), same format as $1a6e (0-100, $80 = just learned, $ff =
; learned).
; The data comes from the GBA magic table (entries 54-56).
; ------------------------------------------------------------------------------

.segment "spell_ex_prop"

; attack data (14 bytes, same layout as MagicProp)
;   targetting, element, flags (3), mp, power, misc, hit rate,
;   special effect, status 1-2, status 3-4
SpellExProp:
; $36: flood (water, all enemies, can't be reflected or dodged)
        .byte   $6e, $80, $00, $02, $20, 60, 100, $00, 150, $ff, $00, $00, $00, $00
; $37: gravija (hp fraction 14/16 of all enemies; stamina defends)
        .byte   $6e, $00, $40, $2a, $b0, 70, 14, $00, $00, $ff, $00, $00, $00, $00
; $38: valor (next physical hit of the target does triple damage)
        .byte   $29, $00, $00, $22, $20, 20, 0, $00, $00, ATTACK_SPECIAL_EFFECT::VALOR, $00, $00, $00, $00
SpellExPropEnd:

.assert SpellExPropEnd - SpellExProp = MAGIC_EX::COUNT * 14, error, "SpellExProp size"

; ------------------------------------------------------------------------------

        .segment "ex_code"

; borrowed battle animation (attack id) of each spell
SpellExAnim:
        .byte   ATTACK::AQUA_RAKE       ; flood
        .byte   ATTACK::QUARTR          ; gravija
        .byte   ATTACK::BERSERK         ; valor

; position of each spell type in the spell lists, for each spell order
; setting ($1d54 & 7): black, effect, white
SPELL_EX_NUM_BLACK = ATTACK::NUM_BLACK_MAGIC + 2        ; + flood, gravija
SPELL_EX_NUM_EFFECT = ATTACK::NUM_EFFECT_MAGIC + 1      ; + valor
SPELL_EX_NUM_WHITE = ATTACK::NUM_WHITE_MAGIC
.assert SPELL_EX_NUM_BLACK + SPELL_EX_NUM_EFFECT + SPELL_EX_NUM_WHITE = MAGIC_EX::END, error, "spell type counts"

SpellExOrderTbl:
        .byte   SPELL_EX_NUM_WHITE, SPELL_EX_NUM_WHITE + SPELL_EX_NUM_BLACK, 0  ; white, black, effect
        .byte   SPELL_EX_NUM_WHITE + SPELL_EX_NUM_EFFECT, SPELL_EX_NUM_WHITE, 0 ; white, effect, black
        .byte   0, SPELL_EX_NUM_BLACK, SPELL_EX_NUM_BLACK + SPELL_EX_NUM_EFFECT ; black, effect, white
        .byte   0, SPELL_EX_NUM_BLACK + SPELL_EX_NUM_WHITE, SPELL_EX_NUM_BLACK  ; black, white, effect
        .byte   SPELL_EX_NUM_EFFECT + SPELL_EX_NUM_WHITE, 0, SPELL_EX_NUM_EFFECT ; effect, white, black
        .byte   SPELL_EX_NUM_EFFECT, 0, SPELL_EX_NUM_EFFECT + SPELL_EX_NUM_BLACK ; effect, black, white
        .byte   SPELL_EX_NUM_WHITE, SPELL_EX_NUM_WHITE + SPELL_EX_NUM_BLACK, 0  ; (6, 7: as 0)
        .byte   SPELL_EX_NUM_WHITE, SPELL_EX_NUM_WHITE + SPELL_EX_NUM_BLACK, 0

; ------------------------------------------------------------------------------

; [ position of a spell in the spell list ]

;  A (8-bit): spell id ($00-$38)
;  X: spell order setting (low 3 bits used)
; returns A (8-bit): position (0-56). X, Y kept.

.proc SpellExOrderPos_ext
        .a8
        php
        rep     #$10
        .i16
        phx
        phy
        ldy     #0                      ; type 0: black
        cmp     #ATTACK::FIRST_EFFECT_MAGIC
        bcc     Add
        ldy     #2                      ; type 2: white
        cmp     #MAGIC_EX::FLOOD
        bcs     Ex
        cmp     #ATTACK::FIRST_WHITE_MAGIC
        bcc     Effect
        sbc     #ATTACK::FIRST_WHITE_MAGIC
        bra     Add
Effect: dey                             ; type 1: effect
        sec
        sbc     #ATTACK::FIRST_EFFECT_MAGIC
        bra     Add
Ex:     ldy     #1
        cmp     #MAGIC_EX::VALOR
        beq     Valor
        ldy     #0                      ; flood, gravija: black, after ultima
        sec
        sbc     #MAGIC_EX::FLOOD - ATTACK::NUM_BLACK_MAGIC
        bra     Add
Valor:  lda     #ATTACK::NUM_EFFECT_MAGIC       ; valor: effect, last
Add:    pha                             ; index in its type
        lda     4,s                     ; spell order setting (saved x)
        and     #$07
        sta     f:hWRMPYA
        lda     #3
        sta     f:hWRMPYB
        rep     #$20
        .a16
        tya
        nop
        clc
        adc     f:hRDMPYL               ; order * 3 + type
        tax
        sep     #$20
        .a8
        pla
        clc
        adc     f:SpellExOrderTbl,x
        ply
        plx
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ offset of a character's learn % of a spell in SPELL_EX_LEARN ]

;  A (8-bit): spell id ($36-$38), B: character (0-11)
; returns X = character * 3 + spell - $36, carry set if the character has no
; learn % (12+: gogo, umaro, ...). A, B, Y kept. 8-bit A, 16-bit X/Y.

.proc SpellExLearnOfs
        .a8
        .i16
        xba
        cmp     #CHAR_PROP::GOGO
        xba
        bcs     Done
        rep     #$20
        .a16
        pha                             ; 1,s: spell, 2,s: character
        and     #$ff00
        xba
        sta     f:hWRMPYA               ; (also writes hWRMPYB, set below)
        sep     #$20
        .a8
        lda     #3
        sta     f:hWRMPYB
        rep     #$20
        .a16
        lda     1,s
        and     #$00ff
        sec
        sbc     #MAGIC_EX::FLOOD
        nop
        clc
        adc     f:hRDMPYL
        tax
        pla
        sep     #$20
        .a8
        clc
Done:   rts
.endproc

; ------------------------------------------------------------------------------

; [ character index from a pointer to its spell row ]

;  A (16-bit): $1a6e + character * 54
; returns A (16-bit, high byte 0): character. 16-bit A.

.proc SpellExRowChar
        .a16
        sec
        sbc     #$1a6e
        phx
        ldx     #$ffff
:       inx
        sec
        sbc     #ATTACK::NUM_MAGIC
        bcs     :-
        txa
        plx
        rts
.endproc

; ------------------------------------------------------------------------------

; [ get the learn % of a spell ]

;  A (8-bit): spell id ($36-$38), B: character (0-11)
; returns A (8-bit): learn % (0 for characters 12+). X, Y kept.

.proc SpellExGetLearn_ext
        .a8
        php
        rep     #$10
        .i16
        phx
        jsr     SpellExLearnOfs
        lda     #0
        bcs     :+
        lda     f:SPELL_EX_LEARN,x
:       plx
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ get the learn % of a spell, character from its spell row pointer ]

;  A (8-bit): spell id ($36-$38)
;  +$f0 (direct page): $1a6e + character * 54 (battle InitSpellList and
;                      ValidateSpellList)
; returns A (8-bit): learn %. X, Y kept.

.proc SpellExRowLearn_ext
        .a8
        php
        rep     #$30
        .a16
        .i16
        phx
        and     #$00ff
        pha
        lda     $f0
        jsr     SpellExRowChar
        xba                             ; B = character
        ora     1,s                     ; A = spell
        sta     1,s
        pla
        sep     #$20
        .a8
        jsl     SpellExGetLearn_ext
        plx
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ battle won: add to the learn % of a spell (IncLearnMagic) ]

;  A (8-bit): learn rate (not 0), Y: spell id ($36-$38)
; direct page: +$f4 = $1a6e + character * 54, $fb = magic points,
; $f1 / $f0 = flags (as in IncLearnMagic)

.proc SpellExIncLearn_ext
        .a8
        php
        rep     #$10
        .i16
        phx
        phy
        pha                             ; learn rate
        rep     #$20
        .a16
        tya
        and     #$00ff
        pha
        lda     $f4
        jsr     SpellExRowChar
        xba
        ora     1,s
        sta     1,s
        pla                             ; A = spell, B = character
        sep     #$20
        .a8
        jsr     SpellExLearnOfs         ; (uses the multiplier too)
        pla                             ; learn rate
        bcs     Done
        sta     f:hWRMPYA
        lda     $fb                     ; magic points
        sta     f:hWRMPYB
        lda     f:SPELL_EX_LEARN,x      ; current learn %
        cmp     #$ff
        beq     Done                    ; already learned
        clc
        adc     f:hRDMPYL               ; + learn rate * magic points (low byte)
        bcs     :+
        cmp     #100
        bcc     :++
:       lda     #$80                    ; just learned (message after battle)
:       sta     f:SPELL_EX_LEARN,x
        lda     $f1
        tsb     $f0
Done:   ply
        plx
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ battle won: next spell just learned ]

; direct page +$f4 = $1a6e + character * 54
; returns A (8-bit): spell id ($36-$38) just learned (now marked learned), or
; $ff if none. X, Y kept.

.proc SpellExNextLearned_ext
        .a8
        php
        rep     #$10
        .i16
        phx
        rep     #$20
        .a16
        lda     $f4
        jsr     SpellExRowChar
        xba
        ora     #MAGIC_EX::VALOR
        sep     #$20
        .a8
Loop:   jsr     SpellExLearnOfs         ; A = spell, B = character
        bcs     None
        pha
        lda     f:SPELL_EX_LEARN,x
        cmp     #$80
        bne     Next
        lda     #$ff                    ; mark learned
        sta     f:SPELL_EX_LEARN,x
        pla
        bra     Done
Next:   pla
        dec
        cmp     #MAGIC_EX::FLOOD
        bcs     Loop
None:   lda     #$ff
Done:   plx
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ is the current battle attack an advance spell? ]

; zb5: battle command, zb6: attack id (battle direct page)
; carry set if the command is MAGIC / X_MAGIC and the attack is $36-$38

.proc SpellExIsCast
        .a8
        lda     $b5
        cmp     #BATTLE_CMD::MAGIC
        beq     :+
        cmp     #BATTLE_CMD::X_MAGIC
        bne     No
:       lda     $b6
        cmp     #MAGIC_EX::FLOOD
        bcc     No
        cmp     #MAGIC_EX::END
        bcs     No
        sec
        rts
No:     clc
        rts
.endproc

; ------------------------------------------------------------------------------
