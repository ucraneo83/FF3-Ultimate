; ------------------------------------------------------------------------------
; FF6 Advance hooks in the world module.
; World mode: dp = world dp ($34/$38 = x/y position in pixels * 16 + 8,
; $ea-$ec = vehicle script pointer, $e7 = script flags).
; ------------------------------------------------------------------------------

; [ airship landing zones ]

; Called from LandAirship after the vanilla Kefka's Tower / Phoenix Cave checks
; (also when dismounting a chocobo, as in Advance).  In the World of Ruin:
;   - tiles x 49-53, y 5-10 with switch $1e4 set (the stone tablet after the
;     eight dragons): Dragons' Den entrance (map $0e3)
;   - tiles x 229-233, y 132-137 with extended bit $08 set (Kaiser Dragon
;     beaten): Soul Shrine island (map $0e5); its door also needs extended
;     bit $5e (cleared game data, set on map $0df after the ending)
; Returns carry set if a script was started.

.a8

.proc LandAirshipEx_ext
        php
        longa
        lda     f:$001f64
        and     #$01ff
        cmp     #$0001
        bne     No                      ; world of ruin only
        lda     f:$001ebc               ; switch $1e4
        and     #$0010
        beq     Shrine
        lda     $34
        cmp     #49 * 16
        bcc     Shrine
        cmp     #54 * 16
        bcs     Shrine
        lda     $38
        cmp     #5 * 16
        bcc     Shrine
        cmp     #11 * 16
        bcs     Shrine
        lda     #.loword(LandDragonsDen)
        bra     Start
Shrine: lda     f:XBIT_EX + ($08 >> 3)  ; extended bit $08
        and     #$0001
        beq     No
        lda     $34
        cmp     #229 * 16
        bcc     No
        cmp     #234 * 16
        bcs     No
        lda     $38
        cmp     #132 * 16
        bcc     No
        cmp     #138 * 16
        bcs     No
        lda     #.loword(LandSoulShrine)
Start:  sta     $ea
        shorta
        lda     #^LandDragonsDen        ; both scripts are in the same bank
        sta     $ec
        stz     $ed
        stz     $ee
        lda     $e7
        ora     #$41
        sta     $e7
        plp
        sec
        rtl
No:     plp
        clc
        rtl
.endproc

.assert ^LandDragonsDen = ^LandSoulShrine, error, "landing scripts must share a bank"

; ------------------------------------------------------------------------------

; [ ferry ride: leviathan ]

; Called from MovePlayer once per tile (tile aligned), before the world script
; runs.  As in Advance: during a world script in the World of Ruin, with
; switch $0cd set and Leviathan not beaten (extended bit $64), the ferry is
; stopped at tile (113,80) (South Figaro -> Nikeah) or (124,76) (Nikeah ->
; South Figaro; also sets extended bit $65 so the event docks at South
; Figaro) and the script continues with FerryLeviathan (load map $0e4).
; $e0/$e2 = tile x/y (high bytes of $df/$e1).

.proc FerryLeviathanEx_ext
        php
        shorta
        lda     $e7
        lsr
        bcc     No                      ; no world script running
        lda     f:$001f64
        cmp     #$01
        bne     No
        lda     f:$001f65
        and     #$01
        bne     No                      ; world of ruin only
        lda     f:XBIT_EX + ($64 >> 3)
        bit     #$10
        bne     No                      ; leviathan beaten
        lda     f:$001e99               ; switch $0cd
        bit     #$20
        beq     No
        lda     f:XBIT_EX + ($65 >> 3)
        and     #$df
        sta     f:XBIT_EX + ($65 >> 3)
        lda     $e0
        cmp     #113
        bne     :+
        lda     $e2
        cmp     #80
        beq     Start
:       lda     $e0
        cmp     #124
        bne     No
        lda     $e2
        cmp     #76
        bne     No
        lda     f:XBIT_EX + ($65 >> 3)
        ora     #$20
        sta     f:XBIT_EX + ($65 >> 3)
Start:  longa
        lda     #.loword(FerryLeviathan)
        sta     $ea
        stz     $ed                     ; script offset
        shorta
        lda     #^FerryLeviathan
        sta     $ec
        stz     $ef                     ; no move in progress
        lda     $e7
        and     #$fb
        sta     $e7
No:     plp
        rtl
.endproc

; ------------------------------------------------------------------------------
