local addonName, ns = ...
ns = ns or {}
ns.Locales = ns.Locales or {}

local L = {}
ns.L = L

local SUPPORTED = {
    auto = true,
    enUS = true,
    ruRU = true,
    esES = true,
}

local CLIENT_ALIAS = {
    ruRU = "ruRU",
    esES = "esES",
    esMX = "esES",
}

local BASE_UI = {
    ADDON_TITLE = "Dungeon Journal",
    ADVENTURE_GUIDE = "Adventure Guide",
    ADDON_TITLE_FULL = "Retail Journal 335",
    BIND_HEADER = "Retail Journal 335",
    BIND_TOGGLE = "Toggle Adventure Guide",
    HOME = "Home",
    ALL = "All",
    DUNGEONS = "Dungeons",
    RAIDS = "Raids",
    NORMAL = "Normal",
    HEROIC = "Heroic",
    NORMAL_SHORT = "N",
    HEROIC_SHORT = "H",
    PLAYER_SIZE_LONG = "%d-Player",
    PLAYER_SIZE_SHORT = "%dP",
    RAID_10N = "10-Player Normal",
    RAID_25N = "25-Player Normal",
    RAID_10H = "10-Player Heroic",
    RAID_25H = "25-Player Heroic",
    RAID_10N_SHORT = "10N",
    RAID_25N_SHORT = "25N",
    RAID_10H_SHORT = "10H",
    RAID_25H_SHORT = "25H",
    RAID_TAG = "Raid",
    RAID_TAG_ALL = "10/25N/H Raid",
    RAID_TAG_TWO = "%s/%s Raid",
    RAID_TAG_SIZE = "%dP Raid",
    CURRENT_INSTANCE = "Current Instance",
    INSTANCE_SINGULAR = "Instance",
    INSTANCE_PLURAL = "Instances",
    INSTANCE_COUNT = "(%d %s)",
    UNKNOWN_DUNGEON = "Unknown Dungeon",
    UNKNOWN_INSTANCE = "Unknown Instance",
    UNKNOWN_BOSS = "Unknown Boss",
    LEVEL_SINGLE = "Level %d",
    LEVEL_PLUS = "Level %d+",
    LEVEL_RANGE = "Levels %d - %d",
    BACK = "< Back",
    BOSSES = "Bosses",
    DUNGEON_MAP = "Dungeon Map",
    WORLD_MAP = "World Map",
    ZONE_MAP = "Zone Map",
    ALL_LOOT = "All Loot",
    ALL_DUNGEON_LOOT = "All Dungeon Loot",
    ALL_RAID_LOOT = "All Raid Loot",
    FULL_DROP_TABLE = "Full drop table",
    FLOOR_N = "Floor %d",
    FLOOR_SHORT_N = "F%d",
    DEFEATED = "Defeated",
    DEFEATED_RATIO = "%d/%d Defeated",
    MECHANICS_LABEL = "Mechanics:",
    LOOT = "Loot",
    LOOT_COUNT = "Loot (%d)",
    ABILITIES = "Abilities",
    ABILITIES_COUNT = "Abilities (%d)",
    ROLE_ALL = "All",
    ROLE_TANK = "Tank",
    ROLE_HEALER = "Healer",
    ROLE_DAMAGE = "Damage",
    ALL_ROLES = "All Roles",
    ROLE_FILTER_TT = "Role Filter: %s",
    ROLE_FILTER_ALL_DESC = "Show entries for all roles.",
    ROLE_FILTER_ONE_DESC = "Filter to %s role entries.",
    ALL_CLASSES = "All Classes",
    ALL_SLOTS = "All Slots",
    CLASS_ALL_SPECS = "%s (All Specs)",
    CLASS_ALL_SHORT = "%s (All)",
    MY_SPEC_OPT = "My Spec: %s (%s)",
    MY_SPEC_SHORT = "My: %s (%s)",
    SPEC_FALLBACK = "Spec",
    SPEC_N = "Spec %d",
    LOWER_ARMOR = "Lower Armor",
    LOWER_ARMOR_TT_TITLE = "Include Lower Armor Tiers",
    LOWER_ARMOR_TT_DESC = "Include equippable lower armor classes (for example, Cloth/Leather/Mail spell gear for Plate and Mail healers or casters).",
    RESET = "Reset",
    ILVL_FMT = "iLvl %d",
    ITEM_LEVEL_FMT = "Item Level %d",
    ITEM_ID_FMT = "Item ID: %d",
    ITEM_FALLBACK = "Item #%d",
    ROLES_LINE = "Roles: %s",
    ITEM_LOADING = "Loading full item details from server...",
    ITEM_FETCH_LINK = "Fetching item link from server; Shift-Click again in a moment.",
    ITEM_FETCH_MODEL = "Fetching item model from server; Ctrl-Click again in a moment.",
    NO_LOOT_MATCH = "No loot items match your current filters.",
    ITEMS_ZERO = "0 items",
    SHOWING_ITEMS = "Showing %d of %d items",
    SELECT_BOSS_AB = "Select a boss from the roster to view encounter mechanics.",
    NO_AB_DETAILS = "Overview encounter details not available for this boss.",
    NO_AB_MATCH = "No boss abilities match the selected role filter.",
    MECH_ZERO = "0 Mechanics",
    MECH_COUNT = "%d Mechanics",
    MECH_COUNT_ONE = "%d Mechanic",
    MECH_OF = "%d of %d Mechanics",
    BOSS_MECHANIC = "Boss Mechanic",
    ENCOUNTER_GUIDE = "Encounter Guide:",
    ROLE_FOCUS = "Role Focus: %s",
    PHASE_FMT = "Phase %s",
    ABILITY_FALLBACK = "Ability",
    UNKNOWN_ABILITY = "Unknown Ability",
    SPELL_FALLBACK = "Spell #%d",
    SEARCH_PLACEHOLDER = "Search instances, bosses, loot...",
    SEARCH_NO_MATCH = "No matches found for \"%s\"",
    SEARCH_TAG_ITEM = "Item",
    SEARCH_TAG_BOSS = "Boss",
    SEARCH_TAG_RAID = "Raid",
    SEARCH_TAG_DUNGEON = "Dungeon",
    SEARCH_SUB_BOSS = "Boss - %s",
    SEARCH_SHOWING = "Showing %d of %d matches",
    SEARCH_ONE = "1 match",
    SEARCH_MANY = "%d matches",
    SHOW_ON_WORLD_MAP = "Show on World Map",
    MAP_HEADER_DEFAULT = "Adventure Guide Map",
    MAP_EMPTY = "Select a dungeon to view its map.",
    BOSS_ICONS = "Boss icons:",
    BOSSES_DEFEATED_FMT = "Bosses Defeated: %d / %d",
    SRC_NATIVE_WOTLK = "Source: Native WotLK WorldMap",
    SRC_WDM_PATCH = "Source: WDM Map Patch",
    SRC_BLIZZ_PARCHMENT = "Source: Blizzard Parchment Layout",
    SRC_PARCHMENT = "Source: Parchment Map",
    STATUS_DEFEATED = "Status: Defeated",
    STATUS_AVAILABLE = "Status: Available",
    CLICK_VIEW_GUIDE = "Click to view loot & encounter guide",
    NEAR_BOSS = "Near %s",
    SUBZONE_FMT = "Subzone: %s",
    INSTANCE_ENTRANCE = "Instance Entrance",
    YOUR_LOCATION = "Your Location",
    HUB_HEADER_DEFAULT = "Select Dungeon / Wing",
    HUB_HEADER_COUNT = "Select Instance (%d)",
    MAP_BTN = "Map",
    HUB_RAID_PREFIX = "[Raid] ",
    RAID_ENTRANCE = "Raid Entrance",
    DUNGEON_ENTRANCE = "Dungeon Entrance",
    RAID_INSTANCE = "Raid Instance",
    CLICK_OPEN_GUIDE = "Click to open Adventure Guide",
    INSTANCE_HUB_COUNT = "Instance Hub (%d Entrances)",
    CLICK_SELECT_INST = "Click to select instance",
    MM_LEFT = "Left-Click: Toggle Adventure Guide",
    MM_RIGHT = "Right-Click: Open Current Dungeon",
    MM_DRAG = "Drag: Move Minimap Button",
    CHAT_PREFIX = "|cffd9b44a[Adventure Guide]|r ",
    CMD_HEADER = "Commands: /ej | /journal | /rj | /retailjournal",
    CMD_TOGGLE = "  /rj              - Toggle Adventure Guide",
    CMD_SEARCH = "  /rj search <txt> - Search bosses, dungeons, or items",
    CMD_MINIMAP = "  /rj minimap      - Toggle minimap button",
    CMD_RESET = "  /rj reset        - Reset window & minimap positions",
    CMD_JUMP = "  /rj <name>       - Jump to matching dungeon",
    MINIMAP_HIDDEN = "Minimap button hidden. Run /rj minimap to restore.",
    MINIMAP_SHOWN = "Minimap button shown.",
    POS_RESET = "Positions reset to defaults.",
    OVERVIEW_WITH_TITLE = "%s (%s) encountered in %s. Click role-badged filters below to inspect role-appropriate loot and encounter abilities.",
    OVERVIEW_NO_TITLE = "%s encountered in %s. Click role-badged filters below to inspect role-appropriate loot and encounter abilities.",
    AB_CAST_BY = "%s cast by %s during the encounter.",
    FB_HEAVY_ASSAULT_NAME = "Heavy Assault",
    FB_HEAVY_ASSAULT_DESC = "%s delivers heavy physical blows to the primary tank target; face away from the party and maintain active mitigation.",
    FB_DARK_SURGE_NAME = "Dark Surge",
    FB_DARK_SURGE_DESC = "Periodically inflicts party-wide spell damage; healers should stabilize affected allies and dispel harmful effects.",
    FB_ENCOUNTER_FOCUS_NAME = "Encounter Focus",
    FB_ENCOUNTER_FOCUS_DESC = "Interrupt key casts, defeat summoned adds rapidly, and avoid ground hazards during %s's encounter.",
    LANG_AUTO = "Auto",
    LANG_AUTO_FULL = "Auto (%s)",
    LANG_ENUS = "English",
    LANG_RURU = "Русский",
    LANG_ESES = "Español",
    LANG_TT_TITLE = "Language",
    LANG_TT_DESC = "Switch interface and journal language immediately.",
    LFG_BADGE_FINAL = "LFG",
    LFG_ROSTER_BTN_TITLE = "LFG Reward Order",
    LFG_ROSTER_BTN_SUB_FMT = "%d/%d steps to reward",
    LFG_ROSTER_FINAL = "Step %d: LFG Reward",
    LFG_ROSTER_FINAL_DONE = "Defeated (LFG Reward)",
    LFG_ROSTER_STEP_REQ = "Step %d - Required",
    LFG_ROSTER_STEP_ANY = "Step %d - Any Order",
    LFG_ROSTER_STEP_RANDOM = "Step %d - %d Random",
    LFG_ROSTER_OPT = "Optional",
    LFG_ROSTER_OPT_HEROIC = "Optional (Heroic)",
    LFG_ROSTER_OPT_RARE = "Optional (Rare)",
    LFG_TT_FINAL = "LFG Order: Step %d/%d - Final Boss (LFG Reward)",
    LFG_TT_REQ = "LFG Order: Step %d/%d (Required)",
    LFG_TT_OPT = "LFG: Optional (can be skipped for reward)",
    LFG_CARD_DIRECT = "LFG Reward: %s (1 target)",
    LFG_CARD_STEPS = "LFG Reward: %s (%d steps)",
    LFG_PANEL_HEADER = "LFG Completion Order (Reward Path)",
    LFG_PANEL_SUB_FMT = "Steps Completed: %d / %d  |  Click any boss below to view loot & abilities",
    LFG_STEP_TAG_SEQ = "Step %d - Required",
    LFG_STEP_TAG_ANY = "Step %d - Kill All (%d/%d in any order)",
    LFG_STEP_TAG_EITHER = "Step %d - Random Encounter (%d/%d)",
    LFG_STEP_TAG_FINAL = "Step %d - FINAL BOSS (LFG Reward)",
    LFG_OPT_SECTION = "Optional Bosses (Can Be Skipped for LFG Reward)",
    LFG_NO_OPTIONAL = "No optional bosses - every encounter follows the required LFG sequence.",
    LFG_REWARD_COMPLETE = "LFG Reward Target Defeated",
    LFG_STEP_DIRECT_REWARD = "Final LFG encounter - defeat this boss to claim the Dungeon Finder reward.",
    LFG_OPT_SKIP = "Optional boss - not required to unlock or complete the LFG reward.",
    LFG_OPT_HEROIC = "Heroic-only optional boss - can be skipped when aiming only for the LFG reward.",
    LFG_OPT_HEROIC_SUMMON = "Optional Heroic summoned boss (quest/key) - not required for LFG completion.",
    LFG_OPT_RARE = "Optional rare spawn - not required for LFG completion.",
    LFG_OPT_QUEST_EVENT = "Optional summoned/quest boss - not required for the LFG reward.",
    LFG_OPT_SHIP_GUARD = "Guards the ship ramp before Edwin VanCleef (skippable only with stealth/aggro resets).",
    LFG_OPT_GNOMER_KEY = "Optional boss near the Workshop Key backdoor shortcut.",
    LFG_OPT_BRD_KEY = "Optional boss (drops Ironfel for the Shadowforge Key quest).",
    LFG_OPT_UBRS_GYTH = "Mounts/spawns during the Warchief Rend Blackhand stadium encounter.",
    LFG_OPT_DME_PUSILLIN = "Optional chase event (drops Crescent Key for Dire Maul shortcuts).",
    LFG_OPT_DMN_TRIBUTE = "Spare all Dire Maul guards & Cho'Rush to unlock the Gordok Tribute chest after King Gordok.",
    LFG_OPT_ANZU = "Heroic-only optional boss summoned by a Druid (drops Reins of the Raven Lord).",
    LFG_OPT_MECH_KEY = "Optional boss dropping one half of the Cache of the Legion key.",
    LFG_OPT_TIMED_DRAKE = "Heroic 25-minute timed bonus boss (drops Reins of the Bronze Drake); optional for LFG reward.",
    LFG_SUM_DIRECT = "No boss gates block the final encounter - rush straight to the LFG reward boss or clear optional bosses for loot.",
    LFG_SUM_SINGLE_BOSS = "Single-boss LFG wing - defeat the final boss inside the chamber to complete.",
    LFG_SUM_RFC = "Take the right fork down to Taragaman the Hungerer - killing him alone awards the LFG reward.",
    LFG_STEP_RFC_FINAL = "Located in the right lava cavern - defeating Taragaman completes Ragefire Chasm LFG.",
    LFG_SUM_WC = "Kill all 4 Druids of the Fang (any order), escort the Disciple of Naralex at entrance, then defeat Mutanus.",
    LFG_STEP_WC_FANGLORDS = "Defeat all 4 Fanglords in any order, then speak with Disciple of Naralex near the entrance to start the awakening escort.",
    LFG_STEP_WC_MUTANUS = "Spawns at the end of the Naralex escort in the final cavern - grants the LFG reward.",
    LFG_SUM_VC = "Linear progression: Rhahk'Zor -> Sneed -> Gilnid unlock the doors -> cannon -> ship bosses -> Edwin VanCleef.",
    LFG_STEP_VC_RHAHK = "Defeating Rhahk'Zor unlocks the heavy door into the Goblin Foundry.",
    LFG_STEP_VC_SNEED = "Opens the door out of the Mast Room into the Foundry lower floor.",
    LFG_STEP_VC_GILNID = "Opens the Ironclad Cove door - loot Defias Gunpowder to fire the cannon.",
    LFG_STEP_VC_VANCLEEF = "At the top of the Juggernaut ship cabin (pass Mr. Smite & Greenskin on deck).",
    LFG_SUM_SFK = "Rethilgore unlocks the Courtyard -> Fenrus unlocks upper ramparts -> Wolf Master Nandos opens Arugal's sanctum.",
    LFG_STEP_SFK_RETHILGORE = "Speak with Deathstalker Adamant / Sorcerer Ashcrombe inside the cell to unlock the Courtyard door.",
    LFG_STEP_SFK_FENRUS = "Clear the spawned Arugal's Voidwalkers after Fenrus to unlock the stairwell toward Nandos.",
    LFG_STEP_SFK_NANDOS = "Opens the door to Archmage Arugal's sanctum tower.",
    LFG_SUM_BFD = "Head down to Twilight Lord Kelris and light all 4 Moonshine Braziers to open Aku'mai's submerged gate.",
    LFG_STEP_BFD_KELRIS = "After defeating Kelris, click all 4 wall braziers around his chamber to open Aku'mai's underwater gate.",
    LFG_SUM_STOCKADE = "Head straight down the central wing to Bazil Thredd - the side-wing bosses can all be skipped.",
    LFG_STEP_STOCKADE_FINAL = "Located in the rear center wing - Bazil Thredd alone completes The Stockade LFG.",
    LFG_SUM_GNOMEREGAN = "Follow the outer tunnels to Tinkers' Court and defeat Mekgineer Thermaplugg (Workshop Key opens backdoor shortcut).",
    LFG_SUM_SM_GY = "Head straight through the graveyard crypts to Bloodmage Thalnos (rare spawns can be skipped).",
    LFG_SUM_SM_CATH = "Clear the Cathedral courtyard, pull Scarlet Commander Mograine in the chapel, then defeat Whitemane.",
    LFG_STEP_SM_MOGRAINE = "Engaging and defeating Mograine triggers High Inquisitor Whitemane to join the fight.",
    LFG_SUM_ULDAMAN = "Head to the Map Chamber & Vault of Archaedas - activate Altar of the Keepers to spawn Archaedas.",
    LFG_STEP_ULDAMAN_FINAL = "Click the Altar of the Keepers inside the vault to awaken Archaedas for LFG completion.",
    LFG_SUM_ZF = "Free the prisoners above the Pyramid, defeat the wave bosses (Nekrum & Sezz'ziz), blast open Ukorz's gate, then kill Ukorz.",
    LFG_STEP_ZF_PYRAMID = "Defeat Sandfury Executioner for cage keys, survive the Pyramid wave & both bosses, then talk to Weegli Blastfuse to blow open Ukorz's door.",
    LFG_SUM_MARA_PURPLE = "Follow the Wicked Grotto (Purple Crystals) side directly to Lord Vyletongue.",
    LFG_SUM_MARA_ORANGE = "Follow Foulspore Cavern (Orange Crystals) past Noxxion to Razorlash.",
    LFG_SUM_ST = "Kill all 6 Atal'ai Troll Defenders on the balcony -> Jammal'an the Prophet -> Shade of Eranikus.",
    LFG_STEP_ST_JAMMALAN = "First kill the 6 Atal'ai Defenders around the upper ring to drop Jammal'an's green barrier; killing Jammal'an removes Eranikus's ward.",
    LFG_SUM_BRD_PRISON = "Short LFG wing: head to the Detention Block cell row and defeat High Interrogator Gerstahn for instant LFG reward.",
    LFG_STEP_BRD_PRISON_FINAL = "BRD Prison ends right here - defeating Gerstahn completes this LFG wing without clearing Upper City.",
    LFG_SUM_BRD_UPPER = "Cross East Garrison / Grim Guzzler -> West Garrison -> The Seven -> light 2 Lyceum braziers -> Magmus -> Emperor.",
    LFG_STEP_BRD_SEVEN = "Defeat The Seven in Summoner's Tomb to unlock the gate leading into The Lyceum.",
    LFG_STEP_BRD_MAGMUS = "Loot Shadowforge Torches from Flame Keepers in The Lyceum, light both braziers to open Magmus's hall, then defeat Magmus.",
    LFG_SUM_UBRS = "Linear wing: Pyroguard Emberseer -> Warchief Rend Blackhand (Stadium) -> General Drakkisath.",
    LFG_STEP_UBRS_EMBERSEER = "Clear channelers and defeat Emberseer to open the exit door to the Rookery & Stadium.",
    LFG_STEP_UBRS_REND = "Defeat the Stadium waves, Gyth, and Rend to open the exit gate toward General Drakkisath.",
    LFG_SUM_DME = "Descend through the Warpwood Quarter courtyard directly to Alzzin the Wildshaper's shrine.",
    LFG_SUM_DMW = "Destroy all 5 Mana Pylons around Immol'thar's prison -> kill Immol'thar -> defeat Prince Tortheldrin.",
    LFG_STEP_DMW_IMMOLTHAR = "Clear the elementals around all 5 Arcane Pylons to shatter Immol'thar's shield; killing Immol'thar unlocks Tortheldrin.",
    LFG_SUM_DMN = "Rush to King Gordok for LFG reward; spare the guards & Cho'Rush to also earn the Gordok Tribute chest.",
    LFG_STEP_DMN_GORDOK = "Defeat King Gordok to complete LFG (sparing the guards beforehand awards Tribute chest loot).",
    LFG_SUM_SCHOLO = "Kill Rattlegore for the Viewing Room Key -> clear all 6 study rooms around Gandling -> Darkmaster Gandling.",
    LFG_STEP_SCHOLO_RATTLE = "Loot Viewing Room Key from Rattlegore to unlock the lower Headmaster's Study wing.",
    LFG_STEP_SCHOLO_ROOMS = "Defeat all 6 instructors inside the outer study rooms around the hall to unlock and spawn Darkmaster Gandling.",
    LFG_SUM_STRAT_MAIN = "Head via the Main Gate into Scarlet Bastion and defeat Balnazzar (Dathrohan).",
    LFG_SUM_STRAT_SERV = "Clear all 3 Ziggurats (boss + acolytes) -> Ramstein the Gorger -> Baron Rivendare.",
    LFG_STEP_STRAT_ZIGGURATS = "Kill all 3 Ziggurat bosses and clear the 5 acolytes inside each Ziggurat to open the Slaughterhouse Gate.",
    LFG_STEP_STRAT_RAMSTEIN = "Clear the Abominations, defeat Ramstein and the undead wave to open Baron Rivendare's doors.",
    LFG_SUM_RAMPS = "Head straight up the central ramparts to Vazruden & Nazan - Gargolmar and Omor guard side bridges and are optional.",
    LFG_STEP_RAMPS_FINAL = "Clear the heralds/Nazan and defeat Vazruden the Herald on the center parapet.",
    LFG_SUM_BF = "Pull the lever before Broggok to defeat his 4 orc waves -> door opens to Keli'dan the Breaker.",
    LFG_STEP_BF_BROGGOK = "Pull the Prison Lever, defeat 4 caged fel orc waves, then kill Broggok to open the corridor gate.",
    LFG_SUM_SHH = "Grand Warlock Nethekurse unlocks the gauntlet hall -> follow straight to Warchief Kargath Bladefist.",
    LFG_SUM_SV = "Kill both Hydromancer Thespia & Mekgineer Steamrigger (any order) and click their Access Panels -> Warlord Kalithresh.",
    LFG_STEP_SV_PANELS = "Click the Main Chamber Access Panel behind both bosses to open the vault door to Warlord Kalithresh.",
    LFG_SUM_MT = "Head through the halls straight to Nexus-Prince Shaffar (Yor is Heroic-only summoned bonus).",
    LFG_SUM_AC = "Cross Bridge of Souls directly to Exarch Maladaar (Avatar of the Martyred is Heroic-only summoned bonus).",
    LFG_SUM_SETH = "Clear through to Talon King Ikiss (Anzu is Heroic-only optional summon by a Druid).",
    LFG_SUM_SLAB = "Strict door chain: Blackheart -> Grandmaster Vorpil -> Murmur (Ambassador Hellmaw can be bypassed).",
    LFG_SUM_ESCORT_3 = "Linear Caverns of Time Thrall escort: Lieutenant Drake -> Captain Skarloc -> Epoch Hunter.",
    LFG_STEP_OHF_DRAKE = "Plant incendiary bombs in 5 barracks barrels in Old Hillsbrad, then defeat Lieutenant Drake.",
    LFG_STEP_OHF_SKARLOC = "Speak to Thrall in Durnholde basement & escort him past the gate ambush against Captain Skarloc.",
    LFG_SUM_BM = "18 Time Rift portals protecting Medivh: Portal 6 (Deja) -> Portal 12 (Temporus) -> Portal 18 (Aeonus).",
    LFG_STEP_BM_6 = "Spawns at Time Rift Portal #6.",
    LFG_STEP_BM_12 = "Spawns at Time Rift Portal #12.",
    LFG_STEP_BM_18 = "Spawns at Time Rift Portal #18 - keep Medivh alive until Aeonus falls.",
    LFG_SUM_MECH = "Ascend the elevator -> clear the bridge past Nethermancer Sepethrea -> Pathaleon the Calculator.",
    LFG_SUM_ARCA = "Kill both Dalliah & Soccothrates (any order) to open Warden Mellichar's hall -> waves -> Harbinger Skyriss.",
    LFG_STEP_ARCA_WARD = "Defeat both Dalliah and Soccothrates to unlock the warded door to Warden Mellichar.",
    LFG_STEP_ARCA_SKYRISS = "Speak with Warden Mellichar to release stasis waves, then defeat Harbinger Skyriss.",
    LFG_SUM_LINEAR_4 = "Strict 4-boss linear sequence: Selin -> Vexallus -> Priestess Delrissa -> Kael'thas Sunstrider.",
    LFG_SUM_NEXUS = "Kill Telestra, Anomalus & Ormorok (any order) and click their 3 Containment Spheres -> Keristrasza (Stoutbeard is optional).",
    LFG_STEP_NEXUS_ORBS = "Defeat all 3 stasis bosses in any order and activate each containment sphere behind them to free Keristrasza.",
    LFG_SUM_AN = "Krik'thir opens the web gate -> pass/clear Hadronox -> drop into the lower pit to defeat Anub'arak.",
    LFG_SUM_OK = "Activate the 2 Ancient Spheres to fight Prince Taldaram -> head down to Herald Volazj (Nadox, Jedoga & Amanitar can be skipped).",
    LFG_STEP_OK_TALDARAM = "Click both Ancient Spheres on the side terraces to drop Taldaram's barrier and open the path downward.",
    LFG_SUM_DTK = "Cross Novos's ritual hall -> climb to The Prophet Tharon'ja (Trollgore & King Dred are optional).",
    LFG_STEP_DTK_NOVOS = "Clear the summoning waves until Novos drops the crystal shield, then defeat Novos to unlock the courtyard.",
    LFG_SUM_VH = "Survive 18 prison waves: 2 random bosses at Waves 6 & 12, followed by Cyanigosa at Wave 18.",
    LFG_STEP_VH_PRISONERS = "Two bosses from this pool spawn at random during Waves 6 and 12 (defeat both to reach Wave 18).",
    LFG_STEP_VH_CYANIGOSA = "Spawns inside Violet Hold at Wave 18 - defeating Cyanigosa grants LFG reward.",
    LFG_SUM_GUNDRAK = "Kill Slad'ran, Colossus & Moorabi (any order) + click all 3 Altars -> bridge unlocks to Gal'darah (Eck is Heroic optional).",
    LFG_STEP_GUNDRAK_ALTARS = "Defeat all 3 bosses and click the Drakkari Altar behind each to extend the central bridge.",
    LFG_SUM_HOS = "Fast RDF route: skip Krystallus & Maiden -> talk to Brann for Tribunal of Ages -> Sjonnir the Ironshaper.",
    LFG_STEP_HOS_TRIBUNAL = "Speak with Brann Bronzebeard to start and survive the Tribunal of Ages wave event; unlocks Sjonnir's door.",
    LFG_SUM_HOL = "Fast RDF route: skip General Bjarngrim -> Volkhan (door) -> Ionar (door) -> Loken.",
    LFG_SUM_OCULUS = "Strict 4-step drake progression: Drakos -> Varos -> Urom -> Ley-Guardian Eregos.",
    LFG_STEP_OCULUS_DRAKOS = "Defeat Drakos to unlock Emerald, Ruby & Amber Drakes from the rescue NPCs.",
    LFG_STEP_OCULUS_VAROS = "Slay 10 Azure Ring Guardians on flying drakes, defeat Varos to unlock the upper ring.",
    LFG_STEP_OCULUS_UROM = "Defeat Urom across the platforms to unlock the top spire for Eregos.",
    LFG_SUM_COS = "Speak with Chromie/Arthas at start -> Meathook (W5) -> Salramm (W10) -> Epoch -> Mal'Ganis (Corruptor is Heroic timed bonus).",
    LFG_STEP_COS_W5 = "Spawns at Scourge Wave 5.",
    LFG_STEP_COS_W10 = "Spawns at Scourge Wave 10.",
    LFG_STEP_COS_EPOCH = "Follow Arthas through the Town Hall to defeat Chrono-Lord Epoch.",
    LFG_SUM_UP = "Fast RDF route: skip Svala Sorrowgrave & Gortok Palehoof -> defeat Skadi (opens gate) -> King Ymiron.",
    LFG_SUM_TOC5 = "3-stage Arena gauntlet: Grand Champions -> Random Argent Champion (Eadric or Paletress) -> The Black Knight.",
    LFG_STEP_TOC5_CHAMPIONS = "Mount tournament warhorses, defeat the opposing faction Champions.",
    LFG_STEP_TOC5_ARGENT = "One of Eadric the Pure or Argent Confessor Paletress appears at random for Stage 2.",
    LFG_SUM_FOS = "Linear path across the Forge bridge to Devourer of Souls (no locked boss doors block Bronjahm).",
    LFG_SUM_POS = "Defeat both Forgemaster Garfrost & Krick & Ick (any order) -> clear Frost tunnel gauntlet -> Scourgelord Tyrannus.",
    LFG_STEP_POS_GAUNTLET = "Both bosses must be slain before Scourgelord Tyrannus opens the tunnel gauntlet to the exit.",
    LFG_SUM_HOR = "Defend the alcoves: Falric (Wave 5) -> Marwyn (Wave 10) -> Escape from The Lich King.",
    LFG_STEP_HOR_MARWYN = "Spawns at Wave 10; opens the door to the Frostmourne escape corridor.",
    LFG_STEP_HOR_ESCAPE = "Lead Jaina/Sylvanas through the 4 ice wall phases until the gunship arrives to finish LFG.",
    LFG_STEP_DOOR_UNLOCK = "Defeating this boss unlocks the door leading to the next encounter.",
}

