local addonName, ns = ...
ns = ns or {}
ns.AddonName = addonName or "RetailJournal335"
ns.Version = "1.2.0"

-- Expose global namespace cleanly for Bindings.xml and slash/macro entry points
RetailJournal335 = ns

-- Blizzard Key Binding localization headers
BINDING_HEADER_RETAILJOURNAL335 = (ns.L and ns.L:T("BIND_HEADER")) or "Retail Journal 335"
BINDING_NAME_TOGGLERETAILJOURNAL335 = (ns.L and ns.L:T("BIND_TOGGLE")) or "Toggle Adventure Guide"

-------------------------------------------------------------------------------
-- Internal Event Bus (ns.Events)
-------------------------------------------------------------------------------
local Events = {}
ns.Events = Events

local eventListeners = {}

function Events:Register(eventName, callback, owner)
    if type(eventName) ~= "string" or type(callback) ~= "function" then
        return
    end
    local list = eventListeners[eventName]
    if not list then
        list = {}
        eventListeners[eventName] = list
    end
    for i = 1, #list do
        if list[i].callback == callback and list[i].owner == owner then
            return
        end
    end
    table.insert(list, { callback = callback, owner = owner })
end

function Events:Unregister(eventName, callback, owner)
    local list = eventListeners[eventName]
    if not list then
        return
    end
    for i = #list, 1, -1 do
        local entry = list[i]
        if entry.callback == callback and (owner == nil or entry.owner == owner) then
            table.remove(list, i)
        end
    end
end

function Events:Fire(eventName, ...)
    local list = eventListeners[eventName]
    if not list or #list == 0 then
        return
    end
    -- Iterate over a shallow snapshot so listeners can register/unregister safely during Fire
    local snapshot = {}
    for i = 1, #list do
        snapshot[i] = list[i]
    end
    for i = 1, #snapshot do
        local entry = snapshot[i]
        local ok, err
        if entry.owner ~= nil then
            ok, err = pcall(entry.callback, entry.owner, ...)
        else
            ok, err = pcall(entry.callback, ...)
        end
        if not ok and geterrorhandler then
            geterrorhandler()(err)
        end
    end
end

-------------------------------------------------------------------------------
-- Shared Utilities (ns.Utils) - Strictly Lua 5.1 Compatible
-------------------------------------------------------------------------------
local Utils = {}
ns.Utils = Utils

local FALLBACK_QUALITY_COLORS = {
    [0] = { r = 0.62, g = 0.62, b = 0.62, hex = "ff9d9d9d" },
    [1] = { r = 1.00, g = 1.00, b = 1.00, hex = "ffffffff" },
    [2] = { r = 0.12, g = 1.00, b = 0.00, hex = "ff1eff00" },
    [3] = { r = 0.00, g = 0.44, b = 0.87, hex = "ff0070dd" },
    [4] = { r = 0.64, g = 0.21, b = 0.93, hex = "ffa335ee" },
    [5] = { r = 1.00, g = 0.50, b = 0.00, hex = "ffff8000" },
}

function Utils.HasAnyBit(a, b)
    a = tonumber(a) or 0
    b = tonumber(b) or 0
    if a == 0 or b == 0 then
        return false
    end
    if bit and bit.band then
        return bit.band(a, b) ~= 0
    end
    while a > 0 and b > 0 do
        if (a % 2 == 1) and (b % 2 == 1) then
            return true
        end
        a = math.floor(a / 2)
        b = math.floor(b / 2)
    end
    return false
end

function Utils.Utf8Len(str)
    if ns.L and ns.L.Utf8Len then
        return ns.L.Utf8Len(str)
    end
    return type(str) == "string" and string.len(str) or 0
end

function Utils.Utf8Sub(str, i, j)
    if ns.L and ns.L.Utf8Sub then
        return ns.L.Utf8Sub(str, i, j)
    end
    return type(str) == "string" and string.sub(str, i, j) or ""
end

function Utils.Utf8Lower(str)
    if ns.L and ns.L.Utf8Lower then
        return ns.L.Utf8Lower(str)
    end
    return type(str) == "string" and string.lower(str) or ""
end

function Utils.Trim(str)
    if type(str) ~= "string" then
        return ""
    end
    return (string.gsub(str, "^%s*(.-)%s*$", "%1"))
end

