local addonName, ns = ...
ns = ns or {}

local BrowseView = {}
ns.BrowseView = BrowseView

local CARD_WIDTH = 382
local CARD_HEIGHT = 114
local CARD_SPACING_X = 14
local CARD_SPACING_Y = 12
local COLUMNS = 2

local function ProbeCardTexture(tex, inst)
    if inst.cardArt and tex:SetTexture(inst.cardArt) then
        tex:SetTexCoord(0, 1, 0, 1)
        tex:SetVertexColor(0.95, 0.95, 0.96, 1)
        return true
    end
    if inst.id then
        local bannerTex = "Interface\\AddOns\\RetailJournal335\\Textures\\Banners\\" .. tostring(inst.id)
        if tex:SetTexture(bannerTex) then
            tex:SetTexCoord(0, 1, 0, 1)
            tex:SetVertexColor(0.95, 0.95, 0.96, 1)
            return true
        end
    end
    if inst.bgTexture and tex:SetTexture(inst.bgTexture) then
        tex:SetTexCoord(0, 1, 0, 1)
        tex:SetVertexColor(0.88, 0.88, 0.90, 1)
        return true
    end
    if inst.id then
        local mapFallback = "Interface\\AddOns\\RetailJournal335\\Textures\\Maps\\" .. tostring(inst.id) .. "_1"
        if tex:SetTexture(mapFallback) then
            tex:SetTexCoord(0.08, 0.92, 0.16, 0.72)
            tex:SetVertexColor(0.75, 0.72, 0.68, 1)
            return true
        end
    end
    if inst.mapFile and inst.mapFile ~= "" then
        local tile1 = "Interface\\WorldMap\\" .. inst.mapFile .. "\\" .. inst.mapFile .. "1_1"
        if tex:SetTexture(tile1) then
            tex:SetTexCoord(0.05, 0.95, 0.10, 0.75)
            tex:SetVertexColor(0.72, 0.74, 0.80, 1)
            return true
        end
        local tileFlat = "Interface\\WorldMap\\" .. inst.mapFile .. "\\" .. inst.mapFile .. "1"
        if tex:SetTexture(tileFlat) then
            tex:SetTexCoord(0.05, 0.95, 0.10, 0.75)
            tex:SetVertexColor(0.72, 0.74, 0.80, 1)
            return true
        end
    end
    tex:SetTexture(ns.Widgets.TEX.JOURNAL_BG)
    tex:SetTexCoord(0.1, 0.9, 0.15, 0.65)
    tex:SetVertexColor(0.65, 0.62, 0.58, 1)
    return false
end

