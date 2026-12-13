-- Headless WoW 3.3.5a End-to-End Integration Test Harness for RetailJournal335
-- Executed inside Fengari Lua VM via tests/run_all.js

local assertCount = 0
local function check(cond, msg)
    assertCount = assertCount + 1
    if not cond then
        error("ASSERTION FAILED: " .. tostring(msg), 2)
    end
end

local ns = _G.__RJ335_NS
assert(ns, "Addon namespace missing")
check(ns.Version == "1.2.0", "Expected addon version 1.2.0, got " .. tostring(ns.Version))

-------------------------------------------------------------------------------
-- 1. Dataset Integrity Assertions (All 61 LFG Dungeons from Classic to WotLK)
-------------------------------------------------------------------------------
local expCounts = { [1] = 0, [2] = 0, [3] = 0 }
local totalBosses, totalLoot, zeroLootBosses = 0, 0, {}

check(#ns.Data.Instances == 84, "Expected 84 Classic+TBC+WotLK dungeons & raids, got " .. tostring(#ns.Data.Instances))

for _, inst in ipairs(ns.Data.Instances) do
    local exp = ns.Utils.NormalizeExpansion(inst)
    expCounts[exp] = (expCounts[exp] or 0) + 1
    check(inst.bosses and #inst.bosses >= 1, "Instance has no bosses: " .. tostring(inst.id))
    for _, b in ipairs(inst.bosses) do
        totalBosses = totalBosses + 1
        check(type(b.portraitIcon) == "string" and b.portraitIcon ~= "", "Missing portraitIcon for " .. tostring(b.id))
        check(not b.portraitIcon:find("QuestionMark"), "QuestionMark portrait on " .. tostring(b.id))
        check(b.floor >= 1 and b.floor <= #inst.floors, "Invalid floor on " .. tostring(b.id))
        check(b.x >= 0.05 and b.x <= 0.95 and b.y >= 0.05 and b.y <= 0.95, "Out of bounds coord on " .. tostring(b.id))
        check(b.abilities and #b.abilities >= 1, "Missing abilities on " .. tostring(b.id))
        if #b.loot == 0 then
            table.insert(zeroLootBosses, b.id)
        end
        for _, drop in ipairs(b.loot) do
            totalLoot = totalLoot + 1
            check(ns.Data.ItemMeta[drop.itemID] ~= nil, "Missing ItemMeta for itemID " .. tostring(drop.itemID))
        end
    end
end

check(expCounts[1] == 34, "Expected 34 Classic instances (29 dungeons + 5 raids), got " .. tostring(expCounts[1]))
check(expCounts[2] == 25, "Expected 25 TBC instances (16 dungeons + 9 raids), got " .. tostring(expCounts[2]))
check(expCounts[3] == 25, "Expected 25 WotLK instances (16 dungeons + 9 raids), got " .. tostring(expCounts[3]))
check(#zeroLootBosses == 0, "Bosses with 0 loot: " .. table.concat(zeroLootBosses, ", "))
check(totalBosses == 459, "Expected 459 bosses (306 dungeon + 153 raid), got " .. tostring(totalBosses))
check(totalLoot >= 7000, "Expected >= 7000 loot drops, got " .. tostring(totalLoot))

-------------------------------------------------------------------------------
-- 2. Lifecycle Boot: ADDON_LOADED + PLAYER_LOGIN + Keybind + Slash Commands
-------------------------------------------------------------------------------
__MockFireWoWEvent("ADDON_LOADED", "RetailJournal335")
__MockFireWoWEvent("PLAYER_LOGIN")

check(type(RetailJournal335DB) == "table", "RetailJournal335DB initialized")
check(_G["RetailJournal335MinimapButton"] ~= nil, "Minimap button created")
check(_G["RetailJournal335WorldMapButton"] ~= nil, "WorldMap Adventure Guide button created")
check(GetBindingAction("SHIFT-J") == "TOGGLERETAILJOURNAL335", "Shift-J default keybind registered")

SlashCmdList["RETAILJOURNAL335"]("utgarde keep")
check(_G["RetailJournal335Frame"] and _G["RetailJournal335Frame"]:IsShown(), "/rj <instance> opens MainFrame")

-------------------------------------------------------------------------------
-- 3. WorldMap Boss Portrait Pin -> OpenEncounter -> Loot & Role-Badged Buttons
-------------------------------------------------------------------------------
-- Simulate opening WorldMap on The Nexus (520 + 1 = 521 for GetCurrentMapAreaID quirk!)
__MockSetWorldMap("TheNexus", 521, 1, true)
WorldMapFrame:Show()
WorldMapFrame_Update()

local visiblePins = {}
for _, pin in ipairs(ns.WorldMapHook.pins or {}) do
    if pin:IsShown() then
        table.insert(visiblePins, pin)
    end
end
check(#visiblePins == 5, "The Nexus should display 5 boss portrait pins on WorldMap, got " .. tostring(#visiblePins))

local telestraPin = nil
for _, p in ipairs(visiblePins) do
    local pTex = p.portrait and (p.portrait._portraitPath or (p.portrait.GetTexture and p.portrait:GetTexture()))
    check(p.portrait and pTex and pTex:find("Textures\\Portraits\\", 1, true) and not pTex:find("QuestionMark", 1, true), "Pin must use unified circular portrait texture")
    if p.boss and p.boss.name == "Grand Magus Telestra" then
        telestraPin = p
    end
end
check(telestraPin ~= nil, "Grand Magus Telestra portrait pin found on The Nexus map")

-- Hover tooltip check
telestraPin:GetScript("OnEnter")(telestraPin)
check(WorldMapTooltip:IsShown() and WorldMapTooltip._title == "Grand Magus Telestra", "Boss pin hover displays boss name tooltip")
telestraPin:GetScript("OnLeave")(telestraPin)

-- Click boss portrait pin -> closes fullscreen WorldMap & opens Loot Table + Role-Badged Buttons
telestraPin:GetScript("OnClick")(telestraPin, "LeftButton")
check(not WorldMapFrame:IsShown(), "Clicking pin closes fullscreen WorldMap")
check(_G["RetailJournal335Frame"]:IsShown(), "Clicking pin opens Adventure Guide")

local instView = ns.UI._controller and ns.UI._controller.frame
check(instView ~= nil, "MainFrame controller available")

-- Verify Role-Badged Filter Buttons (Tank=1, Healer=2, Damage=4, All=7) on LootPanel & Abilities
local telestra = ns.Data.BossByID["the_nexus__grand_magus_telestra"]
local tankCount, healCount, dpsCount = 0, 0, 0
for _, drop in ipairs(telestra.loot) do
    local d = ns.ItemCache:GetItemData(drop.itemID)
    if ns.SpecFilter:MatchesItem(d, { roleMask = 1, classToken = "ALL" }) then tankCount = tankCount + 1 end
    if ns.SpecFilter:MatchesItem(d, { roleMask = 2, classToken = "ALL" }) then healCount = healCount + 1 end
    if ns.SpecFilter:MatchesItem(d, { roleMask = 4, classToken = "ALL" }) then dpsCount = dpsCount + 1 end
end
check(dpsCount > 0 and (tankCount + healCount) > 0, "Telestra loot matches role-badged filters")

-------------------------------------------------------------------------------
-- 4. WotLK SpecFilter (3.3.5a GetTalentTabInfo, Lower Armor Toggle)
-------------------------------------------------------------------------------
__MockSetPlayerSpec("PALADIN", { 51, 20, 0 }) -- Holy Paladin (Tab 1)
local cls, tab = ns.SpecFilter:GetPlayerClassAndSpec()
check(cls == "PALADIN" and tab == 1, "Detected Holy Paladin via 3.3.5a GetTalentTabInfo")

-- Cloth spellpower item should only match Holy Paladin when includeLowerArmor = true
local clothMeta = { "Robes of the Cheating Heart", 4, "INV_Chest_Cloth_01", 219, "INVTYPE_CHEST", "Cloth", 1023, 6 }
check(not ns.SpecFilter:MatchesItem(clothMeta, { classToken = "PALADIN", roleMask = 2, includeLowerArmor = false }), "Cloth excluded for Plate without Lower Armor")
check(ns.SpecFilter:MatchesItem(clothMeta, { classToken = "PALADIN", roleMask = 2, includeLowerArmor = true }), "Cloth included for Holy Paladin with Lower Armor")

-- Plate tank shield item matches Paladin Tank
local shieldMeta = { "Splintered Door of the Citadel", 4, "INV_Shield_62", 219, "INVTYPE_SHIELD", "Shields", 1023, 1 }
check(ns.SpecFilter:MatchesItem(shieldMeta, { classToken = "PALADIN", roleMask = 1, includeLowerArmor = false }), "Tank Shield matches Protection Paladin")

-------------------------------------------------------------------------------
-- 5. Safe 3.3.5a ItemCache & Uncached Tooltip Auto-Refresh
-------------------------------------------------------------------------------
__MockClearItemCache()
local uncached = ns.ItemCache:GetItemData(37179)
check(uncached ~= nil and not uncached.cached and uncached.name == "Infantry Assault Blade", "Uncached item renders immediately from ItemMeta")

local tipOwner = CreateFrame("Button", nil, UIParent)
ns.ItemCache:ShowTooltip(tipOwner, 37179, "ANCHOR_RIGHT")
check(GameTooltip:IsShown(), "Fallback tooltip displays immediately for uncached item")

-- Advance hidden OnUpdate queue past QUERY_INTERVAL (0.09s) -> warms item & refreshes tooltip
__MockTickItemCache(0.15)
__MockSeedServerItem(37179, "Infantry Assault Blade", 3, 200, "One-Hand", "One-Handed Swords", "INVTYPE_WEAPON", "INV_Sword_122")
__MockTickItemCache(0.15)
local nowCached = ns.ItemCache:GetItemData(37179)
check(nowCached.cached and nowCached.link ~= nil, "ItemCache warmed item via SetHyperlink without GET_ITEM_INFO_RECEIVED")

-------------------------------------------------------------------------------
-- 6. Classic Fallback Map + WDM Detection + Outdoor Portal Pins
-------------------------------------------------------------------------------
check(not ns.WorldMapHook:HasWDM(), "Stock 3.3.5a has HasWDM() == false")
local mapWidget = ns.DungeonMapView:Create(UIParent)
mapWidget:SetInstance("scarlet_monastery_cathedral")
local instIdLoaded, floorLoaded = mapWidget:GetInstance()
check(instIdLoaded == "scarlet_monastery_cathedral" and floorLoaded == 4, "Scarlet Monastery Cathedral starts on defaultFloor 4")
check(mapWidget.fallbackTex:IsShown() and #mapWidget.pins >= 3, "Classic fallback schematic & boss portrait pins rendered")

-- Outdoor portal pins in Tirisfal Glades (4 SM wings clustered)
__MockSetWorldMap("Tirisfal", 21, 0, false) -- WMA 20 + 1 = 21
WorldMapFrame:Show()
WorldMapFrame_Update()
local portalCount = 0
for _, p in ipairs(ns.ZonePortalPins.pins or {}) do
    if p:IsShown() then portalCount = portalCount + 1 end
end
check(portalCount == 1, "Tirisfal Glades clusters 4 Scarlet Monastery wings into 1 hub portal pin, got " .. tostring(portalCount))

-------------------------------------------------------------------------------
-- 7. LockoutTracker CLEU UNIT_DIED + Boss Defeated Badges
-------------------------------------------------------------------------------
-- Prince Keleseth npcID = 23953 = 0x5D91 -> 3.3.5a creature GUID: 0xF130005D91000042
__MockSetInstanceContext("Utgarde Keep", 1, 574)
__MockFireWoWEvent("COMBAT_LOG_EVENT_UNFILTERED", 0, "UNIT_DIED", "0x0", "", 0, "0xF130005D91000042", "Prince Keleseth", 0)
check(ns.LockoutTracker:IsBossDefeated("utgarde_keep", "utgarde_keep__prince_keleseth", 1), "CLEU UNIT_DIED marks Prince Keleseth defeated")
local defCnt, totCnt = ns.LockoutTracker:GetInstanceProgress("utgarde_keep", 1)
check(defCnt == 1 and totCnt == 3, "Utgarde Keep progress updated to 1/3 defeated")

-------------------------------------------------------------------------------
-- 10. Unified Portraits, Dungeon Photo Banners & Multi-Wing Feralas/Blackrock Hub Selection
-------------------------------------------------------------------------------
for _, inst in ipairs(ns.Data.Instances) do
    check(type(inst.cardArt) == "string" and inst.cardArt:find("Textures\\Banners\\" .. inst.id, 1, true), "Instance banner set for " .. inst.id)
    for _, b in ipairs(inst.bosses) do
        local p = ns.Utils.GetBossPortrait(b)
        check(type(p) == "string" and p:find("Textures\\Portraits\\" .. b.id, 1, true), "Unified circular portrait set for " .. b.id)
    end
end

WorldMapFrame:Show()
__MockSetWorldMap("Feralas", 121, 0)
WorldMapFrame_Update()
check(ns.ZonePortalPins.pins[1] and ns.ZonePortalPins.pins[1]:IsShown() and #ns.ZonePortalPins.pins[1].entries == 3, "Feralas bundles all 3 Dire Maul wings")
ns.ZonePortalPins.pins[1]:Click()
check(ns.ZonePortalPins.hubMenu and ns.ZonePortalPins.hubMenu:IsShown(), "Dire Maul multi-wing selector opens on World Map")
ns.ZonePortalPins.hubMenu.buttons[2].mapBtn:Click()
check(ns.WorldMapHook.wingBar and ns.WorldMapHook.wingBar:IsShown(), "World Map wing switcher shown on Dire Maul map")

__MockSetWorldMap("BurningSteppes", 29, 0)
WorldMapFrame_Update()
check(ns.ZonePortalPins.pins[1] and #ns.ZonePortalPins.pins[1].entries >= 6, "Blackrock Mountain exposes all 6 BRD/LBRS/UBRS/MC/BWL instances")

-------------------------------------------------------------------------------
-- 11. Raid Support: Classic/TBC/WotLK Raids, 4-Diff Loot & Multi-Diff Lockouts
-------------------------------------------------------------------------------
local raidCount, totalRaidBosses = 0, 0
for _, inst in ipairs(ns.Data.Instances) do
    if inst.isRaid then
        raidCount = raidCount + 1
        totalRaidBosses = totalRaidBosses + #inst.bosses
    end
end
check(raidCount == 23, "Expected 23 Blizzlike raids across Classic/TBC/WotLK, got " .. tostring(raidCount))
check(totalRaidBosses == 153, "Expected 153 raid encounters, got " .. tostring(totalRaidBosses))

local icc = ns.Data.InstanceByID["icecrown_citadel"]
check(icc ~= nil and ns.Utils.IsRaidInstance(icc) and #ns.Utils.GetInstanceDifficulties(icc) == 4, "ICC exposes 4 raid difficulties (10N/25N/10H/25H)")
check(not ns.Utils.IsHeroicDifficulty(icc, 2), "Raid difficulty 2 (25N) is NOT flagged heroic")
check(ns.Utils.IsHeroicDifficulty(icc, 3) and ns.Utils.IsHeroicDifficulty(icc, 4), "Raid difficulties 3/4 (10H/25H) flagged heroic")
check(ns.Utils.GetDifficultyLabel(icc, 1, true) == "10N" and ns.Utils.GetDifficultyLabel(icc, 4, true) == "25H", "Short difficulty labels map to 10N..25H")

local lk = ns.Data.BossByID["icecrown_citadel__the_lich_king"]
check(lk ~= nil and #ns.Utils.GetBossLoot(lk, 1) > 0 and #ns.Utils.GetBossLoot(lk, 4) > 0, "The Lich King has distinct 10N and 25H loot tables")

-- Opening ICC in InstanceView updates UI for 4 difficulties & "All Raid Loot"
ns.UI._controller:SetDifficulty(4)
ns.UI:OpenEncounter("icecrown_citadel", "icecrown_citadel__the_lich_king", "loot")
check(RetailJournal335DB.lastInstanceID == "icecrown_citadel", "UI switches to Icecrown Citadel raid")
check(ns.UI._controller:GetDifficulty() == 4, "UI retains 25H raid difficulty selection")

-- LockoutTracker tracks 25H Lich King npcID (39168 = 0x9904) from boss.npcIDs
__MockSetInstanceContext("Icecrown Citadel", 4, 631, "raid", 25)
__MockFireWoWEvent("COMBAT_LOG_EVENT_UNFILTERED", 0, "UNIT_DIED", "0x0", "", 0, "0xF130009900000010", "The Lich King", 0)
check(ns.LockoutTracker:IsBossDefeated("icecrown_citadel", "icecrown_citadel__the_lich_king", 4), "CLEU UNIT_DIED tracks 25H extra npcIDs lockout")

-- Slash command matches raids across expansions
SlashCmdList["RETAILJOURNAL335"]("ruby sanctum")
check(RetailJournal335DB.lastInstanceID == "ruby_sanctum", "/rj ruby sanctum navigates to The Ruby Sanctum")

-------------------------------------------------------------------------------
-- 8. Multi-Language Support (enUS / ruRU / esES / esMX)
-------------------------------------------------------------------------------
-- 8a. Client locale auto-detection & saved override normalization
RetailJournal335DB.locale = "auto"
__MockSetLocale("ruRU")
check(ns.L:GetClientLocale() == "ruRU" and ns.L:GetActiveLocale() == "ruRU", "Auto-detects ruRU client locale")
__MockSetLocale("esMX")
check(ns.L:GetClientLocale() == "esES" and ns.L:GetActiveLocale() == "esES", "Auto-detects esMX as esES")
__MockSetLocale("esES")
check(ns.L:GetClientLocale() == "esES" and ns.L:GetActiveLocale() == "esES", "Auto-detects esES client locale")
__MockSetLocale("frFR")
check(ns.L:GetClientLocale() == "enUS" and ns.L:GetActiveLocale() == "enUS", "Unsupported client locale falls back to enUS")
__MockSetLocale("enUS")

ns.L:SetLocale("ruRU")
check(RetailJournal335DB.locale == "ruRU" and ns.L:GetActiveLocale() == "ruRU", "Explicit SetLocale('ruRU') overrides enUS client")
ns.L:SetLocale("esMX")
check(RetailJournal335DB.locale == "esES" and ns.L:GetActiveLocale() == "esES", "Explicit SetLocale('esMX') normalizes to esES")

-- 8b. 100% dataset & spell translation coverage for both ruRU and esES
for _, loc in ipairs({ "ruRU", "esES" }) do
    ns.L:SetLocale(loc)
    local tbl = ns.Locales[loc]
    check(type(tbl) == "table", loc .. " locale table registered")

    local otherLoc = (loc == "ruRU") and "esES" or "ruRU"
    local otherTbl = ns.Locales[otherLoc]
    local uiCount = 0
    for k, v in pairs(tbl.UI) do
        uiCount = uiCount + 1
        check(type(v) == "string" and v ~= "", loc .. " UI empty for key " .. tostring(k))
        check(otherTbl.UI[k] ~= nil, otherLoc .. " missing UI key " .. tostring(k))
    end
    check(uiCount >= 165, loc .. " has >= 165 UI strings, got " .. tostring(uiCount))

    for _, expID in ipairs({ 1, 2, 3 }) do
        local expTitle = ns.L:ExpName(expID)
        check(type(expTitle) == "string" and expTitle ~= "" and expTitle ~= tostring(expID), loc .. " missing expansion " .. tostring(expID))
    end

    for _, inst in ipairs(ns.Data.Instances) do
        local locInst = tbl.INSTANCES and tbl.INSTANCES[inst.name]
        check(type(locInst) == "string" and locInst ~= "", loc .. " missing instance name for " .. tostring(inst.id))
        if loc == "ruRU" then
            check(locInst ~= inst.name, "ruRU instance untranslated: " .. tostring(inst.id))
        end

        local locDesc = tbl.INST_DESCS and tbl.INST_DESCS[inst.id]
        check(type(locDesc) == "string" and locDesc ~= "" and locDesc ~= inst.description, loc .. " missing lore desc for " .. tostring(inst.id))
        check(ns.L:InstDesc(inst) == locDesc, loc .. " InstDesc mismatch for " .. tostring(inst.id))

        local locZone = ns.L:InstZone(inst)
        check(type(locZone) == "string" and locZone ~= "", loc .. " missing zone for " .. tostring(inst.id))

        for fIdx, rawFloor in ipairs(inst.floors or {}) do
            local rawName = (type(rawFloor) == "table") and rawFloor.name or rawFloor
            local locFloor = ns.L:FloorName(inst, fIdx)
            check(type(locFloor) == "string" and locFloor ~= "", loc .. " empty floor " .. tostring(fIdx) .. " in " .. tostring(inst.id))
            if type(rawName) == "string" and rawName ~= "" and not string.match(rawName, "^Floor %d+$") then
                check(type(tbl.FLOORS[rawName]) == "string" and tbl.FLOORS[rawName] ~= "", loc .. " missing floor translation: " .. rawName)
            end
        end

        for _, boss in ipairs(inst.bosses) do
            local locBoss = tbl.BOSSES and tbl.BOSSES[boss.name]
            check(type(locBoss) == "string" and locBoss ~= "", loc .. " missing boss translation: " .. tostring(boss.name))
            check(ns.L:BossName(boss) == locBoss, loc .. " BossName mismatch for " .. tostring(boss.id))

            if boss.title and boss.title ~= "" then
                check(type(tbl.TITLES[boss.title]) == "string" and tbl.TITLES[boss.title] ~= "", loc .. " missing boss title: " .. tostring(boss.title))
                check(ns.L:BossTitle(boss) == tbl.TITLES[boss.title], loc .. " BossTitle mismatch for " .. tostring(boss.id))
            end

            local ov = ns.L:BossOverview(inst, boss)
            check(type(ov) == "string" and ov ~= "", loc .. " empty BossOverview for " .. tostring(boss.id))

            for _, ab in ipairs(boss.abilities or {}) do
                local sid = tonumber(ab.spellID)
                if sid and sid > 0 then
                    local sp = tbl.SPELLS and tbl.SPELLS[sid]
                    check(type(sp) == "table" and type(sp[1]) == "string" and sp[1] ~= "", loc .. " missing SPELLS entry for spellID " .. tostring(sid))
                    local abName = ns.L:AbilityName(sid, ab.name)
                    local abDesc = ns.L:AbilityDesc(inst, boss, sid, ab.name, ab.description)
                    check(type(abName) == "string" and abName ~= "", loc .. " empty AbilityName for " .. tostring(sid))
                    check(type(abDesc) == "string" and abDesc ~= "", loc .. " empty AbilityDesc for " .. tostring(sid))
                    check(not string.find(abDesc, "%$"), loc .. " unexpanded $ token in AbilityDesc for spellID " .. tostring(sid))
                else
                    local abName = ns.L:AbilityName(0, ab.name)
                    local abDesc = ns.L:AbilityDesc(inst, boss, 0, ab.name, ab.description)
                    check(type(abName) == "string" and abName ~= "" and abName ~= ab.name, loc .. " fallback AbilityName not translated: " .. tostring(ab.name))
                    check(type(abDesc) == "string" and abDesc ~= "" and abDesc ~= ab.description, loc .. " fallback AbilityDesc not translated: " .. tostring(ab.name))
                end
            end
        end
    end

    for _, cls in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
        local cName = ns.L:ClassName(cls)
        check(type(cName) == "string" and cName ~= "" and cName ~= cls, loc .. " missing class name for " .. cls)
    end
    for _, eq in ipairs({ "INVTYPE_HEAD", "INVTYPE_CHEST", "INVTYPE_CLOAK", "INVTYPE_TRINKET" }) do
        local eqLabel = ns.L:EquipLoc(eq)
        check(type(eqLabel) == "string" and eqLabel ~= "" and eqLabel ~= eq, loc .. " missing equipLoc for " .. eq)
    end
    for _, sc in ipairs({ "Cloth", "Leather", "Mail", "Plate", "Daggers", "Shields" }) do
        local scLabel = ns.L:SubClass(sc)
        check(type(scLabel) == "string" and scLabel ~= "" and scLabel ~= sc, loc .. " missing subclass for " .. sc)
    end
    for _, fl in ipairs({ "Tank", "Healer", "Damage Dealer", "Important", "Magic", "Deadly", "Interruptible" }) do
        local flLabel = ns.L:Flag(fl)
        check(type(flLabel) == "string" and flLabel ~= "", loc .. " empty flag for " .. fl)
    end
end

-- 8c. UTF-8 case folding, reverse subclass canonicalization & multi-language zone index
check(ns.Utils.Utf8Len("Ульдуар") == 7, "Utf8Len handles 2-byte Cyrillic codepoints")
check(ns.Utils.Utf8Sub("Ульдуар", 1, 4) == "Ульд", "Utf8Sub slices Cyrillic characters safely")
check(ns.Utils.Utf8Lower("УЛЬДУАР ЁЖИК") == "ульдуар ёжик", "Utf8Lower folds Cyrillic uppercase + Ё")
check(ns.Utils.Utf8Lower("EL ÓCULO ÁÉÍÑÓÚÜ") == "el óculo áéíñóúü", "Utf8Lower folds Spanish diacritics")

check(ns.L:CanonicalSubClass("Ткань") == "Cloth", "CanonicalSubClass resolves Russian Cloth")
check(ns.L:CanonicalSubClass("ткань") == "Cloth", "CanonicalSubClass resolves lowercase Russian Cloth")
check(ns.L:CanonicalSubClass("Tela") == "Cloth", "CanonicalSubClass resolves Spanish Cloth")
check(ns.L:CanonicalSubClass("Escudos") == "Shields", "CanonicalSubClass resolves Spanish Shields")

local ruNexus = ns.Locales["ruRU"].INSTANCES["The Nexus"]
local esNexus = ns.Locales["esES"].INSTANCES["The Nexus"]
local ruIcc = ns.Locales["ruRU"].INSTANCES["Icecrown Citadel"]
local esIcc = ns.Locales["esES"].INSTANCES["Icecrown Citadel"]
check(ns.Data.InstanceByZoneName[ruNexus] and ns.Data.InstanceByZoneName[ruNexus].id == "the_nexus", "InstanceByZoneName indexes ruRU Nexus")
check(ns.Data.InstanceByZoneName[esNexus] and ns.Data.InstanceByZoneName[esNexus].id == "the_nexus", "InstanceByZoneName indexes esES Nexus")
check(ns.Data.InstanceByZoneName[ruIcc] and ns.Data.InstanceByZoneName[ruIcc].id == "icecrown_citadel", "InstanceByZoneName indexes ruRU ICC")
check(ns.Data.InstanceByZoneName[esIcc] and ns.Data.InstanceByZoneName[esIcc].id == "icecrown_citadel", "InstanceByZoneName indexes esES ICC")

-- 8d. Live locale switching (bindings, localized /rj jump, localized ItemCache + SearchBar)
local localeEvents = 0
ns.Events:Register("LOCALE_CHANGED", function() localeEvents = localeEvents + 1 end)

ns.L:SetLocale("ruRU")
check(localeEvents >= 1, "SetLocale fires LOCALE_CHANGED")
check(_G["BINDING_NAME_TOGGLERETAILJOURNAL335"] == ns.Locales["ruRU"].UI.BIND_TOGGLE, "Keybinding global updated to ruRU")
SlashCmdList["RETAILJOURNAL335"]("нексус")
check(RetailJournal335DB.lastInstanceID == "the_nexus", "/rj Cyrillic 'нексус' navigates to The Nexus")
SlashCmdList["RETAILJOURNAL335"]("search нексус")

ns.L:SetLocale("esES")
check(_G["BINDING_NAME_TOGGLERETAILJOURNAL335"] == ns.Locales["esES"].UI.BIND_TOGGLE, "Keybinding global updated to esES")
SlashCmdList["RETAILJOURNAL335"]("sagrario rubí")
check(RetailJournal335DB.lastInstanceID == "ruby_sanctum", "/rj Spanish 'sagrario rubí' navigates to The Ruby Sanctum")
SlashCmdList["RETAILJOURNAL335"]("pináculo")
check(RetailJournal335DB.lastInstanceID == "utgarde_pinnacle", "/rj Spanish 'pináculo' navigates to Utgarde Pinnacle")

-- Seed an untouched item with Russian GetItemInfo subClass and confirm canonicalSubClass + localized subClass + tooltip rendering
local iccLoot = ns.Data.InstanceByID["icecrown_citadel"].bosses[12].loot[1].itemID
local expectedCanonSc = (ns.Data.ItemMeta[iccLoot] and ns.Data.ItemMeta[iccLoot].subClass) or "Fist Weapons"
ns.L:SetLocale("ruRU")
local expectedRuSc = ns.L:SubClass(expectedCanonSc)
__MockSeedServerItem(iccLoot, "Освященное оружие", 4, 277, "Оружие", expectedRuSc, "INVTYPE_WEAPON", "INV_Sword_04")
local ruItem = ns.ItemCache:GetItemData(iccLoot)
check(ruItem and ruItem.canonicalSubClass == expectedCanonSc, "ItemCache preserves canonicalSubClass for Russian item (got " .. tostring(ruItem and ruItem.canonicalSubClass) .. ")")
check(ruItem.subClass == expectedRuSc, "ItemCache displays Russian subClass (got " .. tostring(ruItem and ruItem.subClass) .. ")")

__MockSeedServerItem(999001, "Освященный покров", 4, 277, "Доспехи", "Ткань", "INVTYPE_CLOAK", "INV_Misc_Cape_18")
local synthRuItem = ns.ItemCache:GetItemData(999001)
if synthRuItem then
    check(synthRuItem.canonicalSubClass == "Cloth", "ItemCache resolves canonicalSubClass from raw Russian GetItemInfo subClass")
    check(synthRuItem.subClass == ns.Locales["ruRU"].SUBCLASSES["Cloth"], "ItemCache displays Russian Cloth subClass")
end
if _G["RetailJournal335Frame"] then
    ns.ItemCache:ShowTooltip(_G["RetailJournal335Frame"], iccLoot)
end

-- Verify LockoutTracker resolves localized ruRU & esES raid lockouts from GetSavedInstanceInfo
local origGetNumSaved = GetNumSavedInstances
local origGetSavedInfo = GetSavedInstanceInfo
local mockSaved = { { ruIcc, 9001, 86400, 4, true, false, 0, true, 25, "25 Player (Heroic)" } }
GetNumSavedInstances = function() return #mockSaved end
GetSavedInstanceInfo = function(idx)
    local r = mockSaved[idx]
    if not r then return nil end
    return r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9], r[10]
end
__MockFireWoWEvent("UPDATE_INSTANCE_INFO")
check(ns.LockoutTracker:IsInstanceLocked("icecrown_citadel", 4) == true, "LockoutTracker locks ICC from ruRU GetSavedInstanceInfo")
mockSaved[1][1] = esIcc
ns.LockoutTracker:ClearInstanceKills("icecrown_citadel")
if RetailJournal335CharDB and RetailJournal335CharDB.saved then RetailJournal335CharDB.saved["icecrown_citadel"] = nil end
__MockFireWoWEvent("UPDATE_INSTANCE_INFO")
check(ns.LockoutTracker:IsInstanceLocked("icecrown_citadel", 4) == true, "LockoutTracker locks ICC from esES GetSavedInstanceInfo")
GetNumSavedInstances = origGetNumSaved
GetSavedInstanceInfo = origGetSavedInfo

-- ============================================================================
-- 9. LFG Completion Sequence Guide & Multi-Language Verification
-- ============================================================================
check(ns.LfgGuide ~= nil, "ns.LfgGuide module loaded")
local lfgDungeonCount = 0
for _, inst in ipairs(ns.Data.Instances) do
    local route = ns.LfgGuide:GetRoute(inst)
    if inst.isRaid then
        check(route == nil, "Raid returns nil LFG route: " .. inst.id)
    else
        lfgDungeonCount = lfgDungeonCount + 1
        check(route ~= nil and type(route.steps) == "table" and #route.steps >= 1, "5-man dungeon has LFG route: " .. inst.id)
        local seen = {}
        local finalCount = 0
        for sIdx, st in ipairs(route.steps) do
            if st.mode == "FINAL" then
                finalCount = finalCount + 1
            end
            for _, bid in ipairs(st.bosses or {}) do
                local bObj = ns.LfgGuide:FindBossObject(inst, bid)
                check(bObj ~= nil, inst.id .. " LFG step " .. sIdx .. " valid boss: " .. tostring(bid))
                check(not seen[bid], inst.id .. " duplicate boss in LFG route: " .. tostring(bid))
                seen[bid] = true
            end
        end
        check(finalCount == 1, inst.id .. " has exactly 1 FINAL step")
        for _, opt in ipairs(route.optional or {}) do
            local bObj = ns.LfgGuide:FindBossObject(inst, opt.id)
            check(bObj ~= nil, inst.id .. " optional boss valid: " .. tostring(opt.id))
            check(not seen[opt.id], inst.id .. " optional duplicate: " .. tostring(opt.id))
            seen[opt.id] = true
        end
        for _, b in ipairs(inst.bosses or {}) do
            check(seen[b.id] == true, inst.id .. " boss accounted for in LFG route: " .. b.id)
            local info = ns.LfgGuide:GetBossInfo(inst, b)
            check(info ~= nil, inst.id .. " GetBossInfo populated for " .. b.id)
        end
    end
end
check(lfgDungeonCount == 61, "All 61 5-man LFG dungeons covered by LfgGuide (got " .. tostring(lfgDungeonCount) .. ")")

-- Verify Maraudon Purple/Orange Blizzlike LFG wing alignment fix
local maraP = ns.Data.InstanceByID["maraudon_purple"]
local maraO = ns.Data.InstanceByID["maraudon_orange"]
check(ns.LfgGuide:GetRoute(maraP).rewardBoss == "maraudon_purple__lord_vyletongue", "Maraudon Purple ends at Lord Vyletongue (LFG 272)")
check(ns.LfgGuide:GetRoute(maraO).rewardBoss == "maraudon_orange__razorlash", "Maraudon Orange ends at Razorlash (LFG 26)")
check(ns.LfgGuide:FindBossObject(maraO, "maraudon_orange__noxxion") ~= nil, "Maraudon Orange includes Noxxion")

-- Verify ANY-order parallel progress (The Nexus) and EITHER-random progress (Trial of the Champion)
ns.LockoutTracker:ClearInstanceKills("the_nexus")
local nexusInst = ns.Data.InstanceByID["the_nexus"]
local d0, t0, rw0 = ns.LfgGuide:GetStepsProgress(nexusInst, 1)
check(d0 == 0 and t0 == 2 and rw0 == false, "The Nexus starts with 0/2 LFG steps complete")
ns.LockoutTracker:MarkBossDefeated("the_nexus", "the_nexus__grand_magus_telestra", 1)
ns.LockoutTracker:MarkBossDefeated("the_nexus", "the_nexus__anomalus", 1)
local d1, _, rw1 = ns.LfgGuide:GetStepsProgress(nexusInst, 1)
check(d1 == 0 and rw1 == false, "The Nexus step 1 incomplete at 2/3 stasis bosses")
ns.LockoutTracker:MarkBossDefeated("the_nexus", "the_nexus__ormorok_the_tree_shaper", 1)
local d2, _, rw2 = ns.LfgGuide:GetStepsProgress(nexusInst, 1)
check(d2 == 1 and rw2 == false, "The Nexus step 1 completes once all 3 stasis bosses die")
ns.LockoutTracker:MarkBossDefeated("the_nexus", "the_nexus__keristrasza", 1)
local d3, _, rw3 = ns.LfgGuide:GetStepsProgress(nexusInst, 1)
check(d3 == 2 and rw3 == true, "The Nexus marks LFG reward complete when Keristrasza dies")
ns.LockoutTracker:ClearInstanceKills("the_nexus")

ns.LockoutTracker:ClearInstanceKills("trial_of_the_champion")
local tocInst = ns.Data.InstanceByID["trial_of_the_champion"]
local argStep = ns.LfgGuide:GetRoute(tocInst).steps[2]
ns.LockoutTracker:MarkBossDefeated("trial_of_the_champion", "trial_of_the_champion__eadric_the_pure", 1)
local okEither, doneE, needE = ns.LfgGuide:IsStepDefeated(tocInst, argStep, 1)
check(okEither == true and doneE == 1 and needE == 1, "Trial of the Champion EITHER step passes on Eadric alone")
ns.LockoutTracker:ClearInstanceKills("trial_of_the_champion")

-- Verify LFG Guide UI + Dungeon Map Badges + Locale Switching across enUS, ruRU, esES
ns.L:SetLocale("enUS")
local rfcFinal = ns.LfgGuide:FindBossObject(ns.Data.InstanceByID["ragefire_chasm"], "ragefire_chasm__taragaman_the_hungerer")
local bt, bk = ns.LfgGuide:GetBossBadgeText(ns.Data.InstanceByID["ragefire_chasm"], rfcFinal)
check(bt == "LFG" and bk == "FINAL", "Taragaman gets FINAL 'LFG' badge in Ragefire Chasm")
check(ns.LfgGuide:GetInstanceSummaryLine(nexusInst):find("Keristrasza") ~= nil, "Browse tooltip summary names Keristrasza")

ns.UI:OpenInstance("the_nexus", "lfg")
ns.UI:OpenInstance("scholomance", "lfg")
ns.UI:OpenInstance("violet_hold", "lfg")
ns.UI:OpenInstance("icecrown_citadel", "lfg") -- Should safely fall back on Raids
ns.L:SetLocale("ruRU")
ns.UI:OpenInstance("the_nexus", "lfg")
local ruSum = ns.LfgGuide:GetInstanceSummaryLine(nexusInst)
check(ruSum and string.find(ruSum, "Награда LFG") ~= nil, "ruRU GetInstanceSummaryLine renders Russian LFG label")
local ruSub = ns.LfgGuide:GetBossRosterSubLabel(ns.Data.InstanceByID["ragefire_chasm"], rfcFinal, false, "")
check(ruSub and string.find(ruSub, "Награда LFG") ~= nil, "ruRU GetBossRosterSubLabel renders Russian LFG label")
ns.L:SetLocale("esES")
ns.UI:OpenInstance("the_nexus", "lfg")
local esSum = ns.LfgGuide:GetInstanceSummaryLine(nexusInst)
check(esSum and string.find(esSum, "Recompensa LFG") ~= nil, "esES GetInstanceSummaryLine renders Spanish LFG label")
local esTip = ns.LfgGuide:GetBossTooltipLine(ns.Data.InstanceByID["ragefire_chasm"], rfcFinal)
check(esTip and string.find(esTip, "Recompensa LFG") ~= nil, "esES GetBossTooltipLine renders Spanish LFG tooltip")

-- Restore clean default locale
ns.L:SetLocale("auto")
__MockSetLocale("enUS")

print(string.format("HEADLESS 3.3.5a HARNESS PASSED: %d/%d assertions succeeded!", assertCount, assertCount))
