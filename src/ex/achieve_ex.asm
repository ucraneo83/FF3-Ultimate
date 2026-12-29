; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: ex/achieve_ex.asm                                                    |
; |                                                                            |
; | description: achievements (the Steam edition's, less Customer Appreciation: 27): unlocking              |
; +----------------------------------------------------------------------------+

; The main menu's Achievements entry (in Advance's Quicksave place) lists
; them (menu/achieve.asm). Unlocked ones are kept per save file in the
; extended save block (ACH_GOT, 27 bits, achievement n = bit n - 1, in the
; list's order: FINAL FANTASY VI Master first); nothing
; is shown when one unlocks. AchEval_ext checks them all from the saved data:
; every 32 field frames and when the list opens. Three need battle hooks,
; which keep their progress in the block too: the slot results seen, the
; desperation attacks seen and the colosseum wins.

.a8
.i16

ACH_TMP         = 1                     ; scratch: 4 bytes on the stack, direct page
                                        ; (not in the save ram: it would be written
                                        ; all the time, to the card on an FXPak)
ACH_RAGES       = 254                   ; all Gau can learn: monsters < 256 in
                                        ; formations < $200 without the no-veldt
                                        ; flag, all but Siegfried and Chupon
ACH_CHESTS      = 206                   ; of the 262 treasure bits in the 33 bytes
                                        ; counted (the original chests; 21 of the
                                        ; Dragons' Den's have higher bits)
ACH_COLOS_WINS  = 10
ACH_MAP_FLOAT   = 394                   ; the Floating Continent: after the last
                                        ; Ultros fight (event battle 107)
ACH_ALL         = (1 << ACH_COUNT_EX) - 1
ACH_COUNT_EX    = 27
ACH_VER_VALUE   = 4                     ; ACH_GOT's order and ACH_SLOT's bits
                                        ; (1-3: 2026-12-08 test builds)

.segment "ex_code"

; ------------------------------------------------------------------------------

; [ field: every frame (field/reset.asm) ]

.proc AchFieldFrame_ext
        php
        shorta
        lda     f:$7e0046               ; vblank counter (a frame missed by lag does
        and     #$1f                    ; no harm: the conditions last)
        bne     :+
        jsl     AchEval_ext
:       plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ battle: slot reels x (battle/action_2.asm) ]

; x = the reels (btlgfx GetSlotAttack): 0 7-7-bar, 1-6 three of a symbol (7,
; dragon, bar, airship, chocobo, diamond), 7 no match; bits 0-5 = 1-6
.proc AchSlot_ext
        php
        longi
        shorta
        pha
        txa
        dec
        cmp     #6
        bcs     :+
        phx
        longa
        and     #$0007
        tax
        shorta
        lda     f:AchBitTbl,x
        ora     f:ACH_SLOT
        sta     f:ACH_SLOT
        plx
:       pla
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ battle: desperation attack a (battle/battle_cmd.asm) ]

; 12: terra to mog, then gogo
.proc AchDesp_ext
        php
        longi
        shorta
        pha
        phx
        sec
        sbc     #ATTACK::FIRST_DESPERATION
        cmp     #12
        bcs     @Done
        longa
        and     #$00ff
        asl
        tax
        lda     f:AchWordBit,x
        ora     f:ACH_DESP
        sta     f:ACH_DESP
@Done:  shorta
        plx
        pla
        plp
        rtl
.endproc

AchWordBit:
        .repeat 16, i
        .word   1 << i
        .endrep

; ------------------------------------------------------------------------------

; [ battle: a colosseum win (battle/win.asm) ]

.proc AchColos_ext
        php
        shorta
        pha
        lda     f:ACH_COLOS
        inc
        beq     :+                      ; stays at 255
        sta     f:ACH_COLOS
:       pla
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ check every achievement ]

.proc AchEval_ext
        php
        longa
        longi
        pha
        phx
        phy
        phd
        pea     0                       ; ACH_TMP
        pea     0
        tsc
        tcd
        lda     f:SAVE_EX_MAGIC
        cmp     #SAVE_EX_MAGIC_VALUE
        jne     Done
        shorta
        lda     f:ACH_VER               ; another order: work them out again
        cmp     #ACH_VER_VALUE
        beq     :+
        lda     #ACH_VER_VALUE
        sta     f:ACH_VER
        lda     #0
        sta     f:ACH_GOT
        sta     f:ACH_GOT+1
        sta     f:ACH_GOT+2
        sta     f:ACH_GOT+3
        sta     f:ACH_SLOT              ; (test builds counted other results)
