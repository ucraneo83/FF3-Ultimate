; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: ex/title_menu_ex.asm                                                 |
; |                                                                            |
; | description: the title screen's menu (New Game, Load Game, Extra)          |
; +----------------------------------------------------------------------------+

; FF6 Advance lists New Game, Load Game and Extra under the title logo, and
; Extra's Bestiary and Music Player (once a file cleared the game) there too. Here
; they are sprites on the SNES title screen (cutscene/title.asm): they show
; once the logo is up, or at the first A / Start; up and down move the hand
; (Load Game is gray without a saved game), A or Start picks. The title then
; ends as on the SNES and the load menu (menu/save_gba.asm) opens on the
; pick: New Game starts at once, Load Game shows the files, Extra its list.
; B there comes back to the title (extended bit TITLE_BACK_XBIT, read by the
; start event, event/event_main.asm).
;
; Graphics: assets/gfx/title_menu.4bpp (tools/gen_title_menu.py) at sprite
; vram $7800 (tiles $180-$1ff, unused by the title), OAM slots 112-124,
; sprite palettes 6 (text) and 7 (gray text). State in sram bank $31.

.a8
.i16

.import FlamesPal, _7e7ba3, _7e7b43         ; cutscene: logo fade targets
.import _7e54af                             ; cutscene: the logo's growth task

TM_BASE         = $317900
TM_MAGIC        = TM_BASE + 0
TM_SHOWN        = TM_BASE + 1               ; the menu is on the screen
TM_CUR          = TM_BASE + 2               ; the hand's row
TM_LIST         = TM_BASE + 7               ; 0 main, 1 Extra
TM_CLEARED      = TM_BASE + $0e             ; a saved game cleared the game
TM_RETURN       = TM_BASE + $0f             ; list to show at the next title
TM_SAVES        = TM_BASE + 3               ; a saved game exists
TM_TOUCHED      = TM_BASE + 4               ; input seen: the title waits
TM_CHOICE       = TM_BASE + 5               ; for the load menu: 1 New Game,
                                            ; 2 Load Game, 4 Bestiary, 5 Music
                                            ; Player, 0 none
TM_FROM_TITLE   = TM_BASE + 6               ; the load menu was opened by it
TM_PREV         = TM_BASE + 8               ; word: pad last frame
TM_SUM          = TM_BASE + $0a             ; word: checksum scratch
TM_END          = TM_BASE + $0c             ; word
TM_T            = TM_BASE + $10             ; scratch: new buttons (word), 6 bytes
TM_SKIP         = TM_BASE + $18             ; A during the intro: 0 off, 1 fade out,
                                            ; 2 fast forward, 3 fade in, 4 fade out
                                            ; then restart the title (after the logo)
TM_SKIPN        = TM_BASE + $19             ; word: fast-forward passes
TM_PRESS        = TM_BASE + $1b             ; "PRESS ANY BUTTON" is up (logo, no menu)
TM_HUSHED       = TM_BASE + $1c             ; the skip stopped the opening theme
TM_DARK         = TM_BASE + $1d             ; TM_REAL holds bg palettes 2-7
TM_BACK         = TM_BASE + $1e             ; word: the backdrop when 4, 5, 7 were set
TM_REAL         = TM_BASE + $20             ; 192 bytes: their colours as the tasks
                                            ; left them (BlackBackground, SkyBack)
TM_RIBBON       = TM_BASE + $e0             ; the ribbon's light: 0 (none) to 31
TM_MAGIC_VALUE  = $a6

TITLE_BACK_XBIT = $67                       ; event: back to the title
TITLE_STATE     = $7e0019                   ; title.asm: state, timer
TITLE_TIMER     = $7e0015
TITLE_LOGO_STATE = 6                        ; the logo and (c) are up from here

TM_OAM          = $7e0300 + 112 * 4         ; slots 112-124
TM_OAM_HI       = $7e0500 + 112 / 4
TM_X            = 104                       ; labels
TM_HAND_X       = 86
TM_PRESS_X      = 128 - 56                  ; seven 16x16 sprites, centred
TM_PRESS_TILE   = $e2                       ; tiles $1e2-$1ef
SONG_PRELUDE    = $01                       ; The Prelude: Advance's title menu music
TM_Y            = 142                       ; first row (12 apart)
TM_ATTR         = $3d                       ; priority 3, palette 6, tiles $1xx
TM_ATTR_GRAY    = $3f                       ; palette 7
TM_PAL          = $7e31c0                   ; cutscene sprite palettes 6, 7

PAD_A           = $0080                     ; hSTDCNTRL1: low byte a x l r
PAD_START       = $1000                     ; high byte b y select start
PAD_UP          = $0800                     ; up down left right
PAD_DOWN        = $0400
PAD_B           = $8000

.segment "ex_code"

; ------------------------------------------------------------------------------

