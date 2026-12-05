.include "src/text/dlg.inc"

.export DTETbl, DlgBankInc, DlgPtrs

; ------------------------------------------------------------------------------

; c0/dfa0
.segment "dte_tbl"

DTETbl:
.if LANG_EN
        .incbin "assets/text/dte_tbl.bin"
.else
        .res $0100
.endif

; ------------------------------------------------------------------------------

; cc/e600
.segment "dialogue_ptrs"

.if LANG_EN
; ff6 advance: the GBA script needs 3 banks: the first dialogue index in the
; second bank, then in the third bank ($ffff: none)
DlgBankInc:
        .repeat 2, b
                @found .set 0
                .repeat DLG::COUNT, i
                        .if @found = 0 .and (b + 1) * $10000 <= array_item DLG, i
                        .word i
                        @found .set 1
                        .endif
                .endrep
                .if !@found
                .word $ffff
                .endif
        .endrep
.else
; find the first dialogue index in the second bank
DlgBankInc:
        @first_bank .set 1
        .repeat DLG::COUNT, i
                .if @first_bank .and $ffff <= array_item DLG, i
                .word i
                @first_bank .set 0
                .endif
        .endrep
        .if @first_bank
                .word $ffff
                ; .out "Only one dialogue bank needed"
        .endif
.endif

DlgPtrs:
        ptr_tbl DLG

; ------------------------------------------------------------------------------

; cd/0000 (ff6 advance: f5/0000, 3 banks for the GBA script)
.segment "dialogue"

.if LANG_EN
        fixed_block $030000
.else
        fixed_block $01b000
.endif

Dlg:   .incbin "assets/text/dlg.bin"
        end_fixed_block

; ------------------------------------------------------------------------------
