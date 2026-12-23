
; +----------------------------------------------------------------------------+
; |                                                                            |
; |                            FINAL FANTASY VI                                |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: skills.asm                                                           |
; |                                                                            |
; | description: skills menu                                                   |
; |                                                                            |
; | created: 9/23/2022                                                         |
; +----------------------------------------------------------------------------+

.include "src/text/attack_name.inc"
.include "src/text/blitz_desc.inc"
.include "src/text/bushido_desc.inc"
.include "src/text/bushido_name.inc"
.include "src/text/dance_name.inc"
.include "src/text/genju_attack_desc.inc"
.include "src/text/genju_bonus_desc.inc"
.include "src/text/genju_bonus_name.inc"
.include "src/text/genju_name.inc"
.include "src/text/lore_desc.inc"
.include "src/text/magic_desc.inc"
.include "src/text/magic_name.inc"
.include "src/text/monster_name.inc"

.import MagicProp, GenjuOrder, GenjuProp, BlitzCode

; ff6 advance: the GBA layout puts the character window at the top and the
; description at the bottom, so the lists are 40 lines higher (english)
.if LANG_EN
SKILLS_LIST_DY = 40
.else
SKILLS_LIST_DY = 0
.endif

; esper list in the GBA layout: 3 columns (rows of 3, with the last row padded)
GENJU_LIST_ROWS = (GENJU_EX::COUNT + 2) / 3
GENJU_LIST_SIZE = GENJU_LIST_ROWS * 3

.segment "menu_code"

; ------------------------------------------------------------------------------

; [ init cursor (skills) ]

LoadSkillsCursor:
@4b50:  ldy     #near SkillsCursorProp
        jmp     LoadCursor

; ------------------------------------------------------------------------------

; [ update cursor (skills) ]

UpdateSkillsCursor:
@4b56:  jsr     MoveCursor

InitSkillsCursor:
@4b59:  ldy     #near SkillsCursorPos
        jsr     UpdateCursorPos
        clr_a
        lda     zSelIndex         ; selected character
        asl
        tax
        lda     z4d
        sta     $0236,x     ; save cursor position
        lda     z4e
        sta     $0237,x
        rts

; ------------------------------------------------------------------------------

; skills cursor data
; NOTE: this is the only cursor that doesn't have an initial position of (0,0)
SkillsCursorProp:
        cursor_prop {0, 1}, {1, 7}, NO_X_WRAP

; skills cursor positions
SkillsCursorPos:
.if LANG_EN
@4b74:  cursor_pos {0, 20}
        cursor_pos {0, 36}
        cursor_pos {0, 76}
        cursor_pos {0, 92}
        cursor_pos {0, 108}
        cursor_pos {0, 124}
        cursor_pos {0, 140}
.else
@4b74:  cursor_pos {0, 20}
        cursor_pos {0, 36}
        cursor_pos {0, 68}
        cursor_pos {0, 84}
        cursor_pos {0, 100}
        cursor_pos {0, 116}
        cursor_pos {0, 132}
.endif

; ------------------------------------------------------------------------------

; [ init cursor (magic) ]

LoadMagicCursor:
@4b82:  ldy     #near MagicCursorProp
        jmp     LoadCursor

; ------------------------------------------------------------------------------

; [ update cursor (magic) ]

UpdateMagicCursor:
@4b88:  jsr     MoveListCursor

InitMagicCursor:
@4b8b:  ldy     #near MagicCursorPos
        jsr     UpdateListCursorPos
        clr_a
        lda     zSelIndex         ; character slot
        asl
        tax
        lda     z4f
        sta     $023e,x     ; save cursor position
        lda     z50
        sta     $023f,x
        lda     zSelIndex
        tax
        lda     z4a
        sta     $0246,x
        rts

; ------------------------------------------------------------------------------

; magic cursor data
MagicCursorProp:
.if LANG_EN
        cursor_prop {0, 0}, {2, 8}, NO_Y_WRAP
.else
        cursor_prop {0, 0}, {3, 9}, NO_Y_WRAP
.endif

; magic cursor positions
MagicCursorPos:
.if LANG_EN
        .repeat 8, yy
        cursor_pos {8, 116 - SKILLS_LIST_DY + yy * 12}
        cursor_pos {112, 116 - SKILLS_LIST_DY + yy * 12}
        .endrep
.else
        .repeat 9, yy
        cursor_pos {8, 104 + yy * 12}
        cursor_pos {80, 104 + yy * 12}
        cursor_pos {152, 104 + yy * 12}
        .endrep
.endif

; ------------------------------------------------------------------------------

; [ init cursor (blitz/swdtech/dance) ]

LoadAbilityCursor:
@4bce:  ldy     #near AbilityCursorProp
        jmp     LoadCursor

; ------------------------------------------------------------------------------

; [ update cursor (blitz/swdtech/dance) ]

UpdateAbilityCursor:
@4bd4:  jsr     MoveCursor

InitAbilityCursor:
@4bd7:  ldy     #near AbilityCursorPos
        sty     ze7
        jmp     UpdateCursorPos

; ------------------------------------------------------------------------------

; blitz/swdtech/dance cursor data
AbilityCursorProp:
        cursor_prop {0, 0}, {2, 4}

; blitz/swdtech/dance cursor positions
AbilityCursorPos:
.if LANG_EN
        .repeat 4, yy
        cursor_pos {8, 116 - SKILLS_LIST_DY + yy * 24}
        cursor_pos {120, 116 - SKILLS_LIST_DY + yy * 24}
        .endrep
.else
        .repeat 4, yy
        cursor_pos {24, 116 - SKILLS_LIST_DY + yy * 24}
        cursor_pos {136, 116 - SKILLS_LIST_DY + yy * 24}
        .endrep
.endif
; ------------------------------------------------------------------------------

.if LANG_EN

; [ init cursor (lore) ]

LoadLoreCursor:
@4bf4:  ldy     #near LoreCursorProp
        jmp     LoadCursor

; ------------------------------------------------------------------------------

; [ update cursor (lore) ]

UpdateLoreCursor:
@4bfa:  jsr     MoveListCursor

InitLoreCursor:
@4bfd:  ldy     #near LoreCursorPos
        jmp     UpdateListCursorPos

; ------------------------------------------------------------------------------

; lore cursor data
LoreCursorProp:
        cursor_prop {0, 0}, {1, 8}, NO_Y_WRAP

; lore cursor positions
LoreCursorPos:
        .repeat 8, yy
        cursor_pos {8, 116 - SKILLS_LIST_DY + yy * 12}
        .endrep

.else

        LoadLoreCursor := LoadGenjuCursor
        UpdateLoreCursor := UpdateGenjuCursor
        InitLoreCursor := InitGenjuCursor

.endif

; ------------------------------------------------------------------------------

; [ init cursor (espers select) ]

LoadGenjuCursor:
@4c18:  ldy     #near GenjuCursorProp
        jmp     LoadCursor

; ------------------------------------------------------------------------------

; [ update cursor (espers select) ]

UpdateGenjuCursor:
@4c1e:  jsr     MoveListCursor

InitGenjuCursor:
@4c21:  ldy     #near GenjuCursorPos
        jmp     UpdateListCursorPos

; ------------------------------------------------------------------------------

; espers select cursor data
GenjuCursorProp:
.if LANG_EN
        cursor_prop {0, 0}, {3, 8}, NO_Y_WRAP   ; GBA: 3 columns
.else
        cursor_prop {0, 0}, {2, 9}, NO_Y_WRAP
.endif

; espers select cursor positions
GenjuCursorPos:
.if LANG_EN
        .repeat 8, yy
        cursor_pos {8, 116 - SKILLS_LIST_DY + yy * 12}
        cursor_pos {80, 116 - SKILLS_LIST_DY + yy * 12}
        cursor_pos {152, 116 - SKILLS_LIST_DY + yy * 12}
        .endrep
.else
        .repeat 9, yy
        cursor_pos {8, 104 + yy * 12}
        cursor_pos {120, 104 + yy * 12}
        .endrep
.endif

; ------------------------------------------------------------------------------

; [ init cursor (rage) ]

LoadRageCursor:
@4c4c:  ldy     #near RageCursorProp
        jmp     LoadCursor

; ------------------------------------------------------------------------------

; [ update cursor (rage) ]

UpdateRageCursor:
@4c52:  jsr     MoveListCursor

InitRageCursor:
@4c55:  ldy     #near RageCursorPos
        jmp     UpdateListCursorPos

; ------------------------------------------------------------------------------

; rage cursor data
RageCursorProp:
.if LANG_EN
        cursor_prop {0, 0}, {2, 8}, NO_Y_WRAP
.else
        cursor_prop {0, 0}, {2, 9}, NO_Y_WRAP
.endif

; rage cursor positions
RageCursorPos:
.if LANG_EN
        .repeat 8, yy
        cursor_pos {24, 116 - SKILLS_LIST_DY + yy * 12}
        cursor_pos {136, 116 - SKILLS_LIST_DY + yy * 12}
        .endrep
.else
        .repeat 9, yy
        cursor_pos {24, 104 + yy * 12}
        cursor_pos {136, 104 + yy * 12}
        .endrep
.endif

; ------------------------------------------------------------------------------

; [ init bg (skills) ]

DrawSkillsWindow:
@4c80:  stz     zPrevMenuState
        jsr     DisableDMA2
        lda     #$01
        sta     hBG1SC
        jsr     ClearBG2ScreenA
        jsr     ClearBG2ScreenB
        ldy     #near SkillsMagicWindow1
        jsr     DrawWindow
        ldy     #near SkillsCharWindow1
        jsr     DrawWindow
        ldy     #near SkillsDescWindow1
        jsr     DrawWindow
        ldy     #near SkillsOptionsWindow2
        jsr     DrawWindow
        ldy     #near SkillsOptionsWindow1
        jsr     DrawWindow
        ldy     #near SkillsMagicWindow2
        jsr     DrawWindow
        ldy     #near SkillsCharWindow2
        jsr     DrawWindow
        ldy     #near SkillsDescWindow2
        jsr     DrawWindow
        ldy     #near SkillsMPWindow
        jsr     DrawWindow
        jsr     TfrBG2ScreenAB
        jsr     _c34d27
        jsr     TfrBG1ScreenAB
        jsr     ClearBG3ScreenA
        jsr     ClearBG3ScreenB
        jsr     ClearBG3ScreenC
        jsr     _c3a662
.if !LANG_EN
        jsr     _c3ae9a