; [ title init, screen off (cutscene LoadTitleGfx) ]

.proc TitleMenuInit_ext
        php
        phb
        shorta
        longi
        lda     #$00
        pha
        plb
        stz     hMDMAEN
        lda     #$80
        sta     hVMAINC
        ldx     #$7800
        stx     hVMADDL
        lda     #$01
        sta     hDMA0::CTRL
        lda     #<hVMDATAL
        sta     hDMA0::HREG
        ldx     #.loword(TitleMenuGfx)
        stx     hDMA0::ADDR
        lda     #^TitleMenuGfx
        sta     hDMA0::ADDR_B
        ldx     #4096
        stx     hDMA0::SIZE
        lda     #BIT_0
        sta     hMDMAEN
        ldx     #$6100                  ; the ribbon: sprite tiles $010-$06f
        stx     hVMADDL
        ldx     #.loword(TitleRibbonGfx)
        stx     hDMA0::ADDR
        lda     #^TitleRibbonGfx
        sta     hDMA0::ADDR_B
        ldx     #96 * 32
        stx     hDMA0::SIZE
        lda     #BIT_0
        sta     hMDMAEN
        jsr     TitleSaves              ; TM_SAVES, TM_CLEARED
        lda     f:TM_MAGIC              ; back from the Extra list?
        cmp     #TM_MAGIC_VALUE
        bne     :+
        lda     f:TM_RETURN
        beq     :+
        cmp     #3
        bcc     @Extra
:       lda     #0
        sta     f:TM_LIST
        lda     f:TM_SAVES              ; Load Game if there is a saved game
        sta     f:TM_CUR
        bra     :+
@Extra: dec                             ; 1 Bestiary, 2 Music Player
        sta     f:TM_CUR
        lda     #1
        sta     f:TM_LIST
:       lda     #0
        sta     f:TM_RETURN
        sta     f:TM_SHOWN
        sta     f:TM_TOUCHED
        sta     f:TM_CHOICE
        sta     f:TM_FROM_TITLE
        sta     f:TM_SKIP
        sta     f:TM_PRESS
        sta     f:TM_DARK
        sta     f:TM_RIBBON
        longa
        lda     #$ffff                  ; buttons held now don't count
        sta     f:TM_PREV
        shorta
        lda     #TM_MAGIC_VALUE
        sta     f:TM_MAGIC
        plb
        plp
        rtl
.endproc

; TM_SAVES: a file's checksum is good (as SlotValidity); TM_CLEARED: such a
; file cleared the game (its SAVE_EX copy, as MusicUnlocked)
.proc TitleSaves
        php
        lda     #0
        sta     f:TM_SAVES
        sta     f:TM_CLEARED
        longa
        lda     f:$307ff8               ; sram initialized
        cmp     #$e41b
        bne     Done
        ldx     #0                      ; the slot's first byte
        ldy     #SAVE_EX_SIZE           ; its SAVE_EX copy
Slot:   lda     #0
        sta     f:TM_SUM
        txa
        clc
        adc     #$09fe
        sta     f:TM_END
Sum:    lda     f:$306000,x
        and     #$00ff
        clc
        adc     f:TM_SUM
        sta     f:TM_SUM
        inx
        txa
        cmp     f:TM_END
        bne     Sum
        lda     f:$306000,x             ; the slot's checksum
        cmp     f:TM_SUM
        bne     Next
        lda     f:TM_SUM                ; (an empty slot sums to 0)
        beq     Next
        shorta
        lda     #1
        sta     f:TM_SAVES
        longa
        phx
        tyx
        lda     f:SAVE_EX_MAGIC,x
        cmp     #SAVE_EX_MAGIC_VALUE
        bne     :+
        lda     f:SAVE_EX_FLAGS,x
        and     #SAVE_EX_FLAG_CLEARED
        beq     :+
        shorta
        lda     #1
        sta     f:TM_CLEARED
        longa
:       plx
Next:   inx
        inx
        tya
        clc
        adc     #SAVE_EX_SIZE
        tay
        cpx     #3 * $0a00
        bne     Slot
Done:   plp
        rts
.endproc

; ------------------------------------------------------------------------------

; [ title loop: input (cutscene TitleLoop); carry set: the title ends ]

.proc TitleMenuInput_ext
        php
        shorta
        longi
        lda     f:TM_MAGIC
        cmp     #TM_MAGIC_VALUE
        jne     NoMenu
        jsr     RealColors              ; for the tasks, which run next
        longa
        lda     f:hSTDCNTRL1L           ; pad now (auto read)
        pha
        eor     f:TM_PREV
        and     1,s                     ; newly pressed
        sta     f:TM_T
        pla
        sta     f:TM_PREV
        shorta
        lda     f:TM_SKIP               ; skipping the intro: no input
        jne     Wait
        lda     f:TM_SHOWN
        jne     Shown
