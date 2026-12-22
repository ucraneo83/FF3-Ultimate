.ifndef MENU_TEXT_INC
MENU_TEXT_INC = 1

; small text codec (default)
#codec s
#char_table null_terminated_en
#char_table text_en
#char_table small_symbols_en

; big text codec
#codec b
#char_table null_terminated_en
#char_table text_en
#char_table big_symbols_en

; japanese small text codec for unused carryover text
#codec j
#char_table null_terminated_jp
#char_table kana
#char_table small_symbols_jp

; ------------------------------------------------------------------------------

; misc. individual text characters
.define ZERO_CHAR                       "0"
.define ELLIPSIS_CHAR                   "_"
.define COLON_CHAR                      ":"
.define GAUGE_EMPTY_CHAR                "{gauge_empty}"
.define GAUGE_FULL_CHAR                 "{gauge_full}"
.define GAUGE_LEFT_CHAR                 "{gauge_left}"
.define GAUGE_RIGHT_CHAR                "{gauge_right}"

; ------------------------------------------------------------------------------

; field menu text strings
.define MAIN_MENU_WOUNDED               {"KO      "}

.define CHAR_BLOCK_1_LEVEL              BG1A, {9, 5}, {"LV{0}"}
.define CHAR_BLOCK_1_HP                 BG1A, {9, 6}, {"HP{0}"}
.define CHAR_BLOCK_1_MP                 BG1A, {9, 7}, {"MP{0}"}
.define CHAR_BLOCK_1_HP_SLASH           BG1A, {15, 6}, {"/{0}"}
.define CHAR_BLOCK_1_MP_SLASH           BG1A, {15, 7}, {"/{0}"}

.define CHAR_BLOCK_2_LEVEL              BG1A, {9, 11}, {"LV{0}"}
.define CHAR_BLOCK_2_HP                 BG1A, {9, 12}, {"HP{0}"}
.define CHAR_BLOCK_2_MP                 BG1A, {9, 13}, {"MP{0}"}
.define CHAR_BLOCK_2_HP_SLASH           BG1A, {15, 12}, {"/{0}"}
.define CHAR_BLOCK_2_MP_SLASH           BG1A, {15, 13}, {"/{0}"}

.define CHAR_BLOCK_3_LEVEL              BG1A, {9, 17}, {"LV{0}"}
.define CHAR_BLOCK_3_HP                 BG1A, {9, 18}, {"HP{0}"}
.define CHAR_BLOCK_3_MP                 BG1A, {9, 19}, {"MP{0}"}
.define CHAR_BLOCK_3_HP_SLASH           BG1A, {15, 18}, {"/{0}"}
.define CHAR_BLOCK_3_MP_SLASH           BG1A, {15, 19}, {"/{0}"}

.define CHAR_BLOCK_4_LEVEL              BG1A, {9, 23}, {"LV{0}"}
.define CHAR_BLOCK_4_HP                 BG1A, {9, 24}, {"HP{0}"}
.define CHAR_BLOCK_4_MP                 BG1A, {9, 25}, {"MP{0}"}
.define CHAR_BLOCK_4_HP_SLASH           BG1A, {15, 24}, {"/{0}"}
.define CHAR_BLOCK_4_MP_SLASH           BG1A, {15, 25}, {"/{0}"}

.define MAIN_MENU_ITEM                  BG3A, {22, 1}, {"Item{0}"}
.define MAIN_MENU_SKILLS                BG3A, {22, 3}, {"Skills{0}"}
.define MAIN_MENU_EQUIP                 BG3A, {22, 5}, {"Equip{0}"}
.define MAIN_MENU_RELIC                 BG3A, {22, 7}, {"Relic{0}"}
.define MAIN_MENU_STATUS                BG3A, {22, 9}, {"Status{0}"}
.define MAIN_MENU_FORMATION             BG3A, {22, 11}, {"Order{0}"}
.define MAIN_MENU_CONFIG                BG3A, {22, 13}, {"Config{0}"}
.define MAIN_MENU_ACHIEVE               BG3A, {22, 15}, {"Achievements{0}"}
.define MAIN_MENU_SAVE                  BG3A, {22, 29}, {"Save{0}"}  ; row 29: 9th line (main_gba.asm)
.define MAIN_MENU_TIME                  BG3A, {21, 21}, {"Time{0}"}
.define MAIN_MENU_COLON                 BG3A, {27, 21}, {":{0}"}
.define MAIN_MENU_STEPS                 BG3A, {21, 23}, {"Steps{0}"}  ; fit 3
.define MAIN_MENU_GIL                   BG3A, {21, 25}, {"Gp{0}"}  ; fit 2

.define GAME_LOAD_YES                   BG3A, {26, 9}, {"Yes{0}"}
.define GAME_LOAD_NO                    BG3A, {26, 11}, {"No{0}"}
.define GAME_LOAD_MSG_1                 BG3A, {23, 3}, {"This{0}"}
.define GAME_LOAD_MSG_2                 BG3A, {23, 5}, {"data?{0}"}

.define GAME_SAVE_MSG_1                 BG3A, {23, 3}, {"Erasing{0}"}
.define GAME_SAVE_MSG_2                 BG3A, {23, 5}, {"data.{0}"}
.define GAME_SAVE_MSG_3                 BG3A, {23, 7}, {"Okay?{0}"}

; character classes (ff6 advance): GBA text only (assets/text_gba), none without it
.define CHAR_CLASS_0                    {"{0}"}  ; fit 7
.define CHAR_CLASS_1                    {"{0}"}  ; fit 7
.define CHAR_CLASS_2                    {"{0}"}  ; fit 7
.define CHAR_CLASS_3                    {"{0}"}  ; fit 7
.define CHAR_CLASS_4                    {"{0}"}  ; fit 7
.define CHAR_CLASS_5                    {"{0}"}  ; fit 7
.define CHAR_CLASS_6                    {"{0}"}  ; fit 7
.define CHAR_CLASS_7                    {"{0}"}  ; fit 7
.define CHAR_CLASS_8                    {"{0}"}  ; fit 7
.define CHAR_CLASS_9                    {"{0}"}  ; fit 7
.define CHAR_CLASS_10                   {"{0}"}  ; fit 7
.define CHAR_CLASS_11                   {"{0}"}  ; fit 7
.define CHAR_CLASS_12                   {"{0}"}  ; fit 7
.define CHAR_CLASS_13                   {"{0}"}  ; fit 7
.define CHAR_CLASS_14                   {"{0}"}  ; fit 7
.define CHAR_CLASS_15                   {"{0}"}  ; fit 7
.define CHAR_CLASS_16                   {"{0}"}  ; fit 7
.define CHAR_CLASS_17                   {"{0}"}  ; fit 7

; ff6 advance: row 1, not 3: the main menu bg3 scroll hdma (main_gba.asm) moves the
; top 31 scanlines 13 px down; centered in its window
.define MAIN_MENU_ORDER                 BG3B, {26, 1}, {"Order{0}"}

; ------------------------------------------------------------------------------

