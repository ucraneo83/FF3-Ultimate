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