local BASE_CLASSES = {
    WARRIOR     = "Warrior",
    PALADIN     = "Paladin",
    HUNTER      = "Hunter",
    ROGUE       = "Rogue",
    PRIEST      = "Priest",
    DEATHKNIGHT = "Death Knight",
    SHAMAN      = "Shaman",
    MAGE        = "Mage",
    WARLOCK     = "Warlock",
    DRUID       = "Druid",
}

local BASE_EQUIPLOCS = {
    INVTYPE_HEAD = "Head",
    INVTYPE_NECK = "Neck",
    INVTYPE_SHOULDER = "Shoulder",
    INVTYPE_BODY = "Shirt",
    INVTYPE_CHEST = "Chest",
    INVTYPE_ROBE = "Chest",
    INVTYPE_WAIST = "Waist",
    INVTYPE_LEGS = "Legs",
    INVTYPE_FEET = "Feet",
    INVTYPE_WRIST = "Wrist",
    INVTYPE_HAND = "Hands",
    INVTYPE_FINGER = "Finger",
    INVTYPE_TRINKET = "Trinket",
    INVTYPE_CLOAK = "Back",
    INVTYPE_WEAPON = "One-Hand",
    INVTYPE_SHIELD = "Off Hand",
    INVTYPE_2HWEAPON = "Two-Hand",
    INVTYPE_WEAPONMAINHAND = "Main Hand",
    INVTYPE_WEAPONOFFHAND = "Off Hand",
    INVTYPE_HOLDABLE = "Held In Off-hand",
    INVTYPE_RANGED = "Ranged",
    INVTYPE_RANGEDRIGHT = "Ranged",
    INVTYPE_THROWN = "Thrown",
    INVTYPE_RELIC = "Relic",
    INVTYPE_TABARD = "Tabard",
    INVTYPE_BAG = "Bag",
    INVTYPE_AMMO = "Ammo",
    INVTYPE_NON_EQUIP = "Non-equippable",
}