.endif
        jsr     UpdateSkillsTextColor
        lda     zSkillsTextColor::Genju
        sta     zTextColor
        ldy     #near SkillsGenjuText
        jsr     DrawPosKana
        lda     zSkillsTextColor::Magic
        sta     zTextColor
        ldy     #near SkillsMagicText
        jsr     DrawPosKana
        lda     zSkillsTextColor::Bushido
        sta     zTextColor
        ldy     #near SkillsBushidoText
        jsr     DrawPosKana
        lda     zSkillsTextColor::Blitz
        sta     zTextColor
        ldy     #near SkillsBlitzText
        jsr     DrawPosKana
        lda     zSkillsTextColor::Lore
        sta     zTextColor
        ldy     #near SkillsLoreText
        jsr     DrawPosKana
        lda     zSkillsTextColor::Rage
        sta     zTextColor
        ldy     #near SkillsRageText
        jsr     DrawPosKana
        lda     zSkillsTextColor::Dance
        sta     zTextColor
        ldy     #near SkillsDanceText
        jsr     DrawPosKana
.if LANG_EN
        lda     #BUTTONS::SKILLS        ; ff6 advance: the buttons (button_gba.asm)
        jsl     ButtonMarks_ext
.endif
        jmp     TfrBG3ScreenAB

; ------------------------------------------------------------------------------

; [  ]

_c34d27:
@4d27:  jsr     ClearBG1ScreenA
        jsr     ClearBG1ScreenB
        lda     #BG1_TEXT_COLOR::TEAL
        sta     zTextColor
        ldx     #near SkillsCharLabelTextList
        ldy     #sizeof_SkillsCharLabelTextList
        jsr     DrawPosList
        jmp     _c34ee5

; ------------------------------------------------------------------------------

; [ update skills text colors ]

UpdateSkillsTextColor:
@4d3d:  lda     #BG3_TEXT_COLOR::GRAY
        ldx     zZero
@4d41:  sta     zSkillsTextColor,x
        inx
        cpx     #zSkillsTextColor::SIZE
        bne     @4d41
        jsr     GetCharPropPtr
        phy
        ldx     #4
@4d50:  phx
        ldx     zZero
@4d53:  lda     $0016,y     ; battle command
        cmp     f:SkillEnabledCmdTbl,x
        bne     @4d60
        lda     #BG3_TEXT_COLOR::DEFAULT
        sta     zSkillsTextColor,x
@4d60:  inx
        cpx     #sizeof_SkillEnabledCmdTbl
        bne     @4d53
        iny
        plx
        dex
        bne     @4d50
        ply
        lda     0,y                     ; espers always disabled for gogo
        cmp     #CHAR_PROP::GOGO
        bne     @4d77
        lda     #BG3_TEXT_COLOR::GRAY
        sta     zSkillsTextColor::Genju
@4d77:  rts

; ------------------------------------------------------------------------------

; battle commands for enabling skills
SkillEnabledCmdTbl:
        .byte   BATTLE_CMD::MAGIC  ; <- magic command enables the genju skill
        .byte   BATTLE_CMD::MAGIC
        .byte   BATTLE_CMD::BUSHIDO
        .byte   BATTLE_CMD::BLITZ
        .byte   BATTLE_CMD::LORE
        .byte   BATTLE_CMD::RAGE
        .byte   BATTLE_CMD::DANCE
        calc_size SkillEnabledCmdTbl

; ------------------------------------------------------------------------------

; [ draw magic menu ]

DrawMagicMenu:
@4d7f:  jsr     ClearBG1ScreenA
        jsr     CalcMagicOrder
        jsr     DrawMagicList
        lda     #BG3_TEXT_COLOR::TEAL
        sta     zTextColor
.if !LANG_EN
        ldy     #near SkillsBlankTitleText
        jsr     DrawPosText
.endif
        ldy     #near SkillsMPCostText
        jsr     DrawPosText
.if LANG_EN
        ldy     #near SkillsMagicTitleText
        jsr     DrawPosText
.endif
        jsr     SkillsPortraitTask
        jmp     InitDMA1BG3ScreenB

; ------------------------------------------------------------------------------

; [ create portrait task (skills) ]

.if LANG_EN

; ff6 advance: the portrait in the character window at the top right
SkillsPortraitTask:
        jsr     _c35807                 ; remove the one shown
SkillsPortraitTaskNew:
        jsr     CreateOnePortraitTask
        phb
        lda     #$7e
        pha
        plb
        clr_a
        lda     zSelIndex
        tay
        jsr     InitPortraitRowPos
        longa
        lda     near wTaskProp::PosX_H,x
        clc
        adc     #72
        sta     near wTaskProp::PosX_H,x
        shorta
        jsr     GetPortraitAnimDataPtr
        longa
        lda     #19
        sta     near wTaskProp::PosY_H,x
        shorta
        jsr     InitAnimTask
        plb
        rts

.else
SkillsPortraitTask := CreateSubPortraitTask
.endif

; ------------------------------------------------------------------------------

; window data for skills menu

.if LANG_EN

