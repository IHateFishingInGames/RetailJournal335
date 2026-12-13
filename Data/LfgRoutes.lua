local addonName, ns = ...
ns = ns or {}
ns.Data = ns.Data or {}

-- Blizzlike 3.3.5a LFG Dungeon Finder completion paths (all 61 Classic, TBC & WotLK dungeons).
-- Each entry maps inst.id -> {
--   rewardBoss = bossID,     -- Blizzlike instance_encounters.lastEncounterDungeon encounter
--   summaryKey = "KEY",      -- Concise localized route overview / shortcut tip
--   steps = {                -- Ordered stages required to reach & complete the LFG reward boss
--     { mode = "SEQ" | "ANY" | "EITHER" | "FINAL", count = N (optional), bosses = { ... }, noteKey = "KEY" },
--     ...
--   },
--   optional = {             -- Skippable encounters (not required for LFG reward)
--     { id = bossID, noteKey = "KEY", heroicOnly = bool (optional), rare = bool (optional) },
--   },
-- }
local LfgRoutes = {
    ---------------------------------------------------------------------------
    -- Classic (29)
    ---------------------------------------------------------------------------
    ragefire_chasm = {
        rewardBoss = "ragefire_chasm__taragaman_the_hungerer",
        summaryKey = "LFG_SUM_RFC",
        steps = {
            {
                mode = "FINAL",
                bosses = { "ragefire_chasm__taragaman_the_hungerer" },
                noteKey = "LFG_STEP_RFC_FINAL",
            },
        },
        optional = {
            { id = "ragefire_chasm__oggleflint", noteKey = "LFG_OPT_SKIP" },
            { id = "ragefire_chasm__jergosh_the_invoker", noteKey = "LFG_OPT_SKIP" },
            { id = "ragefire_chasm__bazzalan", noteKey = "LFG_OPT_SKIP" },
        },
    },

    wailing_caverns = {
        rewardBoss = "wailing_caverns__mutanus_the_devourer",
        summaryKey = "LFG_SUM_WC",
        steps = {
            {
                mode = "ANY",
                count = 4,
                bosses = {
                    "wailing_caverns__lady_anacondra",
                    "wailing_caverns__lord_cobrahn",
                    "wailing_caverns__lord_pythas",
                    "wailing_caverns__lord_serpentis",
                },
                noteKey = "LFG_STEP_WC_FANGLORDS",
            },
            {
                mode = "FINAL",
                bosses = { "wailing_caverns__mutanus_the_devourer" },
                noteKey = "LFG_STEP_WC_MUTANUS",
            },
        },
        optional = {
            { id = "wailing_caverns__kresh", noteKey = "LFG_OPT_SKIP" },
            { id = "wailing_caverns__skum", noteKey = "LFG_OPT_SKIP" },
            { id = "wailing_caverns__verdan_the_everliving", noteKey = "LFG_OPT_SKIP" },
        },
    },

    deadmines = {
        rewardBoss = "deadmines__edwin_vancleef",
        summaryKey = "LFG_SUM_VC",
        steps = {
            { mode = "SEQ", bosses = { "deadmines__rhahkzor" }, noteKey = "LFG_STEP_VC_RHAHK" },
            { mode = "SEQ", bosses = { "deadmines__sneeds_shredder" }, noteKey = "LFG_STEP_VC_SNEED" },
            { mode = "SEQ", bosses = { "deadmines__gilnid" }, noteKey = "LFG_STEP_VC_GILNID" },
            { mode = "FINAL", bosses = { "deadmines__edwin_vancleef" }, noteKey = "LFG_STEP_VC_VANCLEEF" },
        },
        optional = {
            { id = "deadmines__mr_smite", noteKey = "LFG_OPT_SHIP_GUARD" },
            { id = "deadmines__captain_greenskin", noteKey = "LFG_OPT_SHIP_GUARD" },
            { id = "deadmines__cookie", noteKey = "LFG_OPT_SKIP" },
        },
    },

    shadowfang_keep = {
        rewardBoss = "shadowfang_keep__archmage_arugal",
        summaryKey = "LFG_SUM_SFK",
        steps = {
            { mode = "SEQ", bosses = { "shadowfang_keep__rethilgore" }, noteKey = "LFG_STEP_SFK_RETHILGORE" },
            { mode = "SEQ", bosses = { "shadowfang_keep__fenrus_the_devourer" }, noteKey = "LFG_STEP_SFK_FENRUS" },
            { mode = "SEQ", bosses = { "shadowfang_keep__wolf_master_nandos" }, noteKey = "LFG_STEP_SFK_NANDOS" },
            { mode = "FINAL", bosses = { "shadowfang_keep__archmage_arugal" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "shadowfang_keep__razorclaw_the_butcher", noteKey = "LFG_OPT_SKIP" },
            { id = "shadowfang_keep__baron_silverlaine", noteKey = "LFG_OPT_SKIP" },
            { id = "shadowfang_keep__commander_springvale", noteKey = "LFG_OPT_SKIP" },
            { id = "shadowfang_keep__odo_the_blindwatcher", noteKey = "LFG_OPT_SKIP" },
        },
    },

    blackfathom_deeps = {
        rewardBoss = "blackfathom_deeps__akumai",
        summaryKey = "LFG_SUM_BFD",
        steps = {
            { mode = "SEQ", bosses = { "blackfathom_deeps__twilight_lord_kelris" }, noteKey = "LFG_STEP_BFD_KELRIS" },
            { mode = "FINAL", bosses = { "blackfathom_deeps__akumai" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "blackfathom_deeps__ghamoo_ra", noteKey = "LFG_OPT_SKIP" },
            { id = "blackfathom_deeps__lady_sarevess", noteKey = "LFG_OPT_SKIP" },
            { id = "blackfathom_deeps__gelihast", noteKey = "LFG_OPT_SKIP" },
            { id = "blackfathom_deeps__baron_aquanis", noteKey = "LFG_OPT_QUEST_EVENT" },
            { id = "blackfathom_deeps__old_serrakis", noteKey = "LFG_OPT_SKIP" },
        },
    },

    stockade = {
        rewardBoss = "stockade__bazil_thredd",
        summaryKey = "LFG_SUM_STOCKADE",
        steps = {
            { mode = "FINAL", bosses = { "stockade__bazil_thredd" }, noteKey = "LFG_STEP_STOCKADE_FINAL" },
        },
        optional = {
            { id = "stockade__targorr_the_dread", noteKey = "LFG_OPT_SKIP" },
            { id = "stockade__kam_deepfury", noteKey = "LFG_OPT_SKIP" },
            { id = "stockade__dextren_ward", noteKey = "LFG_OPT_SKIP" },
            { id = "stockade__bruegal_ironknuckle", noteKey = "LFG_OPT_RARE", rare = true },
        },
    },

    razorfen_kraul = {
        rewardBoss = "razorfen_kraul__charlga_razorflank",
        summaryKey = "LFG_SUM_DIRECT",
        steps = {
            { mode = "FINAL", bosses = { "razorfen_kraul__charlga_razorflank" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "razorfen_kraul__roogug", noteKey = "LFG_OPT_SKIP" },
            { id = "razorfen_kraul__aggem_thorncurse", noteKey = "LFG_OPT_SKIP" },
            { id = "razorfen_kraul__death_speaker_jargba", noteKey = "LFG_OPT_SKIP" },
            { id = "razorfen_kraul__overlord_ramtusk", noteKey = "LFG_OPT_SKIP" },
            { id = "razorfen_kraul__agathelos_the_raging", noteKey = "LFG_OPT_SKIP" },
        },
    },

    gnomeregan = {
        rewardBoss = "gnomeregan__mekgineer_thermaplugg",
        summaryKey = "LFG_SUM_GNOMEREGAN",
        steps = {
            { mode = "FINAL", bosses = { "gnomeregan__mekgineer_thermaplugg" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "gnomeregan__grubbis", noteKey = "LFG_OPT_SKIP" },
            { id = "gnomeregan__viscous_fallout", noteKey = "LFG_OPT_SKIP" },
            { id = "gnomeregan__electrocutioner_6000", noteKey = "LFG_OPT_SKIP" },
            { id = "gnomeregan__crowd_pummeler_9_60", noteKey = "LFG_OPT_GNOMER_KEY" },
        },
    },

    scarlet_monastery_graveyard = {
        rewardBoss = "scarlet_monastery_graveyard__bloodmage_thalnos",
        summaryKey = "LFG_SUM_SM_GY",
        steps = {
            { mode = "FINAL", bosses = { "scarlet_monastery_graveyard__bloodmage_thalnos" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "scarlet_monastery_graveyard__interrogator_vishas", noteKey = "LFG_OPT_SKIP" },
            { id = "scarlet_monastery_graveyard__azshir_the_sleepless", noteKey = "LFG_OPT_RARE", rare = true },
            { id = "scarlet_monastery_graveyard__fallen_champion", noteKey = "LFG_OPT_RARE", rare = true },
            { id = "scarlet_monastery_graveyard__ironspine", noteKey = "LFG_OPT_RARE", rare = true },
        },
    },

    scarlet_monastery_library = {
        rewardBoss = "scarlet_monastery_library__arcanist_doan",
        summaryKey = "LFG_SUM_DIRECT",
        steps = {
            { mode = "FINAL", bosses = { "scarlet_monastery_library__arcanist_doan" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "scarlet_monastery_library__houndmaster_loksey", noteKey = "LFG_OPT_SKIP" },
        },
    },

    scarlet_monastery_armory = {
        rewardBoss = "scarlet_monastery_armory__herod",
        summaryKey = "LFG_SUM_SINGLE_BOSS",
        steps = {
            { mode = "FINAL", bosses = { "scarlet_monastery_armory__herod" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {},
    },

    scarlet_monastery_cathedral = {
        rewardBoss = "scarlet_monastery_cathedral__high_inquisitor_whitemane",
        summaryKey = "LFG_SUM_SM_CATH",
        steps = {
            { mode = "SEQ", bosses = { "scarlet_monastery_cathedral__scarlet_commander_mograine" }, noteKey = "LFG_STEP_SM_MOGRAINE" },
            { mode = "FINAL", bosses = { "scarlet_monastery_cathedral__high_inquisitor_whitemane" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "scarlet_monastery_cathedral__high_inquisitor_fairbanks", noteKey = "LFG_OPT_SKIP" },
        },
    },

    razorfen_downs = {
        rewardBoss = "razorfen_downs__amnennar_the_coldbringer",
        summaryKey = "LFG_SUM_DIRECT",
        steps = {
            { mode = "FINAL", bosses = { "razorfen_downs__amnennar_the_coldbringer" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "razorfen_downs__tutenkash", noteKey = "LFG_OPT_SKIP" },
            { id = "razorfen_downs__mordresh_fire_eye", noteKey = "LFG_OPT_SKIP" },
            { id = "razorfen_downs__glutton", noteKey = "LFG_OPT_SKIP" },
        },
    },

    uldaman = {
        rewardBoss = "uldaman__archaedas",
        summaryKey = "LFG_SUM_ULDAMAN",
        steps = {
            { mode = "FINAL", bosses = { "uldaman__archaedas" }, noteKey = "LFG_STEP_ULDAMAN_FINAL" },
        },
        optional = {
            { id = "uldaman__revelosh", noteKey = "LFG_OPT_SKIP" },
            { id = "uldaman__the_lost_dwarves", noteKey = "LFG_OPT_SKIP" },
            { id = "uldaman__ironaya", noteKey = "LFG_OPT_SKIP" },
            { id = "uldaman__obsidian_sentinel", noteKey = "LFG_OPT_SKIP" },
            { id = "uldaman__ancient_stone_keeper", noteKey = "LFG_OPT_SKIP" },
            { id = "uldaman__galgann_firehammer", noteKey = "LFG_OPT_SKIP" },
            { id = "uldaman__grimlok", noteKey = "LFG_OPT_SKIP" },
        },
    },

    zulfarrak = {
        rewardBoss = "zulfarrak__chief_ukorz_sandscalp",
        summaryKey = "LFG_SUM_ZF",
        steps = {
            {
                mode = "ANY",
                count = 2,
                bosses = { "zulfarrak__nekrum_gutchewer", "zulfarrak__shadowpriest_sezzziz" },
                noteKey = "LFG_STEP_ZF_PYRAMID",
            },
            { mode = "FINAL", bosses = { "zulfarrak__chief_ukorz_sandscalp" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "zulfarrak__antusul", noteKey = "LFG_OPT_SKIP" },
            { id = "zulfarrak__theka_the_martyr", noteKey = "LFG_OPT_SKIP" },
            { id = "zulfarrak__witch_doctor_zumrah", noteKey = "LFG_OPT_SKIP" },
            { id = "zulfarrak__hydromancer_velratha", noteKey = "LFG_OPT_SKIP" },
            { id = "zulfarrak__gahzrilla", noteKey = "LFG_OPT_QUEST_EVENT" },
        },
    },

    maraudon_purple = {
        rewardBoss = "maraudon_purple__lord_vyletongue",
        summaryKey = "LFG_SUM_MARA_PURPLE",
        steps = {
            { mode = "FINAL", bosses = { "maraudon_purple__lord_vyletongue" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "maraudon_purple__meshlok_the_harvester", noteKey = "LFG_OPT_RARE", rare = true },
        },
    },

    maraudon_orange = {
        rewardBoss = "maraudon_orange__razorlash",
        summaryKey = "LFG_SUM_MARA_ORANGE",
        steps = {
            { mode = "FINAL", bosses = { "maraudon_orange__razorlash" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "maraudon_orange__noxxion", noteKey = "LFG_OPT_SKIP" },
        },
    },

    maraudon_pristine = {
        rewardBoss = "maraudon_pristine__princess_theradras",
        summaryKey = "LFG_SUM_DIRECT",
        steps = {
            { mode = "FINAL", bosses = { "maraudon_pristine__princess_theradras" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "maraudon_pristine__celebras_the_cursed", noteKey = "LFG_OPT_SKIP" },
            { id = "maraudon_pristine__landslide", noteKey = "LFG_OPT_SKIP" },
            { id = "maraudon_pristine__tinkerer_gizlock", noteKey = "LFG_OPT_SKIP" },
            { id = "maraudon_pristine__rotgrip", noteKey = "LFG_OPT_SKIP" },
        },
    },

    sunken_temple = {
        rewardBoss = "sunken_temple__shade_of_eranikus",
        summaryKey = "LFG_SUM_ST",
        steps = {
            { mode = "SEQ", bosses = { "sunken_temple__jammalan_the_prophet" }, noteKey = "LFG_STEP_ST_JAMMALAN" },
            { mode = "FINAL", bosses = { "sunken_temple__shade_of_eranikus" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "sunken_temple__atalalarion", noteKey = "LFG_OPT_QUEST_EVENT" },
            { id = "sunken_temple__dreamscythe", noteKey = "LFG_OPT_SKIP" },
            { id = "sunken_temple__weaver", noteKey = "LFG_OPT_SKIP" },
            { id = "sunken_temple__ogom_the_wretched", noteKey = "LFG_OPT_SKIP" },
            { id = "sunken_temple__morphaz", noteKey = "LFG_OPT_SKIP" },
            { id = "sunken_temple__hazzas", noteKey = "LFG_OPT_SKIP" },
            { id = "sunken_temple__avatar_of_hakkar", noteKey = "LFG_OPT_QUEST_EVENT" },
        },
    },

    brd_prison = {
        rewardBoss = "brd_prison__high_interrogator_gerstahn",
        summaryKey = "LFG_SUM_BRD_PRISON",
        steps = {
            { mode = "FINAL", bosses = { "brd_prison__high_interrogator_gerstahn" }, noteKey = "LFG_STEP_BRD_PRISON_FINAL" },
        },
        optional = {
            { id = "brd_prison__lord_roccor", noteKey = "LFG_OPT_SKIP" },
            { id = "brd_prison__houndmaster_grebmar", noteKey = "LFG_OPT_SKIP" },
            { id = "brd_prison__ring_of_law", noteKey = "LFG_OPT_SKIP" },
            { id = "brd_prison__pyromancer_loregrain", noteKey = "LFG_OPT_SKIP" },
            { id = "brd_prison__warder_stilgiss", noteKey = "LFG_OPT_SKIP" },
            { id = "brd_prison__fineous_darkvire", noteKey = "LFG_OPT_BRD_KEY" },
            { id = "brd_prison__lord_incendius", noteKey = "LFG_OPT_SKIP" },
            { id = "brd_prison__baelgar", noteKey = "LFG_OPT_SKIP" },
        },
    },

    brd_upper_city = {
        rewardBoss = "brd_upper_city__emperor_dagran_thaurissan",
        summaryKey = "LFG_SUM_BRD_UPPER",
        steps = {
            { mode = "SEQ", bosses = { "brd_upper_city__the_seven" }, noteKey = "LFG_STEP_BRD_SEVEN" },
            { mode = "SEQ", bosses = { "brd_upper_city__magmus" }, noteKey = "LFG_STEP_BRD_MAGMUS" },
            { mode = "FINAL", bosses = { "brd_upper_city__emperor_dagran_thaurissan" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "brd_upper_city__general_angerforge", noteKey = "LFG_OPT_SKIP" },
            { id = "brd_upper_city__golem_lord_argelmach", noteKey = "LFG_OPT_SKIP" },
            { id = "brd_upper_city__the_grim_guzzler", noteKey = "LFG_OPT_SKIP" },
            { id = "brd_upper_city__ambassador_flamelash", noteKey = "LFG_OPT_SKIP" },
            { id = "brd_upper_city__panzor_the_invincible", noteKey = "LFG_OPT_RARE", rare = true },
            { id = "brd_upper_city__princess_moira_bronzebeard", noteKey = "LFG_OPT_SKIP" },
        },
    },

    lower_blackrock_spire = {
        rewardBoss = "lower_blackrock_spire__overlord_wyrmthalak",
        summaryKey = "LFG_SUM_DIRECT",
        steps = {
            { mode = "FINAL", bosses = { "lower_blackrock_spire__overlord_wyrmthalak" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "lower_blackrock_spire__highlord_omokk", noteKey = "LFG_OPT_SKIP" },
            { id = "lower_blackrock_spire__shadow_hunter_voshgajin", noteKey = "LFG_OPT_SKIP" },
            { id = "lower_blackrock_spire__war_master_voone", noteKey = "LFG_OPT_SKIP" },
            { id = "lower_blackrock_spire__mother_smolderweb", noteKey = "LFG_OPT_SKIP" },
            { id = "lower_blackrock_spire__urok_doomhowl", noteKey = "LFG_OPT_QUEST_EVENT" },
            { id = "lower_blackrock_spire__quartermaster_zigris", noteKey = "LFG_OPT_SKIP" },
            { id = "lower_blackrock_spire__halycon", noteKey = "LFG_OPT_SKIP" },
            { id = "lower_blackrock_spire__gizrul_the_slavener", noteKey = "LFG_OPT_SKIP" },
        },
    },

    upper_blackrock_spire = {
        rewardBoss = "upper_blackrock_spire__general_drakkisath",
        summaryKey = "LFG_SUM_UBRS",
        steps = {
            { mode = "SEQ", bosses = { "upper_blackrock_spire__pyroguard_emberseer" }, noteKey = "LFG_STEP_UBRS_EMBERSEER" },
            { mode = "SEQ", bosses = { "upper_blackrock_spire__warchief_rend_blackhand" }, noteKey = "LFG_STEP_UBRS_REND" },
            { mode = "FINAL", bosses = { "upper_blackrock_spire__general_drakkisath" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "upper_blackrock_spire__solakar_flamewreath", noteKey = "LFG_OPT_SKIP" },
            { id = "upper_blackrock_spire__jed_runewatcher", noteKey = "LFG_OPT_RARE", rare = true },
            { id = "upper_blackrock_spire__goraluk_anvilcrack", noteKey = "LFG_OPT_SKIP" },
            { id = "upper_blackrock_spire__gyth", noteKey = "LFG_OPT_UBRS_GYTH" },
            { id = "upper_blackrock_spire__the_beast", noteKey = "LFG_OPT_SKIP" },
            { id = "upper_blackrock_spire__lord_valthalak", noteKey = "LFG_OPT_QUEST_EVENT" },
        },
    },

    dire_maul_east = {
        rewardBoss = "dire_maul_east__alzzin_the_wildshaper",
        summaryKey = "LFG_SUM_DME",
        steps = {
            { mode = "FINAL", bosses = { "dire_maul_east__alzzin_the_wildshaper" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "dire_maul_east__pusillin", noteKey = "LFG_OPT_DME_PUSILLIN" },
            { id = "dire_maul_east__zevrim_thornhoof", noteKey = "LFG_OPT_SKIP" },
            { id = "dire_maul_east__hydrospawn", noteKey = "LFG_OPT_SKIP" },
            { id = "dire_maul_east__lethtendris", noteKey = "LFG_OPT_SKIP" },
            { id = "dire_maul_east__isalien", noteKey = "LFG_OPT_QUEST_EVENT" },
        },
    },

    dire_maul_west = {
        rewardBoss = "dire_maul_west__prince_tortheldrin",
        summaryKey = "LFG_SUM_DMW",
        steps = {
            { mode = "SEQ", bosses = { "dire_maul_west__immolthar" }, noteKey = "LFG_STEP_DMW_IMMOLTHAR" },
            { mode = "FINAL", bosses = { "dire_maul_west__prince_tortheldrin" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "dire_maul_west__tendris_warpwood", noteKey = "LFG_OPT_SKIP" },
            { id = "dire_maul_west__illyanna_ravenoak", noteKey = "LFG_OPT_SKIP" },
            { id = "dire_maul_west__magister_kalendris", noteKey = "LFG_OPT_SKIP" },
        },
    },

    dire_maul_north = {
        rewardBoss = "dire_maul_north__king_gordok",
        summaryKey = "LFG_SUM_DMN",
        steps = {
            { mode = "FINAL", bosses = { "dire_maul_north__king_gordok" }, noteKey = "LFG_STEP_DMN_GORDOK" },
        },
        optional = {
            { id = "dire_maul_north__guard_moldar", noteKey = "LFG_OPT_DMN_TRIBUTE" },
            { id = "dire_maul_north__stomper_kreeg", noteKey = "LFG_OPT_DMN_TRIBUTE" },
            { id = "dire_maul_north__guard_fengus", noteKey = "LFG_OPT_DMN_TRIBUTE" },
            { id = "dire_maul_north__guard_slipkik", noteKey = "LFG_OPT_DMN_TRIBUTE" },
            { id = "dire_maul_north__captain_kromcrush", noteKey = "LFG_OPT_DMN_TRIBUTE" },
            { id = "dire_maul_north__chorush_the_observer", noteKey = "LFG_OPT_DMN_TRIBUTE" },
        },
    },

    scholomance = {
        rewardBoss = "scholomance__darkmaster_gandling",
        summaryKey = "LFG_SUM_SCHOLO",
        steps = {
            { mode = "SEQ", bosses = { "scholomance__rattlegore" }, noteKey = "LFG_STEP_SCHOLO_RATTLE" },
            {
                mode = "ANY",
                count = 6,
                bosses = {
                    "scholomance__instructor_malicia",
                    "scholomance__doctor_theolen_krastinov",
                    "scholomance__lorekeeper_polkelt",
                    "scholomance__the_ravenian",
                    "scholomance__lord_alexei_barov",
                    "scholomance__lady_illucia_barov",
                },
                noteKey = "LFG_STEP_SCHOLO_ROOMS",
            },
            { mode = "FINAL", bosses = { "scholomance__darkmaster_gandling" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "scholomance__blood_steward_of_kirtonos", noteKey = "LFG_OPT_SKIP" },
            { id = "scholomance__kirtonos_the_herald", noteKey = "LFG_OPT_QUEST_EVENT" },
            { id = "scholomance__jandice_barov", noteKey = "LFG_OPT_SKIP" },
            { id = "scholomance__marduk_blackpool", noteKey = "LFG_OPT_SKIP" },
            { id = "scholomance__vectus", noteKey = "LFG_OPT_SKIP" },
            { id = "scholomance__ras_frostwhisper", noteKey = "LFG_OPT_SKIP" },
        },
    },

    stratholme_main = {
        rewardBoss = "stratholme_main__balnazzar",
        summaryKey = "LFG_SUM_STRAT_MAIN",
        steps = {
            { mode = "FINAL", bosses = { "stratholme_main__balnazzar" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "stratholme_main__fras_siabi", noteKey = "LFG_OPT_SKIP" },
            { id = "stratholme_main__the_unforgiven", noteKey = "LFG_OPT_SKIP" },
            { id = "stratholme_main__postmaster_malown", noteKey = "LFG_OPT_QUEST_EVENT" },
            { id = "stratholme_main__hearthsinger_forresten", noteKey = "LFG_OPT_RARE", rare = true },
            { id = "stratholme_main__timmy_the_cruel", noteKey = "LFG_OPT_SKIP" },
            { id = "stratholme_main__cannon_master_willey", noteKey = "LFG_OPT_SKIP" },
            { id = "stratholme_main__archivist_galford", noteKey = "LFG_OPT_SKIP" },
            { id = "stratholme_main__sothos_jarien", noteKey = "LFG_OPT_QUEST_EVENT" },
        },
    },

    stratholme_service = {
        rewardBoss = "stratholme_service__baron_rivendare",
        summaryKey = "LFG_SUM_STRAT_SERV",
        steps = {
            {
                mode = "ANY",
                count = 3,
                bosses = {
                    "stratholme_service__baroness_anastari",
                    "stratholme_service__nerubenkan",
                    "stratholme_service__maleki_the_pallid",
                },
                noteKey = "LFG_STEP_STRAT_ZIGGURATS",
            },
            { mode = "SEQ", bosses = { "stratholme_service__ramstein_the_gorger" }, noteKey = "LFG_STEP_STRAT_RAMSTEIN" },
            { mode = "FINAL", bosses = { "stratholme_service__baron_rivendare" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "stratholme_service__magistrate_barthilas", noteKey = "LFG_OPT_SKIP" },
            { id = "stratholme_service__stonespine", noteKey = "LFG_OPT_RARE", rare = true },
        },
    },

    ---------------------------------------------------------------------------
    -- The Burning Crusade (16)
    ---------------------------------------------------------------------------
    hellfire_ramparts = {
        rewardBoss = "hellfire_ramparts__vazruden_the_herald",
        summaryKey = "LFG_SUM_RAMPS",
        steps = {
            { mode = "FINAL", bosses = { "hellfire_ramparts__vazruden_the_herald" }, noteKey = "LFG_STEP_RAMPS_FINAL" },
        },
        optional = {
            { id = "hellfire_ramparts__watchkeeper_gargolmar", noteKey = "LFG_OPT_SKIP" },
            { id = "hellfire_ramparts__omor_the_unscarred", noteKey = "LFG_OPT_SKIP" },
        },
    },

    blood_furnace = {
        rewardBoss = "blood_furnace__kelidan_the_breaker",
        summaryKey = "LFG_SUM_BF",
        steps = {
            { mode = "SEQ", bosses = { "blood_furnace__broggok" }, noteKey = "LFG_STEP_BF_BROGGOK" },
            { mode = "FINAL", bosses = { "blood_furnace__kelidan_the_breaker" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "blood_furnace__the_maker", noteKey = "LFG_OPT_SKIP" },
        },
    },

    shattered_halls = {
        rewardBoss = "shattered_halls__warchief_kargath_bladefist",
        summaryKey = "LFG_SUM_SHH",
        steps = {
            { mode = "SEQ", bosses = { "shattered_halls__grand_warlock_nethekurse" }, noteKey = "LFG_STEP_DOOR_UNLOCK" },
            { mode = "FINAL", bosses = { "shattered_halls__warchief_kargath_bladefist" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "shattered_halls__blood_guard_porung", noteKey = "LFG_OPT_HEROIC", heroicOnly = true },
            { id = "shattered_halls__warbringer_omrogg", noteKey = "LFG_OPT_SKIP" },
        },
    },

    slave_pens = {
        rewardBoss = "slave_pens__quagmirran",
        summaryKey = "LFG_SUM_DIRECT",
        steps = {
            { mode = "FINAL", bosses = { "slave_pens__quagmirran" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "slave_pens__mennu_the_betrayer", noteKey = "LFG_OPT_SKIP" },
            { id = "slave_pens__rokmar_the_crackler", noteKey = "LFG_OPT_SKIP" },
        },
    },

    underbog = {
        rewardBoss = "underbog__the_black_stalker",
        summaryKey = "LFG_SUM_DIRECT",
        steps = {
            { mode = "FINAL", bosses = { "underbog__the_black_stalker" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "underbog__hungarfen", noteKey = "LFG_OPT_SKIP" },
            { id = "underbog__ghazan", noteKey = "LFG_OPT_SKIP" },
            { id = "underbog__swamplord_muselek", noteKey = "LFG_OPT_SKIP" },
        },
    },

    steamvault = {
        rewardBoss = "steamvault__warlord_kalithresh",
        summaryKey = "LFG_SUM_SV",
        steps = {
            {
                mode = "ANY",
                count = 2,
                bosses = { "steamvault__hydromancer_thespia", "steamvault__mekgineer_steamrigger" },
                noteKey = "LFG_STEP_SV_PANELS",
            },
            { mode = "FINAL", bosses = { "steamvault__warlord_kalithresh" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {},
    },

    mana_tombs = {
        rewardBoss = "mana_tombs__nexus_prince_shaffar",
        summaryKey = "LFG_SUM_MT",
        steps = {
            { mode = "FINAL", bosses = { "mana_tombs__nexus_prince_shaffar" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "mana_tombs__pandemonius", noteKey = "LFG_OPT_SKIP" },
            { id = "mana_tombs__tavarok", noteKey = "LFG_OPT_SKIP" },
            { id = "mana_tombs__yor", noteKey = "LFG_OPT_HEROIC_SUMMON", heroicOnly = true },
        },
    },

    auchenai_crypts = {
        rewardBoss = "auchenai_crypts__exarch_maladaar",
        summaryKey = "LFG_SUM_AC",
        steps = {
            { mode = "FINAL", bosses = { "auchenai_crypts__exarch_maladaar" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "auchenai_crypts__shirrak_the_dead_watcher", noteKey = "LFG_OPT_SKIP" },
            { id = "auchenai_crypts__avatar_of_the_martyred", noteKey = "LFG_OPT_HEROIC_SUMMON", heroicOnly = true },
        },
    },

    sethekk_halls = {
        rewardBoss = "sethekk_halls__talon_king_ikiss",
        summaryKey = "LFG_SUM_SETH",
        steps = {
            { mode = "FINAL", bosses = { "sethekk_halls__talon_king_ikiss" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "sethekk_halls__darkweaver_syth", noteKey = "LFG_OPT_SKIP" },
            { id = "sethekk_halls__anzu", noteKey = "LFG_OPT_ANZU", heroicOnly = true },
        },
    },

    shadow_labyrinth = {
        rewardBoss = "shadow_labyrinth__murmur",
        summaryKey = "LFG_SUM_SLAB",
        steps = {
            { mode = "SEQ", bosses = { "shadow_labyrinth__blackheart_the_inciter" }, noteKey = "LFG_STEP_DOOR_UNLOCK" },
            { mode = "SEQ", bosses = { "shadow_labyrinth__grandmaster_vorpil" }, noteKey = "LFG_STEP_DOOR_UNLOCK" },
            { mode = "FINAL", bosses = { "shadow_labyrinth__murmur" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "shadow_labyrinth__ambassador_hellmaw", noteKey = "LFG_OPT_SKIP" },
        },
    },

    old_hillsbrad = {
        rewardBoss = "old_hillsbrad__epoch_hunter",
        summaryKey = "LFG_SUM_ESCORT_3",
        steps = {
            { mode = "SEQ", bosses = { "old_hillsbrad__lieutenant_drake" }, noteKey = "LFG_STEP_OHF_DRAKE" },
            { mode = "SEQ", bosses = { "old_hillsbrad__captain_skarloc" }, noteKey = "LFG_STEP_OHF_SKARLOC" },
            { mode = "FINAL", bosses = { "old_hillsbrad__epoch_hunter" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {},
    },

    black_morass = {
        rewardBoss = "black_morass__aeonus",
        summaryKey = "LFG_SUM_BM",
        steps = {
            { mode = "SEQ", bosses = { "black_morass__chrono_lord_deja" }, noteKey = "LFG_STEP_BM_6" },
            { mode = "SEQ", bosses = { "black_morass__temporus" }, noteKey = "LFG_STEP_BM_12" },
            { mode = "FINAL", bosses = { "black_morass__aeonus" }, noteKey = "LFG_STEP_BM_18" },
        },
        optional = {},
    },

    mechanar = {
        rewardBoss = "mechanar__pathaleon_the_calculator",
        summaryKey = "LFG_SUM_MECH",
        steps = {
            { mode = "SEQ", bosses = { "mechanar__nethermancer_sepethrea" }, noteKey = "LFG_STEP_DOOR_UNLOCK" },
            { mode = "FINAL", bosses = { "mechanar__pathaleon_the_calculator" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "mechanar__gatewatcher_gyro_kill", noteKey = "LFG_OPT_MECH_KEY" },
            { id = "mechanar__gatewatcher_iron_hand", noteKey = "LFG_OPT_MECH_KEY" },
            { id = "mechanar__mechano_lord_capacitus", noteKey = "LFG_OPT_SKIP" },
        },
    },

    botanica = {
        rewardBoss = "botanica__warp_splinter",
        summaryKey = "LFG_SUM_DIRECT",
        steps = {
            { mode = "FINAL", bosses = { "botanica__warp_splinter" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "botanica__commander_sarannis", noteKey = "LFG_OPT_SKIP" },
            { id = "botanica__high_botanist_freywinn", noteKey = "LFG_OPT_SKIP" },
            { id = "botanica__thorngrin_the_tender", noteKey = "LFG_OPT_SKIP" },
            { id = "botanica__laj", noteKey = "LFG_OPT_SKIP" },
        },
    },

    arcatraz = {
        rewardBoss = "arcatraz__harbinger_skyriss",
        summaryKey = "LFG_SUM_ARCA",
        steps = {
            {
                mode = "ANY",
                count = 2,
                bosses = { "arcatraz__dalliah_the_doomsayer", "arcatraz__wrath_scryer_soccothrates" },
                noteKey = "LFG_STEP_ARCA_WARD",
            },
            { mode = "FINAL", bosses = { "arcatraz__harbinger_skyriss" }, noteKey = "LFG_STEP_ARCA_SKYRISS" },
        },
        optional = {
            { id = "arcatraz__zereketh_the_unbound", noteKey = "LFG_OPT_SKIP" },
        },
    },

    magisters_terrace = {
        rewardBoss = "magisters_terrace__kaelthas_sunstrider",
        summaryKey = "LFG_SUM_LINEAR_4",
        steps = {
            { mode = "SEQ", bosses = { "magisters_terrace__selin_fireheart" }, noteKey = "LFG_STEP_DOOR_UNLOCK" },
            { mode = "SEQ", bosses = { "magisters_terrace__vexallus" }, noteKey = "LFG_STEP_DOOR_UNLOCK" },
            { mode = "SEQ", bosses = { "magisters_terrace__priestess_delrissa" }, noteKey = "LFG_STEP_DOOR_UNLOCK" },
            { mode = "FINAL", bosses = { "magisters_terrace__kaelthas_sunstrider" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {},
    },

    ---------------------------------------------------------------------------
    -- Wrath of the Lich King (16)
    ---------------------------------------------------------------------------
    utgarde_keep = {
        rewardBoss = "utgarde_keep__ingvar_the_plunderer",
        summaryKey = "LFG_SUM_DIRECT",
        steps = {
            { mode = "FINAL", bosses = { "utgarde_keep__ingvar_the_plunderer" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "utgarde_keep__prince_keleseth", noteKey = "LFG_OPT_SKIP" },
            { id = "utgarde_keep__skarvold_dalronn", noteKey = "LFG_OPT_SKIP" },
        },
    },

    the_nexus = {
        rewardBoss = "the_nexus__keristrasza",
        summaryKey = "LFG_SUM_NEXUS",
        steps = {
            {
                mode = "ANY",
                count = 3,
                bosses = {
                    "the_nexus__grand_magus_telestra",
                    "the_nexus__anomalus",
                    "the_nexus__ormorok_the_tree_shaper",
                },
                noteKey = "LFG_STEP_NEXUS_ORBS",
            },
            { mode = "FINAL", bosses = { "the_nexus__keristrasza" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "the_nexus__commander_stoutbeard_kolurg", noteKey = "LFG_OPT_HEROIC", heroicOnly = true },
        },
    },

    azjol_nerub = {
        rewardBoss = "azjol_nerub__anubarak",
        summaryKey = "LFG_SUM_AN",
        steps = {
            { mode = "SEQ", bosses = { "azjol_nerub__krikthir_the_gatewatcher" }, noteKey = "LFG_STEP_DOOR_UNLOCK" },
            { mode = "FINAL", bosses = { "azjol_nerub__anubarak" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "azjol_nerub__hadronox", noteKey = "LFG_OPT_SKIP" },
        },
    },

    ahnkahet = {
        rewardBoss = "ahnkahet__herald_volazj",
        summaryKey = "LFG_SUM_OK",
        steps = {
            { mode = "SEQ", bosses = { "ahnkahet__prince_taldaram" }, noteKey = "LFG_STEP_OK_TALDARAM" },
            { mode = "FINAL", bosses = { "ahnkahet__herald_volazj" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "ahnkahet__elder_nadox", noteKey = "LFG_OPT_SKIP" },
            { id = "ahnkahet__amanitar", noteKey = "LFG_OPT_HEROIC", heroicOnly = true },
            { id = "ahnkahet__jedoga_shadowseeker", noteKey = "LFG_OPT_SKIP" },
        },
    },

    draktharon_keep = {
        rewardBoss = "draktharon_keep__the_prophet_tharonja",
        summaryKey = "LFG_SUM_DTK",
        steps = {
            { mode = "SEQ", bosses = { "draktharon_keep__novos_the_summoner" }, noteKey = "LFG_STEP_DTK_NOVOS" },
            { mode = "FINAL", bosses = { "draktharon_keep__the_prophet_tharonja" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "draktharon_keep__trollgore", noteKey = "LFG_OPT_SKIP" },
            { id = "draktharon_keep__king_dred", noteKey = "LFG_OPT_SKIP" },
        },
    },

    violet_hold = {
        rewardBoss = "violet_hold__cyanigosa",
        summaryKey = "LFG_SUM_VH",
        steps = {
            {
                mode = "EITHER",
                count = 2,
                bosses = {
                    "violet_hold__erekem",
                    "violet_hold__moragg",
                    "violet_hold__ichoron",
                    "violet_hold__xevozz",
                    "violet_hold__lavanthor",
                    "violet_hold__zuramat_the_obliterator",
                },
                noteKey = "LFG_STEP_VH_PRISONERS",
            },
            { mode = "FINAL", bosses = { "violet_hold__cyanigosa" }, noteKey = "LFG_STEP_VH_CYANIGOSA" },
        },
        optional = {},
    },

    gundrak = {
        rewardBoss = "gundrak__galdarah",
        summaryKey = "LFG_SUM_GUNDRAK",
        steps = {
            {
                mode = "ANY",
                count = 3,
                bosses = {
                    "gundrak__sladran",
                    "gundrak__drakkari_colossus",
                    "gundrak__moorabi",
                },
                noteKey = "LFG_STEP_GUNDRAK_ALTARS",
            },
            { mode = "FINAL", bosses = { "gundrak__galdarah" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "gundrak__eck_the_ferocious", noteKey = "LFG_OPT_HEROIC", heroicOnly = true },
        },
    },

    halls_of_stone = {
        rewardBoss = "halls_of_stone__sjonnir_the_ironshaper",
        summaryKey = "LFG_SUM_HOS",
        steps = {
            { mode = "SEQ", bosses = { "halls_of_stone__tribunal_of_ages" }, noteKey = "LFG_STEP_HOS_TRIBUNAL" },
            { mode = "FINAL", bosses = { "halls_of_stone__sjonnir_the_ironshaper" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "halls_of_stone__krystallus", noteKey = "LFG_OPT_SKIP" },
            { id = "halls_of_stone__maiden_of_grief", noteKey = "LFG_OPT_SKIP" },
        },
    },

    halls_of_lightning = {
        rewardBoss = "halls_of_lightning__loken",
        summaryKey = "LFG_SUM_HOL",
        steps = {
            { mode = "SEQ", bosses = { "halls_of_lightning__volkhan" }, noteKey = "LFG_STEP_DOOR_UNLOCK" },
            { mode = "SEQ", bosses = { "halls_of_lightning__ionar" }, noteKey = "LFG_STEP_DOOR_UNLOCK" },
            { mode = "FINAL", bosses = { "halls_of_lightning__loken" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "halls_of_lightning__general_bjarngrim", noteKey = "LFG_OPT_SKIP" },
        },
    },

    the_oculus = {
        rewardBoss = "the_oculus__ley_guardian_eregos",
        summaryKey = "LFG_SUM_OCULUS",
        steps = {
            { mode = "SEQ", bosses = { "the_oculus__drakos_the_interrogator" }, noteKey = "LFG_STEP_OCULUS_DRAKOS" },
            { mode = "SEQ", bosses = { "the_oculus__varos_cloudstrider" }, noteKey = "LFG_STEP_OCULUS_VAROS" },
            { mode = "SEQ", bosses = { "the_oculus__mage_lord_urom" }, noteKey = "LFG_STEP_OCULUS_UROM" },
            { mode = "FINAL", bosses = { "the_oculus__ley_guardian_eregos" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {},
    },

    culling_of_stratholme = {
        rewardBoss = "culling_of_stratholme__malganis",
        summaryKey = "LFG_SUM_COS",
        steps = {
            { mode = "SEQ", bosses = { "culling_of_stratholme__meathook" }, noteKey = "LFG_STEP_COS_W5" },
            { mode = "SEQ", bosses = { "culling_of_stratholme__salramm_the_fleshcrafter" }, noteKey = "LFG_STEP_COS_W10" },
            { mode = "SEQ", bosses = { "culling_of_stratholme__chrono_lord_epoch" }, noteKey = "LFG_STEP_COS_EPOCH" },
            { mode = "FINAL", bosses = { "culling_of_stratholme__malganis" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "culling_of_stratholme__infinite_corruptor", noteKey = "LFG_OPT_TIMED_DRAKE", heroicOnly = true },
        },
    },

    utgarde_pinnacle = {
        rewardBoss = "utgarde_pinnacle__king_ymiron",
        summaryKey = "LFG_SUM_UP",
        steps = {
            { mode = "SEQ", bosses = { "utgarde_pinnacle__skadi_the_ruthless" }, noteKey = "LFG_STEP_DOOR_UNLOCK" },
            { mode = "FINAL", bosses = { "utgarde_pinnacle__king_ymiron" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "utgarde_pinnacle__svala_sorrowgrave", noteKey = "LFG_OPT_SKIP" },
            { id = "utgarde_pinnacle__gortok_palehoof", noteKey = "LFG_OPT_SKIP" },
        },
    },

    trial_of_the_champion = {
        rewardBoss = "trial_of_the_champion__the_black_knight",
        summaryKey = "LFG_SUM_TOC5",
        steps = {
            { mode = "SEQ", bosses = { "trial_of_the_champion__grand_champions" }, noteKey = "LFG_STEP_TOC5_CHAMPIONS" },
            {
                mode = "EITHER",
                count = 1,
                bosses = {
                    "trial_of_the_champion__eadric_the_pure",
                    "trial_of_the_champion__argent_confessor_paletress",
                },
                noteKey = "LFG_STEP_TOC5_ARGENT",
            },
            { mode = "FINAL", bosses = { "trial_of_the_champion__the_black_knight" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {},
    },

    forge_of_souls = {
        rewardBoss = "forge_of_souls__devourer_of_souls",
        summaryKey = "LFG_SUM_FOS",
        steps = {
            { mode = "FINAL", bosses = { "forge_of_souls__devourer_of_souls" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {
            { id = "forge_of_souls__bronjahm", noteKey = "LFG_OPT_SKIP" },
        },
    },

    pit_of_saron = {
        rewardBoss = "pit_of_saron__scourgelord_tyrannus",
        summaryKey = "LFG_SUM_POS",
        steps = {
            {
                mode = "ANY",
                count = 2,
                bosses = { "pit_of_saron__forgemaster_garfrost", "pit_of_saron__krick_ick" },
                noteKey = "LFG_STEP_POS_GAUNTLET",
            },
            { mode = "FINAL", bosses = { "pit_of_saron__scourgelord_tyrannus" }, noteKey = "LFG_STEP_DIRECT_REWARD" },
        },
        optional = {},
    },

    halls_of_reflection = {
        rewardBoss = "halls_of_reflection__the_lich_king",
        summaryKey = "LFG_SUM_HOR",
        steps = {
            { mode = "SEQ", bosses = { "halls_of_reflection__falric" }, noteKey = "LFG_STEP_COS_W5" },
            { mode = "SEQ", bosses = { "halls_of_reflection__marwyn" }, noteKey = "LFG_STEP_HOR_MARWYN" },
            { mode = "FINAL", bosses = { "halls_of_reflection__the_lich_king" }, noteKey = "LFG_STEP_HOR_ESCAPE" },
        },
        optional = {},
    },
}

ns.Data.LfgRoutes = LfgRoutes

-------------------------------------------------------------------------------
-- Query Helpers (ns.LfgGuide) - Lazy Cached, Zero Per-Frame Allocations
-------------------------------------------------------------------------------
local LfgGuide = {}
ns.LfgGuide = LfgGuide

local bossIndexCache = {}

local function BuildBossIndex(inst)
    if not inst or not inst.id then
        return nil
    end
    local route = LfgRoutes[inst.id]
    if not route then
        return nil
    end
    local byBoss = {}
    local steps = route.steps or {}
    local totalSteps = #steps
    for sIdx, step in ipairs(steps) do
        local isFinal = (step.mode == "FINAL")
        local kind = isFinal and "FINAL" or "REQUIRED"
        for _, bid in ipairs(step.bosses or {}) do
            byBoss[bid] = {
                kind = kind,
                step = sIdx,
                totalSteps = totalSteps,
                mode = step.mode,
                count = step.count,
                noteKey = step.noteKey,
            }
        end
    end
    for _, opt in ipairs(route.optional or {}) do
        byBoss[opt.id] = {
            kind = "OPTIONAL",
            step = nil,
            totalSteps = totalSteps,
            mode = "OPTIONAL",
            noteKey = opt.noteKey,
            heroicOnly = opt.heroicOnly and true or false,
            rare = opt.rare and true or false,
        }
    end
    bossIndexCache[inst.id] = byBoss
    return byBoss
end

function LfgGuide:GetRoute(inst)
    if not inst or inst.isRaid or not inst.id then
        return nil
    end
    return LfgRoutes[inst.id]
end

function LfgGuide:FindBossObject(inst, bossID)
    if not (inst and inst.bosses and bossID) then
        return nil
    end
    for _, b in ipairs(inst.bosses) do
        if b.id == bossID then
            return b
        end
    end
    return nil
end

function LfgGuide:GetBossInfo(inst, boss)
    if not (inst and boss and inst.id and boss.id) or inst.isRaid then
        return nil
    end
    local byBoss = bossIndexCache[inst.id]
    if not byBoss then
        byBoss = BuildBossIndex(inst)
    end
    return byBoss and byBoss[boss.id] or nil
end

function LfgGuide:GetBossBadgeText(inst, boss)
    local info = self:GetBossInfo(inst, boss)
    if not info then
        return nil, nil
    end
    if info.kind == "FINAL" then
        return (ns.L and ns.L:T("LFG_BADGE_FINAL")) or "LFG", "FINAL"
    elseif info.kind == "REQUIRED" and info.step then
        return tostring(info.step), "REQUIRED"
    end
    return nil, "OPTIONAL"
end

function LfgGuide:ApplyBadgeVisual(badge, inst, boss)
    if not badge then
        return
    end
    local badgeText, badgeKind = self:GetBossBadgeText(inst, boss)
    if type(badgeText) == "string" and badgeText ~= "" then
        if badge.text then
            badge.text:SetText(badgeText)
        end
        if badgeKind == "FINAL" then
            badge:SetWidth(math.max(24, string.len(badgeText) * 7 + 8))
            if badge.border then badge.border:SetVertexColor(0.28, 0.92, 0.44, 0.98) end
            if badge.bg then badge.bg:SetVertexColor(0.06, 0.24, 0.10, 0.96) end
            if badge.text then badge.text:SetTextColor(1.0, 0.88, 0.30) end
        else
            badge:SetWidth(math.max(14, string.len(badgeText) * 7 + 7))
            if badge.border then badge.border:SetVertexColor(0.95, 0.72, 0.22, 0.96) end
            if badge.bg then badge.bg:SetVertexColor(0.20, 0.13, 0.04, 0.96) end
            if badge.text then badge.text:SetTextColor(1.0, 0.86, 0.38) end
        end
        badge:Show()
    else
        badge:Hide()
    end
end

function LfgGuide:GetBossRosterSubLabel(inst, boss, defeated, baseSubLabel)
    local info = self:GetBossInfo(inst, boss)
    if not info then
        return nil, nil
    end
    local loc = ns.L
    if info.kind == "FINAL" then
        local txt = defeated
            and ((loc and loc:T("LFG_ROSTER_FINAL_DONE")) or "Defeated (LFG Reward)")
            or ((loc and loc:T("LFG_ROSTER_FINAL", info.step or 1)) or string.format("Step %d: LFG Reward", info.step or 1))
        return txt, defeated and { 0.35, 0.92, 0.45 } or { 1.0, 0.84, 0.25 }
    elseif info.kind == "REQUIRED" then
        local stepTxt
        if info.mode == "ANY" then
            stepTxt = (loc and loc:T("LFG_ROSTER_STEP_ANY", info.step)) or string.format("Step %d - Any Order", info.step)
        elseif info.mode == "EITHER" then
            stepTxt = (loc and loc:T("LFG_ROSTER_STEP_RANDOM", info.step, info.count or 1)) or string.format("Step %d - %d Random", info.step, info.count or 1)
        else
            stepTxt = (loc and loc:T("LFG_ROSTER_STEP_REQ", info.step)) or string.format("Step %d - Required", info.step)
        end
        if defeated then
            local defText = (loc and loc:T("DEFEATED")) or "Defeated"
            return stepTxt .. " (" .. defText .. ")", { 0.35, 0.90, 0.45 }
        end
        return stepTxt, { 0.96, 0.72, 0.30 }
    end

    -- Optional boss
    local optTxt
    if info.heroicOnly then
        optTxt = (loc and loc:T("LFG_ROSTER_OPT_HEROIC")) or "Optional (Heroic)"
    elseif info.rare then
        optTxt = (loc and loc:T("LFG_ROSTER_OPT_RARE")) or "Optional (Rare)"
    else
        optTxt = (loc and loc:T("LFG_ROSTER_OPT")) or "Optional"
    end
    if defeated then
        local defText = (loc and loc:T("DEFEATED")) or "Defeated"
        return optTxt .. " (" .. defText .. ")", { 0.35, 0.85, 0.45 }
    end
    if baseSubLabel and baseSubLabel ~= "" then
        return optTxt, { 0.56, 0.54, 0.50 }
    end
    return optTxt, { 0.56, 0.54, 0.50 }
end

function LfgGuide:GetBossTooltipLine(inst, boss)
    local info = self:GetBossInfo(inst, boss)
    if not info then
        return nil, nil
    end
    local loc = ns.L
    if info.kind == "FINAL" then
        return (loc and loc:T("LFG_TT_FINAL", info.step or 1, info.totalSteps or 1))
            or string.format("LFG Order: Step %d/%d - Final Boss (LFG Reward)", info.step or 1, info.totalSteps or 1),
            { 1.0, 0.86, 0.25 }
    elseif info.kind == "REQUIRED" then
        local note = (loc and info.noteKey and loc:T(info.noteKey)) or ""
        local head = (loc and loc:T("LFG_TT_REQ", info.step or 1, info.totalSteps or 1))
            or string.format("LFG Order: Step %d/%d (Required)", info.step or 1, info.totalSteps or 1)
        if note ~= "" then
            return head .. " - " .. note, { 0.98, 0.74, 0.28 }
        end
        return head, { 0.98, 0.74, 0.28 }
    end
    local optHead = (loc and loc:T("LFG_TT_OPT")) or "LFG: Optional (can be skipped for reward)"
    local note = (loc and info.noteKey and loc:T(info.noteKey)) or ""
    if info.heroicOnly or info.rare then
        if note ~= "" then
            return optHead .. " - " .. note, { 0.72, 0.72, 0.70 }
        end
    end
    return optHead, { 0.72, 0.72, 0.70 }
end

function LfgGuide:IsStepDefeated(inst, step, difficulty)
    if not (inst and step) then
        return false, 0, 0
    end
    local bosses = step.bosses or {}
    local defeated = 0
    for _, bid in ipairs(bosses) do
        if ns.LockoutTracker and ns.LockoutTracker.IsBossDefeated and ns.LockoutTracker:IsBossDefeated(inst.id, bid, difficulty) then
            defeated = defeated + 1
        end
    end
    local needed
    if step.mode == "EITHER" then
        needed = math.min(#bosses, tonumber(step.count) or 1)
    elseif step.mode == "ANY" then
        needed = math.min(#bosses, tonumber(step.count) or #bosses)
    else
        needed = #bosses
    end
    return (needed > 0 and defeated >= needed), defeated, needed
end

function LfgGuide:GetStepsProgress(inst, difficulty)
    local route = self:GetRoute(inst)
    if not route then
        return 0, 0, false
    end
    local steps = route.steps or {}
    local doneSteps = 0
    local rewardDone = false
    for idx, step in ipairs(steps) do
        local isDone = self:IsStepDefeated(inst, step, difficulty)
        if isDone then
            doneSteps = doneSteps + 1
            if step.mode == "FINAL" or idx == #steps then
                rewardDone = true
            end
        end
    end
    return doneSteps, #steps, rewardDone
end

function LfgGuide:GetInstanceSummaryLine(inst)
    local route = self:GetRoute(inst)
    if not route then
        return nil
    end
    local loc = ns.L
    local rBoss = self:FindBossObject(inst, route.rewardBoss)
    local rName = (rBoss and ((loc and loc:BossName(rBoss)) or rBoss.name)) or ((loc and loc:T("UNKNOWN_BOSS")) or "Final Boss")
    local stepCount = #(route.steps or {})
    if stepCount <= 1 then
        return (loc and loc:T("LFG_CARD_DIRECT", rName)) or ("LFG Reward: " .. rName .. " (1 target)")
    end
    return (loc and loc:T("LFG_CARD_STEPS", rName, stepCount)) or string.format("LFG Reward: %s (%d steps)", rName, stepCount)
end