function Utils.GetQualityColor(quality)
    local q = tonumber(quality) or 1
    if ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q] then
        local c = ITEM_QUALITY_COLORS[q]
        local hex = c.hex
        if type(hex) == "string" and string.sub(hex, 1, 2) == "|c" then
            hex = string.sub(hex, 3)
        elseif not hex then
            hex = string.format("ff%02x%02x%02x", math.floor((c.r or 1) * 255), math.floor((c.g or 1) * 255), math.floor((c.b or 1) * 255))
        end
        return c.r or 1, c.g or 1, c.b or 1, hex
    end
    local fc = FALLBACK_QUALITY_COLORS[q] or FALLBACK_QUALITY_COLORS[1]
    return fc.r, fc.g, fc.b, fc.hex
end

function Utils.GetRoleMask(value, defaultMask)
    local fallback = defaultMask or 7
    if value == nil then
        return fallback
    end
    local t = type(value)
    if t == "number" then
        if value <= 0 then
            return fallback
        end
        return value
    elseif t == "string" then
        local up = string.upper(value)
        if up == "TANK" then
            return 1
        elseif up == "HEALER" or up == "HEAL" then
            return 2
        elseif up == "DAMAGER" or up == "DAMAGE" or up == "DPS" then
            return 4
        elseif up == "ALL" then
            return 7
        end
        return fallback
    elseif t == "table" then
        local mask = 0
        for k, v in pairs(value) do
            if type(k) == "number" then
                mask = mask + Utils.GetRoleMask(v, 0)
            elseif v == true then
                mask = mask + Utils.GetRoleMask(k, 0)
            end
        end
        if mask == 0 then
            return fallback
        end
        if mask > 7 then
            mask = 7
        end
        return mask
    end
    return fallback
end

function Utils.NormalizeExpansion(inst)
    if not inst then
        return 3
    end
    local exp = inst.expansion
    if type(exp) == "number" then
        return exp
    elseif type(exp) == "string" and ns.Schema and ns.Schema.EXPANSIONS then
        local resolved = ns.Schema.EXPANSIONS[string.upper(exp)]
        if resolved then
            return resolved
        end
    end
    return 1
end

function Utils.IsRaidInstance(inst)
    if not inst then
        return false
    end
    return inst.isRaid == true or (inst.maxPlayers and inst.maxPlayers > 5) or false
end

function Utils.InstanceSupportsHeroic(inst)
    if not inst then
        return false
    end
    if inst.hasHeroic == true or inst.heroic == true then
        return true
    end
    if inst.lfgHeroicID or inst.heroicID or inst.heroicLevel then
        return true
    end
    local isRaid = Utils.IsRaidInstance(inst)
    if type(inst.difficulties) == "table" then
        if inst.difficulties[2] == true or inst.difficulties[3] == true or inst.difficulties[4] == true or inst.difficulties.heroic == true then
            return true
        end
        for _, d in ipairs(inst.difficulties) do
            if isRaid then
                if d == 3 or d == 4 or d == "10H" or d == "25H" or d == "heroic" or d == "HEROIC" then
                    return true
                end
            else
                if d == 2 or d == "heroic" or d == "HEROIC" then
                    return true
                end
            end
        end
    end
    if not isRaid and inst.bosses then
        for _, boss in ipairs(inst.bosses) do
            if boss.loot then
                if type(boss.loot[2]) == "table" or type(boss.loot.heroic) == "table" then
                    return true
                end
                for _, entry in ipairs(boss.loot) do
                    if type(entry) == "table" and (entry.difficulty == 2 or entry.heroic == true) then
                        return true
                    end
                end
            end
        end
    end
    return false
end

function Utils.GetInstanceDifficulties(inst)
    if inst and type(inst.difficulties) == "table" and #inst.difficulties > 0 then
        local out = {}
        for _, d in ipairs(inst.difficulties) do
            local n = tonumber(d)
            if n then
                table.insert(out, n)
            end
        end
        if #out > 0 then
            return out
        end
    end
    local list = { 1 }
    if Utils.InstanceSupportsHeroic(inst) then
        table.insert(list, 2)
    end
    return list
end