; ff6 advance: GBA layout. Options (or the list's title) top left, the
; character top right, the list, the description (and mp cost) at the bottom
SkillsOptionsWindow1:                   window_pos BG2A, {1, 1}, {7, 5}
SkillsOptionsWindow2:                   window_pos BG2A, {1, 8}, {7, 10}
SkillsCharWindow1:                      window_pos BG2A, {10, 1}, {19, 5}
SkillsMagicWindow1:                     window_pos BG2A, {1, 8}, {28, 12}
SkillsDescWindow1:                      window_pos BG2A, {1, 22}, {28, 3}
SkillsCharWindow2:                      window_pos BG2B, {10, 1}, {19, 5}
SkillsMagicWindow2:                     window_pos BG2B, {1, 8}, {28, 12}
SkillsMPWindow:                         window_pos BG2B, {1, 1}, {7, 5}
SkillsDescWindow2:                      window_pos BG2B, {1, 22}, {28, 3}

.else

SkillsOptionsWindow1:                   window_pos BG2A, {1, 1}, {6, 4}
SkillsOptionsWindow2:                   window_pos BG2A, {1, 7}, {6, 10}
SkillsCharWindow1:                      window_pos BG2A, {1, 5}, {28, 5}
SkillsMagicWindow1:                     window_pos BG2A, {1, 12}, {28, 13}
SkillsDescWindow1:                      window_pos BG2A, {9, 1}, {20, 2}
SkillsCharWindow2:                      window_pos BG2B, {1, 5}, {28, 5}
SkillsMagicWindow2:                     window_pos BG2B, {1, 12}, {28, 13}
SkillsMPWindow:                         window_pos BG2B, {1, 1}, {6, 2}
SkillsDescWindow2:                      window_pos BG2B, {9, 1}, {20, 2}

.endif

; ------------------------------------------------------------------------------

; [ init bg scrolling hdma (skills) ]

InitSkillsBGScrollHDMA:
@4dbc:  lda     #$02        ; hdma #5 - one address, write twice, absolue addressing
        sta     hDMA5::CTRL
        lda     #<hBG3VOFS
        sta     hDMA5::HREG
        ldy     #near SkillsBG3VScrollHDMATbl
        sty     hDMA5::ADDR
        lda     #^SkillsBG3VScrollHDMATbl
        sta     hDMA5::ADDR_B
        lda     #^SkillsBG3VScrollHDMATbl
        sta     hDMA5::HDMA_B
        lda     #BIT_5
        tsb     zEnableHDMA
        jsr     LoadSkillsBG1VScrollHDMATbl
        ldx     zZero
@4ddf:  lda     f:SkillsBG1HScrollHDMATbl,x   ; load bg1 horizontal scroll hdma table
        sta     $7e9a09,x
        inx
        cpx     #sizeof_SkillsBG1HScrollHDMATbl
        bne     @4ddf
        lda     #$02        ; hdma #6 - one address, write twice, absolue addressing
        sta     hDMA6::CTRL
        lda     #<hBG1HOFS
        sta     hDMA6::HREG
        ldy     #$9a09      ; source = $7e9a09
        sty     hDMA6::ADDR
        lda     #$7e
        sta     hDMA6::ADDR_B
        lda     #$7e
        sta     hDMA6::HDMA_B
        lda     #$02        ; hdma #6 - one address, write twice, absolue addressing
        sta     hDMA7::CTRL
        lda     #<hBG1VOFS
        sta     hDMA7::HREG
        ldy     #$9849      ; source = $7e9849
        sty     hDMA7::ADDR
        lda     #$7e
        sta     hDMA7::ADDR_B
        lda     #$7e
        sta     hDMA7::HDMA_B
        lda     #BIT_6 | BIT_7
        tsb     zEnableHDMA
        rts

; ------------------------------------------------------------------------------

; bg3 vertical scroll hdma table (skills)
SkillsBG3VScrollHDMATbl:
.if LANG_EN
; ff6 advance: the description (bg3 rows 24-27) in two 12-line rows in the
; window at the bottom, the mp cost on the second
        hdma_word 127, 2
        hdma_word 55, 2
        hdma_word 12, 10
        hdma_word 12, 14
        hdma_word 1, -50
.else
        hdma_word 79, 2
        hdma_word 64, 2
.endif
        hdma_end

; ------------------------------------------------------------------------------

; [ load bg1 vertical scroll hdma table (skills) ]

LoadSkillsBG1VScrollHDMATbl:
@4e2d:  ldx     zZero
@4e2f:  lda     f:SkillsBG1VScrollHDMATbl,x
        sta     $7e9849,x
        inx
        cpx     #$0012
        bne     @4e2f
@4e3d:  lda     f:SkillsBG1VScrollHDMATbl,x
        sta     $7e9849,x
        inx
        clr_a
        lda     z49         ; vertical scroll position
        asl4
        and     #$ff
        longa
        clc
        adc     f:SkillsBG1VScrollHDMATbl,x
        sta     $7e9849,x
        shorta
        inx2
.if LANG_EN
        cpx     #$005a
.else
        cpx     #$0063
.endif
        bne     @4e3d
@4e63:  lda     f:SkillsBG1VScrollHDMATbl,x
        sta     $7e9849,x
        inx
.if LANG_EN
        cpx     #$005e
.else
        cpx     #$0067
.endif
        bne     @4e63
        rts

; ------------------------------------------------------------------------------

.if LANG_EN
.segment "bestiary_code"                ; ff6 advance: bank $c3 is full
.endif

; bg1 horizontal scroll hdma table (skills)
SkillsBG1HScrollHDMATbl:
.if LANG_EN
        hdma_word 39, $0100                     ; character (bg1 b)
        hdma_word 32, $0100
        hdma_word 96, $0000                     ; list (bg1 a; bg1 b for the
                                                ; esper detail: $7e9a10)
.else
        hdma_word 39, $0100
        hdma_word 60, $0100
        hdma_word 108, $0000
.endif
        hdma_word 30, $0100
        hdma_end
        calc_size SkillsBG1HScrollHDMATbl

; bg1 vertical scroll hdma table (skills)
SkillsBG1VScrollHDMATbl:
.if LANG_EN
        .repeat 5
        hdma_word 12, 0                         ; character, rows 2-6
        .endrep
        hdma_word 11, 0
.else
        hdma_word 63, 0
        hdma_word 12, 4
        hdma_word 12, 8
        hdma_word 10, 12
        hdma_word 1, 12
.endif
.if LANG_EN
        hdma_word 4, -68
        hdma_word 4, -68
        hdma_word 4, -68
        hdma_word 4, -64
        hdma_word 4, -64
        hdma_word 4, -64
        hdma_word 4, -60
        hdma_word 4, -60
        hdma_word 4, -60
        hdma_word 4, -56
        hdma_word 4, -56
        hdma_word 4, -56
        hdma_word 4, -52
        hdma_word 4, -52
        hdma_word 4, -52
        hdma_word 4, -48
        hdma_word 4, -48
        hdma_word 4, -48
        hdma_word 4, -44
        hdma_word 4, -44
        hdma_word 4, -44
        hdma_word 4, -40
        hdma_word 4, -40
        hdma_word 4, -40
.else
        hdma_word 1, 12
        hdma_word 4, -96
        hdma_word 4, -96
        hdma_word 4, -96
        hdma_word 4, -92
        hdma_word 4, -92
        hdma_word 4, -92
        hdma_word 4, -88
        hdma_word 4, -88
        hdma_word 4, -88
        hdma_word 4, -84
        hdma_word 4, -84
        hdma_word 4, -84
        hdma_word 4, -80
        hdma_word 4, -80
        hdma_word 4, -80
        hdma_word 4, -76
        hdma_word 4, -76
        hdma_word 4, -76
        hdma_word 4, -72
        hdma_word 4, -72
        hdma_word 4, -72
        hdma_word 4, -68
        hdma_word 4, -68
        hdma_word 4, -68
        hdma_word 4, -64
        hdma_word 4, -64
        hdma_word 4, -64
.endif
.if LANG_EN
        hdma_word 30, -111                      ; bg1 b rows 7-14: blank
.else
        hdma_word 30, -224
.endif
        hdma_end
        calc_size SkillsBG1VScrollHDMATbl

.if LANG_EN
.segment "menu_code"
.endif

; ------------------------------------------------------------------------------

; [  ]

GetCharPropPtr:
@4edd:  clr_a
        lda     zSelIndex
        asl
        tax
        ldy     zCharPropPtr,x
        rts

; ------------------------------------------------------------------------------

; [  ]

_c34ee5:
@4ee5:  jsr     GetCharPropPtr
        sty     zSelCharPropPtr
        jmp     @4eed

; ???
.if LANG_EN
@4eed:  lda     #BG1_TEXT_COLOR::DEFAULT        ; ff6 advance: name and class
        sta     zTextColor
        ldy_pos BG1B, {17, 3}
        jsr     DrawCharName
        ldy_pos BG1B, {22, 3}                   ; class, or status icons
        ldx     #make_word 176, 23
.else
@4eed:  ldy_pos BG1B, {9, 10}
        ldx     #make_word 72, 71
.endif
        jsr     DrawStatusIcons
        ldy     #near SkillsCharHPSlashText
        jsr     DrawPosText
        ldy     #near SkillsCharMPSlashText
        jsr     DrawPosText
        ldx     #near SkillsCharBlockTextPosTbl
        jsr     DrawCharBlock

_c34f08:
@4f08:  lda     #BG1_TEXT_COLOR::DEFAULT
        sta     zTextColor
.if LANG_EN
        ldy_pos BG1B, {11, 2}                   ; ff6 advance: top left (gba)
.else
        ldy_pos BG1B, {9, 6}
.endif
        jmp     DrawCharGenjuName

; ------------------------------------------------------------------------------

; ram addresses for lv/hp/mp text (skills)
SkillsCharBlockTextPosTbl:
.if LANG_EN
        bg_pos BG1B, {23, 4}
        bg_pos BG1B, {20, 5}
        bg_pos BG1B, {25, 5}
        bg_pos BG1B, {20, 6}
        bg_pos BG1B, {25, 6}
.else
        bg_pos BG1B, {23, 7}
        bg_pos BG1B, {21, 9}
        bg_pos BG1B, {26, 9}
        bg_pos BG1B, {21, 11}
        bg_pos BG1B, {26, 11}
.endif

; ------------------------------------------------------------------------------

; [ determine spell list display order ]

CalcMagicOrder:
        ldx     #$9d89
        stx     hWMADDL
.if LANG_EN
        ldx     #MAGIC_EX::BTL_SLOTS    ; 57 spells (incl. the advance spells) + 1 empty
.else
        ldx     #$003c
.endif
        lda     #$ff
@4f27:  sta     hWMDATA
        dex
        bne     @4f27
        clr_ay
        lda     $1d54                   ; magic order
        and     #$07
        asl2
        tax
@4f37:  phx
        lda     f:MagicOrderTbl,x
        cmp     #$ff
        beq     @4f47
        jsr     _c34f61
        plx
        inx
        bra     @4f37
@4f47:  plx
        rts

; ------------------------------------------------------------------------------

; magic order offsets
MagicOrderTbl:
        .byte   ATTACK::FIRST_WHITE_MAGIC
        .byte   ATTACK::FIRST_BLACK_MAGIC
        .byte   ATTACK::FIRST_EFFECT_MAGIC
        .byte   $ff

        .byte   ATTACK::FIRST_WHITE_MAGIC
        .byte   ATTACK::FIRST_EFFECT_MAGIC
        .byte   ATTACK::FIRST_BLACK_MAGIC
        .byte   $ff

        .byte   ATTACK::FIRST_BLACK_MAGIC
        .byte   ATTACK::FIRST_EFFECT_MAGIC
        .byte   ATTACK::FIRST_WHITE_MAGIC
        .byte   $ff

        .byte   ATTACK::FIRST_BLACK_MAGIC
        .byte   ATTACK::FIRST_WHITE_MAGIC
        .byte   ATTACK::FIRST_EFFECT_MAGIC
        .byte   $ff

        .byte   ATTACK::FIRST_EFFECT_MAGIC
        .byte   ATTACK::FIRST_WHITE_MAGIC
        .byte   ATTACK::FIRST_BLACK_MAGIC
        .byte   $ff

        .byte   ATTACK::FIRST_EFFECT_MAGIC
        .byte   ATTACK::FIRST_BLACK_MAGIC
        .byte   ATTACK::FIRST_WHITE_MAGIC
        .byte   $ff

; ------------------------------------------------------------------------------

; [ add spell type to spell list ]

_c34f61:
@4f61:  cmp     #ATTACK::FIRST_BLACK_MAGIC
        beq     @4f6e
        cmp     #ATTACK::FIRST_WHITE_MAGIC
        beq     @4f73
        ldx     #ATTACK::NUM_EFFECT_MAGIC
        bra     @4f78
@4f6e:  ldx     #ATTACK::NUM_BLACK_MAGIC
        bra     @4f78
@4f73:  ldx     #ATTACK::NUM_WHITE_MAGIC
        bra     @4f78
@4f78:  stx     ze0
        tax
@4f7b:  tyx
        sta     $7e9d89,x
        inc
        iny
        dec     ze0
        bne     @4f7b
.if LANG_EN
; FF6 Advance spells: flood and gravija after the black magic, valor after the
; effect magic (same order as SpellExOrderPos_ext in battle)
        cmp     #ATTACK::FIRST_EFFECT_MAGIC
        beq     @black_ex
        cmp     #ATTACK::FIRST_WHITE_MAGIC
        bne     @done
        lda     #MAGIC_EX::VALOR
        bra     @add
@black_ex:
        lda     #MAGIC_EX::FLOOD
        tyx
        sta     $7e9d89,x
        iny
        inc
@add:   tyx
        sta     $7e9d89,x
        iny
@done:
.else
        iny3
.endif
        rts

; ------------------------------------------------------------------------------

; [ draw entire magic list ]

DrawMagicList:
@4f87:  jsr     GetListTextPos
.if LANG_EN
        ldy     #8
.else
        ldy     #9
.endif
@4f8d:  phy
        jsr     DrawMagicListRow
        lda     ze6
        inc2
        and     #$1f
        sta     ze6
        ply
        dey
        bne     @4f8d
        rts

; ------------------------------------------------------------------------------

; [ draw one row of magic list ]

DrawMagicListRow:
        array_label UPDATE_LIST_TEXT, LIST_TYPE::MAGIC
@4f9e:  jsr     GetMagicNamePtr
        ldx     #3
        jsr     _c34fc4
        inc     ze5
        jsr     GetMagicNamePtr
.if LANG_EN
        ldx     #16
        jsr     _c34fc4
        inc     ze5
.else
        ldx     #12
        jsr     _c34fc4
        inc     ze5
        jsr     GetMagicNamePtr
        ldx     #21
        jsr     _c34fc4
        inc     ze5
.endif
        rts

; ------------------------------------------------------------------------------

; [ get pointer to magic spell name ]

GetMagicNamePtr:
@4fb5:  ldy     #MAGIC_NAME::ITEM_SIZE
        sty     zeb
        ldy     #near MagicName
        sty     zef
        lda     #^MagicName
        sta     zf1
        rts

; ------------------------------------------------------------------------------

; [  ]

_c34fc4:
@4fc4:  lda     ze6
.if LANG_EN
        inc
.endif
        jsr     GetBG1TilemapPtr
        longa
        txa
        sta     $7e9e89
        shorta
        lda     zPrevMenuState
        beq     @503e
        jsr     GetListMagicIndex
        jsr     _c3514d
        jsr     GetListMagicIndex
        cmp     #$ff
        beq     @501a
        jsr     GetMagicLearnPct
        cmp     #$ff
        bne     @501a
        jsr     GetListMagicIndex
        jsr     LoadArrayItem
.if LANG_EN
        ldx     #$9e92
.else
        ldx     #$9e90
.endif
        stx     hWMADDL
        lda     #$ff
        sta     hWMDATA
        jsr     GetListMagicIndex
        jsr     CalcMPCost
        jsr     HexToDec3
        lda     zf8
        sta     hWMDATA
        lda     zf9
        sta     hWMDATA
.if LANG_EN
        lda     #$ff
        sta     hWMDATA
.endif
        stz     hWMDATA
        jmp     DrawPosTextBuf
@501a:  clr_a
        lda     ze5
        tax
        lda     #$ff
        sta     $7e9d89,x
        jsr     _c351b9
.if LANG_EN
        ldy     #$000b
.else
        ldy     #$0008
.endif
        ldx     #$9e8b
        stx     hWMADDL
        lda     #$ff
@5032:  sta     hWMDATA
        dey
        bne     @5032
        stz     hWMDATA
        jmp     DrawPosTextBuf
@503e:  jsr     GetListMagicIndex
        cmp     #$ff
        beq     @501a
        jsr     GetMagicLearnPct
        cmp     #$00
        beq     @501a
        jsr     GetListMagicIndex
        jsr     LoadArrayItem
.if LANG_EN
        ldx     #$9e92
.else
        ldx     #$9e90
.endif
        stx     hWMADDL
        jsr     GetListMagicIndex
        jsr     GetMagicLearnPct
        cmp     #$ff
        beq     @5088
        pha
        jsr     _c351b9
        lda     #BG3_TEXT_COLOR::TEAL
        sta     zTextColor
.if LANG_EN
        lda     #ELLIPSIS_CHAR
        sta     hWMDATA
.endif
        pla
        jsr     HexToDec3
        lda     zf8
        sta     hWMDATA
        lda     zf9
        sta     hWMDATA
        lda     #$cd
        sta     hWMDATA
@5082:  stz     hWMDATA
        jmp     DrawPosTextBuf
@5088:  lda     #BG3_TEXT_COLOR::GRAY
        sta     zTextColor
        jsr     GetListMagicIndex
        jsr     _c3514d
        lda     #$ff
        sta     hWMDATA
        sta     hWMDATA
        sta     hWMDATA
.if LANG_EN
        sta     hWMDATA
.endif
        bra     @5082

; ------------------------------------------------------------------------------

; [  ]

GetMagicLearnPct:
@50a2:  sta     ze0
        jsr     GetCharPropPtr
        lda     0,y
        cmp     #CHAR_PROP::GOGO
        beq     @50c5
@50ae:  pha
        lda     ze0
        cmp     #MAGIC_EX::FLOOD
        bcs     @ex                     ; branch if an advance spell
        pla
        sta     hWRMPYA
        lda     #$36
        sta     hWRMPYB
        clr_a
        lda     ze0
        longa
        adc     hRDMPYL
        tax
        shorta
        lda     $1a6e,x
        rts
@ex:    xba                             ; B: spell
        pla
        xba                             ; A: spell, B: character
        jsl     SpellExGetLearn_ext     ; (src/ex/spells.asm)
        rts

; loop through characters in party to get Gogo's learn percentage
@50c5:  stz     ze1
@50c7:  clr_a
        lda     ze1
        cmp     zSelIndex
        beq     @50e2
        asl
        tax
        ldy     zCharPropPtr,x
        beq     @50e2
        lda     0,y
        cmp     #CHAR_PROP::GOGO
        bcs     @50e2
        jsr     @50ae
        cmp     #$ff
        beq     @50eb
@50e2:  inc     ze1
        lda     ze1
        cmp     #4
        bne     @50c7
        clr_a
@50eb:  rts

; ------------------------------------------------------------------------------

; [ get selected spell id from list ]

.proc GetListMagicIndex
        clr_a
        lda     ze5
        tax
        lda     $7e9d89,x
        rts
.endproc  ; GetListMagicIndex
; ------------------------------------------------------------------------------

; [  ]

GetMagicPropPtr:
@50f5:  pha
@50f6:  lda     hHVBJOY                 ; wait for hblank
        and     #$40
        beq     @50f6
        pla
        sta     hM7A
        stz     hM7A
        lda     #14
        sta     hM7B
        sta     hM7B
        rts

; ------------------------------------------------------------------------------

; [ get offset of a spell's data from MagicProp ]

; A: spell id from the magic list ($36-$38 are the FF6 Advance spells, whose
;    data is SpellExProp, next to MagicProp: see src/ex/spells.asm)
; X: offset (out, read with MagicProp+n,x). A is kept.

GetSpellPropOfs:
        pha
        jsr     GetMagicPropPtr
        ldx     hMPYL
        pla
        cmp     #MAGIC_EX::FLOOD
        bcc     @done
        cmp     #MAGIC_EX::END
        bcs     @done
        pha
        longa
        txa
        clc
        adc     #.loword(SpellExProp - MagicProp - MAGIC_EX::FLOOD * 14)
        tax
        shorta
        pla
@done:  rts

; ------------------------------------------------------------------------------

; [ calculate mp cost ]

CalcMPCost:
        jsr     GetSpellPropOfs         ; (advance spells for $36-$38)

; X: offset of the attack data from MagicProp
CalcMPCostOfs:
        pha
        lda     f:MagicProp+5,x   ; spell data
        sta     ze0
        pla

; step mine
        cmp     #ATTACK::STEP_MINE
        bne     @512e
        lda     rGameTimeHours
        asl
        sta     ze0
        lda     rGameTimeMinutes
        cmp     #30
        bcc     @512e
        inc     ze0

; economizer
@512e:  lda     $11d7
        bit     #$40
        beq     @513a
        clr_a
        lda     #1                      ; set mp cost to 1 (economizer)
        bra     @514b

; gold hairpin
@513a:  lda     $11d7
        bit     #$20
        beq     @5148
        clr_a
        lda     ze0                     ; halve mp cost (gold hairpin)
        inc
        lsr
        bra     @514b

; normal mp cost
@5148:  clr_a
        lda     ze0
@514b:  tax
        rts

; ------------------------------------------------------------------------------

; [ set spell text color ]

.proc _c3514d
@514d:  cmp     #$2a
        beq     @517b
        cmp     #$12
        beq     @516e
@5155:  jsr     GetSpellPropOfs
        lda     f:MagicProp+3,x
        and     #$01
        beq     @516c
        jsr     GetListMagicIndex
        jsr     CalcMPCost
        jmp     @5188
@516c:  bra     _c351b9
@516e:  sta     ze3
        lda     r0201
        bit     #$01
        beq     @516c
        lda     ze3
        bra     @5155
@517b:  sta     ze3
        lda     r0201
        bit     #$02
        beq     @516c
        lda     ze3
        bra     @5155
@5188:  stx     ze2
        jsr     GetCharPropPtr
        lda     $0014,y
        and     #$20
        beq     @519b
        jsr     GetListMagicIndex
        cmp     #ATTACK::IMP
        bne     _c351b9
@519b:  longa
        lda     $000d,y
        sta     ze0
        shorta
        ldx     ze2
        cpx     ze0
        beq     @51ac
        bcs     _c351b9
@51ac:  clr_a
        lda     ze5
        tax
        lda     #BG1_TEXT_COLOR::DEFAULT
        sta     zTextColor
        sta     $7e9e09,x
        rts

; set spell text color to gray

::_c351b9:
        clr_a
        lda     ze5
        tax
        lda     #BG1_TEXT_COLOR::GRAY
        sta     zTextColor
        sta     $7e9e09,x
        rts

.endproc  ; _c3514d

; ------------------------------------------------------------------------------

; [ draw mp cost for magic/lore list ]

; ff6 advance: the esper list shows the selected esper's mp cost here too (GBA)
.if LANG_EN
DrawGenjuListMPCost:
        jsr     SetListMPCostPos
        cmp     #$ff
        bne     :+
        sta     hWMDATA                 ; empty slot: no cost
        sta     hWMDATA
        bra     ListMPCostEnd
:       jsr     CalcGenjuMPCost
        bra     ListMPCostDigits
.endif

DrawListMPCost:
@51c6:  jsr     SetListMPCostPos
        jsr     CalcMPCost
ListMPCostDigits:
        jsr     HexToDec3
        lda     zf8
        sta     hWMDATA
        lda     zf9
        sta     hWMDATA
ListMPCostEnd:
        stz     hWMDATA
        jmp     DrawPosTextBuf

; A = selected list entry
SetListMPCostPos:
        lda     #BG3_TEXT_COLOR::DEFAULT
        sta     zTextColor
        longa
.if LANG_EN
        lda_pos BG3B, {28, 26}
.else
        lda_pos BG3B, {5, 2}
.endif
        sta     $7e9e89
        shorta
        ldx     #$9e8b
        stx     hWMADDL
        clr_a
        lda     z4b
        tax
        lda     $7e9d89,x
        rts

; ------------------------------------------------------------------------------

; [  ]

InitLoreList:
@51f9:  jsr     ClearBG1ScreenA
        jsr     DrawLoreList
        lda     #BG3_TEXT_COLOR::TEAL
        sta     zTextColor
        ldy     #near SkillsLoreTitleText
        jsr     DrawPosKana
        jsr     SkillsPortraitTask
        jmp     InitDMA1BG3ScreenB

; ------------------------------------------------------------------------------

; [ make a list of known lores ]

ExpandLoreList:
@520f:  ldx     #$9d89
        stx     hWMADDL
        ldx     zZero
        stz     ze0
@5219:  ldy     #8
        lda     $1d29,x     ; known lores
@521f:  ror
        pha
        bcc     @522a
        lda     ze0
        sta     hWMDATA
        bra     @522f
@522a:  lda     #$ff
        sta     hWMDATA
@522f:  inc     ze0
        pla
        dey
        bne     @521f
        inx
        cpx     #$0003
        bne     @5219
        rts

; ------------------------------------------------------------------------------

; [ draw entire lore list ]

DrawLoreList:
@523c:  jsr     ExpandLoreList
        jsr     GetListTextPos
.if LANG_EN
        ldy     #8
.else
        ldy     #9
.endif
@5245:  phy
        jsr     DrawLoreListRow
        lda     ze6
        inc2
        and     #$1f
        sta     ze6
        ply
        dey
        bne     @5245
        rts

; ------------------------------------------------------------------------------

; [ draw one row of lore list ]

DrawLoreListRow:
        array_label UPDATE_LIST_TEXT, LIST_TYPE::LORE
@5256:  lda     #BG1_TEXT_COLOR::DEFAULT
        sta     zTextColor
        jsr     GetLoreNamePtr
        ldx     #3
        jsr     DrawLoreName
        inc     ze5
.if !LANG_EN
        jsr     GetLoreNamePtr
        ldx     #17
        jsr     DrawLoreName
        inc     ze5
.endif
        rts

; ------------------------------------------------------------------------------

; [  ]

GetLoreNamePtr:

@LoreName := AttackName + array_item ATTACK_NAME, 58

@5266:  ldy     #ATTACK_NAME::ITEM_SIZE
        sty     zeb
        ldy     #near @LoreName
        sty     zef
        lda     #^@LoreName
        sta     zf1
        rts

; ------------------------------------------------------------------------------

; [  ]

DrawLoreName:
@5275:  lda     ze6
.if LANG_EN
        inc
.endif
        jsr     GetBG1TilemapPtr
        longa
        txa
        sta     $7e9e89
        shorta
        clr_a
        lda     ze5
        tax
        lda     $7e9d89,x
        cmp     #$ff
        beq     @52c0
        lda     ze5
        jsr     LoadArrayItem
.if LANG_EN
        ldx     #$9e95
.else
        ldx     #$9e93
.endif
        stx     hWMADDL
        lda     #ELLIPSIS_CHAR
        sta     hWMDATA
        lda     ze5
        clc
        adc     #ATTACK::FIRST_LORE
        jsr     CalcMPCost
        jsr     HexToDec3
        lda     zf7
        sta     hWMDATA
        lda     zf8
        sta     hWMDATA
        lda     zf9
        sta     hWMDATA
        stz     hWMDATA
        jmp     DrawPosTextBuf
.if LANG_EN
@52c0:  ldy     #$000e
.else
@52c0:  ldy     #$000c
.endif
        ldx     #$9e8b
        stx     hWMADDL
        lda     #$ff
@52cb:  sta     hWMDATA
        dey
        bne     @52cb
        stz     hWMDATA
        jmp     DrawPosTextBuf

; ------------------------------------------------------------------------------

; [  ]

_c352d7:
@52d7:  jsr     ClearBG1ScreenA
        jsr     _c3536e
.if LANG_EN
        lda     #BG1_TEXT_COLOR::DEFAULT
        sta     zTextColor
        jsr     _c352f4
.else
        jsr     _c3ae09
.endif
        lda     #BG3_TEXT_COLOR::TEAL
        sta     zTextColor
        ldy     #near SkillsBushidoTitleText
        jsr     DrawPosKana
        jsr     SkillsPortraitTask
        jmp     InitDMA1BG3ScreenB

; ------------------------------------------------------------------------------

.if LANG_EN

; [  ]

_c352f4:
@52f4:  jsr     GetListTextPos
        inc     ze6
        stz     ze5
        ldy     #$0004
@52fe:  phy
        jsr     _c35311
        lda     ze6
        inc4
        and     #$1f
        sta     ze6
        ply
        dey
        bne     @52fe
        rts

; ------------------------------------------------------------------------------

; [  ]

_c35311:
@5311:  jsr     _c35328
        ldx     #$0003
        jsr     _c35337
        inc     ze5
        jsr     _c35328
        ldx     #$0011
        jsr     _c35337
        inc     ze5
        rts

; ------------------------------------------------------------------------------

; [  ]

_c35328:
@5328:  ldy     #BUSHIDO_NAME::ITEM_SIZE
        sty     zeb
        ldy     #near BushidoName
        sty     zef
        lda     #^BushidoName
        sta     zf1
        rts

; ------------------------------------------------------------------------------

; [  ]

_c35337:
@5337:  lda     ze6
        jsr     GetBG1TilemapPtr
        longa
        txa
        sta     $7e9e89
        shorta
        clr_a
        lda     ze5
        tax
        lda     $7e9d89,x
        cmp     #$ff
        beq     @5357
        jsr     LoadArrayItem
        jmp     DrawPosTextBuf
@5357:  ldy     #$000c
        ldx     #$9e8b
        stx     hWMADDL
        lda     #$ff
@5362:  sta     hWMDATA
        dey
        bne     @5362
        stz     hWMDATA
        jmp     DrawPosTextBuf

.endif

; ------------------------------------------------------------------------------


; [  ]

_c3536e:
@536e:  ldx     #$9d89
        stx     hWMADDL
        ldy     #$0008
        stz     ze0
        clr_a
        lda     $1cf7
@537d:  ror
        pha
        bcc     @5385
        lda     ze0
        bra     @5387
@5385:  lda     #$ff
@5387:  sta     hWMDATA
        inc     ze0
        pla
        dey
        bne     @537d
        rts

; ------------------------------------------------------------------------------

; [ init rage list ]

InitRageList:
@5391:  jsr     ClearBG1ScreenA
        jsr     DrawRageList
        lda     #BG3_TEXT_COLOR::TEAL
        sta     zTextColor
        ldy     #near SkillsRageTitleText
        jsr     DrawPosKana
        jsr     SkillsPortraitTask
        jmp     InitDMA1BG3ScreenB

; ------------------------------------------------------------------------------

; [ draw entire rage list ]

.proc DrawRageList
        jsr     ExpandRageList
        jsr     GetListTextPos
        ldy     #9
:       phy
        jsr     DrawRageListRow
        lda     ze6
        inc2
        and     #%11111
        sta     ze6
        ply
        dey
        bne     :-
        rts
.endproc  ; DrawRageList

; ------------------------------------------------------------------------------

; [ expand 1-bit rage list in sram to 1-byte per rage list in wram ]

ExpandRageList:
@53c1:  ldx     #$9d89
        stx     hWMADDL
        ldx     zZero
        stz     ze0
@53cb:  ldy     #8
        lda     $1d2c,x                 ; known rages
@53d1:  ror
        pha
        bcc     @53dc
        lda     ze0
        sta     hWMDATA
        bra     @53e1
@53dc:  lda     #$ff
        sta     hWMDATA
@53e1:  inc     ze0
        pla
        dey
        bne     @53d1
        inx
        cpx     #$0020
        bne     @53cb
        rts

; ------------------------------------------------------------------------------

; [ draw one row of rage list ]

DrawRageListRow:
        array_label UPDATE_LIST_TEXT, LIST_TYPE::RAGE
@53ee:  lda     #BG1_TEXT_COLOR::DEFAULT
        sta     zTextColor
        jsr     GetMonsterNamePtr
        ldx     #5
        jsr     DrawRageName
        inc     ze5
        jsr     GetMonsterNamePtr
        ldx     #19
        jsr     DrawRageName
        inc     ze5
        rts

; ------------------------------------------------------------------------------

; [ get pointer to monster name ]

GetMonsterNamePtr:
@5409:  ldy     #MONSTER_NAME::ITEM_SIZE
        sty     zeb
        ldy     #near MonsterName
        sty     zef
        lda     #^MonsterName
        sta     zf1
        rts

; ------------------------------------------------------------------------------

; [ draw monster name for rage list ]

DrawRageName:
@5418:  lda     ze6
.if LANG_EN
        inc
.endif
        jsr     GetBG1TilemapPtr
        longa
        txa
        sta     $7e9e89
        shorta
        clr_a
        lda     ze5
        tax
        lda     $7e9d89,x
        cmp     #$ff
        beq     @543b
        lda     ze5
        jsr     LoadArrayItem
        jmp     DrawPosTextBuf
@543b:  ldy     #MONSTER_NAME::ITEM_SIZE
        ldx     #$9e8b
        stx     hWMADDL
        lda     #$ff
@5446:  sta     hWMDATA
        dey
        bne     @5446
        stz     hWMDATA
        jmp     DrawPosTextBuf

; ------------------------------------------------------------------------------

; [ draw esper selection menu ]

DrawGenjuMenu:
@5452:  jsr     ClearBG1ScreenA
        lda     #BG1_TEXT_COLOR::DEFAULT
        sta     zTextColor
        jsr     DrawGenjuList
        lda     #BG3_TEXT_COLOR::TEAL
        sta     zTextColor
        ldy     #near SkillsGenjuTitleText
        jsr     DrawPosKana
.if LANG_EN
        ldy     #near SkillsMPCostText
        jsr     DrawPosText
        jsr     DrawGenjuListMPCost
.endif
        jsr     SkillsPortraitTask
        jmp     InitDMA1BG3ScreenB

; ------------------------------------------------------------------------------

; [ draw entire esper list ]

DrawGenjuList:
@546c:  jsr     GetGenjuList
        jsr     GetListTextPos
.if LANG_EN
        ldy     #8
.else
        ldy     #9
.endif
@5475:  phy
        jsr     DrawGenjuListRow
        lda     ze6
        inc2
        and     #$1f
        sta     ze6
        ply
        dey
        bne     @5475
        rts

; ------------------------------------------------------------------------------

; [  ]

GetGenjuList:
@5486:  ldx     #$9ded
        stx     hWMADDL
        ldx     zZero
        stz     ze0
@5490:  ldy     #8
        lda     $1a69,x     ; current espers
@5496:  ror
        pha
        bcc     @54a1
        lda     ze0
        sta     hWMDATA
        bra     @54a6
@54a1:  lda     #$ff
        sta     hWMDATA
@54a6:  inc     ze0
        pla
        dey
        bne     @5496
        inx
        cpx     #$0004
        bne     @5490
        ldx     #$9d89
        stx     hWMADDL
        lda     #$ff
.if LANG_EN
        ldx     #GENJU_LIST_SIZE        ; 11 rows of 3 (GBA layout)
.else
        ldx     #$0020                  ; 16 rows of 2 (was 29 bytes)
.endif
@54bd:  sta     hWMDATA
        dex
        bne     @54bd
        ldx     #$9ded
        stx     hWMADDL
        ldy     #GENJU_EX::COUNT
        clr_a
@54cd:  lda     hWMDATA
        bmi     @54df
        pha
        tax
        lda     f:GenjuOrder,x   ; esper order for menu
        dec
        tax
        pla
        sta     $7e9d89,x
@54df:  dey
        bne     @54cd
        rts

; ------------------------------------------------------------------------------

; [ draw one row of esper list ]

DrawGenjuListRow:
        array_label UPDATE_LIST_TEXT, LIST_TYPE::GENJU
@54e3:  jsr     GetGenjuNamePtr
        ldx     #3
        jsr     DrawGenjuName
        inc     ze5
        jsr     GetGenjuNamePtr
.if LANG_EN
        ldx     #12
        jsr     DrawGenjuName
        inc     ze5
        jsr     GetGenjuNamePtr
        ldx     #21
.else
        ldx     #17
.endif
        jsr     DrawGenjuName
        inc     ze5
        rts

; ------------------------------------------------------------------------------

; [ calculate esper mp cost ]

; A: esper index; the FF6 Advance espers (27+) have no attack id, so their
; mp cost comes from GenjuExMP (then economizer / gold hairpin apply)

CalcGenjuMPCost:
        cmp     #ATTACK::NUM_GENJU
        bcs     @ex
        clc
        adc     #ATTACK::FIRST_GENJU
        pha                             ; (not GetSpellPropOfs: ramuh / ifrit /
        jsr     GetMagicPropPtr         ; shiva share their ids with the
        ldx     hMPYL                   ; advance spells)
        pla
        jmp     CalcMPCostOfs
@ex:    sec
        sbc     #ATTACK::NUM_GENJU
        tax
        lda     f:GenjuExMP,x           ; (src/ex/genju_btl.asm)
        sta     ze0
        lda     $11d7
        bit     #$40
        beq     @no_economizer
        clr_a
        lda     #1                      ; economizer
        bra     @done
@no_economizer:
        bit     #$20
        beq     @normal
        clr_a
        lda     ze0                     ; gold hairpin: halve (round up)
        inc
        lsr
        bra     @done
@normal:
        clr_a
        lda     ze0
@done:  tax
        rts

; ------------------------------------------------------------------------------

; [ get pointer to esper name ]

GetGenjuNamePtr:
@54fa:  ldy     #GENJU_NAME::ITEM_SIZE
        sty     zeb
        ldy     #near GenjuName
        sty     zef
        lda     #^GenjuName
        sta     zf1
        rts

; ------------------------------------------------------------------------------

; [ draw esper name ]

DrawGenjuName:
@5509:  lda     ze6
.if LANG_EN
        inc
.endif
        jsr     GetBG1TilemapPtr
        longa
        txa
        sta     $7e9e89
        shorta
        clr_a
        lda     ze5
        tax
        lda     $7e9d89,x
        cmp     #$ff
        beq     @555d
        jsr     _c35574
        jsr     LoadArrayItem
.if LANG_EN
        stz     hWMDATA                 ; GBA: name only, mp cost below
        jmp     DrawPosTextBuf
.else
        clr_a
        lda     ze5
        tax
        lda     $7e9d89,x
        jsr     CalcGenjuMPCost
        pha
        ldx     #$9e93
        stx     hWMADDL
        lda     #ELLIPSIS_CHAR
        sta     hWMDATA
        pla
        jsr     HexToDec3
        lda     zf7
        sta     hWMDATA
        lda     zf8
        sta     hWMDATA
        lda     zf9
        sta     hWMDATA
        stz     hWMDATA
        jmp     DrawPosTextBuf
.endif
.if LANG_EN
@555d:  ldy     #9                      ; one column of 3
.else
@555d:  ldy     #$000c
.endif
        ldx     #$9e8b
        stx     hWMADDL
        lda     #$ff
@5568:  sta     hWMDATA
        dey
        bne     @5568
        stz     hWMDATA
        jmp     DrawPosTextBuf

; ------------------------------------------------------------------------------

; [  ]

_c35574:
@5574:  sta     ze0
        ldx     zZero
        ldy     #$0010
@557b:  lda     $161e,x     ; esper
        cmp     ze0
        beq     @5593
        longa
        txa
        clc
        adc     #$0025
        tax
        shorta
        dey
        bne     @557b
        lda     #BG1_TEXT_COLOR::DEFAULT
        bra     @5595
@5593:  lda     #BG1_TEXT_COLOR::GRAY
@5595:  sta     zTextColor
        lda     ze0
        rts

; ------------------------------------------------------------------------------

; [ show error message if esper is already equipped ]

_c3559a:
@559a:  lda     #BG1_TEXT_COLOR::DEFAULT
        sta     zTextColor
        longa
.if LANG_EN
        lda_pos BG1B, {2, 2}
.else
        lda_pos BG1B, {10, 2}
.endif
        sta     $7e9e89
        lda     #$9e8b
        sta     hWMADDL
        shorta
        ldy     #6
@55b2:  lda     $1602,x                 ; load character name
        cmp     #$ff
        beq     @55c0
        sta     hWMDATA
        inx
        dey
        bne     @55b2
@55c0:  ldx     zZero
@55c2:  lda     f:GenjuEquipErrorMsgText,x
        beq     @55ce
        sta     hWMDATA
        inx
        bra     @55c2
@55ce:  stz     hWMDATA
        jmp     DrawPosTextBuf

; ------------------------------------------------------------------------------

; [ draw blitz menu ]

DrawBlitzMenu:
@55d4:  jsr     ClearBG1ScreenA
        jsr     DrawBlitzList
        lda     #BG3_TEXT_COLOR::TEAL
        sta     zTextColor
        ldy     #near SkillsBlitzTitleText
        jsr     DrawPosKana
        jsr     SkillsPortraitTask
        jmp     InitDMA1BG3ScreenB

; ------------------------------------------------------------------------------

; [ draw entire list of blitz inputs ]

DrawBlitzList:
@55ea:  jsr     GetBlitzList
        jsr     GetListTextPos
        stz     ze5
        inc     ze6
.if !LANG_EN
        inc     ze6
        inc     ze6
.endif
        ldy     #4
@55f7:  phy
        jsr     DrawBlitzListRow
        lda     ze6
        inc4
        and     #$1f
        sta     ze6
        ply
        dey
        bne     @55f7
        rts

; ------------------------------------------------------------------------------

; [ draw one row of blitz inputs ]

DrawBlitzListRow:
.if LANG_EN
@560a:  ldx     #4
        jsr     DrawBlitzInput
        inc     ze5
        ldx     #18
        jsr     DrawBlitzInput
.else
        ldx     #5
        jsr     DrawBlitzInput
        inc     ze5
        ldx     #19
        jsr     DrawBlitzInput
.endif
        inc     ze5
        rts

; ------------------------------------------------------------------------------

; [ get list of known blitzes or dances ]

GetBlitzList:
@561b:  lda     $1d28
        bra     _5623

GetDanceList:
@5620:  lda     $1d4c
_5623:  ldx     #$9d89
        stx     hWMADDL
        ldx     zZero
        ldy     #8
@562e:  ror
        pha
        bcc     @5638
        txa
        sta     hWMDATA
        bra     @563d
@5638:  lda     #$ff
        sta     hWMDATA
@563d:  inx
        pla
        dey
        bne     @562e
        rts

; ------------------------------------------------------------------------------

; [ draw blitz button input code ]

DrawBlitzInput:
@5643:  lda     ze6
        jsr     GetBG1TilemapPtr
        longa
        txa
        sta     $7e9e89
        shorta
        clr_a
        lda     ze5
        tax
        lda     $7e9d89,x
        cmp     #$ff
        beq     @566c
        jsr     GetBlitzInputTiles
        ldy     #$9e89
        sty     ze7
        lda     #$7e
        sta     ze9
        jmp     _c356bc
@566c:  ldy     #$0008
        ldx     #$9e8b
        stx     hWMADDL
        lda     #$ff
@5677:  sta     hWMDATA
        dey
        bne     @5677
        stz     hWMDATA
        jmp     DrawPosTextBuf

; ------------------------------------------------------------------------------

; [ get tiles for blitz button input code ]

GetBlitzInputTiles:
@5683:  pha
        asl3
        sta     ze0
        pla
        asl2
        clc
        adc     ze0
        tax
        ldy     #$9e8b
        sty     hWMADDL
        ldy     #10
@5699:  phx
        lda     f:BlitzCode,x
        asl
        tax
        lda     f:BlitzInputTileTbl,x
        sta     hWMDATA
        inx
        lda     f:BlitzInputTileTbl,x
        sta     hWMDATA
        inx
        plx
        inx
        dey
        bne     @5699
        stz     hWMDATA
        stz     hWMDATA
        rts

; ------------------------------------------------------------------------------

; [  ]

_c356bc:
@56bc:  ldy     zZero
        longa
        lda     [ze7]
        sta     zeb
        inc     ze7
        inc     ze7
        shorta
        lda     #$7e
        sta     zed
@56ce:  longa
        lda     [ze7],y
        beq     @56dc
        sta     [zeb],y
        shorta
        iny2
        bra     @56ce
@56dc:  shorta
        rts

; ------------------------------------------------------------------------------

; [ load esper attack description ]

LoadGenjuAttackDesc:
@56df:  jsr     GetGenjuAttackDescPtr
        jmp     LoadBigText

; ------------------------------------------------------------------------------

; [ load magic description ]

LoadMagicDesc:
@56e5:  jsr     GetMagicDescPtr
        jmp     LoadBigText

; ------------------------------------------------------------------------------

; [ load lore description ]

LoadLoreDesc:
@56eb:  ldx     #near LoreDescPtrs
        stx     ze7
        ldx     #near LoreDesc
        stx     zeb
        lda     #^LoreDescPtrs
        sta     ze9
        lda     #^LoreDesc
        sta     zed
        jmp     LoadBigText

; ------------------------------------------------------------------------------

; [ load swdtech description ]

LoadBushidoDesc:
@5700:  ldx     #near BushidoDescPtrs
        stx     ze7
        ldx     #near BushidoDesc
        stx     zeb
        lda     #^BushidoDescPtrs
        sta     ze9
        lda     #^BushidoDesc
        sta     zed
        jmp     LoadBigText

; ------------------------------------------------------------------------------

; [ load blitz description ]

LoadBlitzDesc:
@5715:  ldx     #near BlitzDescPtrs
        stx     ze7
        ldx     #near BlitzDesc
        stx     zeb
        lda     #^BlitzDescPtrs
        sta     ze9
        lda     #^BlitzDesc
        sta     zed
        jmp     LoadBigText

; ------------------------------------------------------------------------------

; [ load description text ]

.proc LoadBigText

_572a:  ldx     #DESC_TEXT
        stx     hWMADDL
        clr_a
        lda     z4b
        tax
        lda     $7e9d89,x

::LoadItemDesc:
_5738:  cmp     #$ff
        beq     _576d

::_c35d99:
        longa
        asl
        tay
        lda     [ze7],y
        tay
        shorta
_5745:  lda     [zeb],y
        beq     _574f
        sta     hWMDATA
        iny
        bra     _5745
_574f:  dey
        lda     [zeb],y
        iny
        cmp     #$1c
        beq     _5767
        cmp     #$1d
        beq     _5767
        cmp     #$1e
        beq     _5767
        cmp     #$1f
        beq     _5767
_5763:  stz     hWMDATA
        rts
_5767:  stz     hWMDATA
        iny
        bra     _5745
_576d:  lda     #$ff
        sta     hWMDATA
        bra     _5763
.endproc

; ------------------------------------------------------------------------------

; [ draw dance menu ]

DrawDanceMenu:
@5774:  jsr     ClearBG1ScreenA
        jsr     DrawDanceList
        lda     #BG3_TEXT_COLOR::TEAL
        sta     zTextColor
        ldy     #near SkillsDanceTitleText
        jsr     DrawPosKana
        jsr     SkillsPortraitTask
        jmp     InitDMA1BG3ScreenB

; ------------------------------------------------------------------------------

; [ draw dance list text ]

DrawDanceList:
@578a:  jsr     GetDanceList
        jsr     GetListTextPos
        inc     ze6
.if !LANG_EN
        inc     ze6
.endif
        stz     ze5
        ldy     #4
@5797:  phy
        jsr     DrawDanceListRow
        lda     ze6
        inc4
        and     #$1f
        sta     ze6
        ply
        dey
        bne     @5797
        rts

; ------------------------------------------------------------------------------

; [ draw one row of dance list (2 dance names) ]

DrawDanceListRow:
@57aa:  jsr     GetDanceNamePtr
.if LANG_EN
        ldx     #3
        jsr     DrawDanceName
        inc     ze5
        jsr     GetDanceNamePtr
        ldx     #17
        jsr     DrawDanceName
.else
        ldx     #5
        jsr     DrawDanceName
        inc     ze5
        jsr     GetDanceNamePtr
        ldx     #19
        jsr     DrawDanceName
.endif
        inc     ze5
        rts

; ------------------------------------------------------------------------------

; [ get pointer to dance name ]

GetDanceNamePtr:
@57c1:  ldy     #DANCE_NAME::ITEM_SIZE
        sty     zeb
        ldy     #near DanceName
        sty     zef
        lda     #^DanceName
        sta     zf1
        rts

; ------------------------------------------------------------------------------

; [ draw dance name ]

DrawDanceName:
@57d0:  lda     ze6
        jsr     GetBG1TilemapPtr
        longa
        txa
        sta     $7e9e89
        shorta
        clr_a
        lda     ze5
        tax
        lda     $7e9d89,x
        cmp     #$ff
        beq     @57f0
        jsr     LoadArrayItem
        jmp     DrawPosTextBuf
@57f0:  ldy     #DANCE_NAME::ITEM_SIZE
        ldx     #$9e8b
        stx     hWMADDL
        lda     #$ff
@57fb:  sta     hWMDATA
        dey
        bne     @57fb
        stz     hWMDATA
        jmp     DrawPosTextBuf

; ------------------------------------------------------------------------------

; [  ]

_c35807:
@5807:  clr_a
        lda     z60
        tax
        lda     #$ff
        sta     wTaskProp::w7e35c9,x
        rts

; ------------------------------------------------------------------------------

; [  ]

_c35812:
.if LANG_EN
        jsr     DrawTargetMenuGBA       ; ff6 advance: the item target layout
        jsr     GetMagicDescPtr         ; the description in the right column
        ldx     #DESC_TEXT              ; (before the mp cost: its map covers
        stx     hWMADDL                 ; 5 lines)
        jsr     GetSelMagic
        jsr     LoadItemDesc
        jsr     ItemTargetRenderDesc
        jsr     _c3584b
        jmp     _c3319f
.else
@5812:  jsr     ClearBG2ScreenA
        ldy     #near _c3583f
        jsr     DrawWindow
        ldy     #near _c35843
        jsr     DrawWindow
        ldy     #near _c35847
        jsr     DrawWindow
        jsr     TfrBG2ScreenAB
        jsr     ClearBG1ScreenB
        ldy     #$ffc0
        sty     zBG1HScroll
        lda     #$02
        tsb     z45
        jsr     _c3318a
        jsr     _c3584b
        jmp     _c3319f

; ------------------------------------------------------------------------------

_c3583f:
@583f:  .byte   $9d,$58,$13,$18

_c35843:
@5843:  .byte   $8b,$58,$07,$02

_c35847:
@5847:  .byte   $8b,$59,$07,$03
.endif

; ------------------------------------------------------------------------------

; [  ]

_c3584b:
.if LANG_EN
@584b:  lda     #BG3_TEXT_COLOR::TEAL   ; GBA: a teal label
.else
@584b:  lda     #BG3_TEXT_COLOR::DEFAULT
.endif
        sta     zTextColor
        ldy     #near SkillsMPNeededText
        jsr     DrawPosKana
.if LANG_EN
        lda     #BG3_TEXT_COLOR::DEFAULT
        sta     zTextColor
        ldy     zSelCharPropPtr         ; ff6 advance: the caster's name
        phy
        jsr     GetCasterCharPtr
        sty     zSelCharPropPtr
        ldy_pos BG3A, {21, 7}
        jsr     DrawCharName
        ply
        sty     zSelCharPropPtr
.endif
        clr_a
        lda     z4b
        sta     ze5
        jsr     GetMagicNamePtr
        longa
.if LANG_EN
        lda_pos BG3A, {21, 9}           ; (icon under the caster name)
.else
        lda_pos BG3A, {3, 2}
.endif
        sta     $7e9e89
        shorta
        jsr     GetListMagicIndex
        jsr     LoadArrayItem
        jsr     DrawPosTextBuf
        jsr     GetListMagicIndex
        jsr     CalcMPCost
        jsr     HexToDec3
.if LANG_EN
        ldx_pos BG3A, {28, 20}
.else
        ldx_pos BG3A, {5, 8}
.endif
        jsr     DrawNum2
        jmp     DrawPosTextBuf

; ------------------------------------------------------------------------------

SkillsMPNeededText:
        pos_text SKILLS_MP_NEEDED

; ------------------------------------------------------------------------------

; [ init esper detail menu ]

InitGenjuDetailMenu:
@5897:  ldy     z4f
        sty     z8e
        lda     z4a
        sta     z90
        jsr     LoadGenjuProp
        jsr     DrawGenjuDetailMenu
        jsr     InitDMA1BG1ScreenB
        jsr     WaitVblank
        jsr     InitDMA1BG1ScreenA
        longa
        lda     #$0100
        sta     $7e9a10
        shorta
        lda     z49
        sta     z5f
        lda     #$07
        sta     z49
        jsr     LoadSkillsBG1VScrollHDMATbl
        lda     #$c0
        trb     z46
        jsr     LoadGenjuDetailCursor
        jmp     InitGenjuDetailCursor

; ------------------------------------------------------------------------------

; [ menu state $4d: esper detail ]

        array_label MENU_STATE, MENU_STATE::SKILLS_GENJU_DETAIL
@58ce:  jsr     UpdateGenjuDetailCursor
        jsr     _c35b93

; A button
        lda     zNewCtrlState_L
        bit     #JOY_A
        beq     @590a
        clr_a
        lda     z4b
        bne     @590a
        lda     z99
        jsr     _c35574
        sta     ze0
        lda     zTextColor
        cmp     #BG1_TEXT_COLOR::GRAY
        bne     @5902
        jsr     PlayInvalidSfx
        lda     #$10
        tsb     z45
        jsr     _c3559a
        ldy     #$0020
        sty     zWaitCounter
        lda     #MENU_STATE::SKILLS_GENJU_ERROR
        sta     zMenuState
        jmp     InitDMA1BG1ScreenB

; equip esper
@5902:  jsr     PlaySelectSfx
        jsr     _c32929
        bra     _c35913

; B button
@590a:  lda     zNewCtrlState_H
        bit     #>JOY_B
        beq     _597c
        jsr     PlayCancelSfx

_c35913:
@5913:  lda     #$10
        tsb     z45
        lda     z5f
        sta     z49
        jsr     DrawGenjuList
        jsr     CreateScrollArrowTask1
        longa
.if LANG_EN
        lda     #$6000 / (GENJU_LIST_ROWS - 8)  ; as the list init (field_menu)
        sta     wTaskProp::SpeedY_H,x
        lda     #$0068 - SKILLS_LIST_DY
.else
        lda     #$1333
        sta     wTaskProp::SpeedY_H,x
        lda     #$0060
.endif
        sta     wTaskProp::SpeedX_H,x
        shorta
        jsr     LoadGenjuCursor
        lda     z8e
        sta     z4d
        ldy     z8e
        sty     z4f
        lda     z90
        sta     z4a
        lda     z4a
        sta     ze0
        lda     z50
        sec
        sbc     ze0
        sta     z4e
        jsr     InitGenjuCursor
.if LANG_EN
        lda     #GENJU_LIST_ROWS - 8    ; max page scroll position
        sta     z5c
        lda     #3                      ; GBA: 3 columns
        sta     z5b
        lda     #$08
        sta     z5a
.else
        lda     #$05
        sta     z5c
        lda     #$09
        sta     z5a
        lda     #$02
        sta     z5b
.endif
        jsr     InitDMA1BG1ScreenA
        jsr     WaitVblank
        longa
        clr_a
        sta     $7e9a10
        shorta
        ldy     #$0100
        sty     zBG2HScroll
        sty     zBG3HScroll
        jsr     LoadSkillsBG1VScrollHDMATbl
        jsr     InitDMA1BG1ScreenB
        lda     #MENU_STATE::SKILLS_GENJU_SELECT
        sta     zMenuState
_597c:  rts

; ------------------------------------------------------------------------------

; [ load cursor for esper details ]

LoadGenjuDetailCursor:
@597d:  ldy     #near GenjuDetailCursorProp
        jmp     LoadCursor

; ------------------------------------------------------------------------------

; [ update cursor positions for esper details ]

UpdateGenjuDetailCursor:
@5983:  jsr     MoveCursor

InitGenjuDetailCursor:
@5986:  ldy     #near GenjuDetailCursorPos
        jmp     UpdateCursorPos

; ------------------------------------------------------------------------------

GenjuDetailCursorProp:
        cursor_prop {0, 0}, {1, 7}, NO_X_WRAP

GenjuDetailCursorPos:
@5991:  cursor_pos {16, 112 - SKILLS_LIST_DY}
        .repeat 6, i
        cursor_pos {24, 124 - SKILLS_LIST_DY + i * 12}
        .endrep

; ------------------------------------------------------------------------------

; [ draw esper detail menu ]

DrawGenjuDetailMenu:
@599f:  lda     #BG1_TEXT_COLOR::DEFAULT
        sta     zTextColor
        ldy     #near GenjuLearnRateText
        jsr     DrawPosKana
        ldy     #near GenjuLearnPctText
        jsr     DrawPosKana
        lda     z99
        jsr     _c35574
.if LANG_EN
        ldy_pos BG1B, {4, 15}
.else
        ldy_pos BG1B, {4, 16}
.endif
        jsr     InitTextBuf
        clr_a
        lda     z99
        asl3
        tax
        ldy     #8
@59c4:  lda     f:GenjuName,x
        sta     hWMDATA
        inx
        dey
        bne     @59c4
        stz     hWMDATA
        jsr     DrawPosTextBuf
        clr_a
        lda     z4b
        tax
        lda     $7e9d89,x
        sta     hWRMPYA
        lda     #11
        sta     hWRMPYB
        lda     #BG1_TEXT_COLOR::DEFAULT
        sta     zTextColor
.if LANG_EN
        ldy     #$0011
.else
        ldy     #$0012
.endif
        sty     zf5
        longa
        lda     hRDMPYL
        tax
@59f4:  shorta
        lda     f:GenjuProp,x               ; magic learn rate
        sta     ze0
        inx
        lda     f:GenjuProp,x               ; magic spell id
        sta     ze1
        inx
        phx
        ldx     #$0005
        ldy     zf5
        lda     ze1
        pha
        jsr     DrawGenjuMagicName
        ldx     #$0018
        ldy     zf5
        pla
        sta     ze1
        jsr     _c35a84
        plx
        longa
        inc     zf5
        inc     zf5
        lda     zf5
.if LANG_EN
        cmp     #$001b
.else
        cmp     #$001c
.endif
        bne     @59f4
        shorta
        lda     f:GenjuProp,x               ; level up bonus
        cmp     #$ff
        beq     @5a67
        sta     hWRMPYA
        lda     #GENJU_BONUS_NAME::ITEM_SIZE
        sta     hWRMPYB
.if LANG_EN
        ldy_pos BG1B, {5, 27}
.else
        ldy_pos BG1B, {5, 28}
.endif
        jsr     InitTextBuf
        ldx     zZero
@5a43:  lda     f:GenjuAtLevelUpText,x
        sta     hWMDATA
        inx
        cpx     #sizeof_GenjuAtLevelUpText
        bne     @5a43
        ldx     hRDMPYL
        ldy     #GENJU_BONUS_NAME::ITEM_SIZE
@5a56:  lda     f:GenjuBonusName,x
        sta     hWMDATA
        inx
        dey
        bne     @5a56
        stz     hWMDATA
        jmp     DrawPosTextBuf
.if LANG_EN
@5a67:  ldy_pos BG1B, {5, 27}
.else
@5a67:  ldy_pos BG1B, {5, 28}
.endif
        jsr     InitTextBuf
        ldy     #sizeof_GenjuAtLevelUpText + GENJU_BONUS_NAME::ITEM_SIZE
        ldx     #$9e8b
        stx     hWMADDL
        lda     #$ff
@5a78:  sta     hWMDATA
        dey
        bne     @5a78
        stz     hWMDATA
        jmp     DrawPosTextBuf

; ------------------------------------------------------------------------------

; [  ]

_c35a84:
@5a84:  jsr     GetBG1ScreenBPtr
        longa
        txa
        sta     $7e9e89
        shorta
        ldx     #$9e8b
        stx     hWMADDL
        lda     ze1
        cmp     #$ff
        beq     @5ad1
        jsr     GetMagicLearnPct
        cmp     #$ff
        beq     @5ac2
        pha
        lda     #$ff
        sta     hWMDATA
        pla
        jsr     HexToDec3
        lda     zf8
        sta     hWMDATA
        lda     zf9
        sta     hWMDATA
@5ab7:  lda     #$cd
        sta     hWMDATA
@5abc:  stz     hWMDATA
        jmp     DrawPosTextBuf
@5ac2:  lda     #ZERO_CHAR+1
        sta     hWMDATA
        lda     #ZERO_CHAR
        sta     hWMDATA
        sta     hWMDATA
        bra     @5ab7
@5ad1:  lda     #$ff
        sta     hWMDATA
        sta     hWMDATA
        sta     hWMDATA
        sta     hWMDATA
        bra     @5abc

; ------------------------------------------------------------------------------

; [ draw magic name and learn rate in esper/armor detail menu ]

DrawGenjuMagicName:
@5ae1:  jsr     GetBG1ScreenBPtr
        longa
        txa
        sta     $7e9e89
        shorta

DrawItemMagicName:
@5aed:  jsr     GetMagicNamePtr
        lda     ze1
        cmp     #$ff
        beq     @5b26
        jsr     LoadArrayItem
.if LANG_EN
        ldx     #$9e92
.else
        ldx     #$9e90
.endif
        stx     hWMADDL
        lda     #COLON_CHAR
        sta     hWMDATA
        lda     #$ff
        sta     hWMDATA
        sta     hWMDATA
.if !LANG_EN
        sta     hWMDATA
.endif
        lda     #$d7                    ; multiplication sign
        sta     hWMDATA
        lda     ze0
        jsr     HexToDec3
        lda     zf8
        sta     hWMDATA
        lda     zf9
        sta     hWMDATA
        stz     hWMDATA
.if LANG_EN
        lda     #COLON_CHAR             ; ff6 advance: the colon is a column
        sta     f:$7f0000+VWF_COLS
.endif
        jmp     DrawPosTextBuf

; empty magic slot
.if LANG_EN
@5b26:  ldy     #15
.else
@5b26:  ldy     #13
.endif
        ldx     #$9e8b
        stx     hWMADDL
        lda     #$ff
@5b31:  sta     hWMDATA
        dey
        bne     @5b31
        stz     hWMDATA
        jmp     DrawPosTextBuf

; ------------------------------------------------------------------------------

; [ get tilemap offset (bg1, screen B) ]

; Y: vertical position
; X: horizontal position

GetBG1ScreenBPtr:
@5b3d:  longa
        tya
        asl6
        sta     ze7
        txa
        asl
        clc
        adc     ze7
        adc     #near wBG1Tiles::ScreenB
        tax
        shorta
        rts

; ------------------------------------------------------------------------------

; [ load esper properties ]

LoadGenjuProp:
@5b54:  clr_a
        lda     z99
        sta     $7eab8d
        lda     z4b
        tax
        lda     $7e9d89,x
        sta     hWRMPYA
        lda     #11
        sta     hWRMPYB
        phb
        lda     #$7e
        pha
        plb
        ldy     #$0001
        longa
        lda     f:hRDMPYL
        tax
        shorta
@5b7b:  inx
        lda     f:GenjuProp,x               ; esper properties
        sta     $ab8d,y
        inx
        iny
        cpy     #6
        bne     @5b7b
        lda     f:GenjuProp,x
        sta     $ab93
        plb
        rts

; ------------------------------------------------------------------------------

; [  ]

_c35b93:
@5b93:  ldx     #DESC_TEXT
        stx     hWMADDL
        clr_a
        lda     z4b
        tax
        lda     $7eab8d,x
        cmp     #$ff
        beq     @5bd1
        pha
        jsr     GetGenjuDescPtr
        pla
        longa
        asl
        tay
        lda     [ze7],y
        tay
        shorta
@5bb3:  lda     [zeb],y
        beq     @5bbd
        sta     hWMDATA
        iny
        bra     @5bb3
@5bbd:  dey
        lda     [zeb],y
        iny
        cmp     #$1c
        beq     @5bd5
        cmp     #$1d
        beq     @5bd5
        cmp     #$1e
        beq     @5bd5
        cmp     #$1f
        beq     @5bd5
@5bd1:  stz     hWMDATA
        rts
@5bd5:  stz     hWMDATA
        iny
        bra     @5bb3

; ------------------------------------------------------------------------------

; [ load esper or magic description for esper menu ]

GetGenjuDescPtr:
@5bdb:  lda     z4b
        beq     GetGenjuAttackDescPtr
        cmp     #$06
        beq     GetGenjuBonusDescPtr

GetMagicDescPtr:
@5be3:  ldx     #near MagicDescPtrs
        stx     ze7
        ldx     #near MagicDesc
        stx     zeb
        lda     #^MagicDescPtrs
        sta     ze9
        lda     #^MagicDesc
        sta     zed
        rts

GetGenjuBonusDescPtr:
@5bf6:  ldx     #near GenjuBonusDescPtrs
        stx     ze7
        ldx     #near GenjuBonusDesc
        stx     zeb
        lda     #^GenjuBonusDescPtrs
        sta     ze9
        lda     #^GenjuBonusDesc
        sta     zed
        rts

GetGenjuAttackDescPtr:
@5c09:  ldx     #near GenjuAttackDescPtrs
        stx     ze7
        ldx     #near GenjuAttackDesc
        stx     zeb
        lda     #^GenjuAttackDescPtrs
        sta     ze9
        lda     #^GenjuAttackDesc
        sta     zed
        rts

; ------------------------------------------------------------------------------

BlitzInputTileTbl:
.if LANG_EN
@5c1c:  .word   $0000,$0000,$0000,$2097,$2098,$208b,$2091,$20d6
@5c2c:  .word   $a0d4,$60d6,$20d5,$c0d6,$20d4,$a0d6,$60d5
.else
@5c1c:  .word   $0000,$0000,$0000,$2037,$2038,$202b,$2031,$20d6
@5c2c:  .word   $a0d4,$60d6,$20d5,$c0d6,$20d4,$a0d6,$60d5
.endif

.if !LANG_EN
; unused
SkillsListTextPtrs:
@5c3a:  .addr   SkillsGenjuText
        .addr   SkillsMagicText
        .addr   SkillsBushidoText
        .addr   SkillsBlitzText
        .addr   SkillsLoreText
        .addr   SkillsRageText
        .addr   SkillsDanceText
.endif

SkillsGenjuText:                pos_text SKILLS_LIST_GENJU
SkillsMagicText:                pos_text SKILLS_LIST_MAGIC
SkillsBushidoText:              pos_text SKILLS_LIST_BUSHIDO
SkillsBlitzText:                pos_text SKILLS_LIST_BLITZ
SkillsLoreText:                 pos_text SKILLS_LIST_LORE
SkillsRageText:                 pos_text SKILLS_LIST_RAGE
SkillsDanceText:                pos_text SKILLS_LIST_DANCE

SkillsCharLabelTextList:
        .addr   SkillsCharLevelText
        .addr   SkillsCharHPText
        .addr   SkillsCharMPText
        calc_size SkillsCharLabelTextList

; text for small skills window

; there's a bug here: if you first select "espers" and then select "rage" for example, the last two
; characters of espers don't get erased and it instead displays "ragers"

.if !LANG_EN
SkillsBlankTitleText:           pos_text SKILLS_BLANK_TITLE
.endif
SkillsMPCostText:               pos_text SKILLS_MP_COST
.if LANG_EN
SkillsMagicTitleText:           pos_text SKILLS_MAGIC_TITLE
.endif
SkillsLoreTitleText:            pos_text SKILLS_LORE_TITLE
SkillsRageTitleText:            pos_text SKILLS_RAGE_TITLE
SkillsDanceTitleText:           pos_text SKILLS_DANCE_TITLE
SkillsGenjuTitleText:           pos_text SKILLS_GENJU_TITLE
SkillsBlitzTitleText:           pos_text SKILLS_BLITZ_TITLE
SkillsBushidoTitleText:         pos_text SKILLS_BUSHIDO_TITLE

SkillsCharLevelText:            pos_text SKILLS_CHAR_LEVEL
SkillsCharHPText:               pos_text SKILLS_CHAR_HP
SkillsCharMPText:               pos_text SKILLS_CHAR_MP
SkillsCharHPSlashText:          pos_text SKILLS_CHAR_HP_SLASH
SkillsCharMPSlashText:          pos_text SKILLS_CHAR_MP_SLASH

GenjuEquipErrorMsgText:         raw_text GENJU_EQUIP_ERROR_MSG
GenjuLearnPctText:              pos_text GENJU_LEARN_PCT
GenjuLearnRateText:             pos_text GENJU_LEARN_RATE
GenjuAtLevelUpText:
        raw_text GENJU_AT_LEVEL_UP
        calc_size GenjuAtLevelUpText

; ------------------------------------------------------------------------------