local reverseSubClassMap = nil

-------------------------------------------------------------------------------
-- UTF-8 Helpers (Lua 5.1 / WoW 3.3.5a safe)
-------------------------------------------------------------------------------
function L.Utf8Len(str)
    if type(str) ~= "string" then
        return 0
    end
    local count = 0
    local i = 1
    local n = string.len(str)
    while i <= n do
        local b = string.byte(str, i)
        if b < 128 or b >= 192 then
            count = count + 1
        end
        i = i + 1
    end
    return count
end

function L.Utf8Sub(str, startChar, endChar)
    if type(str) ~= "string" or str == "" then
        return ""
    end
    startChar = startChar or 1
    local len = string.len(str)
    local charIdx = 0
    local byteStart = len + 1
    local byteEnd = len
    local i = 1
    while i <= len do
        local b = string.byte(str, i)
        if b < 128 or b >= 192 then
            charIdx = charIdx + 1
            if charIdx == startChar then
                byteStart = i
            end
            if endChar and charIdx == (endChar + 1) then
                byteEnd = i - 1
                break
            end
        end
        i = i + 1
    end
    if byteStart > byteEnd then
        return ""
    end
    return string.sub(str, byteStart, byteEnd)
end

function L.Utf8Lower(str)
    if type(str) ~= "string" or str == "" then
        return ""
    end
    local len = string.len(str)
    local out = {}
    local i = 1
    while i <= len do
        local b = string.byte(str, i)
        if b >= 65 and b <= 90 then
            -- ASCII A-Z -> a-z
            table.insert(out, string.char(b + 32))
            i = i + 1
        elseif b == 208 and i < len then
            local b2 = string.byte(str, i + 1)
            if b2 >= 144 and b2 <= 159 then
                -- Cyrillic А..П -> а..п
                table.insert(out, string.char(208, b2 + 32))
                i = i + 2
            elseif b2 >= 160 and b2 <= 175 then
                -- Cyrillic Р..Я -> р..я (starts with leading byte 209)
                table.insert(out, string.char(209, b2 - 32))
                i = i + 2
            elseif b2 == 129 then
                -- Cyrillic Ё -> ё
                table.insert(out, string.char(209, 145))
                i = i + 2
            else
                table.insert(out, string.char(b, b2))
                i = i + 2
            end
        elseif b == 195 and i < len then
            local b2 = string.byte(str, i + 1)
            if (b2 >= 128 and b2 <= 150) or (b2 >= 152 and b2 <= 158) then
                -- Latin-1 Supplement uppercase (Á, É, Í, Ñ, Ó, Ú, Ü, etc.)
                table.insert(out, string.char(195, b2 + 32))
            else
                table.insert(out, string.char(b, b2))
            end
            i = i + 2
        else
            table.insert(out, string.char(b))
            i = i + 1
        end
    end
    return table.concat(out)