local function GetLockoutProgress(inst, difficulty)
    local total = (inst.bosses and #inst.bosses) or 0
    local defeated = 0
    if ns.LockoutTracker and ns.LockoutTracker.GetInstanceProgress then
        local d, t = ns.LockoutTracker:GetInstanceProgress(inst.id, difficulty)
        if type(d) == "number" then defeated = d end
        if type(t) == "number" and t > 0 then total = t end
    end
    return defeated, total
end

function BrowseView.Create(parent, controller)
    local W = ns.Widgets
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints(parent)

    -- Sub-header controls bar
    local topBar = CreateFrame("Frame", nil, frame)
    topBar:SetHeight(34)
    topBar:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -6)
    topBar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -12, -6)

    local heading = topBar:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    heading:SetPoint("LEFT", topBar, "LEFT", 2, 0)
    heading:SetTextColor(1.0, 0.84, 0.36)

    local subCount = topBar:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    subCount:SetPoint("LEFT", heading, "RIGHT", 10, -1)

    -- Type Filter Pills (shown only if expansion includes raids)
    local typeFilterBar = CreateFrame("Frame", nil, topBar)
    typeFilterBar:SetSize(196, 24)
    typeFilterBar:SetPoint("LEFT", subCount, "RIGHT", 16, 0)
    typeFilterBar:Hide()

    local currentTypeFilter = "ALL" -- "ALL", "DUNGEON", "RAID"
    local typeButtons = {}
    local typeDefs = {
        { key = "ALL",     label = "All",      w = 48 },
        { key = "DUNGEON", label = "Dungeons", w = 74 },
        { key = "RAID",    label = "Raids",    w = 60 },
    }
    local prevTypeBtn = nil
    for _, td in ipairs(typeDefs) do
        local tb = W.CreateJournalButton(typeFilterBar, td.w, 22, td.label)
        if not prevTypeBtn then
            tb:SetPoint("LEFT", typeFilterBar, "LEFT", 0, 0)
        else
            tb:SetPoint("LEFT", prevTypeBtn, "RIGHT", 4, 0)
        end
        tb.filterKey = td.key
        tb:SetScript("OnClick", function()
            currentTypeFilter = td.key
            frame:Refresh()
        end)
        typeButtons[td.key] = tb
        prevTypeBtn = tb
    end

    -- Lockout preview difficulty toggle (Right side)
    local diffGroup = CreateFrame("Frame", nil, topBar)
    diffGroup:SetSize(136, 24)
    diffGroup:SetPoint("RIGHT", topBar, "RIGHT", 0, 0)

    local btnNormal = W.CreateJournalButton(diffGroup, 64, 22, "Normal")
    btnNormal:SetPoint("LEFT", diffGroup, "LEFT", 0, 0)

    local btnHeroic = W.CreateJournalButton(diffGroup, 68, 22, "Heroic")
    btnHeroic:SetPoint("LEFT", btnNormal, "RIGHT", 4, 0)

    local heroicIcon = btnHeroic:CreateTexture(nil, "OVERLAY")
    heroicIcon:SetTexture(W.TEX.LFG_HEROIC)
    heroicIcon:SetTexCoord(0, 16/32, 0, 20/32)
    heroicIcon:SetSize(12, 14)
    heroicIcon:SetPoint("LEFT", btnHeroic, "LEFT", 5, 0)
    btnHeroic.label:ClearAllPoints()
    btnHeroic.label:SetPoint("LEFT", heroicIcon, "RIGHT", 2, 0)

    local previewDiff = 1
    btnNormal:SetScript("OnClick", function()
        previewDiff = 1
        if controller and controller.SetDifficulty then
            controller:SetDifficulty(1, true)
        end
        frame:Refresh()
    end)
    btnHeroic:SetScript("OnClick", function()
        previewDiff = 2
        if controller and controller.SetDifficulty then
            controller:SetDifficulty(2, true)
        end
        frame:Refresh()
    end)

    -- Current instance quick-jump button
    local jumpBtn = W.CreateJournalButton(topBar, 134, 22, "Current Instance")
    jumpBtn:SetPoint("RIGHT", diffGroup, "LEFT", -8, 0)
    jumpBtn:Hide()
    jumpBtn:SetScript("OnClick", function()
        local inst, diff = ns.Utils.FindCurrentPlayerInstance()
        if inst then
            if controller and controller.SetDifficulty then
                controller:SetDifficulty(diff, true)
            end
            ns.UI:OpenInstance(inst.id, "bosses")
        end
    end)

    -- Scrollable Card Grid
    local scroll, scrollChild = W.CreateScrollArea(frame)
    scroll:SetPoint("TOPLEFT", topBar, "BOTTOMLEFT", 0, -6)
    scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -10, 10)

    local cards = {}
    local activeExpansion = 3

    local function AcquireCard(index)
        if cards[index] then
            return cards[index]
        end

        local card = CreateFrame("Button", nil, scrollChild)
        card:SetSize(CARD_WIDTH, CARD_HEIGHT)

        local art = card:CreateTexture(nil, "BACKGROUND")
        art:SetPoint("TOPLEFT", card, "TOPLEFT", 4, -4)
        art:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -4, 4)
        card.art = art

        -- Subtle top-left & bottom dark scrim for crisp title/level contrast over dungeon photos
        local scrimTop = card:CreateTexture(nil, "BORDER")
        scrimTop:SetTexture(W.TEX.WHITE8X8)
        scrimTop:SetHeight(44)
        scrimTop:SetPoint("TOPLEFT", art, "TOPLEFT", 0, 0)
        scrimTop:SetPoint("TOPRIGHT", art, "TOPRIGHT", 0, 0)
        if scrimTop.SetGradientAlpha then
            scrimTop:SetGradientAlpha("VERTICAL", 0.04, 0.03, 0.02, 0.0, 0.04, 0.03, 0.02, 0.72)
        else
            scrimTop:SetVertexColor(0.04, 0.03, 0.02, 0.35)
        end

        local scrimBot = card:CreateTexture(nil, "BORDER")
        scrimBot:SetTexture(W.TEX.WHITE8X8)
        scrimBot:SetHeight(34)
        scrimBot:SetPoint("BOTTOMLEFT", art, "BOTTOMLEFT", 0, 0)
        scrimBot:SetPoint("BOTTOMRIGHT", art, "BOTTOMRIGHT", 0, 0)
        if scrimBot.SetGradientAlpha then
            scrimBot:SetGradientAlpha("VERTICAL", 0.04, 0.03, 0.02, 0.78, 0.04, 0.03, 0.02, 0.0)
        else
            scrimBot:SetVertexColor(0.04, 0.03, 0.02, 0.42)
        end

        local borderTex = card:CreateTexture(nil, "ARTWORK")
        borderTex:SetTexture(W.TEX.CARD_FRAME)
        borderTex:SetAllPoints(card)
        card.borderTex = borderTex

        local hoverGlow = card:CreateTexture(nil, "OVERLAY")
        hoverGlow:SetTexture(W.TEX.WHITE8X8)
        hoverGlow:SetVertexColor(1.0, 0.82, 0.30, 0.14)
        hoverGlow:SetPoint("TOPLEFT", 5, -5)
        hoverGlow:SetPoint("BOTTOMRIGHT", -5, 5)
        hoverGlow:Hide()
        card.hoverGlow = hoverGlow

        -- Top-left dungeon title (matching example wide card screenshot)
        local nameLabel = card:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        nameLabel:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -10)
        nameLabel:SetPoint("RIGHT", card, "RIGHT", -76, 0)
        nameLabel:SetJustifyH("LEFT")
        nameLabel:SetWordWrap(false)
        nameLabel:SetTextColor(1.0, 0.88, 0.48)
        card.nameLabel = nameLabel

        -- Completion pill (X/Y) at top-right
        local progressFrame = CreateFrame("Frame", nil, card)
        progressFrame:SetSize(56, 18)
        progressFrame:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -10)
        W.ApplyPanelBackdrop(progressFrame, 0.05, 0.04, 0.04, 0.82, 0.50, 0.40, 0.22)

        local checkBadge = progressFrame:CreateTexture(nil, "OVERLAY")
        checkBadge:SetTexture(W.TEX.DEFEATED_BADGE)
        checkBadge:SetSize(13, 13)
        checkBadge:SetPoint("LEFT", progressFrame, "LEFT", 4, 0)
        checkBadge:Hide()
        card.checkBadge = checkBadge

        local progressText = progressFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        progressText:SetPoint("CENTER", 0, 0)
        card.progressText = progressText
        card.progressFrame = progressFrame

        -- Bottom-left level range + zone label
        local levelLabel = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        levelLabel:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 14, 10)
        levelLabel:SetJustifyH("LEFT")
        levelLabel:SetTextColor(0.92, 0.88, 0.78)
        card.levelLabel = levelLabel

        local zoneLabel = card:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        zoneLabel:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -32, 10)
        zoneLabel:SetPoint("LEFT", levelLabel, "RIGHT", 10, 0)
        zoneLabel:SetJustifyH("RIGHT")
        zoneLabel:SetWordWrap(false)
        zoneLabel:SetTextColor(0.76, 0.72, 0.64)
        card.zoneLabel = zoneLabel

        local heroicBadge = card:CreateTexture(nil, "OVERLAY")
        heroicBadge:SetTexture(W.TEX.LFG_HEROIC)
        heroicBadge:SetTexCoord(0, 16/32, 0, 20/32)
        heroicBadge:SetSize(14, 17)
        heroicBadge:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -12, 9)
        heroicBadge:Hide()
        card.heroicBadge = heroicBadge

        local watermark = card:CreateTexture(nil, "BORDER")
        watermark:SetSize(44, 44)
        watermark:SetPoint("RIGHT", card, "RIGHT", -18, 2)
        watermark:Hide()
        card.watermark = watermark

        card:SetScript("OnEnter", function(self)
            self.hoverGlow:Show()
            local inst = self.instance
            if not inst then
                return
            end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(inst.name or "Dungeon", 1, 0.84, 0.36)
            local z = ns.Utils.GetInstanceZoneLabel(inst)
            local lvl = ns.Utils.FormatLevelRange(inst)
            if z ~= "" or lvl ~= "" then
                GameTooltip:AddDoubleLine(z, lvl, 0.78, 0.78, 0.78, 0.9, 0.9, 0.9)
            end
            if inst.description and inst.description ~= "" then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(inst.description, 1, 1, 1, true)
            end
            local dCount, tCount = GetLockoutProgress(inst, self.activeDiff or 1)
            if tCount > 0 then
                GameTooltip:AddLine(" ")
                local diffLabel = (self.activeDiff == 2 and ns.Utils.InstanceSupportsHeroic(inst)) and "Heroic" or "Normal"
                GameTooltip:AddLine(string.format("%s Progress: %d / %d Bosses Defeated", diffLabel, dCount, tCount), 0.45, 0.92, 0.55)
            end
            GameTooltip:Show()
        end)

        card:SetScript("OnLeave", function(self)
            self.hoverGlow:Hide()
            GameTooltip:Hide()
        end)

        card:SetScript("OnClick", function(self)
            if self.instance then
                if controller and controller.SetDifficulty then
                    controller:SetDifficulty(self.activeDiff or 1, true)
                end
                ns.UI:OpenInstance(self.instance.id, "bosses")
            end
        end)

        cards[index] = card
        return card
    end

    function frame:SetExpansion(expansionID)
        activeExpansion = tonumber(expansionID) or 3
        currentTypeFilter = "ALL"
        self:Refresh()
    end

    function frame:Refresh()
        if controller and controller.GetDifficulty then
            previewDiff = controller:GetDifficulty() or 1
        end

        local expName = (ns.Schema and ns.Schema.EXPANSION_NAMES and ns.Schema.EXPANSION_NAMES[activeExpansion]) or "Dungeons"
        heading:SetText(expName)

        -- Gather instances for active expansion
        local allExpInstances = {}
        local hasRaids = false
        local hasHeroicAny = false

        if ns.Data and ns.Data.Instances then
            for _, inst in ipairs(ns.Data.Instances) do
                if ns.Utils.NormalizeExpansion(inst) == activeExpansion then
                    table.insert(allExpInstances, inst)
                    if inst.isRaid then
                        hasRaids = true
                    end
                    if ns.Utils.InstanceSupportsHeroic(inst) then
                        hasHeroicAny = true
                    end
                end
            end
        end

        if hasRaids then
            typeFilterBar:Show()
            for k, btn in pairs(typeButtons) do
                btn:SetSelected(currentTypeFilter == k)
            end
        else
            typeFilterBar:Hide()
            currentTypeFilter = "ALL"
        end

        if hasHeroicAny then
            diffGroup:Show()
            btnNormal:SetSelected(previewDiff == 1)
            btnHeroic:SetSelected(previewDiff == 2)
        else
            diffGroup:Hide()
            previewDiff = 1
        end

        local curInst = ns.Utils.FindCurrentPlayerInstance()
        if curInst then
            jumpBtn:Show()
        else
            jumpBtn:Hide()
        end

        local filtered = {}
        for _, inst in ipairs(allExpInstances) do
            if currentTypeFilter == "ALL"
                or (currentTypeFilter == "RAID" and inst.isRaid)
                or (currentTypeFilter == "DUNGEON" and not inst.isRaid) then
                table.insert(filtered, inst)
            end
        end

        subCount:SetText(string.format("(%d %s)", #filtered, #filtered == 1 and "Instance" or "Instances"))

        for i = 1, #cards do
            cards[i]:Hide()
        end

        for idx, inst in ipairs(filtered) do
            local card = AcquireCard(idx)
            local col = (idx - 1) % COLUMNS
            local row = math.floor((idx - 1) / COLUMNS)
            local x = col * (CARD_WIDTH + CARD_SPACING_X)
            local y = row * (CARD_HEIGHT + CARD_SPACING_Y)

            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", x, -y)

            card.instance = inst
            local cardDiff = ns.Utils.NormalizeDifficulty(inst, previewDiff)
            card.activeDiff = cardDiff

            local hasCustomArt = ProbeCardTexture(card.art, inst)
            if not hasCustomArt and inst.bosses and inst.bosses[1] then
                if SetPortraitToTexture then
                    pcall(SetPortraitToTexture, card.watermark, ns.Utils.GetBossPortrait(inst.bosses[1]))
                else
                    card.watermark:SetTexture(ns.Utils.GetBossPortrait(inst.bosses[1]))
                end
                card.watermark:Show()
            else
                card.watermark:Hide()
            end

            card.zoneLabel:SetText(ns.Utils.GetInstanceZoneLabel(inst))
            card.nameLabel:SetText(inst.name or "Unknown Dungeon")

            local lvlText = ns.Utils.FormatLevelRange(inst)
            if inst.isRaid then
                local diffs = ns.Utils.GetInstanceDifficulties(inst)
                local raidTag = "Raid"
                if #diffs > 2 then
                    raidTag = "10/25N/H Raid"
                elseif #diffs == 2 then
                    raidTag = ns.Utils.GetDifficultyLabel(inst, 1, true) .. "/" .. ns.Utils.GetDifficultyLabel(inst, 2, true) .. " Raid"
                elseif inst.maxPlayers then
                    raidTag = tostring(inst.maxPlayers) .. "P Raid"
                end
                lvlText = (lvlText ~= "" and (lvlText .. " | " .. raidTag)) or raidTag
            end
            card.levelLabel:SetText(lvlText)

            if supportsHeroic then
                card.heroicBadge:Show()
            else
                card.heroicBadge:Hide()
            end

            local defeated, total = GetLockoutProgress(inst, cardDiff)
            card.progressText:SetText(string.format("%d/%d", defeated, total))
            if total > 0 and defeated >= total then
                card.checkBadge:Show()
                card.progressText:ClearAllPoints()
                card.progressText:SetPoint("LEFT", card.checkBadge, "RIGHT", 4, 0)
                card.progressText:SetTextColor(0.35, 0.95, 0.45)
            elseif defeated > 0 then
                card.checkBadge:Hide()
                card.progressText:ClearAllPoints()
                card.progressText:SetPoint("CENTER", 0, 0)
                card.progressText:SetTextColor(1.0, 0.82, 0.30)
            else
                card.checkBadge:Hide()
                card.progressText:ClearAllPoints()
                card.progressText:SetPoint("CENTER", 0, 0)
                card.progressText:SetTextColor(0.75, 0.72, 0.68)
            end

            card:Show()
        end

        local totalRows = math.ceil(#filtered / COLUMNS)
        scrollChild:SetHeight(math.max(10, totalRows * (CARD_HEIGHT + CARD_SPACING_Y)))
        scroll:SetVerticalScroll(0)
    end

    if ns.Events then
        ns.Events:Register("LOCKOUT_UPDATED", function()
            if frame:IsVisible() then
                frame:Refresh()
            end
        end)
    end

    return frame
end