; not shown: as Advance, the logo shows "PRESS ANY BUTTON"; any button brings
; the menu and The Prelude. Any button during the intro (clouds and lightning):
; the music stops and the screen fades out, the intro runs to the logo while it
; is black and silent (TitleSkip_ext), then the logo and the menu fade in on a
; black, still screen with The Prelude. After the logo (it fades, the cliffs
; scroll): any button fades out the same way and restarts the title in the dark.
        lda     f:TITLE_STATE
        cmp     #TITLE_LOGO_STATE
        bcc     Intro
        cmp     #TITLE_LOGO_STATE + 1
        bcs     Late
        lda     #1
        sta     f:TM_PRESS
        lda     f:TM_T                  ; a x l r
        and     #$f0
        bne     Show
        lda     f:TM_T+1                ; b y select start
        and     #$f0
        jeq     Wait
        bra     Show
Late:   lda     #0
        sta     f:TM_PRESS
        jsr     AnyButton
        jeq     Wait
        lda     #4
        sta     f:TM_SKIP
        jsr     MusicOff
        jmp     Wait
Intro:  jsr     AnyButton
        jeq     Wait
StartSkip:
        lda     #1
        sta     f:TM_SKIP
        jsr     MusicOff
        jmp     Wait
Show:   lda     #1
        sta     f:TM_SHOWN
        sta     f:TM_TOUCHED            ; the title waits
        lda     #0
        sta     f:TM_PRESS
        jsl     PlayPrelude
        jmp     Wait

; after the logo (it fades, the cliffs and clouds scroll): A or Start fades out
; and comes back to the logo and menu; other buttons do nothing
Shown:  lda     f:TITLE_STATE
        cmp     #TITLE_LOGO_STATE + 1
        bcc     @Menu
        lda     f:TM_T
        and     #<PAD_A
        bne     :+
        lda     f:TM_T+1
        and     #>PAD_START
        jeq     Wait
:       lda     #4
        sta     f:TM_SKIP
        jmp     Wait
@Menu:  lda     f:TM_T+1
        and     #>PAD_UP
        beq     @Down
        jsr     Touched
        lda     #$ff                    ; step -1
        jsr     Step
        jmp     Wait
@Down:  lda     f:TM_T+1
        and     #>PAD_DOWN
        beq     @Back
        jsr     Touched
        lda     #1                      ; step +1
        jsr     Step
        jmp     Wait
@Back:  lda     f:TM_T+1                ; B in the Extra list: the main list
        and     #>PAD_B
        beq     @Pick
        lda     f:TM_LIST
        beq     @Pick
        jsr     Touched
        lda     #0
        sta     f:TM_LIST
        lda     #2
        sta     f:TM_CUR
        jmp     Wait
@Pick:  lda     f:TM_T
        and     #<PAD_A
        bne     :+
        lda     f:TM_T+1
        and     #>PAD_START
        beq     Wait
:       jsr     Touched
        lda     f:TM_CUR
        jsr     Enabled
        beq     Wait
        lda     f:TM_LIST
        bne     @Extra
        lda     f:TM_CUR
        cmp     #2
        beq     @OpenExtra
        inc                             ; 1 New Game, 2 Load Game
        bra     @End
@OpenExtra:
        lda     #1
        sta     f:TM_LIST
        lda     #0
        sta     f:TM_CUR
        bra     Wait
@Extra: lda     f:TM_CUR
        clc
        adc     #4                      ; 4 Bestiary, 5 Music Player
@End:   sta     f:TM_CHOICE
        plp
        sec
        rtl

; the title waits while the player uses the menu
Wait:   lda     f:TM_TOUCHED
        beq     :+
        longa
        lda     #$0100
        sta     f:TITLE_TIMER
        shorta
:       plp
        clc
        rtl

; no menu (power on garbage): the SNES title, any A ends it
NoMenu: lda     f:$7e0006
        bit     #$80
        beq     :+
        plp
        sec
        rtl
:       plp
        clc
        rtl

Touched:
        pha
        lda     #1
        sta     f:TM_TOUCHED
        pla
        rts

; z clear if any button was just pressed (a x l r, b y select start)
AnyButton:
        lda     f:TM_T
        and     #$f0
        bne     :+
        lda     f:TM_T+1
        and     #$f0
:       rts

; the skip: the music stops as the screen fades out
MusicOff:
        lda     #0
        sta     f:TM_HUSHED
        jsl     TitleMusicOff
        rts

; a = step (+1 / -1): the next row that is on, wrapping
Step:   sta     f:TM_T+2
        lda     f:TM_CUR
        sta     f:TM_T+3                ; where it started
@Loop:  lda     f:TM_CUR
        clc
        adc     f:TM_T+2
        bpl     :+
        jsr     Count
        dec
