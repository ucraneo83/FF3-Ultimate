.ifndef CODE_EXT_INC
CODE_EXT_INC = 1

; field module
.global LoadMapCharGfx_ext, CheckBattleWorld_ext, DoPoisonDmg_ext
.global DecTimersMenuBattle_ext
.global FaceSet_ext, FaceSetWait_ext, FaceStart_ext, FaceVram_ext, FacePageBreak_ext, FaceParse_ext
.global FaceFrame_ext, FaceNmi_ext
.global AchFieldFrame_ext, AchSlot_ext, AchDesp_ext, AchColos_ext, AchEval_ext
.global FlashSwap_ext, FlashMath_ext, FlashMain_ext, FlashEnd_ext, FlashCancel_ext
.global TitleMenuInit_ext, TitleMenuInput_ext, TitleMenuDraw_ext, TitleSkip_ext, TitleRestart_ext, TitleChoice_ext, TitleBack_ext

; battle module
.global Battle_ext, UpdateBattleTime_ext
.global UpdateEquip_ext, CalcMagicEffect_ext

; battle graphics module
.global SineTbl8, SineTbl16
.global ExecBtlGfx_ext, Decompress_ext

; cutscene module
.global OpeningCredits_ext, TitleScreen_ext
.global FloatingContScene_ext, WorldOfRuinScene_ext
.global TheEnd_ext

; expansion module
.global PlayMovie_ext, InvItemHi_ext, ItemHiNewGame_ext, ItemHiValidate_ext
.global InvAddItem_ext, InvRemoveItem_ext, EquipHiAt_ext, EquipHiGet_ext, EquipHiSet_ext
.global InvSetHiX_ext, InvSwapHiXY_ext, ItemHiClearInv_ext
.global SetCurHi1_ext, AddListItemHiX_ext, WriteItemRowIds_ext, LootMatch_ext
.global WeaponAnimNum_ext, FindInvSnes_ext, ThrowListCheck_ext
.global PlayerSpeed_ext, LoadLetterGfx_ext, BtlLargeLetter_ext
.global MapBackdrop_ext, MapBackdropColor_ext
.global BtlVwfLetter_ext, BtlVwfFlush_ext, BtlVwfNmi_ext, BtlVwfInit_ext, BtlVwfReload_ext
.global BtlFontTileSrc_ext, WaitTfrVRAM_far, DlgItemName_ext
.global AnimCmd00Ex_ext, AnimCmd00Ret, MagicAnimBase_ext, AnimTypeEx_ext, GenjuExNameIdx_ext
.global BtlBigGenjuAtk_ext
.global LoadSummonGfxBG1_far, SetColorMathHDMA_far

; ff6 advance: calling near (rts) battle graphics routines from other banks.
; c1call / c2call push the caller's return (for an rtl) and the address of an
; rtl in the routine's bank (for its rts), then jump there. Same register
; sizes and data bank as a jsr from that bank. Their return label ends the
; scope of cheap local labels (@name): use plain labels across a call.
.global BtlGfxRtlC1, BtlGfxRtlC2
.global LoadAnimGfxProp, LoadSpriteAnimGfx, LoadBG1AnimGfx, LoadBG3AnimGfx
.global LoadBG3AnimFrames, _c19e80, LoadSpriteAnimPal, CalcVec         ; bank c1
.global CopyThread, SetNumThreads, LoadSummonPalBG1, InitCircle        ; bank c2
.global AnimType5C, AnimType2D                                          ; bank c2

.macro c1call routine
        .local Ret
        phk
        per     Ret - 1
        pea     .loword(BtlGfxRtlC1 - 1)
        jml     routine
Ret:
.endmacro

.macro c2call routine
        .local Ret
        phk
        per     Ret - 1
        pea     .loword(BtlGfxRtlC2 - 1)
        jml     routine
Ret:
.endmacro
.global BtlVwfListLetter_ext
.global BtlVwfLend_ext, BtlVwfUnlend_ext
.global BtlMonCount_ext
.global ObjWalkPose_ext
.global BtlBigAtk_ext, BtlBigGenju_ext, BtlBigMagic_ext, BtlBigItem_ext, BtlBigSpecial_ext
BTL_PLAIN_TEXT = $7f9f70                ; numbers / gauges being drawn (BV_PLAIN)
BTL_BIG_NAME = $7f9db4                  ; attack name window: the name to draw
.global ClearThrowHi_ext, ThrowRowIds_ext, ThrowSelHi_ext, FindActionItem_ext
.global ThrowExecHi_ext, ItemPropPtrHi_ext, ItemPropPtrHiClr_ext, ThrowReturnHi_ext
.global MimicSaveHi_ext, MimicLoadHi_ext
.global AttackNameHi_ext, ThrowAnimHi_ext, JumpAnimHi_ext
.global ItemJumpThrowAnim                ; btlgfx data, used by the jump/throw helpers
.global InvAddSnes_ext, InvRemoveSnes_ext, EquipToInvX_ext, EquipHiClearCharY_ext
.global MonsterGfxOfs_ext, AddMonsterGfxOffset_ext
.global GenjuExMP, GenjuExTargetMP_ext, GenjuExChoose_ext
.global GenjuExLoadProp_ext, GenjuExAnim_ext
.global SaveExNewGame_ext, SaveExLoad_ext, SaveExSave_ext
.global EventBattleEx_ext, EventXbit_ext, GetXbit_ext
.global LandAirshipEx_ext
.global FerryLeviathanEx_ext
.global LoadColosseumPropEx_ext, ColosseumMonsterGfxX_ext, ColosseumMonsterNamePtr_ext
.global ColosseumPrizeHi_ext, ColosseumMsgItemHi_ext, ColosseumExcalipoor_ext
.global FormationRewardEx_ext, FormationRewardDoneEx_ext
.global KillCountEx_ext, CheckBattleWorldEx_ext, WorldBattleEndEx_ext
.global MenuLockEx_ext
.global TheEndEx_ext, TheEndExitEx_ext, EndingBackup_ext
.global SpellExProp, SpellExOrderPos_ext, SpellExGetLearn_ext, SpellExRowLearn_ext
.global SpellExIncLearn_ext, SpellExNextLearned_ext

; menu module
.global OpenMenu_ext, UpdateCtrlBattle_ext, InitCtrl_ext, UpdateCtrlField_ext
.global IncGameTime_ext, LoadSavedGame_ext, EndingCutscene_ext
.global OptimizeCharEquip_ext, EndingAirshipScene_ext

; sound module
.global InitSound_ext, ExecSound_ext
.global TfrSong_ext, TfrSongScript_ext  ; unused

; world module
.global LoadWorld_ext, UpdateMode7Vars_ext, UpdateMode7Rot_ext
.global PushMode7Vars_ext, PopMode7Vars_ext, UpdateMode7Circle_ext
.global MagitekTrain_ext, EndingAirshipScene2_ext

.endif
