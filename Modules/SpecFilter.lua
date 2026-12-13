local addonName, ns = ...
ns = ns or {}

local SpecFilter = {}
ns.SpecFilter = SpecFilter

local CLASS_NAMES = {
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

local ARMOR_RANK = {
    ["Cloth"]   = 1,
    ["Leather"] = 2,
    ["Mail"]    = 3,
    ["Plate"]   = 4,
}

-- Pure-armor class group bitmasks (Priest+Mage+Warlock, Rogue+Druid, Hunter+Shaman)
local ARMOR_GROUP_MASK = {
    ["Cloth"]   = 16 + 128 + 256, -- 400
    ["Leather"] = 8 + 512,        -- 520
    ["Mail"]    = 4 + 64,         -- 68
}

local CLASS_MAX_ARMOR_RANK = {
    WARRIOR     = 4,
    PALADIN     = 4,
    DEATHKNIGHT = 4,
    HUNTER      = 3,
    SHAMAN      = 3,
    ROGUE       = 2,
    DRUID       = 2,
    PRIEST      = 1,
    MAGE        = 1,
    WARLOCK     = 1,
}

local SUBCLASS_ALIAS = {
    ["cloth"] = "Cloth",
    ["leather"] = "Leather",
    ["mail"] = "Mail",
    ["plate"] = "Plate",
    ["shield"] = "Shields",
    ["shields"] = "Shields",
    ["libram"] = "Librams",
    ["librams"] = "Librams",
    ["idol"] = "Idols",
    ["idols"] = "Idols",
    ["totem"] = "Totems",
    ["totems"] = "Totems",
    ["sigil"] = "Sigils",
    ["sigils"] = "Sigils",
    ["one-handed axes"] = "One-Handed Axes",
    ["1h axes"] = "One-Handed Axes",
    ["two-handed axes"] = "Two-Handed Axes",
    ["2h axes"] = "Two-Handed Axes",
    ["one-handed maces"] = "One-Handed Maces",
    ["1h maces"] = "One-Handed Maces",
    ["two-handed maces"] = "Two-Handed Maces",
    ["2h maces"] = "Two-Handed Maces",
    ["one-handed swords"] = "One-Handed Swords",
    ["1h swords"] = "One-Handed Swords",
    ["two-handed swords"] = "Two-Handed Swords",
    ["2h swords"] = "Two-Handed Swords",
    ["polearm"] = "Polearms",
    ["polearms"] = "Polearms",
    ["staff"] = "Staves",
    ["staves"] = "Staves",
    ["fist"] = "Fist Weapons",
    ["fist weapons"] = "Fist Weapons",
    ["dagger"] = "Daggers",
    ["daggers"] = "Daggers",
    ["bow"] = "Bows",
    ["bows"] = "Bows",
    ["crossbow"] = "Crossbows",
    ["crossbows"] = "Crossbows",
    ["gun"] = "Guns",
    ["guns"] = "Guns",
    ["thrown"] = "Thrown",
    ["wand"] = "Wands",
    ["wands"] = "Wands",
}

local RESTRICTED_WEAPON_AND_RELIC_SUBCLASSES = {
    ["Shields"] = true,
    ["Librams"] = true,
    ["Idols"] = true,
    ["Totems"] = true,
    ["Sigils"] = true,
    ["One-Handed Axes"] = true,
    ["Two-Handed Axes"] = true,
    ["One-Handed Maces"] = true,
    ["Two-Handed Maces"] = true,
    ["One-Handed Swords"] = true,
    ["Two-Handed Swords"] = true,
    ["Polearms"] = true,
    ["Staves"] = true,
    ["Fist Weapons"] = true,
    ["Daggers"] = true,
    ["Bows"] = true,
    ["Crossbows"] = true,
    ["Guns"] = true,
    ["Thrown"] = true,
    ["Wands"] = true,
}

-- Verified WotLK 3.3.5a weapon, shield, and relic proficiencies per class
local CLASS_PROFICIENCY = {
    WARRIOR = {
        ["Shields"] = true,
        ["One-Handed Axes"] = true, ["Two-Handed Axes"] = true,
        ["One-Handed Maces"] = true, ["Two-Handed Maces"] = true,
        ["One-Handed Swords"] = true, ["Two-Handed Swords"] = true,
        ["Polearms"] = true, ["Staves"] = true,
        ["Fist Weapons"] = true, ["Daggers"] = true,
        ["Bows"] = true, ["Crossbows"] = true, ["Guns"] = true, ["Thrown"] = true,
    },
    PALADIN = {
        ["Shields"] = true, ["Librams"] = true,
        ["One-Handed Axes"] = true, ["Two-Handed Axes"] = true,
        ["One-Handed Maces"] = true, ["Two-Handed Maces"] = true,
        ["One-Handed Swords"] = true, ["Two-Handed Swords"] = true,
        ["Polearms"] = true,
    },
    DEATHKNIGHT = {
        ["Sigils"] = true,
        ["One-Handed Axes"] = true, ["Two-Handed Axes"] = true,
        ["One-Handed Maces"] = true, ["Two-Handed Maces"] = true,
        ["One-Handed Swords"] = true, ["Two-Handed Swords"] = true,
        ["Polearms"] = true,
    },
    HUNTER = {
        ["One-Handed Axes"] = true, ["Two-Handed Axes"] = true,
        ["One-Handed Swords"] = true, ["Two-Handed Swords"] = true,
        ["Polearms"] = true, ["Staves"] = true,
        ["Fist Weapons"] = true, ["Daggers"] = true,
        ["Bows"] = true, ["Crossbows"] = true, ["Guns"] = true,
    },
    SHAMAN = {
        ["Shields"] = true, ["Totems"] = true,
        ["One-Handed Axes"] = true, ["Two-Handed Axes"] = true,
        ["One-Handed Maces"] = true, ["Two-Handed Maces"] = true,
        ["Staves"] = true, ["Fist Weapons"] = true, ["Daggers"] = true,
    },
    ROGUE = {
        ["One-Handed Axes"] = true, ["One-Handed Maces"] = true, ["One-Handed Swords"] = true,
        ["Fist Weapons"] = true, ["Daggers"] = true,
        ["Bows"] = true, ["Crossbows"] = true, ["Guns"] = true, ["Thrown"] = true,
    },
    DRUID = {
        ["Idols"] = true,
        ["One-Handed Maces"] = true, ["Two-Handed Maces"] = true,
        ["Polearms"] = true, ["Staves"] = true,
        ["Fist Weapons"] = true, ["Daggers"] = true,
    },
    PRIEST = {
        ["One-Handed Maces"] = true, ["Staves"] = true, ["Daggers"] = true, ["Wands"] = true,
    },
    MAGE = {
        ["One-Handed Swords"] = true, ["Staves"] = true, ["Daggers"] = true, ["Wands"] = true,
    },
    WARLOCK = {
        ["One-Handed Swords"] = true, ["Staves"] = true, ["Daggers"] = true, ["Wands"] = true,
    },
}

local SLOT_FILTER_MAP = nil
local function GetSlotFilterMap()
    if SLOT_FILTER_MAP then
        return SLOT_FILTER_MAP
    end
    SLOT_FILTER_MAP = {}
    if ns.Schema and ns.Schema.SLOT_FILTERS then
        for _, entry in ipairs(ns.Schema.SLOT_FILTERS) do
            SLOT_FILTER_MAP[entry.key] = entry
        end
    end
    return SLOT_FILTER_MAP
end

local function NormalizeSubClass(subClass)
    if type(subClass) ~= "string" or subClass == "" then
        return ""
    end
    local canon = (ns.L and ns.L.CanonicalSubClass and ns.L:CanonicalSubClass(subClass)) or subClass
    return SUBCLASS_ALIAS[string.lower(canon)] or canon
end

local function ExtractItemFields(itemMeta)
    if type(itemMeta) ~= "table" then
        return nil
    end
    if itemMeta.equipLoc ~= nil or itemMeta.subClass ~= nil or itemMeta.canonicalSubClass ~= nil or itemMeta.roleMask ~= nil or itemMeta.classMask ~= nil or itemMeta.name ~= nil then
        return {
            equipLoc  = itemMeta.equipLoc or "",
            subClass  = NormalizeSubClass(itemMeta.canonicalSubClass or itemMeta.subClass),
            classMask = itemMeta.classMask or 1023,
            roleMask  = itemMeta.roleMask or 7,
        }
    end
    -- Positional compact format { name, quality, icon, ilvl, equipLoc, subClass, classMask, roleMask }
    return {
        equipLoc  = itemMeta[5] or "",
        subClass  = NormalizeSubClass(itemMeta[6]),
        classMask = itemMeta[7] or 1023,
        roleMask  = itemMeta[8] or 7,
    }
end

function SpecFilter:GetClassName(classToken)
    if ns.L and ns.L.ClassName then
        return ns.L:ClassName(classToken)
    end
    if not classToken or classToken == "ALL" then
        return "All Classes"
    end
    if LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[classToken] then
        return LOCALIZED_CLASS_NAMES_MALE[classToken]
    end
    return CLASS_NAMES[classToken] or classToken
end

function SpecFilter:GetSpecInfo(classToken, specTab)
    if not classToken or not specTab or not ns.Schema or not ns.Schema.CLASS_SPECS then
        return nil
    end
    local specs = ns.Schema.CLASS_SPECS[classToken]
    if not specs then
        return nil
    end
    return specs[specTab]
end

function SpecFilter:GetRoleForSpec(classToken, specTab)
    local info = self:GetSpecInfo(classToken, specTab)
    if info and info.role then
        return info.role
    end
    return 7
end

-- Strictly 3.3.5a compliant: UnitClass + GetTalentTabInfo(..., GetActiveTalentGroup())
function SpecFilter:GetPlayerClassAndSpec()
    local classToken = "WARRIOR"
    if UnitClass then
        local _, token = UnitClass("player")
        if token then
            classToken = token
        end
    end

    local bestTab = 1
    local bestPoints = -1
    if GetNumTalentTabs and GetTalentTabInfo then
        local activeGroup = (GetActiveTalentGroup and GetActiveTalentGroup()) or 1
        local numTabs = GetNumTalentTabs() or 0
        for i = 1, numTabs do
            local _, _, pointsSpent = GetTalentTabInfo(i, false, false, activeGroup)
            pointsSpent = tonumber(pointsSpent) or 0
            if pointsSpent > bestPoints then
                bestPoints = pointsSpent
                bestTab = i
            end
        end
    end

    return classToken, bestTab
end

function SpecFilter:MatchesItem(itemMeta, filterState)
    local item = ExtractItemFields(itemMeta)
    if not item then
        return false
    end
    if type(filterState) ~= "table" then
        return true
    end

    -- 1. Slot filter
    local slotKey = filterState.slotKey
    if slotKey and slotKey ~= "ALL" then
        local slotMap = GetSlotFilterMap()
        local slotDef = slotMap[slotKey]
        if slotDef and slotDef.invTypes then
            if not slotDef.invTypes[item.equipLoc] then
                return false
            end
        end
    end

    -- 2. Role filter (explicit roleMask overrides spec-inferred role; if roleMask is nil & specTab is set, infer role)
    local wantedRole = filterState.roleMask
    if wantedRole == nil and filterState.classToken and filterState.classToken ~= "ALL" and filterState.specTab then
        wantedRole = self:GetRoleForSpec(filterState.classToken, filterState.specTab)
    end
    if wantedRole and wantedRole > 0 and wantedRole < 7 then
        if not ns.Utils.HasAnyBit(item.roleMask, wantedRole) then
            return false
        end
    end

    -- 3. Class + Lower Armor + Weapon/Relic proficiency filter
    local classToken = filterState.classToken
    if classToken and classToken ~= "ALL" then
        local classBit = ns.Schema and ns.Schema.CLASS_BIT and ns.Schema.CLASS_BIT[classToken]
        local classMaxRank = CLASS_MAX_ARMOR_RANK[classToken]
        -- Note: Cloaks have subClass == "Cloth" in WoW 3.3.5a and are worn by all classes!
        local isCloak = (item.equipLoc == "INVTYPE_CLOAK")
        local armorRank = (not isCloak) and ARMOR_RANK[item.subClass] or nil

        if armorRank and classMaxRank then
            if armorRank > classMaxRank then
                return false
            end
            if armorRank < classMaxRank and not filterState.includeLowerArmor then
                return false
            end
        end

        if classBit and item.classMask < 1023 then
            if not ns.Utils.HasAnyBit(item.classMask, classBit) then
                -- Allow lower-armor generic cloth/leather/mail when Include Lower Armor is enabled
                local allowLowerGroup = filterState.includeLowerArmor
                    and armorRank
                    and classMaxRank
                    and (armorRank < classMaxRank)
                    and (ARMOR_GROUP_MASK[item.subClass] == item.classMask)
                if not allowLowerGroup then
                    return false
                end
            end
        end

        if not isCloak and RESTRICTED_WEAPON_AND_RELIC_SUBCLASSES[item.subClass] then
            local prof = CLASS_PROFICIENCY[classToken]
            if prof and not prof[item.subClass] then
                return false
            end
        end
    end

    return true
end