:       pha
        jsr     Count
        sta     f:TM_T+4
        pla
        cmp     f:TM_T+4
        bcc     :+
        lda     #0
:       sta     f:TM_CUR
        cmp     f:TM_T+3
        beq     @Done                   ; nothing else is on
        jsr     Enabled
        beq     @Loop
@Done:  rts
.endproc

; ------------------------------------------------------------------------------

; [ title loop: skip the intro (cutscene TitleLoop, after the tasks) ]

; carry set: run the title loop again at once, without waiting for vblank (a
; fast-forward pass: the nmi does not run, so the timer is counted here)

SKIP_SETTLE     = 4                         ; passes after the logo state (its
                                            ; palette fades are set at once)
SKIP_PER_FRAME  = 32                        ; passes per real frame

.proc TitleSkip_ext
        php
        shorta
        longi
        lda     f:TM_SKIP
        cmp     #2
        beq     Fast
        cmp     #4
        beq     FadeOut
        jcs     Done
        cmp     #3
        jeq     FadeIn
        cmp     #1
        jne     Done
; 1 and 4: fade out, one step a frame (4: the title's states wait meanwhile)
FadeOut:
        cmp     #4
        bne     :+
        longa
        lda     #$0100
        sta     f:TITLE_TIMER
        shorta
:       lda     f:$7e0032
        and     #$0f
        beq     :+
        dec
        sta     f:$7e0032
        jmp     Done
:       lda     f:TM_SKIP
        cmp     #4
        bne     :+
        plp                             ; 4: black: restart the title (V set)
        clc
        sep     #$40
        rtl
:       lda     #$80                    ; forced blank
        sta     f:$7e0032
        lda     #2
        sta     f:TM_SKIP
        longa
        lda     #0
        sta     f:TM_SKIPN
        shorta
        jmp     Done
; 2: one emulated frame; the waits before the logo are cut (each pass costs
; most of a real frame: the flame tasks wait for scanlines), and the logo's
; palette fades are set to their ends at once
Fast:   lda     #$80                    ; stay blank (state 0 turns it on)
        sta     f:$7e0032
        lda     f:TITLE_STATE           ; state 1 started the opening theme:
        cmp     #2                      ; stop it (once) so the screen stays
        bcc     :+                      ; silent until The Prelude
        lda     f:TM_HUSHED
        bne     :+
        lda     #1
        sta     f:TM_HUSHED
        jsl     TitleMusicOff
:       lda     f:TITLE_STATE
        cmp     #TITLE_LOGO_STATE
        bcs     @Count
        longa
        lda     #0
        sta     f:TITLE_TIMER
@Count: longa
        lda     f:TITLE_TIMER
        beq     :+
        dec
        sta     f:TITLE_TIMER
:       shorta
        lda     f:$7e0018               ; frame counter (nmi)
        inc
        sta     f:$7e0018
        longa
        lda     f:TM_SKIPN
        inc
        sta     f:TM_SKIPN
        shorta
        lda     f:TITLE_STATE
        jmi     Done                    ; the title ended
        cmp     #TITLE_LOGO_STATE
        bcc     Again
        longa                           ; the logo state: let it settle
        lda     f:TM_SKIPN
        cmp     #$8000
        bcs     :+
        lda     #$8000                  ; count the settle passes from here
        sta     f:TM_SKIPN
        shorta
        jsr     LogoPals
        longa
        lda     f:TM_SKIPN
:       cmp     #$8000 + SKIP_SETTLE
        shorta
        bcc     Again
        lda     #1                      ; done: fade in on the logo and the
        sta     f:TM_SHOWN              ; menu, black and still (the title
        sta     f:TM_TOUCHED            ; waits), with The Prelude
        lda     #0
        sta     f:TM_PRESS
        jsl     PlayPrelude
        lda     #3
        sta     f:TM_SKIP
        lda     #0
        sta     f:$7e0032
        bra     Done
Again:  lda     f:TM_SKIPN
        and     #SKIP_PER_FRAME - 1
        beq     Done                    ; a real frame now and then
        plp
        sec
        rtl
; 3: fade in, one step a frame
FadeIn: lda     f:$7e0032
        and     #$0f
        cmp     #$0f
        bcc     :+
        lda     #0
        sta     f:TM_SKIP
        bra     Done
:       inc
        sta     f:$7e0032
Done:   plp
        clc
        clv
        rtl

; the logo's fades at their ends (title states 3 and 5): the flames (bg
; palette 0), the band (bg palette 1), the copyright text (sprite palette 1);
; the logo's growth task (it steps on odd frames, $3900 from 1 to $40) to its
; last step, so the next passes draw it full size
LogoPals:
        ldx     #0
