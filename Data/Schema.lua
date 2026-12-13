local addonName, ns = ...

local Schema = {}
ns.Schema = Schema

Schema.EXPANSIONS = {
    CLASSIC = 1,
    TBC     = 2,
    WOTLK   = 3,
}

Schema.EXPANSION_NAMES = {
    [1] = "Classic",
    [2] = "The Burning Crusade",
    [3] = "Wrath of the Lich King",
}

Schema.DIFFICULTY = {
    NORMAL       = 1,
    HEROIC       = 2,
    RAID_10N     = 1,
    RAID_25N     = 2,
    RAID_10H     = 3,
    RAID_25H     = 4,
}

Schema.DIFFICULTY_NAMES = {
    [1] = "5-Player Normal",
    [2] = "5-Player Heroic",
}

Schema.RAID_DIFFICULTY_NAMES = {
    [1] = "10-Player Normal",
    [2] = "25-Player Normal",
    [3] = "10-Player Heroic",
    [4] = "25-Player Heroic",
}

Schema.RAID_DIFFICULTY_SHORT = {
    [1] = "10N",
    [2] = "25N",
    [3] = "10H",
    [4] = "25H",
}

Schema.ROLE = {
    TANK    = 1,
    HEALER  = 2,
    DAMAGER = 4,
    ALL     = 7,
}

Schema.ROLE_INFO = {
    [1] = {
        key = "TANK",
        label = "Tank",
        texCoord = { 0, 19/64, 22/64, 41/64 },
        color = { 0.35, 0.68, 1.0 },
    },
    [2] = {
        key = "HEALER",
        label = "Healer",
        texCoord = { 20/64, 39/64, 1/64, 20/64 },
        color = { 0.25, 0.92, 0.45 },
    },
    [4] = {
        key = "DAMAGER",
        label = "Damage",
        texCoord = { 20/64, 39/64, 22/64, 41/64 },
        color = { 1.0, 0.35, 0.32 },
    },
}

-- Class bitmask constants (10 classes in 3.3.5a)
Schema.CLASS_BIT = {
    WARRIOR     = 1,
    PALADIN     = 2,
    HUNTER      = 4,
    ROGUE       = 8,
    PRIEST      = 16,
    DEATHKNIGHT = 32,
    SHAMAN      = 64,
    MAGE        = 128,
    WARLOCK     = 256,
    DRUID       = 512,
    ALL         = 1023,
}

Schema.CLASS_ORDER = {
    "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST",
    "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK", "DRUID",
}

-- Spec metadata aligned to 3.3.5a talent tab indices (1..3)
Schema.CLASS_SPECS = {
    WARRIOR     = { { tab = 1, name = "Arms", role = 4 }, { tab = 2, name = "Fury", role = 4 }, { tab = 3, name = "Protection", role = 1 } },
    PALADIN     = { { tab = 1, name = "Holy", role = 2 }, { tab = 2, name = "Protection", role = 1 }, { tab = 3, name = "Retribution", role = 4 } },
    HUNTER      = { { tab = 1, name = "Beast Mastery", role = 4 }, { tab = 2, name = "Marksmanship", role = 4 }, { tab = 3, name = "Survival", role = 4 } },
    ROGUE       = { { tab = 1, name = "Assassination", role = 4 }, { tab = 2, name = "Combat", role = 4 }, { tab = 3, name = "Subtlety", role = 4 } },
    PRIEST      = { { tab = 1, name = "Discipline", role = 2 }, { tab = 2, name = "Holy", role = 2 }, { tab = 3, name = "Shadow", role = 4 } },
    DEATHKNIGHT = { { tab = 1, name = "Blood", role = 5 }, { tab = 2, name = "Frost", role = 5 }, { tab = 3, name = "Unholy", role = 5 } },
    SHAMAN      = { { tab = 1, name = "Elemental", role = 4 }, { tab = 2, name = "Enhancement", role = 4 }, { tab = 3, name = "Restoration", role = 2 } },
    MAGE        = { { tab = 1, name = "Arcane", role = 4 }, { tab = 2, name = "Fire", role = 4 }, { tab = 3, name = "Frost", role = 4 } },
    WARLOCK     = { { tab = 1, name = "Affliction", role = 4 }, { tab = 2, name = "Demonology", role = 4 }, { tab = 3, name = "Destruction", role = 4 } },
    DRUID       = { { tab = 1, name = "Balance", role = 4 }, { tab = 2, name = "Feral Combat", role = 5 }, { tab = 3, name = "Restoration", role = 2 } },
}