:       ldx     #0                      ; achievement index
Loop:   phx
        longa
        txa
        asl
        tax
        shorta
        jsr     (.loword(AchTestTbl),x) ; carry set: unlocked
        plx
        bcc     Next
        phx
        txa
        jsr     AchSetBit
        plx
Next:   inx
        cpx     #ACH_COUNT_EX
        bne     Loop
; all the others: the master
        longa
        lda     f:ACH_GOT
        ora     #$0001                  ; (the master's own bit)
        cmp     #.loword(ACH_ALL)
        bne     Done
        lda     f:ACH_GOT+2
        cmp     #.hiword(ACH_ALL)
        bne     Done
        shorta
        lda     #0
        jsr     AchSetBit
Done:   longa
        pla
        pla
        pld
        ply
        plx
        pla
        plp
        rtl
.endproc

; [ set achievement bit a (a8) ]
.proc AchSetBit
        .a8
        pha
        lsr
        lsr
        lsr
        longa
        and     #$00ff
        tay
        lda     1,s
        and     #$0007
        tax
        shorta
        pla
        lda     f:AchBitTbl,x
        tyx
        ora     f:ACH_GOT,x
        sta     f:ACH_GOT,x
        rts
.endproc

AchBitTbl:      .byte   $01, $02, $04, $08, $10, $20, $40, $80

; ------------------------------------------------------------------------------

; tests (a8 i16; x, y free): carry set if unlocked
AchTestTbl:
        .addr   AchNo                   ; master (AchEval_ext)
        .addr   AchTerra
        .addr   AchLocke
        .addr   AchAllChars
        .addr   AchDreams
        .addr   AchRelm
        .addr   AchMog
        .addr   AchUmaro
        .addr   AchGogo
        .addr   AchTools
        .addr   AchBlitz
        .addr   AchBushido
        .addr   AchRage
        .addr   AchSlots
        .addr   AchLore
        .addr   AchDesp
        .addr   AchRuin
        .addr   AchCleared
        .addr   AchGil
        .addr   AchChests
        .addr   AchEspers
        .addr   AchColos
        .addr   AchUltros
        .addr   AchDeathgaze
        .addr   AchDen
        .addr   AchShrine
        .addr   AchOmega
.assert (* - AchTestTbl) / 2 = ACH_COUNT_EX, error, "AchTestTbl"

.a8

; carry set if all bits of mask are set in the byte at addr (the masked
; byte is at most the mask: cmp sets carry only when equal)
.macro ach_bits addr, mask
        lda     f:addr
        and     #mask
        cmp     #mask
        rts
.endmac

AchYes: sec
        rts
AchNo:  clc
        rts

AchTerra:       ach_bits $7e1e80 + ($0070 >> 3), 1 << ($0070 & 7)
AchLocke:       ach_bits $7e1edc, $02
AchRelm:        ach_bits $7e1edd, $01
AchMog:         ach_bits $7e1edd, $04
AchGogo:        ach_bits $7e1edd, $10
AchUmaro:       ach_bits $7e1edd, $20
AchBlitz:       ach_bits $7e1d28, $ff
AchBushido:     ach_bits $7e1cf7, $ff
AchSlots:       ach_bits ACH_SLOT, $3f
AchCleared:     ach_bits SAVE_EX_FLAGS, SAVE_EX_FLAG_CLEARED
AchDeathgaze:   ach_bits $7e1a69 + 1, $20   ; bahamut (esper 13)
AchDen:         ach_bits XBIT_EX + ($08 >> 3), 1 << ($08 & 7)
AchOmega:       ach_bits XBIT_EX + ($5c >> 3), 1 << ($5c & 7)

; the Soul Shrine: switch $1e5 (set the first time all its battles are won;
; the event clears extended bit $7f when it ends), or $7f itself
AchShrine:
        lda     f:$7e1e80 + ($1e5 >> 3)
        and     #1 << ($1e5 & 7)
        beq     :+
        sec
        rts
:       ach_bits XBIT_EX + ($7f >> 3), 1 << ($7f & 7)