; colosseum menu text strings
.define COLOSSEUM_ITEM_TITLE            BG3A, {2, 3}, {"Colosseum{0}"}
.define COLOSSEUM_ITEM_MSG              BG3A, {13, 3}, {"Select an Item{0}"}

.define COLOSSEUM_CHAR_BLANK_NAME       BG3A, {22, 16}, {"      {0}"}
.define COLOSSEUM_CHAR_MSG              BG3A, {6, 19}, {"Select the challenger{0}"}
.define COLOSSEUM_UNKNOWN_PRIZE         BG3A, {2, 3}, {"?????????????{0}"}

; ------------------------------------------------------------------------------

; skills menu strings
.define SKILLS_LIST_GENJU               BG3A, {2, 3}, {"Espers{0}"}
.define SKILLS_LIST_MAGIC               BG3A, {2, 5}, {"Magic{0}"}
.define SKILLS_LIST_BUSHIDO             BG3A, {2, 10}, {"SwdTech{0}"}
.define SKILLS_LIST_BLITZ               BG3A, {2, 12}, {"Blitz{0}"}
.define SKILLS_LIST_LORE                BG3A, {2, 14}, {"Lore{0}"}
.define SKILLS_LIST_RAGE                BG3A, {2, 16}, {"Rage{0}"}
.define SKILLS_LIST_DANCE               BG3A, {2, 18}, {"Dance{0}"}

