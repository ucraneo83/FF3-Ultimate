.include "src/text/magic_desc.inc"

; ------------------------------------------------------------------------------

; d8/c9a0
.segment "magic_desc"

MagicDesc:
.if LANG_EN
; ff6 advance: the GBA descriptions, in bank f0 (cfg/ff6-en.cfg)
        .incbin "assets/text/magic_desc.bin"
.else
        fixed_block $0400
        .incbin "assets/text/magic_desc.bin"
        end_fixed_block
.endif

; ------------------------------------------------------------------------------

; d8/cf80
.segment "magic_desc_ptrs"

MagicDescPtrs:
        ptr_tbl MAGIC_DESC

; ------------------------------------------------------------------------------
