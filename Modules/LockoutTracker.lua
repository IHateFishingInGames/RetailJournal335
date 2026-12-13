local addonName, ns = ...

local LockoutTracker = {}
ns.LockoutTracker = LockoutTracker

local NORMAL_SESSION_TTL = 4 * 3600
local HEROIC_FALLBACK_TTL = 24 * 3600
local RAID_INFO_THROTTLE = 2.0

local function FireEvent(eventName, ...)
    if ns.Events and ns.Events.Fire then
        ns.Events:Fire(eventName, ...)
    end
end

local function Now()
    if type(time) == "function" then
        return time()
    end
    return 0
end

local function GetClock()
    if type(GetTime) == "function" then
        return GetTime()
    end
    return 0
end

local function NormalizeName(str)
    if type(str) ~= "string" then
        return ""
    end
    local s = (ns.L and ns.L.Utf8Lower) and ns.L.Utf8Lower(str) or str:lower()
    s = s:gsub("^the%s+", "")
    s = s:gsub("[%p%s]+", "")
    return s
end

local function GetBand(value, mask)
    if bit and bit.band then
        return bit.band(value, mask)
    end
    -- Pure Lua 5.1 fallback for unit tests without bitlib
    local res = 0
    local bitVal = 1
    while value > 0 and mask > 0 do
        if (value % 2 == 1) and (mask % 2 == 1) then
            res = res + bitVal
        end
        value = math.floor(value / 2)
        mask = math.floor(mask / 2)
        bitVal = bitVal * 2
    end
    return res
end

function LockoutTracker:GetCharacterKey()
    local realm = (type(GetRealmName) == "function" and GetRealmName()) or "Default"
    local player = (type(UnitName) == "function" and UnitName("player")) or "Player"
    return tostring(realm) .. "-" .. tostring(player)
end

function LockoutTracker:GetCharacterDB()
    if type(RetailJournal335DB) ~= "table" then
        RetailJournal335DB = {}
    end
    if type(RetailJournal335DB.lockouts) ~= "table" then
        RetailJournal335DB.lockouts = {}
    end
    local charKey = self:GetCharacterKey()
    local charDB = RetailJournal335DB.lockouts[charKey]
    if type(charDB) ~= "table" then
        charDB = { kills = {}, saved = {} }
        RetailJournal335DB.lockouts[charKey] = charDB
    end
    charDB.kills = charDB.kills or {}
    charDB.saved = charDB.saved or {}
    return charDB
end

-- Parses 3.3.5a Creature (0xF130...) and Vehicle (0xF150...) GUIDs into NPC entry IDs.
-- Handles both 18-char "0x"-prefixed and 16-char raw hex GUID strings cleanly.
function LockoutTracker:ParseNpcID(guid)
    if type(guid) ~= "string" or guid == "" then
        return nil
    end
    local hex = guid:match("^0[xX](%x+)$") or guid:match("^(%x+)$")
    if not hex or #hex ~= 16 then
        return nil
    end
    local typeNibble = tonumber(hex:sub(3, 3), 16)
    if not typeNibble then
        return nil
    end
    local unitType = GetBand(typeNibble, 0x7)
    -- 3 = Creature (0xF130...), 5 = Vehicle (0xF150...)
    if unitType ~= 3 and unitType ~= 5 then
        return nil
    end
    -- Bits 24..47 of 64-bit ObjectGuid (chars 7..12 with "0x", 5..10 without "0x")
    return tonumber(hex:sub(5, 10), 16)
end

function LockoutTracker:NormalizeDifficulty(inst, diffIndex, isDynamic, dynDiff)
    local diff = tonumber(diffIndex) or 1
    if diff < 1 then
        diff = 1
    end
    if isDynamic and tonumber(dynDiff) == 1 and diff <= 2 then
        diff = diff + 2
    end
    local isRaid = inst and (inst.isRaid or (inst.maxPlayers and inst.maxPlayers > 5))
    if not isRaid then
        return (diff == 2) and 2 or 1
    end
    return diff
end