; ff6 advance: the list's title top left, the mp cost in the description window
; (right of the description's second line, which is up to 158 pixels)
.define SKILLS_MP_COST                  BG3B, {23, 26}, {"MP_{0}"} ; fit 5
.define SKILLS_MAGIC_TITLE              BG3B, {2, 4}, {"Magic{0}"} ; fit 6
.define SKILLS_LORE_TITLE               BG3B, {2, 4}, {"Lore{0}"} ; fit 6
.define SKILLS_RAGE_TITLE               BG3B, {2, 4}, {"Rage{0}"} ; fit 6
.define SKILLS_DANCE_TITLE              BG3B, {2, 4}, {"Dance{0}"} ; fit 6
.define SKILLS_GENJU_TITLE              BG3B, {2, 4}, {"Espers{0}"} ; fit 6
.define SKILLS_BLITZ_TITLE              BG3B, {2, 4}, {"Blitz{0}"} ; fit 6
.define SKILLS_BUSHIDO_TITLE            BG3B, {2, 4}, {"SwdTech{0}"} ; fit 6

.define SKILLS_CHAR_LEVEL               BG1B, {17, 4}, {"LV{0}"}
.define SKILLS_CHAR_HP                  BG1B, {17, 5}, {"HP{0}"}
.define SKILLS_CHAR_MP                  BG1B, {17, 6}, {"MP{0}"}
.define SKILLS_CHAR_HP_SLASH            BG1B, {24, 5}, {"/{0}"}
.define SKILLS_CHAR_MP_SLASH            BG1B, {24, 6}, {"/{0}"}

.define SKILLS_MP_NEEDED                BG3A, {21, 21}, {"MP_{0}"} ; fit 6

.define GENJU_EQUIP_ERROR_MSG           {" has it!{0}"}
.define GENJU_LEARN_PCT                 BG1B, {23, 15}, {"Skill{0}"} ; fit 6
.define GENJU_LEARN_RATE                BG1B, {12, 15}, {"Learn.Rate{0}"} ; fit 10
.define GENJU_AT_LEVEL_UP               {"At level up..."}

; ------------------------------------------------------------------------------

; item menu text strings
.define ITEM_TITLE                      BG3A, {25, 3}, {"Item{0}"}
.define ITEM_OPTION_USE                 BG3A, {4, 3}, {"USE{0}"}
.define ITEM_OPTION_ARRANGE             BG3A, {11, 3}, {"ARRANGE{0}"}
.define ITEM_OPTION_RARE                BG3A, {18, 3}, {"RARE{0}"}

.define ITEM_UNKNOWN_ATTACK             BG3B, {29, 23}, {"???{0}"}
.define ITEM_STRENGTH                   BG3B, {19, 15}, {"Vigor{0}"}
.define ITEM_STAMINA                    BG3B, {19, 19}, {"Stamina{0}"}
.define ITEM_MAG_PWR                    BG3B, {19, 21}, {"Mag.Pwr{0}"}
.define ITEM_EVADE                      BG3B, {19, 27}, {"Evade %{0}"}
.define ITEM_MAG_EVADE                  BG3B, {19, 31}, {"MBlock%{0}"}
.define ITEM_SPEED                      BG3B, {19, 17}, {"Speed{0}"}
.define ITEM_ATTACK_PWR                 BG3B, {19, 23}, {"Bat.Pwr{0}"}
.define ITEM_DEFENSE                    BG3B, {19, 25}, {"Defense{0}"}
.define ITEM_MAG_DEF                    BG3B, {19, 29}, {"Mag.Def{0}"}
.define ITEM_ELEMENT_HALF               BG3A, {2, 13}, {"50% Dmg{0}"}
.define ITEM_ELEMENT_ABSORB             BG3A, {16, 13}, {"Absorb HP{0}"}
.define ITEM_ELEMENT_NULL               BG3A, {2, 17}, {"No Effect{0}"}
.define ITEM_ELEMENT_WEAK               BG3A, {16, 17}, {"Weak pt{0}"}
.define ITEM_ATTACK_ELEMENT             BG3A, {2, 13}, {"Attack{0}"}

.define ITEM_STAT_SEP(yy)               BG3B, {27, yy}, {"{2dot}{0}"}
.define ITEM_USAGE_MSG                  {" can be used by:{0}"}

.define ITEM_BUSHIDO                    BG3B, {19, 7}, {"SwdTech{0}"}
.define ITEM_RUNIC                      BG3B, {19, 9}, {"Runic{0}"}
.define ITEM_2HAND                      BG3B, {19, 11}, {"2-hand{0}"}
.define ITEM_OWNED                      BG3A, {21, 9}, {"Owned:{0}"} ; fit 7
.define ITEM_TARGET_TITLE               BG3A, {21, 3}, {"Use on whom?{0}"} ; fit 9
.define ITEM_TARGET_CONFIRM             BG3A, {21, 24}, {"A Confirm{0}"} ; fit 9
.define ITEM_TARGET_BACK                BG3A, {21, 25}, {"B Back{0}"} ; fit 9
.define ITEM_BLANK_QTY                  BG3A, {27, 9}, {"   {0}"}

.define EVADE_MODIFIER_0                {"  0{0}"}
.define EVADE_MODIFIER_PLUS_10          {"+10{0}"}
.define EVADE_MODIFIER_PLUS_20          {"+20{0}"}
.define EVADE_MODIFIER_PLUS_30          {"+30{0}"}
.define EVADE_MODIFIER_PLUS_40          {"+40{0}"}
.define EVADE_MODIFIER_PLUS_50          {"+50{0}"}
.define EVADE_MODIFIER_MINUS_10         {"-10{0}"}
.define EVADE_MODIFIER_MINUS_20         {"-20{0}"}
.define EVADE_MODIFIER_MINUS_30         {"-30{0}"}
.define EVADE_MODIFIER_MINUS_40         {"-40{0}"}
.define EVADE_MODIFIER_MINUS_50         {"-50{0}"}

.define STAT_MODIFIER_0                 {" 0"}
.define STAT_MODIFIER_PLUS_1            {"+1"}
.define STAT_MODIFIER_PLUS_2            {"+2"}
.define STAT_MODIFIER_PLUS_3            {"+3"}
.define STAT_MODIFIER_PLUS_4            {"+4"}
.define STAT_MODIFIER_PLUS_5            {"+5"}
.define STAT_MODIFIER_PLUS_6            {"+6"}
.define STAT_MODIFIER_PLUS_7            {"+7"}
.define STAT_MODIFIER_MINUS_1           {"-1"}
.define STAT_MODIFIER_MINUS_2           {"-2"}
.define STAT_MODIFIER_MINUS_3           {"-3"}
.define STAT_MODIFIER_MINUS_4           {"-4"}
.define STAT_MODIFIER_MINUS_5           {"-5"}
.define STAT_MODIFIER_MINUS_6           {"-6"}
.define STAT_MODIFIER_MINUS_7           {"-7"}

; ------------------------------------------------------------------------------

; equip/relic menu text strings
.define EQUIP_RHAND                     BG1B, {2, 7}, {"R-hand{0}"}
.define EQUIP_LHAND                     BG1B, {2, 8}, {"L-hand{0}"}
.define EQUIP_HEAD                      BG1B, {2, 9}, {"Head{0}"}
.define EQUIP_BODY                      BG1B, {2, 10}, {"Body{0}"}
.define EQUIP_RELIC1                    BG1B, {2, 7}, {"Relic{0}"}
.define EQUIP_RELIC2                    BG1B, {2, 9}, {"Relic{0}"}   ; ff6 advance: 2 rows apart
.define EQUIP_BLANK_OPTIONS             BG1B, {2, 2}, {"                   {0}"}
.define EQUIP_TITLE_EQUIP               BG3A, {25, 3}, {"EQUIP{0}"}
.define EQUIP_TITLE_REMOVE              BG3A, {25, 3}, {"REMOVE{0}"}
.define RELIC_TITLE                     BG3A, {25, 3}, {"RELIC{0}"}  ; ff6 advance: relic menu title
.define EQUIP_OPTION_EQUIP              BG1B, {4, 2}, {"EQUIP{0}"}
.define EQUIP_OPTION_OPTIMUM            BG1B, {12, 2}, {"OPTIMUM{0}"}
.define EQUIP_OPTION_REMOVE             BG1B, {4, 3}, {"RMOVE{0}"}
.define EQUIP_OPTION_EMPTY              BG1B, {12, 3}, {"EMPTY{0}"}
.define RELIC_OPTION_EQUIP              BG1B, {4, 2}, {"EQUIP{0}"}
.define RELIC_OPTION_REMOVE             BG1B, {12, 2}, {"REMOVE{0}"}

.define EQUIP_STRENGTH                  BG3A, {16, 14}, {"Vigor{0}"}
.define EQUIP_SPEED                     BG3A, {16, 15}, {"Speed{0}"}
.define EQUIP_STAMINA                   BG3A, {16, 16}, {"Stamina{0}"}
.define EQUIP_MAG_PWR                   BG3A, {16, 17}, {"Mag.Pwr{0}"}
.define EQUIP_ATTACK_PWR                BG3A, {16, 18}, {"Bat.Pwr{0}"}
.define EQUIP_DEFENSE                   BG3A, {16, 19}, {"Defense{0}"}
.define EQUIP_EVADE                     BG3A, {16, 20}, {"Evade %{0}"}
.define EQUIP_MAG_DEF                   BG3A, {16, 21}, {"Mag.Def{0}"}
.define EQUIP_MAG_EVADE                 BG3A, {16, 22}, {"MBlock%{0}"}
.define EQUIP_ARROW(yy)                 BG3A, {27, (yy-17)/2+14}, {"{rightarrow}{0}"}

.define EQUIP_EMPTY_MSG                 BG1B, {4, 3}, {"Empty{0}"}  ; fit 17
.define EQUIP_OPTIMUM_MSG               BG1B, {4, 3}, {"Optimum{0}"}  ; fit 17
.define RELIC_EMPTY_MSG                 BG1B, {4, 3}, {"Empty{0}"}  ; fit 17
.define RELIC_OPTIMUM_MSG               BG1B, {4, 3}, {"Optimum{0}"}  ; fit 17
.define EQUIP_CHANGED_MSG               BG1B, {4, 2}, {"Equipment changed.{0}"}  ; fit 17

; these are unused in the English translation
.define PARTY_EQUIP_SLOT1_RHAND         BG1A, {3, 4}, {j"みぎ{0}"}
.define PARTY_EQUIP_SLOT1_LHAND         BG1A, {17, 4}, {j"ひだり{0}"}
.define PARTY_EQUIP_SLOT1_HEAD          BG1A, {3, 6}, {j"あたま{0}"}
.define PARTY_EQUIP_SLOT1_BODY          BG1A, {17, 6}, {j"からだ{0}"}
.define PARTY_EQUIP_SLOT1_RELIC1        BG1A, {3, 8}, {j"アク１{0}"}
.define PARTY_EQUIP_SLOT1_RELIC2        BG1A, {17, 8}, {j"アク２{0}"}

.define PARTY_EQUIP_SLOT2_RHAND         BG1A, {3, 12}, {j"みぎ{0}"}
.define PARTY_EQUIP_SLOT2_LHAND         BG1A, {17, 12}, {j"ひだり{0}"}
.define PARTY_EQUIP_SLOT2_HEAD          BG1A, {3, 14}, {j"あたま{0}"}
.define PARTY_EQUIP_SLOT2_BODY          BG1A, {17, 14}, {j"からだ{0}"}
.define PARTY_EQUIP_SLOT2_RELIC1        BG1A, {3, 16}, {j"アク１{0}"}
.define PARTY_EQUIP_SLOT2_RELIC2        BG1A, {17, 16}, {j"アク２{0}"}

.define PARTY_EQUIP_SLOT3_RHAND         BG1A, {3, 20}, {j"みぎ{0}"}
.define PARTY_EQUIP_SLOT3_LHAND         BG1A, {17, 20}, {j"ひだり{0}"}
.define PARTY_EQUIP_SLOT3_HEAD          BG1A, {3, 22}, {j"あたま{0}"}
.define PARTY_EQUIP_SLOT3_BODY          BG1A, {17, 22}, {j"からだ{0}"}
.define PARTY_EQUIP_SLOT3_RELIC1        BG1A, {3, 24}, {j"アク１{0}"}
.define PARTY_EQUIP_SLOT3_RELIC2        BG1A, {17, 24}, {j"アク２{0}"}

.define PARTY_EQUIP_SLOT4_RHAND         BG1A, {3, 28}, {j"みぎ{0}"}
.define PARTY_EQUIP_SLOT4_LHAND         BG1A, {17, 28}, {j"ひだり{0}"}
.define PARTY_EQUIP_SLOT4_HEAD          BG1A, {3, 30}, {j"あたま{0}"}
.define PARTY_EQUIP_SLOT4_BODY          BG1A, {17, 30}, {j"からだ{0}"}
.define PARTY_EQUIP_SLOT4_RELIC1        BG1A, {3, 32}, {j"アク１{0}"}
.define PARTY_EQUIP_SLOT4_RELIC2        BG1A, {17, 32}, {j"アク２{0}"}

; ------------------------------------------------------------------------------

; party menu text strings

.define PARTY_LEVEL                     BG1A, {18, 8}, {"LV{0}"}
.define PARTY_HP                        BG1A, {18, 10}, {"HP{0}"}
.define PARTY_MP                        BG1A, {18, 12}, {"MP{0}"}
.define PARTY_HP_SLASH                  BG1A, {25, 10}, {"/{0}"}
.define PARTY_MP_SLASH                  BG1A, {25, 12}, {"/{0}"}

; ff6 advance: message on the left, title on the right (gba wording at build)
.define PARTY_MSG_1                     BG1A, {2, 3}, {"Form 1 group.      {0}"}
.define PARTY_MSG_2                     BG1A, {2, 3}, {"Form 2 groups.     {0}"}
.define PARTY_MSG_3                     BG1A, {2, 3}, {"Form 3 groups.     {0}"}
.define PARTY_TITLE                     BG1A, {23, 3}, {"Lineup{0}"}
.define PARTY_ERROR_MSG1                BG1A, {2, 3}, {"You need 2 groups! {0}"}
.define PARTY_ERROR_MSG3                BG1A, {2, 3}, {"You need 3 groups! {0}"}
.define PARTY_ERROR_MSG2                BG1A, {2, 3}, {"No one there!      {0}"}

; ------------------------------------------------------------------------------

; status menu text strings
.define STATUS_TITLE                    BG3A, {24, 3}, {"Status{0}"}
.define STATUS_HP_SLASH                 BG1A, {16, 5}, {"/{0}"}
.define STATUS_MP_SLASH                 BG1A, {16, 6}, {"/{0}"}
.define STATUS_EVADE_PERCENT            BG3A, {16, 19}, {"%{0}"}
.define STATUS_MAG_EVADE_PERCENT        BG3A, {16, 21}, {"%{0}"}
.define STATUS_LEVEL                    BG1A, {9, 4}, {"LV{0}"}
.define STATUS_HP                       BG1A, {9, 5}, {"HP{0}"}
.define STATUS_MP                       BG1A, {9, 6}, {"MP{0}"}
.define STATUS_STRENGTH                 BG1A, {3, 13}, {"Vigor{0}"}
.define STATUS_STAMINA                  BG1A, {3, 15}, {"Stamina{0}"}
.define STATUS_MAG_PWR                  BG1A, {3, 16}, {"Mag.Pwr{0}"}
.define STATUS_EVADE                    BG1A, {3, 19}, {"Evade %{0}"}
.define STATUS_MAG_EVADE                BG1A, {3, 21}, {"MBlock%{0}"}
.define STATUS_SPEED                    BG1A, {3, 14}, {"Speed{0}"}
.define STATUS_ATTACK_PWR               BG1A, {3, 17}, {"Bat.Pwr{0}"}
.define STATUS_DEFENSE                  BG1A, {3, 18}, {"Defense{0}"}
.define STATUS_MAG_DEF                  BG1A, {3, 20}, {"Mag.Def{0}"}
.define STATUS_YOUR_EXP                 BG1A, {9, 7}, {"Your Exp:{0}"}
.define STATUS_LEVEL_UP_EXP             BG1A, {9, 8}, {"For level up:{0}"}
; gba layout, both pages (status_gba.asm)
.define STATUS_CMDS                     BG1A, {19, 13}, {"Commands{0}"}
.define STATUS_SET_CMDS                 BG1A, {18, 23}, {"Select Set{0}"} ; fit 12
.define STATUS_NEXT                     BG1A, {25, 24}, {"A Next{0}"}
.define STATUS_NEXT2                    BG1C, {25, 24}, {"A Next{0}"}
.define STATUS_EQ_RHAND                 BG1C, {7, 14}, {"R-hand{0}"}
.define STATUS_EQ_LHAND                 BG1C, {7, 15}, {"L-hand{0}"}
.define STATUS_EQ_HEAD                  BG1C, {7, 16}, {"Head{0}"}
.define STATUS_EQ_BODY                  BG1C, {7, 17}, {"Body{0}"}
.define STATUS_EQ_RELIC1                BG1C, {7, 18}, {"Relic{0}"}
.define STATUS_EQ_RELIC2                BG1C, {7, 19}, {"Relic{0}"}
.define STATUS_EQ_ESPER                 BG1C, {7, 20}, {"Esper{0}"}
.define STATUS_STRENGTH_SEP             BG3A, {10, 26}, {"{2dot}{0}"}
.define STATUS_SPEED_SEP                BG3A, {10, 28}, {"{2dot}{0}"}
.define STATUS_STAMINA_SEP              BG3A, {10, 30}, {"{2dot}{0}"}
.define STATUS_MAG_PWR_SEP              BG3C, {10, 0}, {"{2dot}{0}"}
.define STATUS_DEFENSE_SEP              BG3A, {25, 26}, {"{2dot}{0}"}
.define STATUS_EVADE_SEP                BG3A, {25, 28}, {"{2dot}{0}"}
.define STATUS_ATTACK_PWR_SEP           BG3A, {25, 24}, {"{2dot}{0}"}
.define STATUS_MAG_DEF_SEP              BG3A, {25, 30}, {"{2dot}{0}"}
.define STATUS_MAG_EVADE_SEP            BG3C, {25, 0}, {"{2dot}{0}"}

; ------------------------------------------------------------------------------

; shop menu text strings
.define SHOP_TYPE_1                     BG3A, {23, 3}, {"Weapon{0}"}
.define SHOP_TYPE_2                     BG3A, {23, 3}, {"Armor{0}"}
.define SHOP_TYPE_3                     BG3A, {23, 3}, {"Item{0}"}
.define SHOP_TYPE_4                     BG3A, {23, 3}, {"Relics{0}"}
.define SHOP_TYPE_5                     BG3A, {23, 3}, {"Vendor{0}"}
.define SHOP_OPTIONS_TEXT               BG3A, {3, 7}, {"BUY  SELL  EXIT{0}"}
.define SHOP_GIL_1                      BG3A, {27, 7}, {"GP{0}"}
.define SHOP_GIL_2                      BG3A, {14, 9}, {"GP{0}"}
.define SHOP_GIL_3                      BG3A, {27, 9}, {"GP{0}"}
.define SHOP_OWNED                      BG3A, {21, 11}, {"Owned{0}"}
.define SHOP_EQUIPPED                   BG3A, {21, 13}, {"Equipped{0}"}
.define SHOP_OPT_BUY                    BG3A, {3, 6}, {"BUY{0}"}
.define SHOP_OPT_SELL                   BG3A, {14, 6}, {"SELL{0}"}
.define SHOP_OPT_EXIT                   BG3A, {14, 7}, {"EXIT{0}"}
.define SHOP_HINT_UP                    BG3A, {4, 11}, {"Up: +10{0}"}
.define SHOP_HINT_RIGHT                 BG3A, {11, 11}, {"Right: +1{0}"}
.define SHOP_HINT_DOWN                  BG3A, {4, 13}, {"Down: -10{0}"}
.define SHOP_HINT_LEFT                  BG3A, {11, 13}, {"Left: -1{0}"}
.define SHOP_POWER                      BG3A, {3, 13}, {"Bat Pwr{0}"}
.define SHOP_DEFENSE                    BG3A, {3, 13}, {"Defense{0}"}
.define SHOP_DOTS                       BG3A, {14, 13}, {"_{0}"}
.define SHOP_GREETING_MSG               BG3A, {2, 3}, {"Hi! Can I help you?{0}"}
.define SHOP_BUY_MSG                    BG3A, {2, 3}, {"Help yourself!{0}"}
.define SHOP_BUY_QTY_MSG                BG3A, {2, 3}, {"How many?{0}"}
.define SHOP_SELL_MSG                   BG3A, {2, 3}, {"Whatcha got?{0}"}
.define SHOP_SELL_QTY_MSG               BG3A, {2, 3}, {"How many?{0}"}
.define SHOP_BYE_MSG                    BG3A, {2, 3}, {"Bye!          {0}"}
.define SHOP_NOT_ENOUGH_GIL_MSG         BG3A, {2, 3}, {"You need more GP!{0}"}
.define SHOP_TOO_MANY_MSG               BG3A, {2, 3}, {"Too many!       {0}"}
.define SHOP_ONLY_ONE_MSG               BG3A, {2, 3}, {"One's plenty! {0}"}

; ------------------------------------------------------------------------------

; config menu text strings
.define CONFIG_COLOR_ARROW_BLANK        BG1B, {22, 18}, {"       {0}"}
.define CONFIG_COLOR_ARROW(xx)          BG1B, {xx, 18}, {"{uparrow}{0}"}

.define CONFIG_CONTROLLER               BG1A, {3, 29}, {"Controller{0}"}
.define CONFIG_WAIT                     BG1A, {22, 5}, {"Wait{0}"}
.define CONFIG_FAST                     BG1A, {14, 8}, {"Fast{0}"}
.define CONFIG_SLOW                     BG1A, {22, 8}, {"Slow{0}"}
.define CONFIG_CMD_SHORT                BG1A, {22, 11}, {"Short{0}"}
.define CONFIG_GAUGE_ON                 BG1A, {14, 13}, {"On{0}"}
.define CONFIG_GAUGE_OFF                BG1A, {22, 13}, {"Off{0}"}
.define CONFIG_STEREO                   BG1A, {14, 15}, {"Stereo{0}"}
.define CONFIG_MONO                     BG1A, {22, 15}, {"Mono{0}"}
.define CONFIG_MEMORY                   BG1A, {22, 17}, {"Memory{0}"}
.define CONFIG_OPTIMUM                  BG1A, {14, 15}, {"Optimum{0}"}
.define CONFIG_CTRL_MULTI               BG1A, {22, 29}, {"Multiple{0}"}
.define CONFIG_BATTLE_SPEED_NUM         BG1A, {14, 7}, {"1 2 3 4 5 6{0}"}
.define CONFIG_MSG_SPEED_NUM            BG1A, {14, 9}, {"1 2 3 4 5 6{0}"}
.define CONFIG_CURSOR                   BG1A, {4, 17}, {"Cursor{0}"}

.define CONFIG_TITLE                    BG3A, {24, 2}, {"Config{0}"}
.define CONFIG_CONFIRM                  BG3A, {23, 22}, {"A Confirm{0}"} ; fit 7
.define CONFIG_BACK                     BG3A, {23, 24}, {"B Back{0}"} ; fit 7
.define CONFIG_BATTLE_MODE              BG1A, {4, 5}, {"Bat.Mode{0}"}
.define CONFIG_BATTLE_SPEED             BG1A, {4, 7}, {"Bat.Speed{0}"}
.define CONFIG_MSG_SPEED                BG1A, {4, 9}, {"Msg.Speed{0}"}
.define CONFIG_CMD_SET                  BG1A, {4, 11}, {"Cmd.Set{0}"}
.define CONFIG_GAUGE                    BG1A, {4, 13}, {"Gauge{0}"}
.define CONFIG_SOUND                    BG1A, {3, 15}, {"Sound{0}"}
.define CONFIG_REEQUIP                  BG1A, {4, 15}, {"Reequip{0}"}
.define CONFIG_ACTIVE                   BG1A, {14, 5}, {"Active{0}"}
.define CONFIG_CMD_WINDOW               BG1A, {14, 11}, {"Window{0}"}
.define CONFIG_RESET                    BG1A, {14, 17}, {"Reset{0}"}
.define CONFIG_EMPTY                    BG1A, {22, 15}, {"Empty{0}"}
.define CONFIG_CTRL_SINGLE              BG1A, {14, 29}, {"Single{0}"}

.define CONFIG_MAGIC_ORDER              BG1A, {4, 21}, {"Mag.Order{0}"}
.define CONFIG_WINDOW_LABEL             BG1A, {4, 29}, {"Window Pattern{0}"}
.define CONFIG_COLOR                    BG1A, {4, 31}, {"Font Color{0}"}
.define CONFIG_WINDOW_COLORS            BG1B, {4, 1}, {"Window Colors{0}"}
.define CONFIG_MAGIC_ORDER_A            BG1A, {14, 23}, {"1 …{0}"}
.define CONFIG_MAGIC_ORDER_B            BG1A, {14, 25}, {"2 …{0}"}
.define CONFIG_MAGIC_ORDER_C            BG1A, {14, 27}, {"3 …{0}"}
.define CONFIG_COLOR_BAR_R              BG1A, {9, 8}, {"{gauge_left}{gauge_empty}{gauge_empty}{gauge_empty}{gauge_empty}{gauge_empty}{gauge_empty}{gauge_empty}{gauge_empty}{gauge_right}{0}"}
.define CONFIG_COLOR_BAR_G              BG1A, {9, 11}, {"{gauge_left}{gauge_empty}{gauge_empty}{gauge_empty}{gauge_empty}{gauge_empty}{gauge_empty}{gauge_empty}{gauge_empty}{gauge_right}{0}"}
.define CONFIG_COLOR_BAR_B              BG1A, {9, 14}, {"{gauge_left}{gauge_empty}{gauge_empty}{gauge_empty}{gauge_empty}{gauge_empty}{gauge_empty}{gauge_empty}{gauge_empty}{gauge_right}{0}"}
.define CONFIG_COLOR_R                  BG1A, {4, 8}, {"R{0}"}
.define CONFIG_COLOR_G                  BG1A, {4, 11}, {"G{0}"}
.define CONFIG_COLOR_B                  BG1A, {4, 14}, {"B{0}"}
.define CONFIG_WINDOW_NUM               BG1A, {14, 29}, {"1 2 3 4 5 6 7 8{0}"}
.define CONFIG_PANEL_COLOR              BG3A, {23, 5}, {"L/R: Color{0}"} ; fit 7
.define CONFIG_PANEL_MORE               BG3A, {23, 8}, {"Right: More{0}"} ; fit 7
.define CONFIG_PANEL_LESS               BG3A, {23, 11}, {"Left: Less{0}"} ; fit 7
.define CONFIG_PANEL_SELECT             BG3A, {23, 14}, {"Select:{0}"} ; fit 7
.define CONFIG_PANEL_DEFAULT            BG3A, {24, 15}, {"Default{0}"} ; fit 6
.define CONFIG_MAGIC_ORDER_NUM          BG1A, {14, 21}, {"1 2 3 4 5 6{0}"}
.define CONFIG_FONT                     BG1B, {14, 15}, {"Font{0}"}
.define CONFIG_WINDOW                   BG1B, {22, 15}, {"Window{0}"}

.define CONFIG_RETURN                   BG1B, {25, 14}, {j"もどす{0}"}
.define CONFIG_COLOR_BOX                BG1B, {22, 17}, {"{1}{2}{3}{4}{5}{6}{7}{0}"}
.define CONFIG_MAGIC_TYPE_1             {"Healing   "}
.define CONFIG_MAGIC_TYPE_2             {"Attack    "}
.define CONFIG_MAGIC_TYPE_3             {"Effect    "}

; config help texts (ff6 advance): the GBA ones from assets/text_gba
; (tools/gba_text_import.py) replace these; fit: cells each line covers
; config option names and value help texts (ff6 advance)
.define CONFIG_NAME_0                   BG3A, {2, 2}, {"Battle Mode{0}"} ; fit 19
.define CONFIG_NAME_1                   BG3A, {2, 2}, {"Battle Speed{0}"} ; fit 19
.define CONFIG_NAME_2                   BG3A, {2, 2}, {"Battle Messages{0}"} ; fit 19
.define CONFIG_NAME_3                   BG3A, {2, 2}, {"Command Settings{0}"} ; fit 19
.define CONFIG_NAME_4                   BG3A, {2, 2}, {"ATB Gauge{0}"} ; fit 19
.define CONFIG_NAME_5                   BG3A, {2, 2}, {"Reequip{0}"} ; fit 19
.define CONFIG_NAME_6                   BG3A, {2, 2}, {"Cursor Position{0}"} ; fit 19
.define CONFIG_NAME_7                   BG3A, {2, 2}, {"Auto-Dash{0}"} ; fit 19
.define CONFIG_NAME_8                   BG3A, {2, 2}, {"Magic Order{0}"} ; fit 19
.define CONFIG_NAME_9                   BG3A, {2, 2}, {"Window Pattern{0}"} ; fit 19
.define CONFIG_NAME_10                  BG3A, {2, 2}, {"Font Color{0}"} ; fit 19
.define CONFIG_NAME_11                  BG3A, {2, 2}, {"Window Colors{0}"} ; fit 19
.define CONFIG_NAME_12                  BG3A, {2, 2}, {"Bestiary{0}"} ; fit 19
.define CONFIG_VHELP_0_0                BG3A, {2, 22}, {"Time flows while you choose.{0}"} ; fit 19
.define CONFIG_VHELP_0_1                BG3A, {2, 24}, {"{0}"} ; fit 19
.define CONFIG_VHELP_0_2                BG3A, {2, 26}, {"{0}"} ; fit 19
.define CONFIG_VHELP_1_0                BG3A, {2, 22}, {"Time waits while you choose{0}"} ; fit 19
.define CONFIG_VHELP_1_1                BG3A, {2, 24}, {"items or magic.{0}"} ; fit 19
.define CONFIG_VHELP_1_2                BG3A, {2, 26}, {"{0}"} ; fit 19
.define CONFIG_VHELP_2_0                BG3A, {2, 22}, {"1 is the fastest battle speed.{0}"} ; fit 19
.define CONFIG_VHELP_2_1                BG3A, {2, 24}, {"{0}"} ; fit 19
.define CONFIG_VHELP_2_2                BG3A, {2, 26}, {"{0}"} ; fit 19
.define CONFIG_VHELP_3_0                BG3A, {2, 22}, {"1 shows battle messages the{0}"} ; fit 19
.define CONFIG_VHELP_3_1                BG3A, {2, 24}, {"shortest time.{0}"} ; fit 19
.define CONFIG_VHELP_3_2                BG3A, {2, 26}, {"{0}"} ; fit 19
.define CONFIG_VHELP_4_0                BG3A, {2, 22}, {"Up/Down: Select command{0}"} ; fit 19
.define CONFIG_VHELP_4_1                BG3A, {2, 24}, {"Left: Row{0}"} ; fit 19
.define CONFIG_VHELP_4_2                BG3A, {2, 26}, {"Right: Defend{0}"} ; fit 19
.define CONFIG_VHELP_5_0                BG3A, {2, 22}, {"Control Pad: Select command{0}"} ; fit 19
.define CONFIG_VHELP_5_1                BG3A, {2, 24}, {"L Button: Row{0}"} ; fit 19
.define CONFIG_VHELP_5_2                BG3A, {2, 26}, {"R Button: Defend{0}"} ; fit 19
.define CONFIG_VHELP_6_0                BG3A, {2, 22}, {"Show the ATB gauge in battle.{0}"} ; fit 19
.define CONFIG_VHELP_6_1                BG3A, {2, 24}, {"{0}"} ; fit 19
.define CONFIG_VHELP_6_2                BG3A, {2, 26}, {"{0}"} ; fit 19
.define CONFIG_VHELP_7_0                BG3A, {2, 22}, {"Hide the ATB gauge in battle.{0}"} ; fit 19
.define CONFIG_VHELP_7_1                BG3A, {2, 24}, {"{0}"} ; fit 19
.define CONFIG_VHELP_7_2                BG3A, {2, 26}, {"{0}"} ; fit 19
.define CONFIG_VHELP_8_0                BG3A, {2, 22}, {"Optimum equipment when relics{0}"} ; fit 19
.define CONFIG_VHELP_8_1                BG3A, {2, 24}, {"change it.{0}"} ; fit 19
.define CONFIG_VHELP_8_2                BG3A, {2, 26}, {"{0}"} ; fit 19
.define CONFIG_VHELP_9_0                BG3A, {2, 22}, {"Remove the equipment when{0}"} ; fit 19
.define CONFIG_VHELP_9_1                BG3A, {2, 24}, {"relics change it.{0}"} ; fit 19
.define CONFIG_VHELP_9_2                BG3A, {2, 26}, {"{0}"} ; fit 19
.define CONFIG_VHELP_10_0               BG3A, {2, 22}, {"The cursor starts at the top.{0}"} ; fit 19
.define CONFIG_VHELP_10_1               BG3A, {2, 24}, {"{0}"} ; fit 19
.define CONFIG_VHELP_10_2               BG3A, {2, 26}, {"{0}"} ; fit 19
.define CONFIG_VHELP_11_0               BG3A, {2, 22}, {"The cursor stays where it was.{0}"} ; fit 19
.define CONFIG_VHELP_11_1               BG3A, {2, 24}, {"{0}"} ; fit 19
.define CONFIG_VHELP_11_2               BG3A, {2, 26}, {"{0}"} ; fit 19
.define CONFIG_VHELP_12_0               BG3A, {2, 22}, {"Dash without holding B.{0}"} ; fit 19
.define CONFIG_VHELP_12_1               BG3A, {2, 24}, {"{0}"} ; fit 19
.define CONFIG_VHELP_12_2               BG3A, {2, 26}, {"{0}"} ; fit 19
.define CONFIG_VHELP_13_0               BG3A, {2, 22}, {"Hold B to dash.{0}"} ; fit 19
.define CONFIG_VHELP_13_1               BG3A, {2, 24}, {"{0}"} ; fit 19
.define CONFIG_VHELP_13_2               BG3A, {2, 26}, {"{0}"} ; fit 19
.define CONFIG_HELP_BLANK_0             BG3A, {2, 22}, {"{0}"} ; fit 19
.define CONFIG_HELP_BLANK_1             BG3A, {2, 24}, {"{0}"} ; fit 19
.define CONFIG_HELP_BLANK_2             BG3A, {2, 26}, {"{0}"} ; fit 19
.define CONFIG_HELP_0_0                 BG3A, {2, 22}, {"Active or Wait time in battle.{0}"} ; fit 19
.define CONFIG_HELP_0_1                 BG3A, {2, 24}, {"{0}"} ; fit 19
.define CONFIG_HELP_0_2                 BG3A, {2, 26}, {"{0}"} ; fit 19
.define CONFIG_HELP_1_0                 BG3A, {2, 22}, {"The speed of battles.{0}"} ; fit 19
.define CONFIG_HELP_1_1                 BG3A, {2, 24}, {"{0}"} ; fit 19
.define CONFIG_HELP_1_2                 BG3A, {2, 26}, {"{0}"} ; fit 19
.define CONFIG_HELP_2_0                 BG3A, {2, 22}, {"The speed of battle messages.{0}"} ; fit 19
.define CONFIG_HELP_2_1                 BG3A, {2, 24}, {"{0}"} ; fit 19
.define CONFIG_HELP_2_2                 BG3A, {2, 26}, {"{0}"} ; fit 19
.define CONFIG_HELP_3_0                 BG3A, {2, 22}, {"Window or Shortcut command entry.{0}"} ; fit 19
.define CONFIG_HELP_3_1                 BG3A, {2, 24}, {"{0}"} ; fit 19
.define CONFIG_HELP_3_2                 BG3A, {2, 26}, {"{0}"} ; fit 19
.define CONFIG_HELP_4_0                 BG3A, {2, 22}, {"Show or hide the ATB gauge.{0}"} ; fit 19
.define CONFIG_HELP_4_1                 BG3A, {2, 24}, {"{0}"} ; fit 19
.define CONFIG_HELP_4_2                 BG3A, {2, 26}, {"{0}"} ; fit 19
.define CONFIG_HELP_5_0                 BG3A, {2, 22}, {"Equipment changes after relics.{0}"} ; fit 19
.define CONFIG_HELP_5_1                 BG3A, {2, 24}, {"{0}"} ; fit 19
.define CONFIG_HELP_5_2                 BG3A, {2, 26}, {"{0}"} ; fit 19
.define CONFIG_HELP_6_0                 BG3A, {2, 22}, {"Where the menu cursor starts.{0}"} ; fit 19
.define CONFIG_HELP_6_1                 BG3A, {2, 24}, {"{0}"} ; fit 19
.define CONFIG_HELP_6_2                 BG3A, {2, 26}, {"{0}"} ; fit 19
.define CONFIG_HELP_7_0                 BG3A, {2, 22}, {"Walk faster without holding B.{0}"} ; fit 19
.define CONFIG_HELP_7_1                 BG3A, {2, 24}, {"{0}"} ; fit 19
.define CONFIG_HELP_7_2                 BG3A, {2, 26}, {"{0}"} ; fit 19
.define CONFIG_HELP_8_0                 BG3A, {2, 22}, {"The order of the magic lists.{0}"} ; fit 19
.define CONFIG_HELP_8_1                 BG3A, {2, 24}, {"{0}"} ; fit 19
.define CONFIG_HELP_8_2                 BG3A, {2, 26}, {"{0}"} ; fit 19
.define CONFIG_HELP_9_0                 BG3A, {2, 22}, {"The look of the windows.{0}"} ; fit 19
.define CONFIG_HELP_9_1                 BG3A, {2, 24}, {"{0}"} ; fit 19
.define CONFIG_HELP_9_2                 BG3A, {2, 26}, {"{0}"} ; fit 19
.define CONFIG_HELP_10_0                BG3A, {2, 22}, {"The color of the text.{0}"} ; fit 19
.define CONFIG_HELP_10_1                BG3A, {2, 24}, {"{0}"} ; fit 19
.define CONFIG_HELP_10_2                BG3A, {2, 26}, {"{0}"} ; fit 19
.define CONFIG_HELP_11_0                BG3A, {2, 22}, {"The colors of the windows.{0}"} ; fit 19
.define CONFIG_HELP_11_1                BG3A, {2, 24}, {"{0}"} ; fit 19
.define CONFIG_HELP_11_2                BG3A, {2, 26}, {"{0}"} ; fit 19
.define CONFIG_HELP_12_0                BG3A, {2, 22}, {"Opens the bestiary.{0}"} ; fit 19
.define CONFIG_HELP_12_1                BG3A, {2, 24}, {"{0}"} ; fit 19
.define CONFIG_HELP_12_2                BG3A, {2, 26}, {"{0}"} ; fit 19

.define CMD_ARRANGE_TITLE               BG3A, {3, 2}, {"Arrange{0}"}

.define CHAR_CTRL_TITLE                 BG3A, {2, 12}, {"Controller{0}"}
.define CHAR_1_CTRL_1                   BG3A, {12, 15}, {"Cntlr1{0}"}
.define CHAR_1_CTRL_2                   BG3A, {21, 15}, {"Cntlr2{0}"}
.define CHAR_2_CTRL_1                   BG3A, {12, 17}, {"Cntlr1{0}"}
.define CHAR_2_CTRL_2                   BG3A, {21, 17}, {"Cntlr2{0}"}
.define CHAR_3_CTRL_1                   BG3A, {12, 19}, {"Cntlr1{0}"}
.define CHAR_3_CTRL_2                   BG3A, {21, 19}, {"Cntlr2{0}"}
.define CHAR_4_CTRL_1                   BG3A, {12, 21}, {"Cntlr1{0}"}
.define CHAR_4_CTRL_2                   BG3A, {21, 21}, {"Cntlr2{0}"}

; ------------------------------------------------------------------------------

; save menu text strings
.define SAVE_SLOT_1_EMPTY               BG3A, {3, 8}, {"Empty{0}"}
.define SAVE_SLOT_2_EMPTY               BG3A, {3, 15}, {"Empty{0}"}
.define SAVE_SLOT_3_EMPTY               BG3A, {3, 22}, {"Empty{0}"}
.define SAVE_SLOT_1_TIME                BG3A, {3, 10}, {"Time{0}"}
.define SAVE_SLOT_2_TIME                BG3A, {3, 17}, {"Time{0}"}
.define SAVE_SLOT_3_TIME                BG3A, {3, 24}, {"Time{0}"}
.define SAVE_SLOT_1_TIME_COLON          BG3A, {4, 11}, {":{0}"}
.define SAVE_SLOT_2_TIME_COLON          BG3A, {4, 18}, {":{0}"}
.define SAVE_SLOT_3_TIME_COLON          BG3A, {4, 25}, {":{0}"}
.define SAVE_SLOT_1_LEVEL               BG3A, {25, 8}, {"LV{0}"}
.define SAVE_SLOT_2_LEVEL               BG3A, {25, 15}, {"LV{0}"}
.define SAVE_SLOT_3_LEVEL               BG3A, {25, 22}, {"LV{0}"}
.define SAVE_SLOT_1_HP_SLASH            BG3A, {25, 10}, {"/{0}"}
.define SAVE_SLOT_2_HP_SLASH            BG3A, {25, 17}, {"/{0}"}
.define SAVE_SLOT_3_HP_SLASH            BG3A, {25, 24}, {"/{0}"}

; ff6 advance: title menu and save / load screens (save_gba.asm)
.define FILE_SAVE_TITLE                 BG3A, {22, 1}, {"Save Game{0}"}
.define FILE_LOAD_TITLE                 BG3A, {22, 1}, {"Load Game{0}"}
.define FILE_PICK_TITLE                 BG3A, {23, 1}, {"Bestiary{0}"}
.define FILE_LABEL                      BG3A, {21, 7}, {"File{0}"}
.define FILE_LABEL_TOP                  BG3A, {21, 1}, {"File{0}"}
.define FILE_NUM_1                      BG3A, {26, 7}, {"1 / 3{0}"}
.define FILE_NUM_2                      BG3A, {26, 7}, {"2 / 3{0}"}
.define FILE_NUM_3                      BG3A, {26, 7}, {"3 / 3{0}"}
.define FILE_TOP_1                      BG3A, {26, 1}, {"1 / 3{0}"}
.define FILE_TOP_2                      BG3A, {26, 1}, {"2 / 3{0}"}
.define FILE_TOP_3                      BG3A, {26, 1}, {"3 / 3{0}"}
.define FILE_CONFIRM_A                  BG3A, {21, 9}, {"A Confirm{0}"}
.define FILE_BACK_B                     BG3A, {21, 11}, {"B Back{0}"}
.define FILE_SAVE_MSG_1                 BG3A, {21, 3}, {"Overwrite this{0}"}
.define FILE_SAVE_MSG_2                 BG3A, {21, 5}, {"save file?{0}"}
.define FILE_LOAD_MSG                   BG3A, {21, 3}, {"Load this data?{0}"}
.define FILE_YES                        BG3A, {25, 9}, {"Yes{0}"}
.define FILE_NO                         BG3A, {25, 11}, {"No{0}"}
.define FILE_EMPTY                      BG1A, {8, 13}, {"Empty{0}"}
.define TITLE_MENU_NEW                  BG1A, {13, 11}, {"New Game{0}"}
.define TITLE_MENU_LOAD                 BG1A, {13, 13}, {"Load Game{0}"}
.define TITLE_MENU_EXTRA                BG1A, {13, 15}, {"Extra{0}"}
.define TITLE_MENU_BESTIARY             BG1A, {13, 11}, {"Bestiary{0}"}
.define TITLE_MENU_MUSIC                BG1A, {13, 13}, {"Music Player{0}"}

.define SAVE_TITLE                      BG3A, {15, 4}, {"Save{0}"}
.define NEW_GAME_TITLE                  BG3A, {13, 4}, {"New Game{0}"}
; ff6 advance: title box of the load screen (26 wide, drawn over each other)
.define LOAD_TOP_TITLE                  BG3A, {3, 4}, {"    New Game      Extra   {0}"}
.define LOAD_EXTRA_TITLE                BG3A, {3, 4}, {"   Bestiary               {0}"}
.define LOAD_MUSIC_TITLE                BG3A, {17, 4}, {"Music Player{0}"}
.define LOAD_PICK_TITLE                 BG3A, {3, 4}, {"       Choose a file      {0}"}

; ------------------------------------------------------------------------------

; element symbols
.define ELEMENT_SYMBOLS                 {b"{water}{earth}{holy}{wind}{poison}{lightning}{ice}{fire}{0}"}

; ------------------------------------------------------------------------------

; name change menu text
.define NAME_CHANGE_MSG                 BG1B, {9, 3}, {"Please enter a name.{0}"}

.define NAME_CHANGE_LETTERS_1           {"ABCDEabcde"}
.define NAME_CHANGE_LETTERS_2           {"FGHIJfghij"}
.define NAME_CHANGE_LETTERS_3           {"KLMNOklmno"}
.define NAME_CHANGE_LETTERS_4           {"PQRSTpqrst"}
.define NAME_CHANGE_LETTERS_5           {"UVWXYuvwxy"}
.define NAME_CHANGE_LETTERS_6           {"Z!?/:z”'-."}
.define NAME_CHANGE_LETTERS_7           {"0123456789"}

; ------------------------------------------------------------------------------

; final order menu text strings
.define FINAL_ORDER_END                 BG1A, {4, 31}, {"End{0}"}
.define FINAL_ORDER_RESET               BG1A, {4, 5}, {"Reset{0}"}
.define FINAL_ORDER_MSG                 BG1A, {10, 3}, {"Determine order{0}"}


; ff6 advance: bestiary labels with the SNES wording (the labels only Advance
; has are generated from the user's GBA ROM: assets/data/battle_ex/bestiary_text.inc)
.define MUSIC_TITLE                     {"Music Player{0}"}
.define MUSIC_NOW                       {"Now Playing{0}"}
.define ACH_TITLE                       {"Achievements{0}"}
.define MUSIC_NONE                      {"---{0}"}
.define MUSIC_SLASH                     {"/{0}"}
.define BESTIARY_LV                     {"LV{0}"}
.define BESTIARY_HP                     {"HP{0}"}
.define BESTIARY_MP                     {"MP{0}"}
.define BESTIARY_BAT_PWR                {"Bat.Pwr{0}"}
.define BESTIARY_DEFENSE                {"Defense{0}"}
.define BESTIARY_EVADE                  {"Evade %{0}"}
.define BESTIARY_MAG_PWR                {"Mag.Pwr{0}"}
.define BESTIARY_MAG_DEF                {"Mag.Def{0}"}
.define BESTIARY_MBLOCK                 {"MBlock%{0}"}
.define BESTIARY_GP                     {"GP{0}"}
.define BESTIARY_EXP                    {"Exp.{0}"}
.define BESTIARY_NULL                   {"No Effect{0}"}
.define BESTIARY_WEAK                   {"Weak pt{0}"}
.define BESTIARY_ABSORB                 {"Absorb HP{0}"}
.define BESTIARY_PERCENT                {"%{0}"}
.define BESTIARY_SLASH                  {"/{0}"}
.define BESTIARY_HIDDEN                 {"???{0}"}
; ------------------------------------------------------------------------------

.endif