function Utils.NormalizeDifficulty(inst, difficulty)
    local diff = tonumber(difficulty) or 1
    local diffs = Utils.GetInstanceDifficulties(inst)
    for _, d in ipairs(diffs) do
        if d == diff then
            return diff
        end
    end
    -- Map 10H->10N (3->1) and 25H->25N (4->2) if raid only supports 2 sizes
    if diff == 3 then
        for _, d in ipairs(diffs) do if d == 1 then return 1 end end
    elseif diff == 4 then
        for _, d in ipairs(diffs) do if d == 2 then return 2 end end
    end
    return diffs[1] or 1
end

function Utils.IsHeroicDifficulty(inst, difficulty)
    local diff = tonumber(difficulty) or 1
    if Utils.IsRaidInstance(inst) then
        return diff >= 3
    end
    return diff == 2
end

function Utils.GetDifficultyLabel(inst, difficulty, short)
    local diff = Utils.NormalizeDifficulty(inst, difficulty)
    local loc = ns.L
    if Utils.IsRaidInstance(inst) then
        local diffs = Utils.GetInstanceDifficulties(inst)
        if #diffs == 1 then
            local sz = tonumber(inst.maxPlayers) or 25
            if loc then
                return loc:T(short and "PLAYER_SIZE_SHORT" or "PLAYER_SIZE_LONG", sz)
            end
            return short and (tostring(sz) .. "P") or (tostring(sz) .. "-Player")
        elseif #diffs == 2 then
            local p = (diff == 2) and 25 or 10
            if loc then
                return loc:T(short and "PLAYER_SIZE_SHORT" or "PLAYER_SIZE_LONG", p)
            end
            return short and (tostring(p) .. "P") or (tostring(p) .. "-Player")
        end
        if loc then
            local mapShort = { [1] = "RAID_10N_SHORT", [2] = "RAID_25N_SHORT", [3] = "RAID_10H_SHORT", [4] = "RAID_25H_SHORT" }
            local mapLong  = { [1] = "RAID_10N",       [2] = "RAID_25N",       [3] = "RAID_10H",       [4] = "RAID_25H" }
            local key = (short and mapShort[diff]) or (not short and mapLong[diff])
            if key then
                return loc:T(key)
            end
        end
        if short then
            return (ns.Schema and ns.Schema.RAID_DIFFICULTY_SHORT and ns.Schema.RAID_DIFFICULTY_SHORT[diff]) or tostring(diff)
        end
        return (ns.Schema and ns.Schema.RAID_DIFFICULTY_NAMES and ns.Schema.RAID_DIFFICULTY_NAMES[diff]) or tostring(diff)
    end
    if diff == 2 then
        if loc then
            return loc:T(short and "HEROIC_SHORT" or "HEROIC")
        end
        return short and "H" or "Heroic"
    end
    if loc then
        return loc:T(short and "NORMAL_SHORT" or "NORMAL")
    end
    return short and "N" or "Normal"
end

function Utils.FormatLevelRange(inst)
    if not inst then
        return ""
    end
    if type(inst.levelRange) == "string" and inst.levelRange ~= "" then
        return inst.levelRange
    end
    local minLvl = inst.levelMin or inst.minLevel or (type(inst.levels) == "table" and inst.levels[1])
    local maxLvl = inst.levelMax or inst.maxLevel or (type(inst.levels) == "table" and inst.levels[2])
    local loc = ns.L
    if minLvl and maxLvl then
        if minLvl == maxLvl then
            return loc and loc:T("LEVEL_SINGLE", minLvl) or string.format("Level %d", minLvl)
        end
        return loc and loc:T("LEVEL_RANGE", minLvl, maxLvl) or string.format("Levels %d - %d", minLvl, maxLvl)
    elseif minLvl then
        return loc and loc:T("LEVEL_PLUS", minLvl) or string.format("Level %d+", minLvl)
    end
    return ""
end

local DIFF_STRING_TO_ID = {
    ["NORMAL"] = 1,
    ["N"] = 1,
    ["10N"] = 1,
    ["20"] = 1,
    ["40"] = 1,
    ["HEROIC"] = 2,
    ["H"] = 2,
    ["25N"] = 2,
    ["10H"] = 3,
    ["25H"] = 4,
}