AchNo3: clc
        rts

; all 14 characters available
AchAllChars:
        lda     f:$7e1ede
        cmp     #$ff
        bne     AchNo3
        ach_bits $7e1edf, $3f

; switches $24, $26, $27 and $28
AchDreams:
        lda     f:$7e1e84
        and     #$d0
        cmp     #$d0
        bne     AchNo3
        ach_bits $7e1e85, $01

AchLore:
        lda     f:$7e1d29
        and     f:$7e1d2a
        and     f:$7e1d2b
        cmp     #$ff
        rts

AchDesp:
        longa
        lda     f:ACH_DESP
        and     #$0fff
        cmp     #$0fff
        shorta
        rts

AchColos:
        lda     f:ACH_COLOS
        cmp     #ACH_COLOS_WINS
        rts

; espers 0-30; odin (11) or raiden (12): the ancient castle turns the one into
; the other, so that no game has both
AchEspers:
        lda     f:$7e1a69 + 1
        bit     #$18
        beq     AchNo3
        ora     #$18
        and     f:$7e1a69
        and     f:$7e1a6b
        cmp     #$ff
        bne     AchNo3
        ach_bits $7e1a6c, $7f

AchYes4: sec
        rts
AchNo4: clc
        rts

; the last ultros fight won: on the floating continent, or already in the world
; of ruin (a save from another version, past the place)
AchUltros:
        longa
        lda     f:$7e1f64
        and     #$01ff
        cmp     #ACH_MAP_FLOAT
        shorta
        beq     AchYes4
; switch $a4: the world of ruin, set as celes wakes on the solitary island
AchRuin:        ach_bits $7e1e80 + ($00a4 >> 3), 1 << ($00a4 & 7)

; gil >= 1,000,000 ($0f4240)
AchGil:
        lda     f:$7e1862
        cmp     #$0f
        bcc     AchNo4
        bne     AchYes4
        longa
        lda     f:$7e1860
        cmp     #$4240
        shorta
        rts

AchRage:
        ldx     #$1d2c
        ldy     #32
        jsr     AchPopCount
        .a16
        cmp     #ACH_RAGES
        shorta
        rts

AchChests:
        ldx     #$1e40
        ldy     #(258 + 7) / 8
        jsr     AchPopCount
        .a16
        cmp     #ACH_CHESTS
        shorta
        rts

; all 8 tools ($a3-$aa with the 9th bit clear) in the inventory
AchTools:
        lda     #0
        sta     z:ACH_TMP
        ldx     #0
@Loop:  lda     f:$7e1869,x
        sec
        sbc     #ITEM::NOISEBLASTER
        cmp     #8
        bcs     @Next
        sta     z:ACH_TMP+1             ; tool 0-7
        phx
        longa
        txa
        lsr
        lsr
        lsr
        tay                             ; 9th bit: byte x / 8, bit x % 8
        txa
        and     #$0007
        tax
        shorta
        lda     f:AchBitTbl,x
        tyx
        and     f:$7e0000+ITEM_HI_INV,x
        beq     @Tool
        plx
        bra     @Next
@Tool:  longa
        lda     z:ACH_TMP+1
        and     #$0007
        tax
        shorta
        lda     f:AchBitTbl,x
        ora     z:ACH_TMP
        sta     z:ACH_TMP
        plx
@Next:  inx
        cpx     #256
        bne     @Loop
        lda     z:ACH_TMP
        cmp     #$ff
        rts

; the bits set in y bytes at $7e:x; out: a16 = the count
.proc AchPopCount
        .a8
        longa
        lda     #0
        sta     z:ACH_TMP+2
@Byte:  lda     f:$7e0000,x
        phx
        and     #$00ff
        tax
        lda     f:AchPopTbl,x
        and     #$00ff
        clc
        adc     z:ACH_TMP+2
        sta     z:ACH_TMP+2
        plx
        inx
        dey
        bne     @Byte
        rts
.endproc

AchPopTbl:
        .repeat 256, i
        .byte   (i & 1) + (i >> 1 & 1) + (i >> 2 & 1) + (i >> 3 & 1) + (i >> 4 & 1) + (i >> 5 & 1) + (i >> 6 & 1) + (i >> 7 & 1)
        .endrep
