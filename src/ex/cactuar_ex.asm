; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: ex/cactuar_ex.asm                                                    |
; |                                                                            |
; | description: kill counters and the Gigantuar encounter (Cactuar esper)     |
; +----------------------------------------------------------------------------+

; As in Advance: once 10 Cactrots are killed, stepping on world of ruin tile
; (63,192) starts formation $27f (Gigantuar) until extended bit $61 is set
; (by the magicite event on map $1af).  Winning that battle loads map $1af
; (8,8), whose trigger gives the Cactuar magicite.  Advance keeps a kill
; counter per monster; the SNES port keeps these two by id and the bestiary
; counters by entry, in the extended save block.

KILL_EX_CACTROT   = SAVE_EX_LIVE + $50  ; word, saturates at $7fff
KILL_EX_GIGANTUAR = SAVE_EX_LIVE + $52
GIGANTUAR_FORMATION = $027f
CACTUAR_TILE_X  = 63
CACTUAR_TILE_Y  = 192

; ------------------------------------------------------------------------------

; [ count killed monsters (start of the victory routine) ]

; As Advance (GBA $0f4b90, $0f4c30): each monster slot whose status 1 has
; wound, petrify or zombie ($c2) is counted when the battle is won (colosseum
; battles included).  Some formations also count slots that don't end that way
; (KillFormTbl), two count slot 1 as monster $119, and the last battle's first
; tier also counts monsters $157-$15f.  Not ported: Advance also counts slots
; 1-2 of formations $1b7 and $1dd from a battle graphics script command.
; Only the Cactrot and Gigantuar counters (by id) and the bestiary counters
; (by entry) are kept.  Both stop at $7fff.

.proc KillCountEx_ext
        php
        rep     #$30
        .a16
        .i16
        pha
        phx
        phy
        phb
        sep     #$20
        .a8
        lda     #$7e
        pha
        plb
        rep     #$20
        .a16

; look up the formation: y = forced slot mask (low byte), flags (high byte)
        ldy     #0
        ldx     #0
Find:   lda     f:KillFormTbl,x
        cmp     #$ffff
        beq     Found
        cmp     a:$3ed4                 ; battle index
        bne     :+
        lda     f:KillFormTbl+2,x
        tay
        bra     Found
:       inx4
        bra     Find
Found:  tya
        bit     #KILL_FORM_TIER
        beq     :+
        ldx     #$0157
Tier:   phx
        phy
        txa
        jsr     CountMonster
        ply
        plx
        inx
        cpx     #$0160
        bne     Tier
:       ldx     #0                      ; monster slot * 2
Loop:   lda     a:$3eec,x               ; monster status 1
        and     #$00c2
        bne     Count
        tya
        and     f:SlotBitTbl,x
        beq     Next
Count:  cpx     #0                      ; slot 1 as monster $119, even if empty
        bne     :+
        tya
        bit     #KILL_FORM_SUBST
        beq     :+
        lda     #$0119
        bra     Kill
:       lda     a:$2001,x               ; monster id ($ffff = empty slot)
        cmp     #$ffff
        beq     Next
Kill:   phx
        phy
        jsr     CountMonster
        ply
        plx
Next:   inx2
        cpx     #12
        bne     Loop
        plb
        ply
        plx
        pla
        plp
        rtl
.endproc

; [ count one kill of monster a ]

.a16
.i16
.proc CountMonster
        cmp     #MONSTER::CACTROT
        bne     :+
        ldx     #KILL_EX_CACTROT - SAVE_EX_LIVE
        jsr     IncCounter
        lda     #MONSTER::CACTROT
        bra     Entry
:       cmp     #MONSTER::GIGANTUAR
        bne     Entry
        ldx     #KILL_EX_GIGANTUAR - SAVE_EX_LIVE
        jsr     IncCounter
        lda     #MONSTER::GIGANTUAR
Entry:  cmp     #BESTIARY_ID_COUNT
        bcs     Done
        asl
        tax
        lda     f:BestiaryRev,x         ; bestiary entry ($ffff = not listed)
        cmp     #BESTIARY_COUNT
        bcs     Done
        asl
        clc
        adc     #BESTIARY_KILLS - SAVE_EX_LIVE
        tax
        jsr     IncCounter