local function MatchLootEntryDifficulty(entryDiff, wantedDiff)
    if entryDiff == nil then
        return true
    end
    if type(entryDiff) == "number" then
        return entryDiff == wantedDiff
    elseif type(entryDiff) == "string" then
        local up = string.upper(entryDiff)
        if up == "ALL" or up == "BOTH" then
            return true
        end
        local mapped = DIFF_STRING_TO_ID[up]
        if mapped then
            return wantedDiff == mapped
        end
    elseif type(entryDiff) == "table" then
        if entryDiff[wantedDiff] == true then
            return true
        end
        for _, v in ipairs(entryDiff) do
            if v == wantedDiff then
                return true
            end
        end
        return false
    end
    return true
end

function Utils.GetBossLoot(boss, difficulty)
    local results = {}
    if not boss or not boss.loot then
        return results
    end
    local wantedDiff = tonumber(difficulty) or 1
    local loot = boss.loot
    local seen = {}

    local function AddEntry(raw, forcedDiff)
        local itemID, entryDiff, dropRate, note
        if type(raw) == "number" then
            itemID = raw
            entryDiff = forcedDiff
        elseif type(raw) == "table" then
            itemID = raw.itemID or raw.id or raw[1]
            entryDiff = forcedDiff or raw.difficulty or raw.difficulties or (raw.heroic and 2) or (raw.normal and 1)
            dropRate = raw.dropRate or raw.chance
            note = raw.note
        end
        itemID = tonumber(itemID)
        if not itemID or itemID <= 0 then
            return
        end
        if not MatchLootEntryDifficulty(entryDiff, wantedDiff) then
            return
        end
        if seen[itemID] then
            return
        end
        seen[itemID] = true
        table.insert(results, {
            itemID = itemID,
            difficulty = entryDiff or wantedDiff,
            dropRate = dropRate,
            note = note,
            bossID = boss.id,
            bossName = boss.name,
        })
    end

    -- Support difficulty-keyed tables ({ [1] = {...}, [2] = {...}, [3] = {...}, [4] = {...} } or { normal = {...}, heroic = {...} })
    local hasDiffBuckets = (type(loot[1]) == "table" and loot[1].itemID == nil and loot[1].id == nil and type(loot[1][1]) ~= "nil")
        or (type(loot[2]) == "table" and loot[2].itemID == nil and loot[2].id == nil)
        or (type(loot[3]) == "table" and loot[3].itemID == nil and loot[3].id == nil)
        or (type(loot[4]) == "table" and loot[4].itemID == nil and loot[4].id == nil)
        or (type(loot.normal) == "table")
        or (type(loot.heroic) == "table")

    if hasDiffBuckets then
        local bucket = loot[wantedDiff]
        if not bucket then
            if wantedDiff == 2 then
                bucket = loot.heroic
            elseif wantedDiff == 1 then
                bucket = loot.normal
            end
        end
        if type(bucket) == "table" then
            for _, raw in ipairs(bucket) do
                AddEntry(raw, wantedDiff)
            end
        end
        if type(loot.shared) == "table" then
            for _, raw in ipairs(loot.shared) do
                AddEntry(raw, nil)
            end
        end
    else
        for _, raw in ipairs(loot) do
            AddEntry(raw, nil)
        end
    end

    return results
end

