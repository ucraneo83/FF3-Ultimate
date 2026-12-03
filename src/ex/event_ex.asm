; ------------------------------------------------------------------------------
; FF6 Advance event commands, called from the field module's event handlers.
; Field mode on entry: A 8-bit, X/Y 16-bit, data bank = field ram.
; ------------------------------------------------------------------------------

.a8
.i16

; [ event command $69: battle with a 16-bit formation ]

; like EventBattle + EventCmd_4d, with the formation given directly
; $eb = bs------ (b: disable blur, s: disable sound effect)
; $ec = battle bg ($3f = map default)
; +$ed = formation

.proc EventBattleEx_ext
        longa
        lda     $ed
        sta     f:$0011e0               ; formation
        shorta
        lda     $eb                     ; blur/sound flags
        and     #$c0
        sta     $078a
        lda     $ec                     ; battle bg
        and     #$3f
        cmp     #$3f
        bne     :+
        lda     $0522                   ; map default
        and     #$7f
:       sta     f:$0011e2
        lda     #0
        sta     f:$0011e3
        lda     $1ed7
        and     #$10
        lsr
        sta     f:$0011e4
        lda     #1                      ; enable battle
        sta     $56
        ldx     $0541                   ; scroll and party position
        stx     $1f66
        ldx     a:$00af
        stx     $1fc0
        lda     #$e0                    ; map startup event, no auto fade-in,
        sta     $11fa                   ; don't update map size
        lda     #0                      ; B = 0: the caller adds 16-bit A to the event pc
        xba
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ event command $e5/$e6: set/clear extended event bit ]

; $ea = command, $eb = bit ($00-$7f)

.proc EventXbit_ext
        php
        longai
        lda     $eb
        and     #$0007
        tax                             ; bit
        lda     $eb
        and     #$007f
        lsr3
        tay                             ; byte
        shorta
        lda     f:XbitMaskTbl,x
        tyx
        xba                             ; B = mask
        lda     $ea
        cmp     #$e5
        bne     Clear
        xba
        ora     f:XBIT_EX,x
        bra     Store
Clear:  xba
        eor     #$ff
        and     f:XBIT_EX,x
Store:  sta     f:XBIT_EX,x
        plp
        lda     #0                      ; B = 0: the caller adds 16-bit A to the event pc
        xba
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ test extended event bit (switch $4000+n) ]

; Y = switch >> 3 ($0800+), X = bit (0-7)
; returns A = bit masked, Z set if clear

.proc GetXbit_ext
        phx
        tyx
        lda     f:XBIT_EX - ($4000 >> 3),x
        plx
        and     f:XbitMaskTbl,x
        rtl
.endproc

XbitMaskTbl:
        .byte   $01, $02, $04, $08, $10, $20, $40, $80

; ------------------------------------------------------------------------------

; [ main menu disabled? ]

; Replaces the $1eb8 bit 2 check in CheckMenu.  As in Advance, the main menu
; is also disabled on maps $0de (Gilgamesh), $0df (Soul Shrine) and $1af
; (Cactuar scene).  Returns a = 0 (z set) if the menu can open.

.proc MenuLockEx_ext
        lda     f:$001eb8
        and     #$04
        bne     Done                    ; disabled by an event
        lda     f:$001f65
        and     #$01
        bne     Hi
        lda     f:$001f64
        cmp     #$de
        beq     Lock
        cmp     #$df
        beq     Lock
        bra     No
Hi:     lda     f:$001f64
        cmp     #$af
        beq     Lock
No:     lda     #0
        rtl
Lock:   lda     #1
Done:   rtl
.endproc

; ------------------------------------------------------------------------------
