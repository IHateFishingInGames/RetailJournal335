local addonName, ns = ...
ns = ns or {}

local InstanceView = {}
ns.InstanceView = InstanceView

local BOSS_ROW_HEIGHT = 46

local function IsBossDefeated(inst, boss, difficulty)
    if not inst or not boss then
        return false
    end
    if ns.LockoutTracker and ns.LockoutTracker.IsBossDefeated then
        return ns.LockoutTracker:IsBossDefeated(inst.id, boss.id, difficulty) and true or false
    end
    return false
end

local function CountInstanceLoot(inst, boss, difficulty)
    if boss then
        return #ns.Utils.GetBossLoot(boss, difficulty)
    end
    local count = 0
    if inst and inst.bosses then
        for _, b in ipairs(inst.bosses) do
            count = count + #ns.Utils.GetBossLoot(b, difficulty)
        end
    end
    return count
end

function InstanceView.Create(parent, controller)
    local W = ns.Widgets
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints(parent)

    -- State
    local currentInst = nil
    local currentBoss = nil -- nil means "All Dungeon Loot"
    local currentDiff = 1
    local currentViewMode = "encounters" -- "encounters" or "map"
    local currentSubTab = "loot" -- "loot" or "abilities"
    local currentHighlightItemID = nil

    -- Top Instance Control Bar
    local topBar = CreateFrame("Frame", nil, frame)
    topBar:SetHeight(42)
    topBar:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -6)
    topBar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -12, -6)
    W.ApplyPanelBackdrop(topBar, 0.10, 0.08, 0.07, 0.90, 0.48, 0.39, 0.22)

    local loc = ns.L
    local backBtn = W.CreateJournalButton(topBar, 76, 24, (loc and loc:T("BACK")) or "< Back")
    backBtn:SetPoint("LEFT", topBar, "LEFT", 8, 0)
    backBtn:SetScript("OnClick", function()
        if currentInst then
            ns.UI:OpenBrowse(ns.Utils.NormalizeExpansion(currentInst))
        else
            ns.UI:OpenBrowse(3)
        end
    end)

    local instTitle = topBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    instTitle:SetPoint("TOPLEFT", backBtn, "TOPRIGHT", 10, 1)
    instTitle:SetTextColor(1.0, 0.85, 0.38)

    local instSub = topBar:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    instSub:SetPoint("BOTTOMLEFT", backBtn, "BOTTOMRIGHT", 10, -1)

    -- Right-side View Mode & Difficulty Controls
    local worldMapBtn = W.CreateJournalButton(topBar, 108, 24, (loc and loc:T("WORLD_MAP")) or "World Map")
    worldMapBtn:SetPoint("RIGHT", topBar, "RIGHT", -8, 0)
    worldMapBtn:SetScript("OnClick", function()
        if not currentInst then
            return
        end
        if ns.WorldMapHook and ns.WorldMapHook.HighlightBoss then
            local targetBossID = currentBoss and currentBoss.id or (currentInst.bosses and currentInst.bosses[1] and currentInst.bosses[1].id)
            ns.WorldMapHook:HighlightBoss(currentInst.id, targetBossID)
        elseif ToggleWorldMap then
            ToggleWorldMap()
        end
    end)

    local tabMap = W.CreateTabButton(topBar, 92, 24, (loc and loc:T("DUNGEON_MAP")) or "Dungeon Map")
    tabMap:SetPoint("RIGHT", worldMapBtn, "LEFT", -6, 0)

    local tabEncounters = W.CreateTabButton(topBar, 92, 24, (loc and loc:T("BOSSES")) or "Bosses")
    tabEncounters:SetPoint("RIGHT", tabMap, "LEFT", -4, 0)

    local diffButtons = {}
    for i = 1, 4 do
        local btn = W.CreateJournalButton(topBar, 64, 24, "")
        if i == 1 then
            btn:SetPoint("RIGHT", tabEncounters, "LEFT", -10, 0)
        else
            btn:SetPoint("RIGHT", diffButtons[i - 1], "LEFT", -4, 0)
        end
        local hIcon = btn:CreateTexture(nil, "OVERLAY")
        hIcon:SetTexture(W.TEX.LFG_HEROIC)
        hIcon:SetTexCoord(0, 16/32, 0, 20/32)
        hIcon:SetSize(11, 13)
        hIcon:SetPoint("LEFT", btn, "LEFT", 4, 0)
        hIcon:Hide()
        btn.heroicIcon = hIcon
        btn:Hide()
        diffButtons[i] = btn
    end

    -- Left Column: Boss Roster
    local rosterPanel = CreateFrame("Frame", nil, frame)
    rosterPanel:SetWidth(214)
    rosterPanel:SetPoint("TOPLEFT", topBar, "BOTTOMLEFT", 0, -6)
    rosterPanel:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 12, 10)
    W.ApplyPanelBackdrop(rosterPanel, 0.08, 0.07, 0.06, 0.92, 0.44, 0.36, 0.20)

    -- "All Dungeon Loot" button at top of roster
    local allLootBtn = CreateFrame("Button", nil, rosterPanel)
    allLootBtn:SetHeight(42)
    allLootBtn:SetPoint("TOPLEFT", rosterPanel, "TOPLEFT", 6, -6)
    allLootBtn:SetPoint("TOPRIGHT", rosterPanel, "TOPRIGHT", -6, -6)
    W.ApplyPanelBackdrop(allLootBtn, 0.14, 0.11, 0.08, 0.95, 0.52, 0.42, 0.22)

    local allLootIcon = allLootBtn:CreateTexture(nil, "ARTWORK")
    allLootIcon:SetSize(28, 28)
    allLootIcon:SetPoint("LEFT", allLootBtn, "LEFT", 7, 0)
    if SetPortraitToTexture then
        SetPortraitToTexture(allLootIcon, "Interface\\Icons\\INV_Box_02")
    else
        allLootIcon:SetTexture("Interface\\Icons\\INV_Box_02")
    end

    local allLootRing = allLootBtn:CreateTexture(nil, "OVERLAY")
    allLootRing:SetTexture(W.TEX.BOSS_RING)
    allLootRing:SetSize(34, 34)
    allLootRing:SetPoint("CENTER", allLootIcon, "CENTER", 0, 0)

    local allLootTitle = allLootBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    allLootTitle:SetPoint("TOPLEFT", allLootIcon, "TOPRIGHT", 8, -2)
    allLootTitle:SetText("All Dungeon Loot")
    allLootTitle:SetTextColor(1.0, 0.86, 0.42)

    local allLootSub = allLootBtn:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    allLootSub:SetPoint("BOTTOMLEFT", allLootIcon, "BOTTOMRIGHT", 8, 2)
    allLootSub:SetText((loc and loc:T("FULL_DROP_TABLE")) or "Full drop table")

    local allLootHl = allLootBtn:CreateTexture(nil, "HIGHLIGHT")
    allLootHl:SetTexture(W.TEX.WHITE8X8)
    allLootHl:SetVertexColor(0.95, 0.78, 0.30, 0.14)
    allLootHl:SetPoint("TOPLEFT", 3, -3)
    allLootHl:SetPoint("BOTTOMRIGHT", -3, 3)

    allLootBtn:SetScript("OnClick", function()
        if currentInst then
            ns.UI:OpenInstance(currentInst.id, "all_loot")
        end
    end)

    local rosterScroll, rosterChild = W.CreateScrollArea(rosterPanel)
    rosterScroll:SetPoint("TOPLEFT", allLootBtn, "BOTTOMLEFT", 0, -6)
    rosterScroll:SetPoint("BOTTOMRIGHT", rosterPanel, "BOTTOMRIGHT", -6, 6)

    local bossRows = {}
    local function AcquireBossRow(idx)
        if bossRows[idx] then
            return bossRows[idx]
        end

        local row = CreateFrame("Button", nil, rosterChild)
        row:SetHeight(BOSS_ROW_HEIGHT)

        local bg = row:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetTexture(W.TEX.WHITE8X8)
        bg:SetVertexColor(0.13, 0.11, 0.09, 0.85)
        row.bg = bg

        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetTexture(W.TEX.WHITE8X8)
        hl:SetVertexColor(0.95, 0.78, 0.32, 0.14)

        local selBorder = CreateFrame("Frame", nil, row)
        selBorder:SetAllPoints()
        selBorder:SetBackdrop({ edgeFile = W.TEX.TOOLTIP_BORDER, edgeSize = 10 })
        selBorder:SetBackdropBorderColor(0.96, 0.78, 0.28, 1.0)
        selBorder:Hide()
        row.selBorder = selBorder

        local portraitBtn = W.CreateBossPortrait(row, 36)
        portraitBtn:SetPoint("LEFT", row, "LEFT", 5, 0)
        row.portraitBtn = portraitBtn

        local nameFs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        nameFs:SetPoint("TOPLEFT", portraitBtn, "TOPRIGHT", 7, -5)
        nameFs:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        nameFs:SetJustifyH("LEFT")
        nameFs:SetWordWrap(false)
        row.nameFs = nameFs

        local subFs = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        subFs:SetPoint("BOTTOMLEFT", portraitBtn, "BOTTOMRIGHT", 7, 5)
        subFs:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        subFs:SetJustifyH("LEFT")
        subFs:SetWordWrap(false)
        row.subFs = subFs

        local function SelectThisBoss()
            if row.boss and currentInst then
                ns.UI:OpenEncounter(currentInst.id, row.boss.id, currentSubTab)
            end
        end
        row:SetScript("OnClick", SelectThisBoss)
        portraitBtn:SetScript("OnClick", SelectThisBoss)

        bossRows[idx] = row
        return row
    end

    -- Right Column Host
    local rightHost = CreateFrame("Frame", nil, frame)
    rightHost:SetPoint("TOPLEFT", rosterPanel, "TOPRIGHT", 8, 0)
    rightHost:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, 10)

    -- Map View Container
    local mapPanel = CreateFrame("Frame", nil, rightHost)
    mapPanel:SetAllPoints(rightHost)
    W.ApplyPanelBackdrop(mapPanel, 0.07, 0.06, 0.05, 0.94, 0.48, 0.39, 0.22)
    mapPanel:Hide()

    local dungeonMapWidget = nil

    local function EnsureMapWidget()
        if dungeonMapWidget then
            return dungeonMapWidget
        end
        if ns.DungeonMapView and ns.DungeonMapView.Create then
            local widget = ns.DungeonMapView:Create(mapPanel)
            if widget then
                if widget.SetAllPoints then
                    widget:ClearAllPoints()
                    widget:SetPoint("TOPLEFT", mapPanel, "TOPLEFT", 6, -6)
                    widget:SetPoint("BOTTOMRIGHT", mapPanel, "BOTTOMRIGHT", -6, 6)
                end
                dungeonMapWidget = widget
                return dungeonMapWidget
            end
        end
        return nil
    end

    local function RefreshMapPanel()
        local w = EnsureMapWidget()
        if w then
            if w.Show then w:Show() end
            local selectedID = currentBoss and currentBoss.id or nil
            if w.SetInstance then
                w:SetInstance(currentInst, currentDiff, selectedID)
            elseif w.SetDungeon then
                w:SetDungeon(currentInst and currentInst.id, currentDiff, selectedID)
            elseif w.LoadInstance then
                w:LoadInstance(currentInst, currentDiff, selectedID)
            elseif w.Refresh then
                w:Refresh(currentInst, currentDiff, selectedID)
            end
        end
    end

    -- Encounters Container (Top Boss Banner + Lower Loot/Abilities Pane)
    local encounterPanel = CreateFrame("Frame", nil, rightHost)
    encounterPanel:SetAllPoints(rightHost)

    -- Boss Overview + Circular Portrait Banner
    local banner = CreateFrame("Frame", nil, encounterPanel)
    banner:SetHeight(114)
    banner:SetPoint("TOPLEFT", encounterPanel, "TOPLEFT", 0, 0)
    banner:SetPoint("TOPRIGHT", encounterPanel, "TOPRIGHT", 0, 0)
    W.ApplyPanelBackdrop(banner, 0.10, 0.08, 0.07, 0.94, 0.52, 0.42, 0.22)

    -- Unified Circular Boss Portrait Card
    local modelCard = CreateFrame("Frame", nil, banner)
    modelCard:SetSize(96, 96)
    modelCard:SetPoint("LEFT", banner, "LEFT", 8, 0)

    local fallbackPortrait = modelCard:CreateTexture(nil, "ARTWORK")
    fallbackPortrait:SetSize(80, 80)
    fallbackPortrait:SetPoint("CENTER", modelCard, "CENTER", 0, 0)

    local fallbackRing = modelCard:CreateTexture(nil, "OVERLAY")
    fallbackRing:SetTexture(W.TEX.BOSS_RING)
    fallbackRing:SetSize(88, 88)
    fallbackRing:SetPoint("CENTER", modelCard, "CENTER", 0, 0)

    local modelDefeatedBadge = modelCard:CreateTexture(nil, "OVERLAY")
    modelDefeatedBadge:SetTexture(W.TEX.DEFEATED_BADGE)
    modelDefeatedBadge:SetSize(20, 20)
    modelDefeatedBadge:SetPoint("BOTTOMRIGHT", modelCard, "BOTTOMRIGHT", -4, 4)
    if type(modelDefeatedBadge.SetDrawLayer) == "function" then
        modelDefeatedBadge:SetDrawLayer("OVERLAY")
    end
    modelDefeatedBadge:Hide()

    local function ApplyBossModel()
        if not currentBoss then
            if SetPortraitToTexture then
                pcall(SetPortraitToTexture, fallbackPortrait, "Interface\\Icons\\INV_Box_02")
            else
                fallbackPortrait:SetTexture("Interface\\Icons\\INV_Box_02")
            end
            fallbackPortrait:Show()
            fallbackRing:Show()
            modelDefeatedBadge:Hide()
            return
        end

        local portraitPath = ns.Utils.GetBossPortrait(currentBoss)
        if type(portraitPath) == "string" and portraitPath:find("Textures[\\/]Portraits") then
            fallbackPortrait:SetTexture(portraitPath)
            if fallbackPortrait.SetTexCoord then
                fallbackPortrait:SetTexCoord(0.02, 0.98, 0.02, 0.98)
            end
        elseif SetPortraitToTexture then
            local ok = pcall(SetPortraitToTexture, fallbackPortrait, portraitPath)
            if not ok then
                fallbackPortrait:SetTexture(W.TEX.FALLBACK_ICON)
            end
        else
            fallbackPortrait:SetTexture(portraitPath)
        end

        if IsBossDefeated(currentInst, currentBoss, currentDiff) then
            modelDefeatedBadge:Show()
        else
            modelDefeatedBadge:Hide()
        end

        fallbackPortrait:Show()
        fallbackRing:Show()
    end

    -- Boss Banner Right Side: Title, SubTabs (Loot / Abilities), Overview, Quick Mechanic Chips
    local bossTitle = banner:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    bossTitle:SetPoint("TOPLEFT", modelCard, "TOPRIGHT", 12, -4)
    bossTitle:SetTextColor(1.0, 0.86, 0.42)

    local bossStatus = banner:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    bossStatus:SetPoint("LEFT", bossTitle, "RIGHT", 8, 0)

    local subTabAbilities = W.CreateTabButton(banner, 134, 22, (loc and loc:T("ABILITIES")) or "Abilities")
    subTabAbilities:SetPoint("TOPRIGHT", banner, "TOPRIGHT", -8, -8)

    local subTabLoot = W.CreateTabButton(banner, 110, 22, (loc and loc:T("LOOT")) or "Loot")
    subTabLoot:SetPoint("RIGHT", subTabAbilities, "LEFT", -4, 0)

    bossTitle:SetPoint("RIGHT", subTabLoot, "LEFT", -8, 0)
    bossTitle:SetJustifyH("LEFT")
    bossTitle:SetWordWrap(false)

    local bossDesc = banner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bossDesc:SetPoint("TOPLEFT", bossTitle, "BOTTOMLEFT", 0, -4)
    bossDesc:SetPoint("RIGHT", banner, "RIGHT", -10, 0)
    bossDesc:SetHeight(34)
    bossDesc:SetJustifyH("LEFT")
    bossDesc:SetJustifyV("TOP")
    bossDesc:SetWordWrap(true)
    bossDesc:SetTextColor(0.86, 0.84, 0.78)

    -- Role-Badged Quick Mechanic Chips Row right on the Boss Overview Banner
    local quickMechLabel = banner:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    quickMechLabel:SetPoint("BOTTOMLEFT", modelCard, "BOTTOMRIGHT", 12, 10)
    quickMechLabel:SetText((loc and loc:T("MECHANICS_LABEL")) or "Mechanics:")

    local quickMechRow = CreateFrame("Frame", nil, banner)
    quickMechRow:SetHeight(22)
    quickMechRow:SetPoint("LEFT", quickMechLabel, "RIGHT", 6, 0)
    quickMechRow:SetPoint("RIGHT", banner, "RIGHT", -8, 0)

    local quickChips = {}
    local function AcquireQuickChip(idx)
        if quickChips[idx] then
            return quickChips[idx]
        end
        local chip = CreateFrame("Button", nil, quickMechRow)
        chip:SetHeight(20)
        W.ApplyPanelBackdrop(chip, 0.14, 0.11, 0.09, 0.92, 0.45, 0.37, 0.22)

        local roleTex = chip:CreateTexture(nil, "ARTWORK")
        roleTex:SetTexture(W.TEX.LFG_ROLES)
        roleTex:SetSize(13, 13)
        roleTex:SetPoint("LEFT", chip, "LEFT", 4, 0)
        chip.roleTex = roleTex

        local spellTex = chip:CreateTexture(nil, "ARTWORK")
        spellTex:SetSize(14, 14)
        spellTex:SetPoint("LEFT", roleTex, "RIGHT", 2, 0)
        spellTex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        chip.spellTex = spellTex

        local label = chip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetPoint("LEFT", spellTex, "RIGHT", 4, 0)
        label:SetPoint("RIGHT", chip, "RIGHT", -6, 0)
        label:SetJustifyH("LEFT")
        label:SetWordWrap(false)
        chip.label = label

        chip:SetScript("OnEnter", function(self)
            if self.ability and ns.AbilitiesPanel then
                ns.AbilitiesPanel.ShowSpellTooltip(self, self.ability)
            end
        end)
        chip:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        chip:SetScript("OnClick", function(self)
            if self.ability and ns.AbilitiesPanel then
                ns.AbilitiesPanel.HandleSpellClick(self, self.ability)
            end
        end)

        quickChips[idx] = chip
        return chip
    end

    local function RefreshQuickMechanicChips()
        for i = 1, #quickChips do
            quickChips[i]:Hide()
        end
        if not currentBoss then
            quickMechLabel:Hide()
            quickMechRow:Hide()
            return
        end
        local abilities = ns.Utils.GetBossAbilities(currentBoss, currentDiff)
        if #abilities == 0 then
            quickMechLabel:Hide()
            quickMechRow:Hide()
            return
        end
        quickMechLabel:Show()
        quickMechRow:Show()

        local maxWidth = math.max(380, quickMechRow:GetWidth() or 0)
        local usedWidth = 0
        local maxChips = math.min(4, #abilities)

        for i = 1, maxChips do
            local ab = abilities[i]
            local chip = AcquireQuickChip(i)
            chip.ability = ab

            -- Pick representative role badge icon (Tank -> Healer -> Damage -> All/Guide)
            local coord = { 0, 19/64, 1/64, 20/64 }
            if ab.roleMask and ab.roleMask < 7 then
                if ns.Utils.HasAnyBit(ab.roleMask, 1) then
                    coord = { 0, 19/64, 22/64, 41/64 }
                elseif ns.Utils.HasAnyBit(ab.roleMask, 2) then
                    coord = { 20/64, 39/64, 1/64, 20/64 }
                elseif ns.Utils.HasAnyBit(ab.roleMask, 4) then
                    coord = { 20/64, 39/64, 22/64, 41/64 }
                end
            end
            chip.roleTex:SetTexCoord(coord[1], coord[2], coord[3], coord[4])
            chip.spellTex:SetTexture(ab.icon or W.TEX.FALLBACK_ICON)

            local nameStr = ab.name or ((ns.L and ns.L:T("ABILITY_FALLBACK")) or "Ability")
            local charLen = ns.Utils.Utf8Len(nameStr)
            if charLen > 16 then
                nameStr = ns.Utils.Utf8Sub(nameStr, 1, 14) .. ".."
                charLen = 16
            end
            chip.label:SetText(nameStr)
            local chipW = math.min(142, math.max(76, 44 + charLen * 5.8))

            if usedWidth + chipW > maxWidth then
                break
            end

            chip:SetWidth(chipW)
            chip:ClearAllPoints()
            chip:SetPoint("LEFT", quickMechRow, "LEFT", usedWidth, 0)
            chip:Show()
            usedWidth = usedWidth + chipW + 4
        end
    end

    -- Lower Pane: LootPanel & AbilitiesPanel
    local detailPane = CreateFrame("Frame", nil, encounterPanel)
    detailPane:SetPoint("TOPLEFT", banner, "BOTTOMLEFT", 0, -6)
    detailPane:SetPoint("BOTTOMRIGHT", encounterPanel, "BOTTOMRIGHT", 0, 0)

    local lootPanel = ns.LootPanel.Create(detailPane, controller)
    local abilitiesPanel = ns.AbilitiesPanel.Create(detailPane, controller)

    -- Button handlers
    for i = 1, #diffButtons do
        diffButtons[i]:SetScript("OnClick", function(selfBtn)
            if not currentInst or not selfBtn._diffID then return end
            currentDiff = selfBtn._diffID
            if controller and controller.SetDifficulty then
                controller:SetDifficulty(currentDiff, true)
            end
            frame:Refresh()
            if ns.Events then
                ns.Events:Fire("SELECTION_CHANGED", currentInst.id, currentBoss and currentBoss.id, currentDiff, currentSubTab)
            end
        end)
    end

    tabEncounters:SetScript("OnClick", function()
        currentViewMode = "encounters"
        frame:Refresh()
    end)

    tabMap:SetScript("OnClick", function()
        currentViewMode = "map"
        frame:Refresh()
    end)

    subTabLoot:SetScript("OnClick", function()
        currentSubTab = "loot"
        frame:Refresh()
    end)

    subTabAbilities:SetScript("OnClick", function()
        if currentBoss then
            currentSubTab = "abilities"
            frame:Refresh()
        end
    end)

    function frame:SetSelection(inst, bossID, tab, difficulty, highlightItemID)
        currentInst = inst
        currentDiff = ns.Utils.NormalizeDifficulty(inst, difficulty)
        currentHighlightItemID = tonumber(highlightItemID)

        -- Resolve boss object
        currentBoss = nil
        if bossID ~= nil and inst and inst.bosses then
            for _, b in ipairs(inst.bosses) do
                if b.id == bossID or tostring(b.id) == tostring(bossID) or b.npcID == bossID then
                    currentBoss = b
                    break
                end
            end
        elseif bossID == nil and inst and inst.bosses and #inst.bosses > 0 and tab ~= "all_loot" then
            -- Default to first boss when opening an instance unless All Dungeon Loot was explicitly requested
            if tab == "loot" or tab == "abilities" then
                currentBoss = inst.bosses[1]
            elseif tab == "bosses" then
                currentBoss = inst.bosses[1]
            end
        end

        if tab == "map" then
            currentViewMode = "map"
        else
            currentViewMode = "encounters"
        end

        if tab == "abilities" and currentBoss then
            currentSubTab = "abilities"
        else
            currentSubTab = "loot"
        end

        -- Auto-switch difficulty if highlightItemID is only found on another difficulty
        if currentHighlightItemID and currentBoss then
            local foundInCurrent = false
            for _, entry in ipairs(ns.Utils.GetBossLoot(currentBoss, currentDiff)) do
                if entry.itemID == currentHighlightItemID then
                    foundInCurrent = true
                    break
                end
            end
            if not foundInCurrent then
                local diffs = ns.Utils.GetInstanceDifficulties(inst)
                for _, altDiff in ipairs(diffs) do
                    if altDiff ~= currentDiff then
                        local foundAlt = false
                        for _, entry in ipairs(ns.Utils.GetBossLoot(currentBoss, altDiff)) do
                            if entry.itemID == currentHighlightItemID then
                                foundAlt = true
                                break
                            end
                        end
                        if foundAlt then
                            currentDiff = altDiff
                            if controller and controller.SetDifficulty then
                                controller:SetDifficulty(altDiff, true)
                            end
                            break
                        end
                    end
                end
            end
        end

        self:Refresh()
    end

    function frame:Refresh()
        if not currentInst then
            return
        end

        local lObj = ns.L
        backBtn:SetLabelText((lObj and lObj:T("BACK")) or "< Back")
        worldMapBtn:SetLabelText((lObj and lObj:T("WORLD_MAP")) or "World Map")
        tabMap:SetLabelText((lObj and lObj:T("DUNGEON_MAP")) or "Dungeon Map")
        tabEncounters:SetLabelText((lObj and lObj:T("BOSSES")) or "Bosses")
        allLootSub:SetText((lObj and lObj:T("FULL_DROP_TABLE")) or "Full drop table")
        quickMechLabel:SetText((lObj and lObj:T("MECHANICS_LABEL")) or "Mechanics:")

        local diffs = ns.Utils.GetInstanceDifficulties(currentInst)
        currentDiff = ns.Utils.NormalizeDifficulty(currentInst, currentDiff)
        local isRaid = ns.Utils.IsRaidInstance(currentInst)

        allLootTitle:SetText((lObj and lObj:T(isRaid and "ALL_RAID_LOOT" or "ALL_DUNGEON_LOOT")) or (isRaid and "All Raid Loot" or "All Dungeon Loot"))

        -- Top Bar
        local instDisplayName = (lObj and lObj:InstName(currentInst)) or currentInst.name or ((lObj and lObj:T("UNKNOWN_INSTANCE")) or "Unknown Instance")
        instTitle:SetText(instDisplayName)
        local defeatedCount, totalCount = 0, (currentInst.bosses and #currentInst.bosses) or 0
        if ns.LockoutTracker and ns.LockoutTracker.GetInstanceProgress then
            local d, t = ns.LockoutTracker:GetInstanceProgress(currentInst.id, currentDiff)
            if type(d) == "number" then defeatedCount = d end
            if type(t) == "number" and t > 0 then totalCount = t end
        end
        local lvlRange = ns.Utils.FormatLevelRange(currentInst)
        local subParts = {}
        local zoneText = ns.Utils.GetInstanceZoneLabel(currentInst)
        if zoneText ~= "" then
            table.insert(subParts, zoneText)
        end
        if lvlRange ~= "" then
            table.insert(subParts, lvlRange)
        end
        table.insert(subParts, (lObj and lObj:T("DEFEATED_RATIO", defeatedCount, totalCount)) or string.format("%d/%d Defeated", defeatedCount, totalCount))
        instSub:SetText(table.concat(subParts, " | "))

        local useShort = (#diffs > 2) or isRaid
        for i = 1, #diffButtons do
            diffButtons[i]:Hide()
            diffButtons[i]._diffID = nil
        end
        for idx = 1, math.min(#diffs, #diffButtons) do
            local diffId = diffs[idx]
            local btn = diffButtons[#diffs - idx + 1]
            local label = ns.Utils.GetDifficultyLabel(currentInst, diffId, useShort)
            local isHeroic = ns.Utils.IsHeroicDifficulty(currentInst, diffId)
            local labelChars = ns.Utils.Utf8Len(label)
            btn._diffID = diffId
            btn.label:SetText(label)
            btn.label:ClearAllPoints()
            if isHeroic then
                btn:SetWidth(math.max(useShort and 54 or 68, math.min(92, labelChars * 6.8 + 24)))
                btn.heroicIcon:Show()
                btn.label:SetPoint("LEFT", btn.heroicIcon, "RIGHT", 2, 0)
            else
                btn:SetWidth(math.max(useShort and 46 or 64, math.min(88, labelChars * 6.8 + 16)))
                btn.heroicIcon:Hide()
                btn.label:SetPoint("CENTER", 0, 0)
            end
            btn:SetSelected(currentDiff == diffId)
            btn:Show()
        end

        tabEncounters:SetSelected(currentViewMode == "encounters")
        tabMap:SetSelected(currentViewMode == "map")

        -- Boss Roster
        local isAllLootSelected = (currentBoss == nil)
        if isAllLootSelected and currentViewMode == "encounters" then
            allLootBtn:SetBackdropColor(0.32, 0.24, 0.12, 0.98)
            allLootBtn:SetBackdropBorderColor(0.96, 0.78, 0.28, 1.0)
        else
            allLootBtn:SetBackdropColor(0.14, 0.11, 0.08, 0.95)
            allLootBtn:SetBackdropBorderColor(0.52, 0.42, 0.22, 0.90)
        end

        for i = 1, #bossRows do
            bossRows[i]:Hide()
        end

        local bosses = currentInst.bosses or {}
        for idx, b in ipairs(bosses) do
            local row = AcquireBossRow(idx)
            local y = (idx - 1) * (BOSS_ROW_HEIGHT + 3)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", rosterChild, "TOPLEFT", 0, -y)
            row:SetPoint("TOPRIGHT", rosterChild, "TOPRIGHT", 0, -y)

            row.boss = b
            local defeated = IsBossDefeated(currentInst, b, currentDiff)
            local selected = (currentBoss ~= nil and currentBoss.id == b.id)

            row.portraitBtn:SetBossVisual(ns.Utils.GetBossPortrait(b), defeated, selected)
            row.nameFs:SetText((lObj and lObj:BossName(b)) or b.name or ("Boss " .. idx))
            if selected then
                row.bg:SetVertexColor(0.28, 0.21, 0.10, 0.95)
                row.nameFs:SetTextColor(1.0, 0.90, 0.52)
                row.selBorder:Show()
            else
                row.bg:SetVertexColor(0.13, 0.11, 0.09, 0.85)
                row.nameFs:SetTextColor(0.92, 0.88, 0.80)
                row.selBorder:Hide()
            end

            local subLabel = (lObj and lObj:BossTitle(b)) or b.title or b.subtitle or ""
            local defeatedText = (lObj and lObj:T("DEFEATED")) or "Defeated"
            if subLabel == "" and b.floor and b.floor > 1 then
                subLabel = (lObj and lObj:T("FLOOR_N", b.floor)) or ("Floor " .. b.floor)
            elseif defeated then
                subLabel = defeatedText
            end
            row.subFs:SetText(subLabel)
            if defeated and subLabel == defeatedText then
                row.subFs:SetTextColor(0.35, 0.90, 0.45)
            else
                row.subFs:SetTextColor(0.65, 0.62, 0.56)
            end

            row:Show()
        end
        rosterChild:SetHeight(math.max(10, #bosses * (BOSS_ROW_HEIGHT + 3)))

        -- Right Host View Switching
        if currentViewMode == "map" then
            encounterPanel:Hide()
            mapPanel:Show()
            RefreshMapPanel()
            return
        end

        mapPanel:Hide()
        encounterPanel:Show()

        -- Top Banner
        ApplyBossModel()

        local lootCount = CountInstanceLoot(currentInst, currentBoss, currentDiff)
        subTabLoot:SetLabelText((lObj and lObj:T("LOOT_COUNT", lootCount)) or string.format("Loot (%d)", lootCount))

        local instDescText = (lObj and lObj:InstDesc(currentInst)) or currentInst.description or ""
        if currentBoss then
            local abCount = #ns.Utils.GetBossAbilities(currentBoss, currentDiff)
            subTabAbilities:SetEnabledState(true)
            subTabAbilities:SetLabelText((lObj and lObj:T("ABILITIES_COUNT", abCount)) or string.format("Abilities (%d)", abCount))
            bossTitle:SetText((lObj and lObj:BossName(currentBoss)) or currentBoss.name or ((lObj and lObj:T("SEARCH_TAG_BOSS")) or "Boss"))
            if IsBossDefeated(currentInst, currentBoss, currentDiff) then
                bossStatus:SetText("[" .. ((lObj and lObj:T("DEFEATED")) or "Defeated") .. "]")
                bossStatus:SetTextColor(0.35, 0.95, 0.45)
            else
                bossStatus:SetText("")
            end
            local desc = (lObj and lObj:BossOverview(currentInst, currentBoss))
                or currentBoss.description or currentBoss.overview or currentBoss.lore or instDescText
            bossDesc:SetText(desc)
        else
            currentSubTab = "loot"
            subTabAbilities:SetEnabledState(false)
            subTabAbilities:SetLabelText((lObj and lObj:T("ABILITIES")) or "Abilities")
            bossTitle:SetText(instDisplayName .. " - " .. ((lObj and lObj:T("ALL_LOOT")) or "All Loot"))
            bossStatus:SetText("")
            bossDesc:SetText(instDescText)
        end

        RefreshQuickMechanicChips()

        subTabLoot:SetSelected(currentSubTab == "loot")
        subTabAbilities:SetSelected(currentSubTab == "abilities")

        if currentSubTab == "abilities" and currentBoss then
            lootPanel:Hide()
            abilitiesPanel:Show()
            abilitiesPanel:SetData(currentBoss, currentDiff)
        else
            abilitiesPanel:Hide()
            lootPanel:Show()
            lootPanel:SetData(currentInst, currentBoss, currentDiff, currentHighlightItemID)
        end
    end

    if ns.Events then
        ns.Events:Register("LOCKOUT_UPDATED", function()
            if frame:IsVisible() and currentInst then
                frame:Refresh()
            end
        end)
        ns.Events:Register("LOCALE_CHANGED", function()
            if frame:IsVisible() and currentInst then
                frame:Refresh()
            end
        end)
    end

    return frame
end