end

-------------------------------------------------------------------------------
-- Locale Resolution & Live Switching
-------------------------------------------------------------------------------
function L:GetClientLocale()
    local raw = (type(GetLocale) == "function" and GetLocale()) or "enUS"
    return CLIENT_ALIAS[raw] or "enUS"
end

function L:GetPreferredLocale()
    if type(RetailJournal335DB) == "table" and type(RetailJournal335DB.locale) == "string" then
        local pref = RetailJournal335DB.locale
        if pref == "Auto" then pref = "auto" end
        if pref == "esMX" then pref = "esES" end
        if SUPPORTED[pref] then
            return pref
        end
    end
    return "auto"
end

function L:GetActiveLocale()
    local pref = self:GetPreferredLocale()
    if pref ~= "auto" and (pref == "enUS" or ns.Locales[pref]) then
        return pref
    end
    return self:GetClientLocale()
end

function L:GetLocaleTable(loc)
    local target = loc or self:GetActiveLocale()
    if target == "esMX" then target = "esES" end
    return ns.Locales and ns.Locales[target]
end

function L:GetLocaleNativeName(loc)
    if loc == "ruRU" then
        return "Русский"
    elseif loc == "esES" or loc == "esMX" then
        return "Español"
    elseif loc == "enUS" then
        return "English"
    end
    return "Auto"