function LockoutTracker:GetActiveDifficulty(inst)
    if type(GetInstanceInfo) == "function" then
        local instName, instType, diffIndex, _, _, dynDiff, isDynamic, instMapID = GetInstanceInfo()
        local expectedMapID = inst and (inst.instanceMapID or inst.mapID)
        if instType == "party" or instType == "raid" then
            if inst and ((expectedMapID and instMapID == expectedMapID) or (inst.name and instName == inst.name)) then
                return self:NormalizeDifficulty(inst, diffIndex, isDynamic, dynDiff)
            end
        end
    end
    local isRaid = inst and (inst.isRaid or (inst.maxPlayers and inst.maxPlayers > 5))
    if isRaid and type(GetRaidDifficulty) == "function" then
        local rd = GetRaidDifficulty() or 1
        if ns.Utils and ns.Utils.NormalizeDifficulty then
            return ns.Utils.NormalizeDifficulty(inst, rd)
        end
        return rd
    elseif not isRaid and type(GetDungeonDifficulty) == "function" then
        return (GetDungeonDifficulty() == 2) and 2 or 1
    end
    return 1
end

function LockoutTracker:BuildFallbackIndexes()
    if self._indexesBuilt then
        return
    end
    self._indexesBuilt = true
    self._normZoneMap = {}
    self._extraNpcToBoss = {}

    if not (ns.Data and ns.Data.Instances) then
        return
    end
    for _, inst in ipairs(ns.Data.Instances) do
        if ns.L and ns.L.AllInstanceNames then
            for _, candName in ipairs(ns.L:AllInstanceNames(inst)) do
                self._normZoneMap[NormalizeName(candName)] = inst
            end
        else
            if inst.name then
                self._normZoneMap[NormalizeName(inst.name)] = inst
            end
            if inst.aliases then
                for _, alias in ipairs(inst.aliases) do
                    self._normZoneMap[NormalizeName(alias)] = inst
                end
            end
        end
        if inst.bosses then
            for _, boss in ipairs(inst.bosses) do
                if boss.npcIDs then
                    for _, extraNpcID in ipairs(boss.npcIDs) do
                        if not (ns.Data.BossByNpcID and ns.Data.BossByNpcID[extraNpcID]) then
                            self._extraNpcToBoss[extraNpcID] = boss
                        end
                    end
                end
            end
        end
    end
end

function LockoutTracker:ResolveInstanceByName(name)
    if type(name) ~= "string" or name == "" then
        return nil
    end
    if ns.Data and ns.Data.InstanceByZoneName and ns.Data.InstanceByZoneName[name] then
        return ns.Data.InstanceByZoneName[name]
    end
    self:BuildFallbackIndexes()
    return self._normZoneMap[NormalizeName(name)]
end

function LockoutTracker:ResolveBossByNpcID(npcID)
    if not npcID then
        return nil
    end
    if ns.Data and ns.Data.BossByNpcID and ns.Data.BossByNpcID[npcID] then
        return ns.Data.BossByNpcID[npcID]
    end
    self:BuildFallbackIndexes()
    return self._extraNpcToBoss[npcID]
end

function LockoutTracker:ClearExpired()
    local now = Now()
    if self._lastClearAt == now then
        return false
    end
    self._lastClearAt = now
    local charDB = self:GetCharacterDB()
    local changed = false

    for instID, diffTable in pairs(charDB.kills) do
        if type(diffTable) == "table" then
            for diffKey, bossTable in pairs(diffTable) do
                if type(bossTable) == "table" then
                    for bossID, entry in pairs(bossTable) do
                        if type(entry) ~= "table" or (entry.expiresAt and entry.expiresAt > 0 and now >= entry.expiresAt) then
                            bossTable[bossID] = nil
                            changed = true
                        end
                    end
                end
            end
        end
    end

    for instID, diffTable in pairs(charDB.saved) do
        if type(diffTable) == "table" then
            for diffKey, info in pairs(diffTable) do
                if type(info) ~= "table" or (info.expiresAt and info.expiresAt > 0 and now >= info.expiresAt) then
                    diffTable[diffKey] = nil
                    changed = true
                end
            end
        end
    end

    return changed
end

function LockoutTracker:ClearInstanceKills(instanceID, difficulty)
    if not instanceID then
        return
    end
    local charDB = self:GetCharacterDB()
    local instKills = charDB.kills[instanceID]
    if not instKills then
        return
    end
    if difficulty then
        if instKills[difficulty] then
            instKills[difficulty] = nil
            FireEvent("LOCKOUT_UPDATED")
        end
    else
        charDB.kills[instanceID] = nil
        FireEvent("LOCKOUT_UPDATED")
    end
