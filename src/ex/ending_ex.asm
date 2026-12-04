; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: ex/ending_ex.asm                                                     |
; |                                                                            |
; | description: after "the end": back to the field (cleared game data)        |
; +----------------------------------------------------------------------------+

; On the SNES the "the end" screen loops forever.  In Advance a button press
; leaves it and the game continues on map $0df (7,32), whose trigger asks
; "Save cleared game data?" (event commands $67 save menu, $66 title screen).
; The "the end" code uses RAM in $0500-$1bff (and clears $1a00-$1a1f, item
; quantities), so $0000-$1fff is copied to bank $7f while it runs; the map
; load afterwards rebuilds bank $7f.

THE_END_BACKUP  = $7fe000               ; $0000-$1fff while "the end" runs
THE_END_STATE   = $7fdffe               ; $ff = waiting, 15-0 = fading out
THE_END_JOY     = $7fdfff               ; buttons down last frame

; ------------------------------------------------------------------------------

; [ "the end" (returns after a button press) ]

; Called from event command $bb with interrupts disabled.

.proc TheEndEx_ext
        php
        phb
        phd
        rep     #$30
        .a16
        .i16
        lda     #$1fff
        ldx     #$0000
        ldy     #.loword(THE_END_BACKUP)
        mvn     #$00, #^THE_END_BACKUP
        sep     #$20
        .a8
        lda     #$ff
        sta     f:THE_END_STATE
        sta     f:THE_END_JOY           ; a button must be released first
        jsl     TheEnd_ext
        rep     #$30
        .a16
        lda     #$1fff
        ldx     #.loword(THE_END_BACKUP)
        ldy     #$0000
        mvn     #^THE_END_BACKUP, #$00
        pld
        plb
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ "the end": exit check (once per frame, after the stars have faded in) ]

; Returns carry set once the screen has faded out after a button press.

.proc TheEndExitEx_ext
        php
        sep     #$20
        .a8
        lda     #$81                    ; nmi and auto joypad read
        sta     f:hNMITIMEN
        lda     f:THE_END_STATE
        bpl     Fade
        lda     f:hSTDCNTRL1L
        ora     f:hSTDCNTRL1H
        pha
        lda     f:THE_END_JOY
        bne     :+                      ; something was down last frame
        lda     1,s
        beq     :+
        lda     #15                     ; new press: fade out
        sta     f:THE_END_STATE
:       pla
        sta     f:THE_END_JOY
        plp
        clc
        rtl
Fade:   sta     f:hINIDISP
        dec
        sta     f:THE_END_STATE
        bpl     :+
        lda     f:SAVE_EX_FLAGS         ; game cleared: the music player
        ora     #SAVE_EX_FLAG_CLEARED   ; unlocks once this is saved
        sta     f:SAVE_EX_FLAGS
        plp
        sec
        rtl
:       plp
        clc
        rtl
.endproc

; ------------------------------------------------------------------------------