Done:   rts
.endproc

; [ add 1 to the counter at SAVE_EX_LIVE + x, up to $7fff; bit 15 is kept ]

.a16
.i16
.proc IncCounter
        lda     f:SAVE_EX_LIVE,x
        and     #$7fff
        cmp     #$7fff
        beq     :+
        lda     f:SAVE_EX_LIVE,x
        inc     a
        sta     f:SAVE_EX_LIVE,x
:       rts
.endproc

; formation, then forced slots (bit n = slot n+1) and KILL_FORM_* flags
KILL_FORM_SUBST = $0100                 ; slot 1 counts as monster $119
KILL_FORM_TIER  = $0200                 ; also count monsters $157-$15f

KillFormTbl:
        .word   $0183, %000001
        .word   $01a8, KILL_FORM_SUBST
        .word   $01b0, %000011
        .word   $01b1, %000011
        .word   $01b3, %000111
        .word   $01ba, %001011
        .word   $01c4, KILL_FORM_SUBST
        .word   $01cb, %011101
        .word   $01ce, %011001
        .word   $01d7, KILL_FORM_TIER | %000001
        .word   $01db, %000001
        .word   $01e4, %001011
        .word   $0273, %000011
        .word   $0275, %000001
        .word   $ffff

SlotBitTbl:
        .word   $01, $02, $04, $08, $10, $20

; monster id -> bestiary entry (tools/gen_advance_events.py)
BestiaryRev:
        .incbin "assets/data/battle_ex/bestiary_rev.bin"

; ------------------------------------------------------------------------------

; [ world map random battle check (CheckBattleWorld + Gigantuar) ]

; Called from MovePlayer after PushDP, in place of CheckBattleWorld_ext.
; Returns a = 1 if a battle starts (formation in $11e0), else 0.  The world
; dp is saved at $0a00, so $0ae0/$0ae2 = tile x/y.  Advance checks this before
; the random roll, so the encounter is certain on that tile.

.proc CheckBattleWorldEx_ext
        jsl     CheckBattleWorld_ext    ; also sets the battle bg
        php
        sep     #$20
        .a8
        pha
        lda     f:$001f64
        cmp     #$01
        bne     No
        lda     f:$001f65
        and     #$01
        bne     No                      ; world of ruin only
        lda     f:XBIT_EX + ($61 >> 3)
        bit     #$02
        bne     No                      ; cactuar already obtained
        lda     f:$000ae0
        cmp     #CACTUAR_TILE_X
        bne     No
        lda     f:$000ae2
        cmp     #CACTUAR_TILE_Y
        bne     No
        rep     #$20
        .a16
        lda     f:KILL_EX_CACTROT
        cmp     #10
        bcc     No16
        lda     #GIGANTUAR_FORMATION
        sta     f:$0011e0
        sep     #$20
        .a8
        lda     f:$001ed7
        and     #$10
        lsr
        sta     f:$0011e4
        pla
        lda     #1
        plp
        rtl
No16:   sep     #$20
No:     pla
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ world map: after a random battle ]

; Called from the world main loop before ReloadMap (party not defeated).  As
; in Advance: after formation $27f with a Gigantuar killed, the world map
; reloads with a script that loads map $1af; after any world battle with 10
; Cactrots killed, extended bit $62 is set.

.proc WorldBattleEndEx_ext
        php
        rep     #$20
        .a16
        lda     f:$0011e0
        cmp     #GIGANTUAR_FORMATION
        bne     :+
        lda     f:KILL_EX_GIGANTUAR
        beq     :+
        lda     #0
        sta     f:$0011e0
        lda     #.loword(CactuarScene)
        sta     f:$0011fd               ; world script (see InitWorld)
        sep     #$20
        .a8
        lda     #^CactuarScene & $7f    ; bit 7 clear: vehicle script mode
        sta     f:$0011ff
        rep     #$20
        .a16
:       lda     f:KILL_EX_CACTROT
        cmp     #10
        bcc     :+
        sep     #$20
        .a8
        lda     f:XBIT_EX + ($62 >> 3)
        ora     #$04
        sta     f:XBIT_EX + ($62 >> 3)
:       plp
        rtl
.endproc

; ------------------------------------------------------------------------------