end

function LockoutTracker:MarkBossDefeated(instanceID, bossID, difficulty, expiresAt, savedID)
    if not instanceID or not bossID then
        return false
    end
    local inst = ns.Data and ns.Data.InstanceByID and ns.Data.InstanceByID[instanceID]
    local diffKey = difficulty or self:GetActiveDifficulty(inst)
    local charDB = self:GetCharacterDB()

    charDB.kills[instanceID] = charDB.kills[instanceID] or {}
    charDB.kills[instanceID][diffKey] = charDB.kills[instanceID][diffKey] or {}

    local now = Now()
    local savedInfo = charDB.saved[instanceID] and charDB.saved[instanceID][diffKey]
    local resolvedSavedID = savedID or (savedInfo and savedInfo.id)
    local resolvedExpiry = expiresAt
    if not resolvedExpiry then
        if savedInfo and savedInfo.expiresAt and savedInfo.expiresAt > now then
            resolvedExpiry = savedInfo.expiresAt
        elseif diffKey >= 2 or (inst and inst.isRaid) then
            resolvedExpiry = now + HEROIC_FALLBACK_TTL
        else
            resolvedExpiry = now + NORMAL_SESSION_TTL
        end
    end

    local prev = charDB.kills[instanceID][diffKey][bossID]
    charDB.kills[instanceID][diffKey][bossID] = {
        killedAt = now,
        expiresAt = resolvedExpiry,
        savedID = resolvedSavedID,
    }

    if not prev then
        FireEvent("LOCKOUT_UPDATED")
    end
    return true
end

function LockoutTracker:IsBossDefeated(instanceID, bossID, difficulty)
    if not instanceID or not bossID then
        return false
    end
    self:ClearExpired()
    local inst = ns.Data and ns.Data.InstanceByID and ns.Data.InstanceByID[instanceID]
    local diffKey = difficulty or self:GetActiveDifficulty(inst)
    local charDB = self:GetCharacterDB()
    local diffTable = charDB.kills[instanceID] and charDB.kills[instanceID][diffKey]
    if not diffTable then
        return false
    end
    local entry = diffTable[bossID]
    if not entry then
        return false
    end
    if entry.expiresAt and entry.expiresAt > 0 and Now() >= entry.expiresAt then
        diffTable[bossID] = nil
        return false
    end
    return true
end

function LockoutTracker:GetInstanceProgress(instanceID, difficulty)
    local inst = ns.Data and ns.Data.InstanceByID and ns.Data.InstanceByID[instanceID]
    if not inst or not inst.bosses then
        return 0, 0
    end
    local totalCount = #inst.bosses
    if totalCount == 0 then
        return 0, 0
    end
    local diffKey = difficulty or self:GetActiveDifficulty(inst)
    local defeatedCount = 0
    for _, boss in ipairs(inst.bosses) do
        if self:IsBossDefeated(instanceID, boss.id, diffKey) then
            defeatedCount = defeatedCount + 1
        end
    end
    return defeatedCount, totalCount
end

function LockoutTracker:IsInstanceLocked(instanceID, difficulty)
    if not instanceID then
        return false, 0
    end
    self:ClearExpired()
    local inst = ns.Data and ns.Data.InstanceByID and ns.Data.InstanceByID[instanceID]
    local diffKey = difficulty or self:GetActiveDifficulty(inst)
    local charDB = self:GetCharacterDB()
    local savedInfo = charDB.saved[instanceID] and charDB.saved[instanceID][diffKey]
    if not savedInfo or not savedInfo.locked then
        return false, 0
    end
    local remaining = (savedInfo.expiresAt or 0) - Now()
    if remaining <= 0 then
        charDB.saved[instanceID][diffKey] = nil
        return false, 0
    end
    return true, remaining
end

local function MatchBossByName(inst, encName)
    if not (inst and inst.bosses and type(encName) == "string") then
        return nil
    end
    local normEnc = NormalizeName(encName)
    for _, boss in ipairs(inst.bosses) do
        if boss.name == encName or NormalizeName(boss.name) == normEnc then
            return boss
        end
        if ns.L and ns.L.AllBossNames then
            for _, locName in ipairs(ns.L:AllBossNames(boss)) do
                if locName == encName or NormalizeName(locName) == normEnc then
                    return boss
                end
            end
        end
    end
    return nil