local function NormalizeAbilityEntry(raw, inst, boss)
    if type(raw) ~= "table" then
        return nil
    end
    local spellID = tonumber(raw.spellID or raw.id or raw[1])
    local spellName, _, spellIcon
    if spellID and spellID > 0 and GetSpellInfo then
        spellName, _, spellIcon = GetSpellInfo(spellID)
    end
    local rawName = raw.name
    local name = (ns.L and ns.L:AbilityName(spellID, rawName, spellName))
        or rawName or spellName or (spellID and ("Spell #" .. spellID)) or "Unknown Ability"
    local icon = raw.icon or spellIcon or "Interface\\Icons\\INV_Misc_QuestionMark"
    if type(icon) == "string" and not string.find(icon, "[\\/]") then
        icon = "Interface\\Icons\\" .. icon
    end
    local roleMask = Utils.GetRoleMask(raw.roleMask or raw.roles or raw.role, 7)

    local flags = {}
    if type(raw.flags) == "table" then
        for _, f in ipairs(raw.flags) do
            table.insert(flags, tostring(f))
        end
    elseif type(raw.flag) == "string" and raw.flag ~= "" then
        table.insert(flags, raw.flag)
    end
    if raw.heroicOnly or raw.heroic then
        table.insert(flags, "Heroic")
    end
    if raw.deadly then
        table.insert(flags, "Deadly")
    end
    if raw.important then
        table.insert(flags, "Important")
    end
    if raw.interruptible then
        table.insert(flags, "Interrupt")
    end
    if raw.magic then
        table.insert(flags, "Magic")
    end
    if raw.curse then
        table.insert(flags, "Curse")
    end
    if raw.poison then
        table.insert(flags, "Poison")
    end
    if raw.disease then
        table.insert(flags, "Disease")
    end

    local children = nil
    local rawChildren = raw.children or raw.subAbilities
    if type(rawChildren) == "table" and #rawChildren > 0 then
        children = {}
        for _, sub in ipairs(rawChildren) do
            local normSub = NormalizeAbilityEntry(sub, inst, boss)
            if normSub then
                table.insert(children, normSub)
            end
        end
    end

    local rawDesc = raw.description or raw.desc or raw.summary or ""
    local desc = (ns.L and ns.L:AbilityDesc(inst, boss, spellID, rawName, rawDesc)) or rawDesc

    return {
        spellID = spellID,
        name = name,
        icon = icon,
        roleMask = roleMask,
        description = desc,
        phase = raw.phase,
        heroicOnly = (raw.heroicOnly == true or raw.difficulty == 2),
        flags = flags,
        children = children,
    }
end

function Utils.GetBossAbilities(boss, difficulty, inst)
    local out = {}
    if not boss then
        return out
    end
    local rawList = boss.abilities or boss.spells or boss.mechanics
    if type(rawList) ~= "table" then
        return out
    end
    local wantedDiff = tonumber(difficulty) or 1
    local resolvedInst = inst or (boss.instanceID and ns.Data and ns.Data.InstanceByID and ns.Data.InstanceByID[boss.instanceID])
    local isHeroic = Utils.IsHeroicDifficulty(resolvedInst, wantedDiff)
    for _, raw in ipairs(rawList) do
        local norm = NormalizeAbilityEntry(raw, resolvedInst, boss)
        if norm then
            if not (norm.heroicOnly and not isHeroic) then
                table.insert(out, norm)
            end
        end
    end
    return out
end

function Utils.GetBossPortrait(boss)
    if boss then
        local path = boss.portrait or boss.portraitTexture or boss.portraitIcon or boss.icon
        if type(path) == "string" and path ~= "" then
            if not string.find(path, "[\\/]") then
                return "Interface\\Icons\\" .. path
            end
            return path
        end
    end
    return "Interface\\Icons\\INV_Misc_QuestionMark"
end

function Utils.GetInstanceZoneLabel(inst)
    if not inst then
        return ""
    end
    local raw = nil
    if type(inst.zone) == "string" and inst.zone ~= "" then
        raw = inst.zone
    elseif type(inst.zoneName) == "string" and inst.zoneName ~= "" then
        raw = inst.zoneName
    elseif type(inst.location) == "string" and inst.location ~= "" then
        raw = inst.location
    elseif type(inst.outdoorZone) == "string" and inst.outdoorZone ~= "" then
        raw = inst.outdoorZone
    elseif type(inst.outdoorZone) == "table" and inst.outdoorZone.name then
        raw = inst.outdoorZone.name
    elseif type(inst.portal) == "table" and inst.portal.zoneName then
        raw = inst.portal.zoneName
    end
    if not raw or raw == "" then
        return ""
    end
    if ns.L and ns.L.InstZone then
        return ns.L:InstZone(inst, raw)
    end
    return raw
end