end

function L:GetLocaleDropdownLabel(pref)
    pref = pref or self:GetPreferredLocale()
    if pref == "auto" then
        return self:T("LANG_AUTO")
    end
    return self:GetLocaleNativeName(pref)
end

function L:ApplyGlobalBindings()
    if type(_G) ~= "table" then
        return
    end
    -- Safe writes to Blizzard keybinding display strings (no addon globals leaked)
    rawset(_G, "BINDING_HEADER_RETAILJOURNAL335", self:T("BIND_HEADER"))
    rawset(_G, "BINDING_NAME_TOGGLERETAILJOURNAL335", self:T("BIND_TOGGLE"))
end

function L:SetLocale(pref, silent)
    if pref == "Auto" or pref == nil or pref == "" then
        pref = "auto"
    elseif pref == "esMX" then
        pref = "esES"
    end
    if not SUPPORTED[pref] then
        pref = "auto"
    end
    if type(RetailJournal335DB) == "table" then
        RetailJournal335DB.locale = pref
    end
    self:ApplyGlobalBindings()
    if not silent and ns.Events and type(ns.Events.Fire) == "function" then
        ns.Events:Fire("LOCALE_CHANGED", self:GetActiveLocale(), pref)
    end
    return self:GetActiveLocale()
end

function L:SyncSavedLocale()
    self:ApplyGlobalBindings()