end

function LockoutTracker:ScanSavedInstances()
    if type(GetNumSavedInstances) ~= "function" or type(GetSavedInstanceInfo) ~= "function" then
        return
    end

    local charDB = self:GetCharacterDB()
    local now = Now()
    local activeSaved = {}
    local numSaved = GetNumSavedInstances() or 0
    local hasEncAPI = type(GetSavedInstanceEncounterInfo) == "function"
    local changed = self:ClearExpired()

    for i = 1, numSaved do
        local name, savedID, reset, difficulty, locked, extended, _, isRaid, maxPlayers, difficultyName, numEncounters = GetSavedInstanceInfo(i)
        local inst = self:ResolveInstanceByName(name)
        if inst and (locked or (reset and reset > 0)) then
            local diffKey = self:NormalizeDifficulty(inst, difficulty, false, 0)
            local expiresAt = (reset and reset > 0) and (now + reset) or (now + HEROIC_FALLBACK_TTL)

            activeSaved[inst.id] = activeSaved[inst.id] or {}
            activeSaved[inst.id][diffKey] = true

            charDB.saved[inst.id] = charDB.saved[inst.id] or {}
            charDB.saved[inst.id][diffKey] = {
                id = savedID,
                reset = reset or 0,
                expiresAt = expiresAt,
                locked = not not locked,
                extended = not not extended,
                isRaid = not not isRaid,
                maxPlayers = maxPlayers,
                difficultyName = difficultyName,
            }

            -- Sync existing combat-log kills with the authoritative savedID / reset timer
            local diffKills = charDB.kills[inst.id] and charDB.kills[inst.id][diffKey]
            if diffKills then
                for bossID, entry in pairs(diffKills) do
                    if entry.savedID and savedID and entry.savedID ~= savedID then
                        diffKills[bossID] = nil
                        changed = true
                    else
                        if not entry.savedID and (now - (entry.killedAt or 0)) <= 600 then
                            entry.savedID = savedID
                        end
                        entry.expiresAt = expiresAt
                    end
                end
            end

            -- Feature-gated: only exists if custom server / backport provides GetSavedInstanceEncounterInfo
            if hasEncAPI then
                local limit = tonumber(numEncounters) or 30
                for encIdx = 1, limit do
                    local encName, _, isKilled = GetSavedInstanceEncounterInfo(i, encIdx)
                    if not encName then
                        break
                    end
                    if isKilled then
                        local boss = MatchBossByName(inst, encName)
                        if boss then
                            charDB.kills[inst.id] = charDB.kills[inst.id] or {}
                            charDB.kills[inst.id][diffKey] = charDB.kills[inst.id][diffKey] or {}
                            if not charDB.kills[inst.id][diffKey][boss.id] then
                                changed = true
                            end
                            charDB.kills[inst.id][diffKey][boss.id] = {
                                killedAt = now,
                                expiresAt = expiresAt,
                                savedID = savedID,
                            }
                        end
                    end
                end
            end
        end
    end

    -- Purge previously saved-instance kills when their lockout no longer exists
    for instID, diffMap in pairs(charDB.saved) do
        if type(diffMap) == "table" then
            for diffKey, info in pairs(diffMap) do
                if not (activeSaved[instID] and activeSaved[instID][diffKey]) then
                    diffMap[diffKey] = nil
                    if charDB.kills[instID] and charDB.kills[instID][diffKey] then
                        for bossID, entry in pairs(charDB.kills[instID][diffKey]) do
                            if entry.savedID then
                                charDB.kills[instID][diffKey][bossID] = nil
                            end
                        end
                    end
                    changed = true
                end
            end
        end
    end

    if changed or numSaved > 0 then
        FireEvent("LOCKOUT_UPDATED")
    end
end

function LockoutTracker:RequestSavedInstanceRefresh()
    if type(RequestRaidInfo) ~= "function" then
        return
    end
    local clock = GetClock()
    if self._lastRaidInfoReq and (clock - self._lastRaidInfoReq) < RAID_INFO_THROTTLE then
        return
    end
    self._lastRaidInfoReq = clock
    RequestRaidInfo()
