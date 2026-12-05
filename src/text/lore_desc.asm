.include "src/text/lore_desc.inc"

; ------------------------------------------------------------------------------

; ed/77a0
.segment "lore_desc"

LoreDesc:
.if LANG_EN
; ff6 advance: the GBA descriptions, in bank f0 (cfg/ff6-en.cfg)
        .incbin "assets/text/lore_desc.bin"
.else
        .incbin "assets/text/lore_desc.bin"
.endif

; ------------------------------------------------------------------------------

; ed/7a70
.segment "lore_desc_ptrs"

LoreDescPtrs:
        ptr_tbl LORE_DESC

; ------------------------------------------------------------------------------