end

-------------------------------------------------------------------------------
-- String & Entity Lookups
-------------------------------------------------------------------------------
function L:T(key, ...)
    local tbl = self:GetLocaleTable()
    local val = (tbl and tbl.UI and tbl.UI[key]) or BASE_UI[key] or key
    if select("#", ...) > 0 and type(val) == "string" then
        local ok, formatted = pcall(string.format, val, ...)
        if ok and formatted then
            return formatted
        end
    end
    return val
end

function L:ExpName(expID, fallback)
    local id = tostring(expID or "")
    local tbl = self:GetLocaleTable()
    if tbl and tbl.EXPANSIONS and tbl.EXPANSIONS[id] then
        return tbl.EXPANSIONS[id]
    end
    if ns.Schema and ns.Schema.EXPANSION_NAMES and ns.Schema.EXPANSION_NAMES[tonumber(expID) or 0] then
        return ns.Schema.EXPANSION_NAMES[tonumber(expID)]
    end
    return fallback or id
end

function L:InstName(inst)
    if not inst then
        return self:T("UNKNOWN_INSTANCE")
    end
    local raw = inst.name or ""
    if raw == "" then
        return self:T("UNKNOWN_INSTANCE")
    end
    local tbl = self:GetLocaleTable()
    return (tbl and tbl.INSTANCES and tbl.INSTANCES[raw]) or raw