function Utils.FindCurrentPlayerInstance()
    if not ns.Data then
        return nil, 1
    end
    local instName, instType, diffIndex, _, _, dynDiff, isDynamic, instMapID
    if GetInstanceInfo then
        instName, instType, diffIndex, _, _, dynDiff, isDynamic, instMapID = GetInstanceInfo()
    end

    local function ResolveDiffForInst(inst)
        if ns.LockoutTracker and ns.LockoutTracker.NormalizeDifficulty then
            return ns.LockoutTracker:NormalizeDifficulty(inst, diffIndex or 1, isDynamic, dynDiff)
        end
        return Utils.NormalizeDifficulty(inst, diffIndex or 1)
    end

    if instType == "party" or instType == "raid" then
        if instName and ns.Data.InstanceByZoneName and ns.Data.InstanceByZoneName[instName] then
            local found = ns.Data.InstanceByZoneName[instName]
            return found, ResolveDiffForInst(found)
        end
        if instMapID and ns.Data.InstanceByMapID and ns.Data.InstanceByMapID[instMapID] then
            local found = ns.Data.InstanceByMapID[instMapID]
            return found, ResolveDiffForInst(found)
        end
    end

    if GetMapInfo then
        local mapFile = GetMapInfo()
        if mapFile and ns.Data.InstanceByMapFile and ns.Data.InstanceByMapFile[mapFile] then
            local found = ns.Data.InstanceByMapFile[mapFile]
            return found, ResolveDiffForInst(found)
        end
    end

    if GetRealZoneText then
        local zone = GetRealZoneText()
        if zone and ns.Data.InstanceByZoneName and ns.Data.InstanceByZoneName[zone] then
            local found = ns.Data.InstanceByZoneName[zone]
            return found, ResolveDiffForInst(found)
        end
    end

    return nil, 1
end

-------------------------------------------------------------------------------
-- Public UI API Router (ns.UI)
-------------------------------------------------------------------------------
local UI = ns.UI or {}
ns.UI = UI

function UI:_EnsureController()
    if not self._controller and self._BuildMainFrame then
        self._controller = self._BuildMainFrame()
    end
    return self._controller
end

function UI:Open()
    local ctrl = self:_EnsureController()
    if ctrl and ctrl.Open then
        ctrl:Open()
    end
end

function UI:Close()
    if self._controller and self._controller.Close then
        self._controller:Close()
    end
end

function UI:Toggle()
    local ctrl = self:_EnsureController()
    if ctrl and ctrl.Toggle then
        ctrl:Toggle()
    end
end

function UI:OpenBrowse(expansionID)
    local ctrl = self:_EnsureController()
    if ctrl and ctrl.OpenBrowse then
        ctrl:OpenBrowse(expansionID)
    end
end

function UI:OpenInstance(instanceID, tab)
    local ctrl = self:_EnsureController()
    if ctrl and ctrl.OpenInstance then
        ctrl:OpenInstance(instanceID, tab)
    end
end

function UI:OpenEncounter(instanceID, bossID, tab, highlightItemID)
    local ctrl = self:_EnsureController()
    if ctrl and ctrl.OpenEncounter then
        ctrl:OpenEncounter(instanceID, bossID, tab, highlightItemID)
    end
end

function UI:OpenSearch(query)
    local ctrl = self:_EnsureController()
    if ctrl and ctrl.OpenSearch then
        ctrl:OpenSearch(query)
    end
end

function ns:Toggle()
    ns.UI:Toggle()
end

-------------------------------------------------------------------------------
-- SavedVariables Initialization
-------------------------------------------------------------------------------
local function InitSavedVariables()
    if type(RetailJournal335DB) ~= "table" then
        RetailJournal335DB = {}
    end
    local db = RetailJournal335DB
    if db.minimapPos == nil then db.minimapPos = 225 end
    if db.minimapHidden == nil then db.minimapHidden = false end
    if db.lastExpansion == nil then db.lastExpansion = 3 end
    if db.lastDifficulty == nil then db.lastDifficulty = 1 end
    if db.mapPinScale == nil then db.mapPinScale = 0.90 end
    if db.locale == nil then db.locale = "auto" end
    if ns.L and ns.L.SyncSavedLocale then
        ns.L:SyncSavedLocale()
    end
    if type(db.lockouts) ~= "table" then db.lockouts = {} end
    if type(db.filterState) ~= "table" then
        db.filterState = {
            roleMask = 7,
            includeLowerArmor = false,
            slotKey = "ALL",
            classToken = "ALL",
            specTab = nil,
        }
    else
        if db.filterState.roleMask == nil then db.filterState.roleMask = 7 end
        if db.filterState.includeLowerArmor == nil then db.filterState.includeLowerArmor = false end
        if db.filterState.slotKey == nil then db.filterState.slotKey = "ALL" end
        if db.filterState.classToken == nil then db.filterState.classToken = "ALL" end
    end

    if type(RetailJournal335CharDB) ~= "table" then
        RetailJournal335CharDB = {}
    end
    local cdb = RetailJournal335CharDB
    if type(cdb.lockouts) ~= "table" then cdb.lockouts = {} end
