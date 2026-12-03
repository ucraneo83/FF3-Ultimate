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
; counter per monster (bestiary); only the two used here are kept, in the
; extended save block.

KILL_EX_CACTROT   = SAVE_EX_LIVE + $50  ; word, saturates at $7fff
KILL_EX_GIGANTUAR = SAVE_EX_LIVE + $52
GIGANTUAR_FORMATION = $027f
CACTUAR_TILE_X  = 63
CACTUAR_TILE_Y  = 192

; ------------------------------------------------------------------------------

; [ count killed monsters (start of the victory routine) ]

; Advance counts each monster slot whose status 1 has wound, petrify or
; zombie ($c2) when the battle is won (colosseum battles included).

.proc KillCountEx_ext
        php
        rep     #$30
        .a16
        .i16
        pha
        phx
        ldx     #10
Loop:   lda     f:$7e3eec,x             ; monster status 1
        and     #$00c2
        beq     Next
        lda     f:$7e2001,x             ; monster id ($ffff = empty slot)
        cmp     #MONSTER::CACTROT
        bne     :+
        lda     f:KILL_EX_CACTROT
        cmp     #$7fff
        bcs     Next
        inc     a
        sta     f:KILL_EX_CACTROT
        bra     Next
:       cmp     #MONSTER::GIGANTUAR
        bne     Next
        lda     f:KILL_EX_GIGANTUAR
        cmp     #$7fff
        bcs     Next
        inc     a
        sta     f:KILL_EX_GIGANTUAR
Next:   dex2
        bpl     Loop
        plx
        pla
        plp
        rtl
.endproc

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