@Task:  longa
        lda     f:$7e3200,x             ; task code pointers
        cmp     #.loword(_7e54af)
        shorta
        bne     :+
        lda     f:$7e3900,x
        cmp     #$3f
        bcs     :+
        lda     #$3f
        sta     f:$7e3900,x
:       inx
        inx
        cpx     #$0100
        bne     @Task
        ldx     #0
:       lda     f:FlamesPal,x
        sta     f:$7e3000,x
        lda     f:_7e7ba3,x
        sta     f:$7e3020,x
        lda     f:_7e7b43,x
        sta     f:$7e3120,x
        inx
        cpx     #$20
        bne     :-
        rts
.endproc

; ------------------------------------------------------------------------------

; [ The Prelude: Advance's title menu music ]

.proc PlayPrelude
        php
        shorta
        lda     #$10                    ; play song (as PlayTitleSong)
        sta     f:$001300
        lda     #SONG_PRELUDE
        sta     f:$001301
        lda     #$ff
        sta     f:$001302
        jsl     ExecSound_ext
        plp
        rtl
.endproc

; [ stop the music (as cutscene SoundOff) ]

.proc TitleMusicOff
        php
        shorta
        lda     #$f0
        sta     f:$001300
        jsl     ExecSound_ext
        plp
        rtl
.endproc

; ------------------------------------------------------------------------------

; [ title restarted in the dark (cutscene TitleLoop, after InitTitle) ]

; InitTitle ran TitleMenuInit_ext again: go on fast-forwarding to the logo

.proc TitleRestart_ext
        php
        shorta
        lda     #2
        sta     f:TM_SKIP
        lda     #0
        sta     f:TM_SKIPN
        sta     f:TM_SKIPN+1
        plp
        rtl
.endproc

; a = rows of the list shown
.proc Count
        lda     f:TM_LIST
        beq     :+
        lda     f:TM_CLEARED            ; Bestiary, Music Player once cleared
        inc
        rts
:       lda     #3
        rts
.endproc

; a = row: z clear if it can be picked
.proc Enabled
        pha
        lda     f:TM_LIST
        bne     @Extra
        pla
        beq     @Yes                    ; New Game
@Saves: lda     f:TM_SAVES              ; Load Game, Extra
        rts
@Extra: pla
        beq     @Saves                  ; Bestiary
        lda     f:TM_CLEARED            ; Music Player
        rts
@Yes:   lda     #1
        rts
.endproc

; ------------------------------------------------------------------------------

; [ title loop: draw, after the tasks made the sprites (cutscene TitleLoop) ]

.proc TitleMenuDraw_ext
        php
        shorta
        longi
        lda     f:TM_MAGIC
        cmp     #TM_MAGIC_VALUE
        jne     Exit
        jsr     SkyBack                 ; the logo went without a button
        lda     f:TM_SHOWN
        jeq     Press
        lda     f:TM_TOUCHED            ; untouched: gone when the logo fades
        bne     :+
        lda     f:TITLE_STATE
        cmp     #TITLE_LOGO_STATE + 1
        jcs     Done
:       jsr     BlackBackground
; palettes 6 (white text, dark shadow) and 7 (gray text); the hand: 12-15
; (the menu's cursor colours, menu_pal/pal_0017)
        ldx     #0
:       lda     f:TitleMenuPal,x
        sta     f:TM_PAL,x
        inx
        cpx     #$40
        bne     :-
; the rows: four 16x16 sprites each, unused ones off the screen
        ldx     #0                      ; oam offset
        lda     #0
@Row:   sta     f:TM_T+2                ; row
        jsr     Count
        sta     f:TM_T+5
        lda     f:TM_T+2
        cmp     f:TM_T+5
        bcc     :+
        lda     #$f0                    ; no such row
        sta     f:TM_T+3
        bra     @Y
:       asl                             ; y = TM_Y + 12 * row
        asl
        sta     f:TM_T+3
        asl
        clc
        adc     f:TM_T+3
        clc
        adc     #TM_Y
        sta     f:TM_T+3
@Y:     lda     f:TM_LIST               ; first tile of the label
        asl
        asl
        asl
        clc
        adc     f:TM_T+2
        phx
        longa
        and     #$00ff
        tax
        shorta
        lda     f:TitleLabelTile,x
        plx
        sta     f:TM_T+5
        lda     f:TM_T+2                ; gray if it can't be picked
        jsr     Enabled
        bne     :+
        lda     #TM_ATTR_GRAY
        bra     :++
:       lda     #TM_ATTR
:       sta     f:TM_T+4
        lda     #0                      ; part
@Part:  pha
        asl
        asl
        asl
        asl
        clc
        adc     #TM_X
        sta     f:TM_OAM,x
        lda     f:TM_T+3
        sta     f:TM_OAM+1,x
        pla
        pha
        asl
        clc
        adc     f:TM_T+5
        sta     f:TM_OAM+2,x
        lda     f:TM_T+4
        sta     f:TM_OAM+3,x
        inx
        inx
        inx
        inx
        pla
        inc
        cmp     #4
        bne     @Part
        lda     f:TM_T+2
        inc
        cmp     #3
        jne     @Row
; the hand
        lda     #TM_HAND_X
        sta     f:TM_OAM,x
        lda     f:TM_CUR
        asl
        asl
        sta     f:TM_T+3
        asl
        clc
        adc     f:TM_T+3
        clc
        adc     #TM_Y - 4
        sta     f:TM_OAM+1,x
        lda     #$e0                    ; tile $1e0
        sta     f:TM_OAM+2,x
        lda     #TM_ATTR
        sta     f:TM_OAM+3,x
; high table: slots 112-124 small, x < 256
        lda     #0
        ldx     #0
:       sta     f:TM_OAM_HI,x
        inx
        cpx     #4
        bne     :-
Done:   jsr     Ribbon
Exit:   plp
        rtl

; "PRESS ANY BUTTON" while the logo is up (blinking: 32 frames on, 32 off)
Press:  lda     f:TM_PRESS
        jeq     Done
        jsr     BlackBackground         ; no clouds or lightning behind it
        ldx     #0
:       lda     f:TitleMenuPal,x        ; palettes 6 and 7
        sta     f:TM_PAL,x
        inx
        cpx     #$40
        bne     :-
        lda     f:TITLE_STATE
        cmp     #TITLE_LOGO_STATE
        bne     @Off
        lda     f:$7e0018               ; frame counter (nmi)
        and     #$20
        bne     @Off
        ldx     #0
        lda     #0
@Spr:   pha
        asl
        asl
        asl
        asl
        clc
        adc     #TM_PRESS_X
        sta     f:TM_OAM,x
        lda     #TM_Y + 12
        sta     f:TM_OAM+1,x
        pla
        pha
        asl
        clc
        adc     #TM_PRESS_TILE
        sta     f:TM_OAM+2,x
        lda     #TM_ATTR
        sta     f:TM_OAM+3,x
        inx
        inx
        inx
        inx
        pla
        inc
        cmp     #7
        bne     @Spr
        bra     @Hi
@Off:   ldx     #0
:       lda     #$f0
        sta     f:TM_OAM+1,x
        inx
        inx
        inx
        inx
        cpx     #7 * 4
        bne     :-
@Hi:    lda     #0
        ldx     #0
:       sta     f:TM_OAM_HI,x
        inx
        cpx     #2
        bne     :-
        jmp     Done
.endproc

; [ the "ULTIMATE" ribbon under the logo (our own drawing, tools/gen_title_ribbon.py) ]

; It lights up with the copyright text and goes with the logo. The copyright text
; (its task draws it every frame, sprite tiles $100-$147) makes room for it.

TM_ROOM         = 22                        ; lines the copyright text moves down
TM_RIBBON_X     = 35                        ; 176 wide, in the logo's middle
TM_RIBBON_Y     = 114
TM_RIBBON_ATTR  = $3a                       ; priority 3, palette 5, tiles $0xx
TM_RIBBON_OAM   = $7e0300 + 84 * 4          ; slots 84-105
TM_RIBBON_HI    = $7e0500 + 84 / 4
TM_RIBBON_PAL   = $7e31a0                   ; cutscene sprite palette 5

.proc Ribbon
        shorta
        lda     f:TITLE_STATE
        cmp     #TITLE_LOGO_STATE
        beq     @On
        cmp     #TITLE_LOGO_STATE + 1
        beq     @Off
        lda     f:TM_RIBBON                 ; no logo: none
        jeq     Done
        lda     #0
        bra     @Set
@On:    jsr     MakeRoom
        lda     f:TM_SKIP                   ; the screen is dark: there at once
        beq     :+
        lda     f:TM_RIBBON
        cmp     #31
        beq     Draw
        lda     #31
        bra     @Set
:       lda     f:$7e0018                   ; brighter every other frame
        lsr
        bcs     Draw
        lda     f:TM_RIBBON
        cmp     #31
        beq     Draw
        inc
        bra     @Set
@Off:   jsr     MakeRoom
        lda     f:TM_RIBBON
        jeq     Done
        lda     f:$7e0018                   ; darker every fourth frame
        and     #3
        bne     Draw
        lda     f:TM_RIBBON
        dec
@Set:   sta     f:TM_RIBBON
        jsr     Light
        lda     f:TM_RIBBON
        beq     Hide
Draw:   phb
        longa
        lda     #22 * 4 - 1
        ldx     #.loword(RibbonSprites)
        ldy     #.loword(TM_RIBBON_OAM)
        mvn     #^RibbonSprites,#^TM_RIBBON_OAM
        stz     a:.loword(TM_RIBBON_HI)     ; small, x < 256
        stz     a:.loword(TM_RIBBON_HI)+2
        stz     a:.loword(TM_RIBBON_HI)+4
        shorta
        plb
Done:   rts
Hide:   ldx     #0
        lda     #$f0
:       sta     f:TM_RIBBON_OAM+1,x
        inx
        inx
        inx
        inx
        cpx     #22 * 4
        bne     :-
        rts

; the copyright text, lower
MakeRoom:
        phb
        lda     #$7e
        pha
        plb
        longa
        ldx     #23 * 4
@Text:  lda     a:$0302,x                   ; tile
        and     #$01ff
        cmp     #$0100
        bcc     @Next
        cmp     #$0148
        bcs     @Next
        lda     a:$0300,x
        cmp     #$e000
        bcs     @Next
        adc     #TM_ROOM << 8
        sta     a:$0300,x
@Next:  dex
        dex
        dex
        dex
        bpl     @Text
        shorta
        plb
        rts

; the palette at TM_RIBBON
Light:  longa
        lda     f:TM_RIBBON
        and     #$001f
        asl5
        tax
        .repeat 15, i
        lda     f:TitleRibbonPal+2+2*i,x
        sta     f:TM_RIBBON_PAL+2+2*i
        .endrep
        shorta
        rts
.endproc

; 11 columns: x, y, tile, attributes; lines 0-15, then 16-23
.macro ribbon_row yy, first
        .repeat 11, i
        .byte   TM_RIBBON_X + i * 16, yy
        .byte   $10 + ((first + i) / 8) * 32 + ((first + i) .mod 8) * 2, TM_RIBBON_ATTR
        .endrep
.endmacro

RibbonSprites:
        ribbon_row TM_RIBBON_Y, 0
        ribbon_row TM_RIBBON_Y + 16, 11

; [ with the menu up: the background black and still ]

; The logo is bg1 in palette 0, its flames palette 1. The backdrop (colour 0),
; palette 1 colour 1 (the flame band's dark fill) and bg palettes 2-7 (the
; clouds and lightning, which their tasks keep animating) go black every frame,
; after the tasks (the palette buffer is sent in nmi). Sprite palettes (the
; copyright text, the menu) stay.

TM_CG           = $7e3000                   ; cutscene palette buffer (cgram copy)

.proc BlackBackground
        lda     f:TITLE_STATE
        cmp     #TITLE_LOGO_STATE
        jne     Done
        longa
        lda     #0
        sta     f:TM_CG                     ; backdrop
        sta     f:TM_CG+$22                 ; the flame band's dark fill (bg2)
        shorta
        lda     f:TM_DARK                   ; 4, 5 and 7 (the cliffs, the town):
        bne     Moving                      ; kept once, they are still by now
        longa
        ldx     #$001e
:       lda     f:TM_CG+$80,x
        sta     f:TM_REAL+$40,x
        lda     f:TM_CG+$a0,x
        sta     f:TM_REAL+$60,x
        lda     f:TM_CG+$e0,x
        sta     f:TM_REAL+$a0,x
        dex
        dex
        bpl     :-
        lda     #0
        sta     f:TM_BACK                   ; (black)
        shorta
        lda     #1
        sta     f:TM_DARK
Moving: longa                               ; 2, 3 and 6: the clouds
        ldx     #$001e
:       lda     f:TM_CG+$40,x
        sta     f:TM_REAL,x
        lda     f:TM_CG+$60,x
        sta     f:TM_REAL+$20,x
        lda     f:TM_CG+$c0,x
        sta     f:TM_REAL+$80,x
        lda     #0
        sta     f:TM_CG+$40,x
        sta     f:TM_CG+$60,x
        sta     f:TM_CG+$c0,x
        sta     f:TM_CG+$80,x               ; (still loading after a skipped intro)
        sta     f:TM_CG+$a0,x
        sta     f:TM_CG+$e0,x
        dex
        dex
        bpl     :-
        shorta
        lda     #$f0                        ; the lightning bolt and any other
        ldx     #17 * 4 + 1                 ; task sprite (slots 17-111) off the
:       sta     f:$7e0300,x                 ; screen; the copyright text (0-16)
        inx                                 ; and the menu (112-124) stay
        inx
        inx
        inx
        cpx     #112 * 4 + 1
        bne     :-
Done:   rts
.endproc

; [ the clouds' palettes as their tasks left them, before the tasks go on ]

.proc RealColors
        lda     f:TM_DARK
        beq     Done
        longa
        ldx     #$001e
:       lda     f:TM_REAL,x
        sta     f:TM_CG+$40,x
        lda     f:TM_REAL+$20,x
        sta     f:TM_CG+$60,x
        lda     f:TM_REAL+$80,x
        sta     f:TM_CG+$c0,x
        dex
        dex
        bpl     :-
        shorta
Done:   rts
.endproc

; [ the title left alone: the sky comes back as the logo fades ]

; Title state 6 fades bg palettes 0 and 1 to the sky's dark blue, from the black
; above. The clouds' palettes hold that blue too, on most of the screen: it is
; the backdrop's colour until the fade is over, so no tile stands out.

SKY_COLOR       = $1063                     ; _7e7b63

.proc SkyBack
        lda     f:TM_DARK
        jeq     Done
        lda     f:TITLE_STATE
        cmp     #TITLE_LOGO_STATE + 1
        jcc     Done
        phb
        lda     #^TM_CG
        pha
        plb
        longa
        lda     f:TM_CG                     ; the backdrop now
        tay
        cmp     f:TM_BACK
        beq     Clouds
        sta     f:TM_BACK                   ; it changed: 4, 5 and 7
        ldx     #$001e
Still:  lda     f:TM_REAL+$40,x
        cmp     #SKY_COLOR
        bne     :+
        tya
:       sta     a:.loword(TM_CG)+$80,x
        lda     f:TM_REAL+$60,x
        cmp     #SKY_COLOR
        bne     :+
        tya
:       sta     a:.loword(TM_CG)+$a0,x
        lda     f:TM_REAL+$a0,x
        cmp     #SKY_COLOR
        bne     :+
        tya
:       sta     a:.loword(TM_CG)+$e0,x
        dex
        dex
        bpl     Still
Clouds: cpy     #SKY_COLOR
        beq     Last
        ldx     #$001e
Color:  lda     a:.loword(TM_CG)+$40,x
        sta     f:TM_REAL,x
        cmp     #SKY_COLOR
        bne     :+
        tya
        sta     a:.loword(TM_CG)+$40,x
:       lda     a:.loword(TM_CG)+$60,x
        sta     f:TM_REAL+$20,x
        cmp     #SKY_COLOR
        bne     :+
        tya
        sta     a:.loword(TM_CG)+$60,x
:       lda     a:.loword(TM_CG)+$c0,x
        sta     f:TM_REAL+$80,x
        cmp     #SKY_COLOR
        bne     :+
        tya
        sta     a:.loword(TM_CG)+$c0,x
:       dex
        dex
        bpl     Color
        shorta
        plb
Done:   rts
        .a16
Last:   shorta
        plb
        lda     #0
        sta     f:TM_DARK
        rts
.endproc

; first tile of each label: main list (8 bytes), Extra list
TitleLabelTile:
        .byte   $80,$a0,$c0,0,0,0,0,0
        .byte   $88,$a8,$a8,0,0,0,0,0

TitleMenuPal:
        .word   $0000,$7fff,$1084,$0000,$0000,$0000,$0000,$0000
        .word   $0000,$0000,$0000,$0000,$1463,$7ffe,$6314,$4e6f
        .word   $0000,$4a52,$1084,$0000,$0000,$0000,$0000,$0000
        .word   $0000,$0000,$0000,$0000,$1463,$7ffe,$6314,$4e6f

; ------------------------------------------------------------------------------

; [ load menu init (menu/save_gba.asm LoadInitEN): the title's pick ]

; out: a = TM_CHOICE (then cleared), 0 none
.proc TitleChoice_ext
        php
        shorta
        lda     f:TM_MAGIC
        cmp     #TM_MAGIC_VALUE
        bne     None
        lda     f:TM_CHOICE
        beq     None
        pha
        lda     #0
        sta     f:TM_CHOICE
        lda     #1
        sta     f:TM_FROM_TITLE
        pla
        plp
        rtl
None:   lda     #0
        plp
        rtl
.endproc

; [ load menu, B: back to the title? ]

; in: a = where the title's hand goes (0 main list, 1 Bestiary, 2 Music
; Player); carry set if the title
; opened the load menu: then the start event goes back to the title
; (TITLE_BACK_XBIT set)
.proc TitleBack_ext
        php
        shorta
        pha
        lda     f:TM_MAGIC
        cmp     #TM_MAGIC_VALUE
        bne     No
        lda     f:TM_FROM_TITLE
        beq     No
        lda     #0
        sta     f:TM_FROM_TITLE
        pla
        sta     f:TM_RETURN
        lda     f:XBIT_EX + (TITLE_BACK_XBIT >> 3)
        ora     #1 << (TITLE_BACK_XBIT & 7)
        sta     f:XBIT_EX + (TITLE_BACK_XBIT >> 3)
        plp
        sec
        rtl
No:     pla
        plp
        clc
        rtl
.endproc

; ------------------------------------------------------------------------------

TitleMenuGfx:
        .incbin "assets/gfx/title_menu.4bpp"
TitleRibbonGfx:
        .incbin "assets/gfx/title_ribbon.4bpp"
TitleRibbonPal:
        .incbin "assets/gfx/title_ribbon.pal"