end

local function ApplyDefaultKeyBinding()
    if not RetailJournal335DB or RetailJournal335DB.defaultBindingApplied then
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        return
    end
    if not GetBindingKey or not GetBindingAction or not SetBinding then
        return
    end
    local existingKey = GetBindingKey("TOGGLERETAILJOURNAL335")
    local shiftJAction = GetBindingAction("SHIFT-J") or ""
    if not existingKey and shiftJAction == "" then
        SetBinding("SHIFT-J", "TOGGLERETAILJOURNAL335")
        if SaveBindings and GetCurrentBindingSet then
            pcall(SaveBindings, GetCurrentBindingSet())
        end
    end
    RetailJournal335DB.defaultBindingApplied = true
end

-------------------------------------------------------------------------------
-- Non-Tainting Minimap Button (NEVER touches MainMenuBarArtFrame microbuttons)
-------------------------------------------------------------------------------
local minimapButton = nil

local function UpdateMinimapButtonPosition()
    if not minimapButton or not Minimap then
        return
    end
    local angle = math.rad((RetailJournal335DB and RetailJournal335DB.minimapPos) or 225)
    local radius = 80
    local x = math.cos(angle) * radius
    local y = math.sin(angle) * radius
    minimapButton:ClearAllPoints()
    minimapButton:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function CreateMinimapButton()
    if minimapButton or not Minimap then
        return
    end
    local btn = CreateFrame("Button", "RetailJournal335MinimapButton", Minimap)
    btn:SetSize(32, 32)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:EnableMouse(true)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetSize(20, 20)
    bg:SetPoint("CENTER", 0, 0)

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER", 0, 0)
    if SetPortraitToTexture then
        SetPortraitToTexture(icon, "Interface\\Icons\\INV_Misc_Book_09")
    else
        icon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end

    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(52, 52)
    border:SetPoint("TOPLEFT", 0, 0)

    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    hl:SetBlendMode("ADD")
    hl:SetAllPoints(btn)

    btn:SetScript("OnDragStart", function(self)
        self:LockHighlight()
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale() or 1
            cx = cx / scale
            cy = cy / scale
            local deg = math.deg(math.atan2(cy - my, cx - mx))
            if RetailJournal335DB then
                RetailJournal335DB.minimapPos = deg
            end
            UpdateMinimapButtonPosition()
        end)
    end)

    btn:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        self:UnlockHighlight()
    end)

    btn:SetScript("OnClick", function(_, mouseBtn)
        if mouseBtn == "RightButton" then
            local inst, diff = Utils.FindCurrentPlayerInstance()
            if inst then
                if RetailJournal335DB then
                    RetailJournal335DB.lastDifficulty = diff
                end
                ns.UI:OpenInstance(inst.id, "bosses")
                return
            end
        end
        ns.UI:Toggle()
    end)

    btn:SetScript("OnEnter", function(self)
        local loc = ns.L
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(loc and loc:T("ADVENTURE_GUIDE") or "Adventure Guide", 1, 0.82, 0)
        GameTooltip:AddLine(loc and loc:T("ADDON_TITLE_FULL") or "RetailJournal335", 0.7, 0.7, 0.7)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(loc and loc:T("MM_LEFT") or "Left-Click: Toggle Adventure Guide", 1, 1, 1)
        GameTooltip:AddLine(loc and loc:T("MM_RIGHT") or "Right-Click: Open Current Dungeon", 1, 1, 1)
        GameTooltip:AddLine(loc and loc:T("MM_DRAG") or "Drag: Move Minimap Button", 0.8, 0.8, 0.8)
        GameTooltip:Show()
    end)

    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    minimapButton = btn
    UpdateMinimapButtonPosition()

    if RetailJournal335DB and RetailJournal335DB.minimapHidden then
        btn:Hide()
    else
        btn:Show()
    end
end

-------------------------------------------------------------------------------
-- Slash Commands (/ej, /journal, /rj, /retailjournal)
-------------------------------------------------------------------------------
local function PrintMsg(msg)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        local prefix = (ns.L and ns.L:T("CHAT_PREFIX")) or "|cffd9b44a[Adventure Guide]|r "
        DEFAULT_CHAT_FRAME:AddMessage(prefix .. tostring(msg))
    end
