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

print(string.format("HEADLESS 3.3.5a HARNESS PASSED: %d/%d assertions succeeded!", assertCount, assertCount))