end

function L:InstZone(inst, rawZone)
    local z = rawZone
    if (not z or z == "") and inst then
        z = (type(inst.zone) == "string" and inst.zone ~= "" and inst.zone)
            or (type(inst.zoneName) == "string" and inst.zoneName ~= "" and inst.zoneName)
            or (type(inst.location) == "string" and inst.location ~= "" and inst.location)
            or (type(inst.outdoorZone) == "string" and inst.outdoorZone ~= "" and inst.outdoorZone)
            or (type(inst.outdoorZone) == "table" and inst.outdoorZone.name)
            or (type(inst.portal) == "table" and inst.portal.zoneName)
            or ""
    end
    if not z or z == "" then
        return ""
    end
    local tbl = self:GetLocaleTable()
    return (tbl and tbl.ZONES and tbl.ZONES[z]) or z
end

function L:InstDesc(inst)
    if not inst then
        return ""
    end
    local tbl = self:GetLocaleTable()
    if tbl and tbl.INST_DESCS and inst.id and tbl.INST_DESCS[inst.id] then
        return tbl.INST_DESCS[inst.id]
    end
    return inst.description or ""
end

function L:FloorName(inst, floorNum, rawName)
    local f = tonumber(floorNum) or 1
    local raw = rawName
    if (not raw or raw == "") and inst and type(inst.floors) == "table" then
        local entry = inst.floors[f]
        if type(entry) == "string" then
            raw = entry
        elseif type(entry) == "table" then
            raw = entry.name
        end
    end
    if type(raw) == "string" and raw ~= "" then
        local tbl = self:GetLocaleTable()
        if tbl and tbl.FLOORS and tbl.FLOORS[raw] then
            return tbl.FLOORS[raw]
        end
        local explicitFloorNum = string.match(raw, "^Floor (%d+)$")
        if explicitFloorNum then
            return self:T("FLOOR_N", tonumber(explicitFloorNum))
        end
        return raw
    end
    return self:T("FLOOR_N", f)
end

function L:BossName(boss)
    if not boss then
        return self:T("UNKNOWN_BOSS")
    end
    local raw = boss.name or ""
    if raw == "" then
        return self:T("UNKNOWN_BOSS")
    end
    local tbl = self:GetLocaleTable()
    return (tbl and tbl.BOSSES and tbl.BOSSES[raw]) or raw
end

function L:BossTitle(boss)
    if not boss or not boss.title or boss.title == "" then
        return nil
    end
    local tbl = self:GetLocaleTable()
    return (tbl and tbl.TITLES and tbl.TITLES[boss.title]) or boss.title
end

function L:BossOverview(inst, boss)
    if not boss then
        return ""
    end
    local active = self:GetActiveLocale()
    if active == "enUS" then
        return boss.overview or boss.description or ""
    end
    local bName = self:BossName(boss)
    local bTitle = self:BossTitle(boss)
    local iName = self:InstName(inst)
    if bTitle and bTitle ~= "" then
        return self:T("OVERVIEW_WITH_TITLE", bName, bTitle, iName)
    end
    return self:T("OVERVIEW_NO_TITLE", bName, iName)
end

function L:AbilityName(spellID, rawName, liveSpellName)
    local sid = tonumber(spellID)
    local active = self:GetActiveLocale()
    if active == "enUS" then
        return rawName or liveSpellName or (sid and sid > 0 and self:T("SPELL_FALLBACK", sid)) or self:T("UNKNOWN_ABILITY")
    end
    if sid == 0 or not sid then
        if rawName == "Heavy Assault" then return self:T("FB_HEAVY_ASSAULT_NAME") end
        if rawName == "Dark Surge" then return self:T("FB_DARK_SURGE_NAME") end
        if rawName == "Encounter Focus" then return self:T("FB_ENCOUNTER_FOCUS_NAME") end
    end
    local tbl = self:GetLocaleTable(active)
    if sid and sid > 0 and tbl and tbl.SPELLS and tbl.SPELLS[sid] and tbl.SPELLS[sid][1] then
        return tbl.SPELLS[sid][1]
    end
    if active == self:GetClientLocale() and type(liveSpellName) == "string" and liveSpellName ~= "" then
        return liveSpellName
    end
    return rawName or liveSpellName or (sid and sid > 0 and self:T("SPELL_FALLBACK", sid)) or self:T("UNKNOWN_ABILITY")
end

function L:AbilityDesc(inst, boss, spellID, rawName, rawDesc)
    local sid = tonumber(spellID)
    local active = self:GetActiveLocale()
    if active == "enUS" then
        return rawDesc or ""
    end
    local bName = self:BossName(boss)
    if sid == 0 or not sid then
        if rawName == "Heavy Assault" then return self:T("FB_HEAVY_ASSAULT_DESC", bName) end
        if rawName == "Dark Surge" then return self:T("FB_DARK_SURGE_DESC") end
        if rawName == "Encounter Focus" then return self:T("FB_ENCOUNTER_FOCUS_DESC", bName) end
    end
    local tbl = self:GetLocaleTable(active)
    if sid and sid > 0 and tbl and tbl.SPELLS and tbl.SPELLS[sid] then
        local sp = tbl.SPELLS[sid]
        if sp[2] and sp[2] ~= "" then
            return sp[2]
        end
        return self:T("AB_CAST_BY", sp[1] or (rawName or ""), bName)
    end
    return rawDesc or ""
