; +----------------------------------------------------------------------------+
; |                                                                            |
; |                         FINAL FANTASY VI ADVANCE                           |
; |                                                                            |
; +----------------------------------------------------------------------------+
; | file: ex/ex_main.asm                                                       |
; |                                                                            |
; | description: expansion module (code in the 4 MB expansion banks)           |
; +----------------------------------------------------------------------------+

.p816

.include "src/common/const.inc"
.include "src/common/hardware.inc"
.include "src/common/macros.inc"
.include "src/common/code_ext.inc"

; battle ram shared by the battle and battle graphics modules (wItemList, ...)
.include "src/battle/battle_common.inc"

; ff6 advance world-mode scripts (event/event_main.asm, segment event_ex)
.import LandDragonsDen, LandSoulShrine, FerryLeviathan
.import ColosseumProp, ColosseumPropEx
.import CactuarScene

; ------------------------------------------------------------------------------

        .segment "ex_code"

.if MOVIES
        .include "movie.asm"
.endif
        .include "items.asm"
        .include "items_inv.asm"
        .include "items_btl.asm"
        .include "items_fld.asm"
        .include "genju_btl.asm"
        .include "save_ex.asm"
        .include "spells.asm"
        .include "event_ex.asm"
        .include "world_ex.asm"
        .include "colosseum_ex.asm"
        .include "reward_ex.asm"
        .include "cactuar_ex.asm"
        .include "ending_ex.asm"
        .include "dash_ex.asm"
        .include "backdrop_ex.asm"
        .include "dlg_font_ex.asm"
        .include "face_ex.asm"
        .include "achieve_ex.asm"
        .include "title_menu_ex.asm"
        .include "flash_ex.asm"
        .include "btl_vwf_ex.asm"
        .include "genju_anim_ex.asm"
        .include "dlg_item_ex.asm"