end
ns.Print = PrintMsg

local function HandleSlashCommand(input)
    local msg = Utils.Trim(input or "")
    local lower = Utils.Utf8Lower(msg)
    local loc = ns.L

    if msg == "" then
        ns.UI:Toggle()
        return
    end

    if lower == "help" or lower == "?" then
        PrintMsg(loc and loc:T("CMD_HEADER") or "Commands: /ej | /journal | /rj | /retailjournal")
        PrintMsg(loc and loc:T("CMD_TOGGLE") or "  /rj              - Toggle Adventure Guide")
        PrintMsg(loc and loc:T("CMD_SEARCH") or "  /rj search <txt> - Search bosses, dungeons, or items")
        PrintMsg(loc and loc:T("CMD_MINIMAP") or "  /rj minimap      - Toggle minimap button")
        PrintMsg(loc and loc:T("CMD_RESET") or "  /rj reset        - Reset window & minimap positions")
        PrintMsg(loc and loc:T("CMD_JUMP") or "  /rj <name>       - Jump to matching dungeon")
        return
    elseif lower == "minimap" then
        if RetailJournal335DB then
            RetailJournal335DB.minimapHidden = not RetailJournal335DB.minimapHidden
            if minimapButton then
                if RetailJournal335DB.minimapHidden then
                    minimapButton:Hide()
                    PrintMsg(loc and loc:T("MINIMAP_HIDDEN") or "Minimap button hidden. Run /rj minimap to restore.")
                else
                    minimapButton:Show()
                    PrintMsg(loc and loc:T("MINIMAP_SHOWN") or "Minimap button shown.")
                end
            end
        end
        return
    elseif lower == "reset" then
        if RetailJournal335DB then
            RetailJournal335DB.framePos = nil
            RetailJournal335DB.minimapPos = 225
            RetailJournal335DB.minimapHidden = false
        end
        if minimapButton then
            minimapButton:Show()
            UpdateMinimapButtonPosition()
        end
        if ns.UI._controller and ns.UI._controller.ResetPosition then
            ns.UI._controller:ResetPosition()
        end
        PrintMsg(loc and loc:T("POS_RESET") or "Positions reset to defaults.")
        return
    end

    local searchQuery = string.match(msg, "^[Ss][Ee][Aa][Rr][Cc][Hh]%s+(.+)$")
    if searchQuery then
        ns.UI:OpenSearch(searchQuery)
        return
    end

    -- Try direct instance name match across English and localized instance names
    if ns.Data and ns.Data.Instances then
        for _, inst in ipairs(ns.Data.Instances) do
            if loc and loc.AllInstanceNames then
                for _, candName in ipairs(loc:AllInstanceNames(inst)) do
                    if string.find(Utils.Utf8Lower(candName), lower, 1, true) then
                        ns.UI:OpenInstance(inst.id, "bosses")
                        return
                    end
                end
            elseif inst.name and string.find(string.lower(inst.name), lower, 1, true) then
                ns.UI:OpenInstance(inst.id, "bosses")
                return
            end
        end
    end

    -- Otherwise open search with query
    ns.UI:OpenSearch(msg)
end

SLASH_RETAILJOURNAL3351 = "/ej"
SLASH_RETAILJOURNAL3352 = "/journal"
SLASH_RETAILJOURNAL3353 = "/rj"
SLASH_RETAILJOURNAL3354 = "/retailjournal"
SlashCmdList["RETAILJOURNAL335"] = HandleSlashCommand

-------------------------------------------------------------------------------
-- Blizzard Addon Event Driver
-------------------------------------------------------------------------------
local addonBooted = false
local function BootAddonOnce()
    if addonBooted then
        return
    end
    addonBooted = true
    InitSavedVariables()
    CreateMinimapButton()
    ApplyDefaultKeyBinding()
    Events:Fire("ADDON_READY")
end

local driver = CreateFrame("Frame")
driver:RegisterEvent("ADDON_LOADED")
driver:RegisterEvent("PLAYER_LOGIN")

driver:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ns.AddonName then
        BootAddonOnce()
    elseif event == "PLAYER_LOGIN" then
        BootAddonOnce()
        Events:Fire("PLAYER_LOGIN")
    end
end)