end

function L:ClassName(classToken)
    if not classToken or classToken == "ALL" then
        return self:T("ALL_CLASSES")
    end
    local active = self:GetActiveLocale()
    local tbl = self:GetLocaleTable(active)
    if tbl and tbl.CLASSES and tbl.CLASSES[classToken] then
        return tbl.CLASSES[classToken]
    end
    if active == "enUS" then
        return BASE_CLASSES[classToken] or classToken
    end
    if LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[classToken] then
        return LOCALIZED_CLASS_NAMES_MALE[classToken]
    end
    return BASE_CLASSES[classToken] or classToken
end

function L:SpecName(rawName, tabIndex)
    if not rawName or rawName == "" then
        return self:T("SPEC_N", tonumber(tabIndex) or 1)
    end
    local tbl = self:GetLocaleTable()
    if tbl and tbl.SPECS and tbl.SPECS[rawName] then
        return tbl.SPECS[rawName]
    end
    return rawName
end

function L:SlotLabel(slotKey, fallback)
    if not slotKey then
        return fallback or self:T("ALL_SLOTS")
    end
    local tbl = self:GetLocaleTable()
    if tbl and tbl.SLOTS and tbl.SLOTS[slotKey] then
        return tbl.SLOTS[slotKey]
    end
    return fallback or slotKey
end

function L:EquipLoc(equipLoc)
    if not equipLoc or equipLoc == "" then
        return ""
    end
    local active = self:GetActiveLocale()
    local tbl = self:GetLocaleTable(active)
    if tbl and tbl.EQUIPLOCS and tbl.EQUIPLOCS[equipLoc] then
        return tbl.EQUIPLOCS[equipLoc]
    end
    if active == self:GetClientLocale() and type(_G) == "table" and type(_G[equipLoc]) == "string" and _G[equipLoc] ~= "" then
        return _G[equipLoc]
    end
    return BASE_EQUIPLOCS[equipLoc] or (type(_G) == "table" and _G[equipLoc]) or equipLoc
end

function L:CanonicalSubClass(rawSubClass)
    if type(rawSubClass) ~= "string" or rawSubClass == "" then
        return ""
    end
    if not reverseSubClassMap then
        reverseSubClassMap = {}
        for _, tbl in pairs(ns.Locales) do
            if type(tbl) == "table" and type(tbl.SUBCLASSES) == "table" then
                for enKey, trVal in pairs(tbl.SUBCLASSES) do
                    if type(enKey) == "string" and type(trVal) == "string" and trVal ~= "" then
                        reverseSubClassMap[trVal] = enKey
                        reverseSubClassMap[L.Utf8Lower(trVal)] = enKey
                    end
                end
            end
        end
    end
    return reverseSubClassMap[rawSubClass] or reverseSubClassMap[L.Utf8Lower(rawSubClass)] or rawSubClass
end

function L:SubClass(canonicalOrRaw, liveSubClass)
    local active = self:GetActiveLocale()
    if active == "enUS" then
        return self:CanonicalSubClass(canonicalOrRaw)
    end
    local canon = self:CanonicalSubClass(canonicalOrRaw)
    local tbl = self:GetLocaleTable(active)
    if canon ~= "" and tbl and tbl.SUBCLASSES and tbl.SUBCLASSES[canon] then
        return tbl.SUBCLASSES[canon]
    end
    if active == self:GetClientLocale() and type(liveSubClass) == "string" and liveSubClass ~= "" then
        return liveSubClass
    end
    return canon ~= "" and canon or (canonicalOrRaw or "")
end

function L:Flag(flagName)
    if not flagName or flagName == "" then
        return ""
    end
    local tbl = self:GetLocaleTable()
    return (tbl and tbl.FLAGS and tbl.FLAGS[flagName]) or flagName
end

function L:Note(noteName)
    if not noteName or noteName == "" then
        return ""
    end
    local tbl = self:GetLocaleTable()
    return (tbl and tbl.NOTES and tbl.NOTES[noteName]) or noteName
end

function L:RoleName(roleKeyOrMask)
    if roleKeyOrMask == 1 or roleKeyOrMask == "TANK" then return self:T("ROLE_TANK") end
    if roleKeyOrMask == 2 or roleKeyOrMask == "HEALER" then return self:T("ROLE_HEALER") end
    if roleKeyOrMask == 4 or roleKeyOrMask == "DAMAGER" then return self:T("ROLE_DAMAGE") end
    return self:T("ROLE_ALL")
end

-------------------------------------------------------------------------------
-- Multi-Language Reverse Indexing Helpers (Search, Lockout, Targeting)
-------------------------------------------------------------------------------
function L:AllInstanceNames(inst)
    local out = {}
    if not inst then
        return out
    end
    local seen = {}
    local function add(s)
        if type(s) == "string" and s ~= "" and not seen[s] then
            seen[s] = true
            table.insert(out, s)
        end
    end
    add(inst.name)
    for _, tbl in pairs(ns.Locales) do
        if type(tbl) == "table" and type(tbl.INSTANCES) == "table" and inst.name then
            add(tbl.INSTANCES[inst.name])
        end
    end
    if type(inst.aliases) == "table" then
        for _, a in ipairs(inst.aliases) do
            add(a)
        end
    end
    return out
end

function L:AllBossNames(boss)
    local out = {}
    if not boss then
        return out
    end
    local seen = {}
    local function add(s)
        if type(s) == "string" and s ~= "" and not seen[s] then
            seen[s] = true
            table.insert(out, s)
        end
    end
    add(boss.name)
    for _, tbl in pairs(ns.Locales) do
        if type(tbl) == "table" and type(tbl.BOSSES) == "table" and boss.name then
            add(tbl.BOSSES[boss.name])
        end
    end
    return out
end

function L:AllFloorNames(rawName)
    local out = {}
    if type(rawName) ~= "string" or rawName == "" then
        return out
    end
    local seen = {}
    local function add(s)
        if type(s) == "string" and s ~= "" and not seen[s] then
            seen[s] = true
            table.insert(out, s)
        end
    end
    add(rawName)
    for _, tbl in pairs(ns.Locales) do
        if type(tbl) == "table" and type(tbl.FLOORS) == "table" then
            add(tbl.FLOORS[rawName])
        end
    end
    return out
end
