; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: ex/dash_ex.asm                                                       |
; |                                                                            |
; | description: dash (b button or the auto-dash config option)               |
; +----------------------------------------------------------------------------+

; As Advance (GBA 0x081403C0, called where the SNES sets the party's speed
; for a step on a field map; the world map has its own movement code):
;   - events can turn the sprint shoes off ($1eb8 bit 1): speed 2, no dash;
;   - otherwise speed 2, or 3 with the sprint shoes (they don't count on maps
;     $d9-$db, the cave to the Sealed Gate);
;   - +1 while B is held or with auto-dash on, so 4 with the sprint shoes;
;     not as Advance: with auto-dash on, holding B walks (the GBA keeps
;     dashing);
;   - while an event runs (GBA 0x081404E0) the speed is at most 3 on map
;     $075 (Imperial Camp) and at most 2 on map $053 (South Figaro
;     basement 1).

.scope EventScript
        .import NoEvent
.endscope

.a8
.i16

.proc PlayerSpeed_ext
        .a8
        lda     f:$7e1eb8
        and     #$02
        bne     Walk                    ; disabled by an event
        lda     f:$7e11df
        and     #$20
        beq     NoShoes
        lda     z:$83                   ; map index (high byte)
        bne     Shoes
        lda     z:$82
        cmp     #$d9
        bcc     Shoes
        cmp     #$dc
        bcc     NoShoes                 ; cave to the Sealed Gate
Shoes:  lda     #3
        bra     Dash
NoShoes:
        lda     #2
Dash:   pha
        lda     f:SAVE_EX_FLAGS
        and     #SAVE_EX_FLAG_AUTODASH
        beq     :+
        lda     #$80                    ; auto-dash: b walks
:       eor     z:$07                   ; b button (current controller state)
        bmi     Faster
        pla
        bra     Cap
Faster: pla
        inc
        bra     Cap
Walk:   lda     #2
        rtl

; a = speed; x and y are kept
Cap:    pha                             ; speed
        lda     z:$83
        bne     Keep
        lda     z:$82
        cmp     #$75                    ; imperial camp: at most 3
        bne     :+
        lda     #3
        bra     Limit
:       cmp     #$53                    ; south figaro basement 1: at most 2
        bne     Keep
        lda     #2
Limit:  pha                             ; the cap, while an event runs
        lda     z:$e5
        ora     z:$e6
        bne     Event
        lda     z:$e7
        cmp     #^EventScript::NoEvent
        bne     Event
        pla                             ; no event: no cap
        bra     Keep
Event:  pla
        cmp     1,s
        bcs     Keep                    ; cap >= speed
        sta     1,s
Keep:   pla
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ walking pose from the position ]

; The walking pose changes every 8 pixels: stride, standing, other stride,
; standing (ObjMoveTileTbl). At the fastest dash (speed 4, 4 pixels a frame)
; that is every 2 frames and the legs flicker. Advance (captured with the
; cleared save, Sprint Shoes forced) shows only the two strides there, one
; per 16-pixel tile (table entry 1 on even tiles, 3 on odd ones), in all
; directions; slower speeds are as on the SNES. Done here for the party
; object at speed 4.
; In: a = position (pixels, low byte), y = object; out: a = pose counter
; (field: db = $00)

.a8
.i16
.proc ObjWalkPose_ext
        pha
        cpy     $0803                   ; the party object?
        bne     Normal
        lda     $0875,y                 ; object speed
        cmp     #4
        bcc     Normal
        pla
        lsr3
        ora     #1                      ; entry 1 or 3: a stride, every 16 px
        rtl
Normal: pla
        lsr3
        rtl
.endproc
