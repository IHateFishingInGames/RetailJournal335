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