end

function LockoutTracker:OnCombatLogEvent(...)
    local _, subEvent, arg3, _, _, arg6, _, arg8 = ...
    if subEvent ~= "UNIT_DIED" then
        return
    end

    -- 3.3.5a passes sourceGUID as arg3 and destGUID as arg6 (no hideCaster).
    -- Guard defensively if a boolean hideCaster is ever injected by a backport/test.
    local destGUID = (type(arg3) == "boolean") and select(7, ...) or arg6
    local npcID = self:ParseNpcID(destGUID)
    if not npcID then
        return
    end

    local boss = self:ResolveBossByNpcID(npcID)
    if not boss or not boss.instanceID then
        return
    end

    local inst = ns.Data and ns.Data.InstanceByID and ns.Data.InstanceByID[boss.instanceID]
    local diffKey = 1
    if type(GetInstanceInfo) == "function" then
        local instName, instType, diffIndex, _, _, dynDiff, isDynamic, instMapID = GetInstanceInfo()
        local expectedMapID = inst and (inst.instanceMapID or inst.mapID)
        if instType == "party" or instType == "raid" then
            if expectedMapID and instMapID and instMapID > 0 and instMapID ~= expectedMapID then
                return
            end
            diffKey = self:NormalizeDifficulty(inst, diffIndex, isDynamic, dynDiff)
        elseif inst then
            diffKey = self:GetActiveDifficulty(inst)
        end
    elseif inst then
        diffKey = self:GetActiveDifficulty(inst)
    end

    self:MarkBossDefeated(boss.instanceID, boss.id, diffKey)

    if diffKey >= 2 or (inst and inst.isRaid) then
        self:RequestSavedInstanceRefresh()
    end
end

function LockoutTracker:OnSystemMessage(msg)
    if type(msg) ~= "string" then
        return
    end
    local pattern
    if type(INSTANCE_RESET_SUCCESS) == "string" then
        pattern = "^" .. INSTANCE_RESET_SUCCESS:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1"):gsub("%%%%s", "(.+)") .. "$"
    else
        pattern = "^(.+) has been reset%.$"
    end
    local resetName = msg:match(pattern)
    if not resetName then
        return
    end
    local inst = self:ResolveInstanceByName(resetName)
    if inst then
        local isRaid = inst.isRaid or (inst.maxPlayers and inst.maxPlayers > 5)
        if not isRaid then
            self:ClearInstanceKills(inst.id, 1)
        end
    end
end

function LockoutTracker:Init()
    if self._initialized then
        return
    end
    self._initialized = true

    self:GetCharacterDB()
    self:ClearExpired()

    if type(CreateFrame) ~= "function" then
        return
    end

    local eventFrame = CreateFrame("Frame")
    self.eventFrame = eventFrame
    eventFrame:RegisterEvent("ADDON_LOADED")
    eventFrame:RegisterEvent("PLAYER_LOGIN")
    eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
    eventFrame:RegisterEvent("UPDATE_INSTANCE_INFO")
    eventFrame:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
    eventFrame:RegisterEvent("CHAT_MSG_SYSTEM")
    eventFrame:RegisterEvent("PLAYER_DIFFICULTY_CHANGED")

    eventFrame:SetScript("OnEvent", function(_, event, ...)
        if event == "ADDON_LOADED" then
            local loadedAddon = ...
            if loadedAddon == addonName then
                LockoutTracker:GetCharacterDB()
                LockoutTracker:ClearExpired()
            end
        elseif event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
            LockoutTracker:BuildFallbackIndexes()
            LockoutTracker:ClearExpired()
            LockoutTracker:ScanSavedInstances()
            LockoutTracker:RequestSavedInstanceRefresh()
        elseif event == "UPDATE_INSTANCE_INFO" then
            LockoutTracker:ScanSavedInstances()
        elseif event == "COMBAT_LOG_EVENT_UNFILTERED" then
            LockoutTracker:OnCombatLogEvent(...)
        elseif event == "CHAT_MSG_SYSTEM" then
            LockoutTracker:OnSystemMessage(...)
        elseif event == "PLAYER_DIFFICULTY_CHANGED" then
            FireEvent("LOCKOUT_UPDATED")
        end
    end)
end

LockoutTracker:Init()