Schema.SLOT_FILTERS = {
    { key = "ALL",      label = "All Slots" },
    { key = "HEAD",     label = "Head",        invTypes = { INVTYPE_HEAD = true } },
    { key = "NECK",     label = "Neck",        invTypes = { INVTYPE_NECK = true } },
    { key = "SHOULDER", label = "Shoulder",    invTypes = { INVTYPE_SHOULDER = true } },
    { key = "BACK",     label = "Back",        invTypes = { INVTYPE_CLOAK = true } },
    { key = "CHEST",    label = "Chest",       invTypes = { INVTYPE_CHEST = true, INVTYPE_ROBE = true } },
    { key = "WRIST",    label = "Wrist",       invTypes = { INVTYPE_WRIST = true } },
    { key = "HANDS",    label = "Hands",       invTypes = { INVTYPE_HAND = true } },
    { key = "WAIST",    label = "Waist",       invTypes = { INVTYPE_WAIST = true } },
    { key = "LEGS",     label = "Legs",        invTypes = { INVTYPE_LEGS = true } },
    { key = "FEET",     label = "Feet",        invTypes = { INVTYPE_FEET = true } },
    { key = "FINGER",   label = "Finger",      invTypes = { INVTYPE_FINGER = true } },
    { key = "TRINKET",  label = "Trinket",     invTypes = { INVTYPE_TRINKET = true } },
    { key = "WEAPON",   label = "Weapons",     invTypes = { INVTYPE_WEAPON = true, INVTYPE_2HWEAPON = true, INVTYPE_WEAPONMAINHAND = true, INVTYPE_WEAPONOFFHAND = true, INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true } },
    { key = "OFFHAND",  label = "Off-Hand / Shield", invTypes = { INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true, INVTYPE_RELIC = true } },
    { key = "OTHER",    label = "Mounts / Recipes / Misc", invTypes = { INVTYPE_BAG = true, INVTYPE_NON_EQUIP = true, [""] = true } },
}

-- Shared container populated by Data/WotLK.lua, Data/TBC.lua, Data/Classic.lua, Data/ItemMeta.lua
ns.Data = ns.Data or {
    Instances = {},
    InstanceByID = {},
    InstanceByMapID = {},
    InstanceByMapFile = {},
    InstanceByZoneName = {},
    BossByID = {},
    BossByNpcID = {},
    ItemMeta = {},
}

function ns.RegisterInstance(inst)
    table.insert(ns.Data.Instances, inst)
    ns.Data.InstanceByID[inst.id] = inst
    if inst.mapID and inst.mapID > 0 then
        ns.Data.InstanceByMapID[inst.mapID] = inst
    end
    if inst.mapFile and inst.mapFile ~= "" then
        ns.Data.InstanceByMapFile[inst.mapFile] = inst
    end
    if inst.name then
        ns.Data.InstanceByZoneName[inst.name] = inst
    end
    if ns.L and ns.L.AllInstanceNames then
        for _, locName in ipairs(ns.L:AllInstanceNames(inst)) do
            ns.Data.InstanceByZoneName[locName] = inst
        end
    end
    if inst.aliases then
        for _, alias in ipairs(inst.aliases) do
            ns.Data.InstanceByZoneName[alias] = inst
        end
    end
    if inst.bosses then
        for _, boss in ipairs(inst.bosses) do
            boss.instanceID = inst.id
            ns.Data.BossByID[boss.id] = boss
            if boss.npcID then
                ns.Data.BossByNpcID[boss.npcID] = boss
            end
        end
    end
end
