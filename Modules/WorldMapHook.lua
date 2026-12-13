local addonName, ns = ...

local WorldMapHook = {}
ns.WorldMapHook = WorldMapHook

local DEFAULT_PIN_SIZE = 38
local HIGHLIGHT_DURATION = 6.0
local ADDON_BASE = "Interface\\AddOns\\" .. (addonName or "RetailJournal335") .. "\\"
local FALLBACK_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

local KNOWN_TERRAIN_MAPS = {
    CoTStratholme = true,
    Ulduar = true,
    BlackTemple = true,
    SunwellPlateau = true,
}

local KNOWN_FLAT_MAPS = {
    ZulFarrak = true,
    CoTHillsbradFoothills = true,
    CoTTheBlackMorass = true,
    TheRubySanctum = true,
    ZulGurub = true,
    RuinsofAhnQiraj = true,
    CoTMountHyjal = true,
    ZulAman = true,
}

local function GetClock()
    if type(GetTime) == "function" then
        return GetTime()
    end
    return 0
end

local function GetBasePOIFrameLevel()
    return WORLDMAP_POI_FRAMELEVEL or 100
end

function WorldMapHook:GetAddonTexturePath(relPath)
    return ADDON_BASE .. relPath
end

function WorldMapHook:GetProbeTexture()
    if not self._probeTex and type(CreateFrame) == "function" then
        local f = CreateFrame("Frame")
        self._probeFrame = f
        self._probeTex = f:CreateTexture(nil, "BACKGROUND")
    end
    return self._probeTex
end

-- Zero-side-effect client MPQ probe for WDM-patch Classic/TBC dungeon tiles.
function WorldMapHook:HasWDM()
    if self._hasWDM ~= nil then
        return self._hasWDM
    end
    local probeTex = self:GetProbeTexture()
    if not probeTex or type(probeTex.SetTexture) ~= "function" then
        self._hasWDM = false
        return false
    end
    local hasClassic = probeTex:SetTexture("Interface\\WorldMap\\Ragefire\\Ragefire1_1") ~= nil
    local hasTBC = probeTex:SetTexture("Interface\\WorldMap\\HellfireRamparts\\HellfireRamparts1_1") ~= nil
    self._hasWDM = (hasClassic or hasTBC) and true or false
    return self._hasWDM
end

function WorldMapHook:CanProbeAddonTextures()
    if self._canProbeAddon ~= nil then
        return self._canProbeAddon
    end
    local probeTex = self:GetProbeTexture()
    if not probeTex or type(probeTex.SetTexture) ~= "function" then
        self._canProbeAddon = false
        return false
    end
    self._canProbeAddon = probeTex:SetTexture(self:GetAddonTexturePath("Textures\\UI\\BossPinRing")) ~= nil
    return self._canProbeAddon
end

function WorldMapHook:ClearCache()
    self._hasWDM = nil
    self._canProbeAddon = nil
    self._indexedCount = nil
    self._byAreaID = nil
    self._byMapFile = nil
end

function WorldMapHook:NormalizeExpansion(inst)
    if ns.Utils and type(ns.Utils.NormalizeExpansion) == "function" then
        return ns.Utils.NormalizeExpansion(inst)
    end
    if inst and type(inst.expansion) == "number" then
        return inst.expansion
    end
    return 1
end

function WorldMapHook:HasTileMapAvailable(inst)
    if not inst or not inst.mapFile or inst.mapFile == "" then
        return false
    end
    if self:NormalizeExpansion(inst) == 3 then
        return true
    end
    return self:HasWDM()
end

-- GetCurrentMapAreaID() has a +1 offset in 3.3.5a; normalize to WorldMapArea.dbc ID.
function WorldMapHook:GetNormalizedMapAreaID()
    if type(GetCurrentMapAreaID) ~= "function" then
        return 0
    end
    local rawID = GetCurrentMapAreaID() or 0
    if rawID <= 0 then
        return 0
    end
    return rawID - 1
end

function WorldMapHook:GetInstanceWorldMapAreaID(inst)
    if not inst then
        return nil
    end
    return inst.worldMapAreaID or inst.wmaID or inst.worldMapID
end

function WorldMapHook:GetFloorCount(inst)
    if not inst then
        return 1
    end
    if type(inst.floors) == "table" then
        return math.max(1, #inst.floors)
    elseif type(inst.floors) == "number" then
        return math.max(1, inst.floors)
    end
    if type(GetNumDungeonMapLevels) == "function" then
        local levels = GetNumDungeonMapLevels()
        if levels and levels > 0 then
            return levels
        end
    end
    return 1
end

function WorldMapHook:GetFloorName(inst, floorNum)
    local f = tonumber(floorNum) or 1
    local rawName = nil
    if inst and type(inst.floors) == "table" then
        local entry = inst.floors[f]
        if type(entry) == "string" and entry ~= "" then
            rawName = entry
        elseif type(entry) == "table" and entry.name and entry.name ~= "" then
            rawName = entry.name
        end
    end
    if rawName then
        if ns.L and ns.L.FloorName then
            return ns.L:FloorName(inst, f, rawName)
        end
        return rawName
    end
    if inst and inst.mapFile and inst.mapFile ~= "" and (not ns.L or ns.L:GetActiveLocale() == ns.L:GetClientLocale()) then
        local isFlat = (inst.flatMap ~= nil) and inst.flatMap or KNOWN_FLAT_MAPS[inst.mapFile]
        local usesTerrain = (inst.usesTerrainMap ~= nil) and inst.usesTerrainMap or KNOWN_TERRAIN_MAPS[inst.mapFile]
        local suffix = usesTerrain and (f - 1) or f
        if isFlat then
            suffix = 0
        end
        local globalKey = "DUNGEON_FLOOR_" .. string.upper(inst.mapFile) .. tostring(suffix)
        if type(_G) == "table" and type(_G[globalKey]) == "string" and _G[globalKey] ~= "" then
            return _G[globalKey]
        end
    end
    if ns.L and ns.L.T then
        return ns.L:T("FLOOR_N", f)
    end
    return "Floor " .. tostring(f)
end

function WorldMapHook:GetTileTexturePath(inst, floorNum, tileIndex)
    local mapFile = inst.mapFile
    local f = tonumber(floorNum) or 1
    local isFlat = (inst.flatMap ~= nil) and inst.flatMap or KNOWN_FLAT_MAPS[mapFile]
    local usesTerrain = (inst.usesTerrainMap ~= nil) and inst.usesTerrainMap or KNOWN_TERRAIN_MAPS[mapFile]
    local prefix
    if isFlat then
        prefix = mapFile
    elseif usesTerrain then
        local adjusted = f - 1
        if adjusted <= 0 then
            prefix = mapFile
        else
            prefix = mapFile .. tostring(adjusted) .. "_"
        end
    else
        prefix = mapFile .. tostring(f) .. "_"
    end
    return "Interface\\WorldMap\\" .. mapFile .. "\\" .. prefix .. tostring(tileIndex)
end

function WorldMapHook:GetFallbackMapTexturePath(inst, floorNum)
    local f = tonumber(floorNum) or 1
    local floorPath = self:GetAddonTexturePath("Textures\\Maps\\" .. inst.id .. "_" .. tostring(f))
    if not self:CanProbeAddonTextures() then
        return floorPath, true
    end

    local probeTex = self:GetProbeTexture()
    if probeTex:SetTexture(floorPath) ~= nil then
        return floorPath, true
    end
    if f > 1 then
        local floor1Path = self:GetAddonTexturePath("Textures\\Maps\\" .. inst.id .. "_1")
        if probeTex:SetTexture(floor1Path) ~= nil then
            return floor1Path, true
        end
    end
    return self:GetAddonTexturePath("Textures\\UI\\JournalBg"), false
end

function WorldMapHook:ResolveBossIcon(boss)
    local icon = boss and (boss.portrait or boss.portraitTexture or boss.portraitIcon or boss.icon)
    if type(icon) ~= "string" or icon == "" then
        return FALLBACK_ICON
    end
    if not icon:find("[\\/]") then
        return "Interface\\Icons\\" .. icon
    end
    return icon
end

function WorldMapHook:ApplyBossPortrait(tex, iconPath)
    if not tex then
        return
    end
    if type(iconPath) == "string" and iconPath:find("Textures[\\/]Portraits") then
        if type(tex.SetTexture) == "function" then
            tex:SetTexture(iconPath)
        end
        if type(tex.SetTexCoord) == "function" then
            tex:SetTexCoord(0.02, 0.98, 0.02, 0.98)
        end
        return
    end
    if type(SetPortraitToTexture) == "function" then
        local ok = pcall(SetPortraitToTexture, tex, iconPath)
        if ok then
            return
        end
        ok = pcall(SetPortraitToTexture, tex, FALLBACK_ICON)
        if ok then
            return
        end
    end
    if type(tex.SetTexture) == "function" then
        tex:SetTexture(iconPath)
    end
end

function WorldMapHook:CloseFullscreenMapIfNeeded()
    if not (WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown()) then
        return
    end
    local isWindowed = WORLDMAP_SETTINGS and WORLDMAP_WINDOWED_SIZE and WORLDMAP_SETTINGS.size == WORLDMAP_WINDOWED_SIZE
    if isWindowed then
        return
    end
    if type(InCombatLockdown) == "function" and InCombatLockdown() then
        return
    end
    if type(HideUIPanel) == "function" then
        HideUIPanel(WorldMapFrame)
    elseif type(WorldMapFrame.Hide) == "function" then
        WorldMapFrame:Hide()
    end
end

function WorldMapHook:ResolveDifficulty(inst)
    local rawDiff = 1
    if ns.LockoutTracker and ns.LockoutTracker.GetActiveDifficulty then
        rawDiff = ns.LockoutTracker:GetActiveDifficulty(inst)
    elseif type(GetDungeonDifficulty) == "function" then
        rawDiff = (GetDungeonDifficulty() == 2) and 2 or 1
    end
    if ns.Utils and ns.Utils.NormalizeDifficulty then
        return ns.Utils.NormalizeDifficulty(inst, rawDiff)
    end
    return rawDiff
end

function WorldMapHook:ShowBossTooltip(pin, useWorldMapTooltip)
    if not (pin and pin.inst and pin.boss) then
        return
    end
    local tooltip = (useWorldMapTooltip and WorldMapTooltip) or GameTooltip
    if not tooltip or type(tooltip.SetOwner) ~= "function" then
        return
    end

    local loc = ns.L
    tooltip:SetOwner(pin, "ANCHOR_RIGHT")
    tooltip:ClearLines()
    tooltip:SetText((loc and loc:BossName(pin.boss)) or pin.boss.name or "Unknown Boss", 1.0, 0.82, 0.0)

    local bossTitle = (loc and loc:BossTitle(pin.boss)) or pin.boss.title
    if bossTitle and bossTitle ~= "" then
        tooltip:AddLine(bossTitle, 0.85, 0.85, 0.85, true)
    end

    local summary = (loc and loc:BossOverview(pin.inst, pin.boss))
        or pin.boss.roleSummary or pin.boss.overview or pin.boss.summary or pin.boss.description
    if summary and summary ~= "" then
        tooltip:AddLine(" ")
        tooltip:AddLine(summary, 0.82, 0.82, 0.78, true)
    end

    if ns.LfgGuide and ns.LfgGuide.GetBossTooltipLine then
        local lfgLine, lfgColor = ns.LfgGuide:GetBossTooltipLine(pin.inst, pin.boss)
        if lfgLine and lfgLine ~= "" then
            local lc = lfgColor or { 1.0, 0.84, 0.28 }
            tooltip:AddLine(" ")
            tooltip:AddLine(lfgLine, lc[1], lc[2], lc[3], true)
        end
    end

    local defeated = ns.LockoutTracker and ns.LockoutTracker.IsBossDefeated
        and ns.LockoutTracker:IsBossDefeated(pin.inst.id, pin.boss.id, pin.difficulty)
    tooltip:AddLine(" ")
    if defeated then
        tooltip:AddLine((loc and loc:T("STATUS_DEFEATED")) or "Status: Defeated", 0.20, 0.90, 0.30)
    else
        tooltip:AddLine((loc and loc:T("STATUS_AVAILABLE")) or "Status: Available", 1.0, 0.82, 0.20)
    end
    tooltip:AddLine((loc and loc:T("CLICK_VIEW_GUIDE")) or "Click to view loot & encounter guide", 0.40, 0.80, 1.0)
    tooltip:Show()
end

function WorldMapHook:HideBossTooltip(useWorldMapTooltip)
    local tooltip = (useWorldMapTooltip and WorldMapTooltip) or GameTooltip
    if tooltip and type(tooltip.Hide) == "function" then
        tooltip:Hide()
    end
end

function WorldMapHook:CreateBossPin(parent, size, options)
    options = options or {}
    local pinSize = size or DEFAULT_PIN_SIZE
    local useWorldMapTooltip = options.useWorldMapTooltip and true or false

    local pin = CreateFrame("Button", nil, parent)
    pin:SetSize(pinSize, pinSize)
    if type(pin.EnableMouse) == "function" then
        pin:EnableMouse(true)
    end
    if type(pin.RegisterForClicks) == "function" then
        pin:RegisterForClicks("LeftButtonUp")
    end

    local portraitSize = math.floor(pinSize * 0.90)

    local portrait = pin:CreateTexture(nil, "ARTWORK")
    portrait:SetSize(portraitSize, portraitSize)
    portrait:SetPoint("CENTER", pin, "CENTER", 0, 0)
    pin.portrait = portrait

    local highlight = pin:CreateTexture(nil, "OVERLAY")
    highlight:SetTexture(self:GetAddonTexturePath("Textures\\UI\\BossPinHighlight"))
    if type(highlight.SetBlendMode) == "function" then
        highlight:SetBlendMode("ADD")
    end
    local hlSize = math.floor(pinSize * 1.28)
    highlight:SetSize(hlSize, hlSize)
    highlight:SetPoint("CENTER", pin, "CENTER", 0, 0)
    if type(highlight.SetDrawLayer) == "function" then
        highlight:SetDrawLayer("OVERLAY")
    end
    highlight:Hide()
    pin.highlight = highlight

    local ring = pin:CreateTexture(nil, "OVERLAY")
    ring:SetTexture(self:GetAddonTexturePath("Textures\\UI\\BossPinRing"))
    ring:SetSize(pinSize, pinSize)
    ring:SetPoint("CENTER", pin, "CENTER", 0, 0)
    if type(ring.SetDrawLayer) == "function" then
        ring:SetDrawLayer("OVERLAY")
    end
    pin.ring = ring

    local badgeSize = math.max(12, math.floor(pinSize * 0.42))
    local badge = pin:CreateTexture(nil, "OVERLAY")
    badge:SetTexture(self:GetAddonTexturePath("Textures\\UI\\BossDefeatedBadge"))
    badge:SetSize(badgeSize, badgeSize)
    badge:SetPoint("BOTTOMRIGHT", pin, "BOTTOMRIGHT", 2, -2)
    if type(badge.SetDrawLayer) == "function" then
        badge:SetDrawLayer("OVERLAY")
    end
    badge:Hide()
    pin.defeatedBadge = badge

    local lfgBadge = CreateFrame("Frame", nil, pin)
    lfgBadge:SetSize(14, 13)
    lfgBadge:SetPoint("TOPLEFT", pin, "TOPLEFT", -3, 3)
    if type(lfgBadge.SetFrameLevel) == "function" and type(pin.GetFrameLevel) == "function" then
        lfgBadge:SetFrameLevel((pin:GetFrameLevel() or 1) + 4)
    end
    local lfgBorder = lfgBadge:CreateTexture(nil, "BACKGROUND")
    lfgBorder:SetAllPoints()
    lfgBorder:SetTexture("Interface\\Buttons\\WHITE8X8")
    lfgBorder:SetVertexColor(0.95, 0.74, 0.22, 0.96)
    lfgBadge.border = lfgBorder

    local lfgBg = lfgBadge:CreateTexture(nil, "BORDER")
    lfgBg:SetPoint("TOPLEFT", 1, -1)
    lfgBg:SetPoint("BOTTOMRIGHT", -1, 1)
    lfgBg:SetTexture("Interface\\Buttons\\WHITE8X8")
    lfgBg:SetVertexColor(0.16, 0.11, 0.04, 0.96)
    lfgBadge.bg = lfgBg

    local lfgText = lfgBadge:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    lfgText:SetPoint("CENTER", 0, 0)
    lfgText:SetText("")
    lfgBadge.text = lfgText
    lfgBadge:Hide()
    pin.lfgBadge = lfgBadge

    function pin:ApplyPinScale(scale)
        local s = tonumber(scale) or 1.0
        local curSize = math.max(20, math.floor((self._pinSize or DEFAULT_PIN_SIZE) * s + 0.5))
        self:SetSize(curSize, curSize)
        local pSize = math.floor(curSize * 0.90)
        if self.portrait then
            self.portrait:SetSize(pSize, pSize)
        end
        if self.ring then
            self.ring:SetSize(curSize, curSize)
        end
        if self.highlight then
            local hs = math.floor(curSize * 1.28)
            self.highlight:SetSize(hs, hs)
        end
        if self.defeatedBadge then
            local bs = math.max(10, math.floor(curSize * 0.42))
            self.defeatedBadge:SetSize(bs, bs)
        end
        if self.lfgBadge and type(self.lfgBadge.SetScale) == "function" then
            self.lfgBadge:SetScale(math.max(0.80, math.min(1.20, s)))
        end
    end

    pin._pinSize = pinSize
    pin._useWorldMapTooltip = useWorldMapTooltip
    pin._onSelectBoss = options.onSelectBoss

    pin:SetScript("OnEnter", function(selfPin)
        selfPin._hovered = true
        if selfPin.highlight then
            selfPin.highlight:Show()
        end
        WorldMapHook:ShowBossTooltip(selfPin, selfPin._useWorldMapTooltip)
    end)

    pin:SetScript("OnLeave", function(selfPin)
        selfPin._hovered = false
        if selfPin.highlight and not selfPin.isHighlighted and not selfPin.isSelected then
            selfPin.highlight:Hide()
        end
        WorldMapHook:HideBossTooltip(selfPin._useWorldMapTooltip)
    end)

    pin:SetScript("OnClick", function(selfPin)
        if not (selfPin.inst and selfPin.boss) then
            return
        end
        if selfPin._useWorldMapTooltip then
            WorldMapHook:CloseFullscreenMapIfNeeded()
        end
        if type(selfPin._onSelectBoss) == "function" then
            selfPin._onSelectBoss(selfPin.inst, selfPin.boss)
        end
        if ns.UI and type(ns.UI.OpenEncounter) == "function" then
            ns.UI:OpenEncounter(selfPin.inst.id, selfPin.boss.id, "loot")
        end
    end)

    return pin
end

function WorldMapHook:ConfigureBossPin(pin, inst, boss, difficulty, isHighlighted, isSelected)
    if not (pin and inst and boss) then
        return
    end
    pin.inst = inst
    pin.boss = boss
    pin.difficulty = difficulty or self:ResolveDifficulty(inst)
    pin.isHighlighted = isHighlighted and true or false
    pin.isSelected = isSelected and true or false

    self:ApplyBossPortrait(pin.portrait, self:ResolveBossIcon(boss))

    local defeated = ns.LockoutTracker and ns.LockoutTracker.IsBossDefeated
        and ns.LockoutTracker:IsBossDefeated(inst.id, boss.id, pin.difficulty)

    if defeated then
        if pin.defeatedBadge then
            pin.defeatedBadge:Show()
        end
        if pin.portrait then
            if type(pin.portrait.SetDesaturated) == "function" then
                pin.portrait:SetDesaturated(true)
            end
            if type(pin.portrait.SetVertexColor) == "function" then
                pin.portrait:SetVertexColor(0.62, 0.62, 0.62, 1.0)
            end
        end
        if pin.ring and type(pin.ring.SetVertexColor) == "function" then
            pin.ring:SetVertexColor(0.76, 0.80, 0.72, 1.0)
        end
    else
        if pin.defeatedBadge then
            pin.defeatedBadge:Hide()
        end
        if pin.portrait then
            if type(pin.portrait.SetDesaturated) == "function" then
                pin.portrait:SetDesaturated(false)
            end
            if type(pin.portrait.SetVertexColor) == "function" then
                pin.portrait:SetVertexColor(1.0, 1.0, 1.0, 1.0)
            end
        end
        if pin.ring and type(pin.ring.SetVertexColor) == "function" then
            pin.ring:SetVertexColor(1.0, 1.0, 1.0, 1.0)
        end
    end

    if pin.highlight then
        if pin.isHighlighted or pin.isSelected or pin._hovered then
            pin.highlight:Show()
        else
            pin.highlight:Hide()
            if type(pin.highlight.SetAlpha) == "function" then
                pin.highlight:SetAlpha(1.0)
            end
            if type(pin.highlight.SetScale) == "function" then
                pin.highlight:SetScale(1.0)
            end
        end
    end

    if pin.lfgBadge then
        if ns.LfgGuide and ns.LfgGuide.ApplyBadgeVisual then
            ns.LfgGuide:ApplyBadgeVisual(pin.lfgBadge, inst, boss)
        else
            pin.lfgBadge:Hide()
        end
    end
end

function WorldMapHook:BuildMapIndexes()
    local instances = ns.Data and ns.Data.Instances
    local count = instances and #instances or 0
    if self._indexedCount == count and self._byAreaID and self._byMapFile then
        return
    end
    self._indexedCount = count
    self._byAreaID = {}
    self._byMapFile = {}

    if not instances then
        return
    end
    for _, inst in ipairs(instances) do
        local wmaID = self:GetInstanceWorldMapAreaID(inst)
        if wmaID and wmaID > 0 then
            self._byAreaID[wmaID] = self._byAreaID[wmaID] or {}
            table.insert(self._byAreaID[wmaID], inst)
        end
        if inst.mapFile and inst.mapFile ~= "" then
            self._byMapFile[inst.mapFile] = self._byMapFile[inst.mapFile] or {}
            table.insert(self._byMapFile[inst.mapFile], inst)
        end
    end
end

function WorldMapHook:ResolveCurrentDungeonInstance()
    local knownInInst = false
    if type(IsInInstance) == "function" then
        local inInst, instType = IsInInstance()
        if not inInst or (instType ~= "party" and instType ~= "raid") then
            return nil
        end
        knownInInst = true
    elseif type(GetInstanceInfo) ~= "function" then
        return nil
    end

    if type(GetInstanceInfo) == "function" then
        local instName, instType, _, _, _, _, _, instMapID = GetInstanceInfo()
        if instType == "party" or instType == "raid" then
            if instName and ns.Data and ns.Data.InstanceByZoneName and ns.Data.InstanceByZoneName[instName] then
                return ns.Data.InstanceByZoneName[instName]
            end
            if instMapID and ns.Data and ns.Data.InstanceByMapID and ns.Data.InstanceByMapID[instMapID] then
                return ns.Data.InstanceByMapID[instMapID]
            end
        elseif not knownInInst then
            return nil
        end
    end

    if type(GetRealZoneText) == "function" then
        local zoneName = GetRealZoneText()
        if zoneName and ns.Data and ns.Data.InstanceByZoneName and ns.Data.InstanceByZoneName[zoneName] then
            return ns.Data.InstanceByZoneName[zoneName]
        end
    end
    return nil
end

function WorldMapHook:ResolveActiveWorldMapInstances()
    self:BuildMapIndexes()
    local areaID = self:GetNormalizedMapAreaID()
    if areaID > 0 and self._byAreaID[areaID] then
        return self._byAreaID[areaID]
    end

    local mapFile = (type(GetMapInfo) == "function" and GetMapInfo()) or nil
    if mapFile and mapFile ~= "" then
        if self._byMapFile[mapFile] then
            return self._byMapFile[mapFile]
        end
        if ns.Data and ns.Data.InstanceByMapFile and ns.Data.InstanceByMapFile[mapFile] then
            return { ns.Data.InstanceByMapFile[mapFile] }
        end
    end
    return nil
end

function WorldMapHook:IsFallbackActive()
    return self._fallbackActive and true or false
end

function WorldMapHook:EnsureOverlays()
    if not WorldMapDetailFrame or self.pinOverlay then
        return
    end

    local baseLevel = GetBasePOIFrameLevel()

    local fallbackOverlay = CreateFrame("Frame", "RetailJournal335WorldMapFallbackOverlay", WorldMapDetailFrame)
    fallbackOverlay:SetAllPoints(WorldMapDetailFrame)
    fallbackOverlay:SetFrameLevel(baseLevel + 4)
    if type(fallbackOverlay.EnableMouse) == "function" then
        fallbackOverlay:EnableMouse(true)
    end
    fallbackOverlay:Hide()

    local backdrop = fallbackOverlay:CreateTexture(nil, "BACKGROUND")
    backdrop:SetAllPoints(fallbackOverlay)
    backdrop:SetTexture(0.05, 0.05, 0.06, 0.97)
    fallbackOverlay.backdrop = backdrop

    -- Native Blizzard parchment floor maps are 3:2 (1002:668)
    local mapCanvas = CreateFrame("Frame", nil, fallbackOverlay)
    mapCanvas:SetSize(942, 628)
    mapCanvas:SetPoint("CENTER", fallbackOverlay, "CENTER", 0, -14)
    fallbackOverlay.mapCanvas = mapCanvas

    local mapTex = mapCanvas:CreateTexture(nil, "ARTWORK")
    mapTex:SetAllPoints(mapCanvas)
    mapCanvas.mapTex = mapTex

    local titleText = fallbackOverlay:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    titleText:SetPoint("TOP", fallbackOverlay, "TOP", 0, -6)
    fallbackOverlay.titleText = titleText

    local subText = fallbackOverlay:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subText:SetPoint("TOP", titleText, "BOTTOM", 0, -1)
    fallbackOverlay.subText = subText

    local prevBtn = CreateFrame("Button", nil, fallbackOverlay, "UIPanelButtonTemplate")
    prevBtn:SetSize(24, 20)
    prevBtn:SetPoint("RIGHT", titleText, "LEFT", -14, 0)
    prevBtn:SetText("<")
    prevBtn:SetScript("OnClick", function()
        WorldMapHook:StepFallbackFloor(-1)
    end)
    fallbackOverlay.prevBtn = prevBtn

    local nextBtn = CreateFrame("Button", nil, fallbackOverlay, "UIPanelButtonTemplate")
    nextBtn:SetSize(24, 20)
    nextBtn:SetPoint("LEFT", titleText, "RIGHT", 14, 0)
    nextBtn:SetText(">")
    nextBtn:SetScript("OnClick", function()
        WorldMapHook:StepFallbackFloor(1)
    end)
    fallbackOverlay.nextBtn = nextBtn

    local pinOverlay = CreateFrame("Frame", "RetailJournal335WorldMapPinOverlay", WorldMapDetailFrame)
    pinOverlay:SetAllPoints(WorldMapDetailFrame)
    pinOverlay:SetFrameLevel(baseLevel + 5)
    pinOverlay:Show()

    -- Multi-wing selector bar for shared WorldMapArea dungeons (Dire Maul, Scarlet Monastery, etc.)
    local wingBar = CreateFrame("Frame", "RetailJournal335WorldMapWingBar", pinOverlay)
    wingBar:SetSize(640, 26)
    wingBar:SetPoint("TOPLEFT", pinOverlay, "TOPLEFT", 12, -32)
    wingBar:SetFrameLevel(baseLevel + 12)
    wingBar:Hide()
    wingBar.buttons = {}
    self.wingBar = wingBar

    local playerPin = self:CreatePlayerArrow(mapCanvas)
    if playerPin and playerPin.SetFrameLevel then
        playerPin:SetFrameLevel(baseLevel + 10)
    end
    fallbackOverlay.playerPin = playerPin

    self.fallbackOverlay = fallbackOverlay
    self.pinOverlay = pinOverlay
    self.pins = self.pins or {}
end

function WorldMapHook:CreatePlayerArrow(parent)
    if not parent or type(CreateFrame) ~= "function" then
        return nil
    end
    local arrow = CreateFrame("Frame", nil, parent)
    arrow:SetSize(24, 24)
    if type(arrow.EnableMouse) == "function" then
        arrow:EnableMouse(false)
    end
    local tex = arrow:CreateTexture(nil, "OVERLAY")
    tex:SetAllPoints(arrow)
    tex:SetTexture("Interface\\Minimap\\MinimapArrow")
    if type(tex.SetDrawLayer) == "function" then
        tex:SetDrawLayer("OVERLAY")
    end
    arrow.tex = tex
    arrow:Hide()
    return arrow
end

function WorldMapHook:UpdateApproxLocation(event)
    local curInst = self:ResolveCurrentDungeonInstance()
    if not curInst then
        self._approxLoc = nil
        return
    end

    local wingGroup = self:GetSharedWingGroup(curInst)
    local searchInsts = (wingGroup and #wingGroup > 0) and wingGroup or { curInst }

    local loc = ns.L
    local toLower = (loc and loc.Utf8Lower) or string.lower
    if event == "PLAYER_TARGET_CHANGED" and type(UnitName) == "function" then
        local tName = UnitName("target")
        if tName and tName ~= "" then
            local targetLower = toLower(tName)
            for _, candidate in ipairs(searchInsts) do
                if candidate.bosses then
                    for _, boss in ipairs(candidate.bosses) do
                        local matched = false
                        if boss.name and toLower(boss.name) == targetLower then
                            matched = true
                        elseif loc and loc.AllBossNames then
                            for _, bn in ipairs(loc:AllBossNames(boss)) do
                                if toLower(bn) == targetLower then
                                    matched = true
                                    break
                                end
                            end
                        end
                        if matched and boss.x and boss.y then
                            local fl = boss.floor or candidate.defaultFloor or 1
                            local bDisplay = (loc and loc:BossName(boss)) or boss.name
                            self._approxLoc = {
                                instanceID = candidate.id,
                                instanceMapID = candidate.instanceMapID,
                                floor = fl,
                                x = boss.x,
                                y = boss.y,
                                label = (loc and loc:T("NEAR_BOSS", bDisplay)) or ("Near " .. bDisplay),
                            }
                            self.indoorFallbackFloor = fl
                            if WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown() and self._fallbackActive then
                                self:RefreshPins()
                            end
                            return
                        end
                    end
                end
            end
        end
        return
    end

    local subZone = ""
    if type(GetSubZoneText) == "function" then
        subZone = GetSubZoneText() or ""
    end
    if subZone == "" and type(GetMinimapZoneText) == "function" then
        subZone = GetMinimapZoneText() or ""
    end
    if subZone ~= "" then
        local subLower = toLower(subZone)
        for _, candidate in ipairs(searchInsts) do
            if type(candidate.floors) == "table" then
                for flIdx, flInfo in ipairs(candidate.floors) do
                    local flName = type(flInfo) == "table" and flInfo.name or flInfo
                    local matchedFl = (type(flName) == "string" and flName ~= "" and toLower(flName) == subLower)
                    if not matchedFl and type(flName) == "string" and flName ~= "" and loc and loc.AllFloorNames then
                        for _, lf in ipairs(loc:AllFloorNames(flName)) do
                            if toLower(lf) == subLower then
                                matchedFl = true
                                break
                            end
                        end
                    end
                    if matchedFl then
                        self.indoorFallbackFloor = flIdx
                        local cx, cy = 0.5, 0.5
                        if candidate.bosses then
                            local sx, sy, cnt = 0, 0, 0
                            for _, b in ipairs(candidate.bosses) do
                                if (b.floor or 1) == flIdx and b.x and b.y then
                                    sx = sx + b.x
                                    sy = sy + b.y
                                    cnt = cnt + 1
                                end
                            end
                            if cnt > 0 then
                                cx = sx / cnt
                                cy = sy / cnt
                            elseif candidate.entrance and candidate.entrance.x and candidate.entrance.y and flIdx == (candidate.defaultFloor or 1) then
                                cx, cy = candidate.entrance.x, candidate.entrance.y
                            end
                        end
                        self._approxLoc = {
                            instanceID = candidate.id,
                            instanceMapID = candidate.instanceMapID,
                            floor = flIdx,
                            x = cx,
                            y = cy,
                            label = (loc and loc:T("SUBZONE_FMT", subZone)) or ("Subzone: " .. subZone),
                        }
                        if WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown() and self._fallbackActive then
                            self:RefreshPins()
                        end
                        return
                    end
                end
            end
        end
    end

    if (not self._approxLoc or self._approxLoc.instanceMapID ~= curInst.instanceMapID) and curInst.entrance and curInst.entrance.x and curInst.entrance.y then
        local defFl = curInst.defaultFloor or 1
        self.indoorFallbackFloor = defFl
        self._approxLoc = {
            instanceID = curInst.id,
            instanceMapID = curInst.instanceMapID,
            floor = defFl,
            x = curInst.entrance.x,
            y = curInst.entrance.y,
            label = (loc and loc:T("INSTANCE_ENTRANCE")) or "Instance Entrance",
        }
    end
end

function WorldMapHook:ResolvePlayerMapPosition(inst, floorNum)
    if not inst or type(GetPlayerMapPosition) ~= "function" then
        return nil
    end
    local curInst = self:ResolveCurrentDungeonInstance()
    if not curInst then
        return nil
    end
    local sameInst = (curInst.id == inst.id)
    if not sameInst and inst.instanceMapID and curInst.instanceMapID and inst.instanceMapID == curInst.instanceMapID then
        sameInst = true
    end
    if not sameInst then
        return nil
    end

    local facing = (type(GetPlayerFacing) == "function" and GetPlayerFacing()) or 0

    -- 1. Try exact 3.3.5a client GPS (native WotLK dungeons or Classic/TBC with WDM MPQ patch)
    local curArea = self:GetNormalizedMapAreaID()
    local curFile = (type(GetMapInfo) == "function" and GetMapInfo()) or nil
    local mapMatches = true
    if inst.worldMapAreaID and inst.worldMapAreaID > 0 and curArea > 0 and curArea ~= inst.worldMapAreaID then
        if not (inst.mapFile and inst.mapFile ~= "" and curFile == inst.mapFile) then
            mapMatches = false
        end
    end
    local curFloor = (type(GetCurrentMapDungeonLevel) == "function" and GetCurrentMapDungeonLevel()) or 0
    if mapMatches and not (curFloor > 0 and floorNum and curFloor ~= floorNum) then
        local px, py = GetPlayerMapPosition("player")
        if px and py and (px > 0 or py > 0) then
            return px, py, facing, true, "Your Location"
        end
    end

    -- 2. Approximate Pure-Lua fallback (subzone / boss proximity / entrance)
    local approx = self._approxLoc
    if approx and (approx.instanceID == inst.id or (approx.instanceMapID and inst.instanceMapID and approx.instanceMapID == inst.instanceMapID)) then
        if not floorNum or approx.floor == floorNum then
            return approx.x, approx.y, facing, false, approx.label
        end
    end
    if inst.entrance and inst.entrance.x and inst.entrance.y and (not floorNum or floorNum == (inst.defaultFloor or 1)) then
        return inst.entrance.x, inst.entrance.y, facing, false, "Instance Entrance"
    end
    return nil
end

function WorldMapHook:UpdatePlayerArrow(arrow, anchorFrame, inst, floorNum, cw, ch)
    if not (arrow and anchorFrame and inst) then
        if arrow then arrow:Hide() end
        return false, false, nil
    end
    local px, py, facing, isExact, label = self:ResolvePlayerMapPosition(inst, floorNum)
    if px and py then
        arrow:ClearAllPoints()
        arrow:SetPoint("CENTER", anchorFrame, "TOPLEFT", px * cw, -py * ch)
        if arrow.tex then
            if type(arrow.tex.SetRotation) == "function" then
                arrow.tex:SetRotation(facing or 0)
            end
            if type(arrow.tex.SetVertexColor) == "function" then
                if isExact then
                    arrow.tex:SetVertexColor(1.0, 1.0, 1.0, 1.0)
                else
                    arrow.tex:SetVertexColor(0.35, 0.92, 1.0, 0.95)
                end
            end
        end
        arrow._isExactPos = isExact
        arrow._posLabel = label
        arrow:Show()
        return true, isExact, label
    end
    arrow:Hide()
    return false, false, nil
end

function WorldMapHook:UpdateFallbackPlayerPin()
    if not (self._fallbackActive and self.fallbackOverlay and self.fallbackOverlay:IsShown() and self._activeFallbackInst) then
        if self.fallbackOverlay and self.fallbackOverlay.playerPin then
            self.fallbackOverlay.playerPin:Hide()
        end
        return false
    end
    local canvas = self.fallbackOverlay.mapCanvas
    local cw = (canvas.GetWidth and canvas:GetWidth()) or 942
    local ch = (canvas.GetHeight and canvas:GetHeight()) or 628
    if cw <= 0 then cw = 942 end
    if ch <= 0 then ch = 628 end
    return self:UpdatePlayerArrow(self.fallbackOverlay.playerPin, canvas, self._activeFallbackInst, self._activeFallbackFloor, cw, ch)
end

function WorldMapHook:GetSharedWingGroup(inst)
    if not inst then
        return nil
    end
    self:BuildMapIndexes()
    local wmaID = self:GetInstanceWorldMapAreaID(inst)
    if wmaID and wmaID > 0 and self._byAreaID and self._byAreaID[wmaID] and #self._byAreaID[wmaID] > 1 then
        return self._byAreaID[wmaID], "area:" .. tostring(wmaID)
    end
    if inst.mapFile and inst.mapFile ~= "" and self._byMapFile and self._byMapFile[inst.mapFile] and #self._byMapFile[inst.mapFile] > 1 then
        return self._byMapFile[inst.mapFile], "file:" .. tostring(inst.mapFile)
    end
    return nil, nil
end

function WorldMapHook:GetSelectedWingInstance(instList)
    if not instList or #instList == 0 then
        return nil
    end
    if #instList == 1 then
        return instList[1]
    end
    self._selectedWingByGroup = self._selectedWingByGroup or {}
    local _, gKey = self:GetSharedWingGroup(instList[1])
    local chosenID = gKey and self._selectedWingByGroup[gKey]
    if chosenID then
        for _, inst in ipairs(instList) do
            if inst.id == chosenID then
                return inst
            end
        end
    end
    return instList[1]
end

function WorldMapHook:SelectWingInstance(inst)
    if not inst then
        return
    end
    self._selectedWingByGroup = self._selectedWingByGroup or {}
    local _, gKey = self:GetSharedWingGroup(inst)
    if gKey then
        self._selectedWingByGroup[gKey] = inst.id
    end
    local targetFloor = inst.defaultFloor or 1
    if self.forcedFallback then
        self.forcedFallback = {
            instanceID = inst.id,
            floor = targetFloor,
        }
    elseif self:HasTileMapAvailable(inst) and type(SetDungeonMapLevel) == "function" then
        local numLevels = (type(GetNumDungeonMapLevels) == "function" and GetNumDungeonMapLevels()) or 0
        if numLevels >= targetFloor and targetFloor >= 1 then
            SetDungeonMapLevel(targetFloor)
        end
    end
    self:RefreshPins()
end

function WorldMapHook:UpdateWingBar(instList, selectedInst)
    if not self.wingBar then
        return
    end
    if not instList or #instList <= 1 then
        self.wingBar:Hide()
        return
    end
    local prevBtn = nil
    for i, inst in ipairs(instList) do
        local btn = self.wingBar.buttons[i]
        if not btn then
            btn = CreateFrame("Button", nil, self.wingBar, "UIPanelButtonTemplate")
            btn:SetHeight(22)
            if type(btn.EnableMouse) == "function" then
                btn:EnableMouse(true)
            end
            self.wingBar.buttons[i] = btn
        end
        local label = (ns.L and ns.L:InstName(inst)) or inst.name or inst.id
        local short = label:match("^[^%-]+%-%s*(.+)$") or label:match("^.-%s+\226\128\148%s+(.+)$")
        if short and #instList >= 3 then
            label = short
        end
        btn:SetText(label)
        local charCount = (ns.L and ns.L.Utf8Len and ns.L.Utf8Len(label)) or #label
        btn:SetWidth(math.max(96, math.min(200, (charCount * 7) + 22)))
        btn:ClearAllPoints()
        if not prevBtn then
            btn:SetPoint("LEFT", self.wingBar, "LEFT", 0, 0)
        else
            btn:SetPoint("LEFT", prevBtn, "RIGHT", 4, 0)
        end
        local isSel = (selectedInst and inst.id == selectedInst.id)
        if type(btn.LockHighlight) == "function" and type(btn.UnlockHighlight) == "function" then
            if isSel then btn:LockHighlight() else btn:UnlockHighlight() end
        end
        btn._wingInst = inst
        btn:SetScript("OnClick", function(selfBtn)
            WorldMapHook:SelectWingInstance(selfBtn._wingInst)
        end)
        btn:Show()
        prevBtn = btn
    end
    for i = #instList + 1, #self.wingBar.buttons do
        self.wingBar.buttons[i]:Hide()
    end
    self.wingBar:Show()
end

function WorldMapHook:StepFallbackFloor(delta)
    if not self._activeFallbackInst then
        return
    end
    local total = self:GetFloorCount(self._activeFallbackInst)
    local cur = self._activeFallbackFloor or 1
    local nxt = cur + delta
    if nxt < 1 then
        nxt = total
    elseif nxt > total then
        nxt = 1
    end
    if self.forcedFallback then
        self.forcedFallback.floor = nxt
    else
        self.indoorFallbackFloor = nxt
    end
    self:RefreshPins()
end

function WorldMapHook:EnsureToggleButtons()
    if not WorldMapFrame or self.guideButton then
        return
    end

    local guideBtn = CreateFrame("Button", "RetailJournal335WorldMapButton", WorldMapFrame, "UIPanelButtonTemplate")
    guideBtn:SetSize(124, 22)
    guideBtn:SetText((ns.L and ns.L:T("ADVENTURE_GUIDE")) or "Adventure Guide")
    guideBtn:SetScript("OnClick", function()
        local activeInsts = WorldMapHook:ResolveActiveWorldMapInstances()
        local targetInst = WorldMapHook._activeFallbackInst or WorldMapHook:GetSelectedWingInstance(activeInsts)
        WorldMapHook:CloseFullscreenMapIfNeeded()
        if targetInst and ns.UI and type(ns.UI.OpenInstance) == "function" then
            ns.UI:OpenInstance(targetInst.id, "loot")
        elseif ns.UI and type(ns.UI.Toggle) == "function" then
            ns.UI:Toggle()
        end
    end)

    local fallbackBtn = CreateFrame("Button", "RetailJournal335WorldMapFallbackButton", WorldMapFrame, "UIPanelButtonTemplate")
    fallbackBtn:SetSize(112, 22)
    fallbackBtn:SetText((ns.L and ns.L:T("ZONE_MAP")) or "Zone Map")
    fallbackBtn:Hide()
    fallbackBtn:SetScript("OnClick", function()
        if WorldMapHook.forcedFallback then
            WorldMapHook.forcedFallback = nil
            WorldMapHook.fallbackEnabled = false
        else
            WorldMapHook.fallbackEnabled = not WorldMapHook.fallbackEnabled
        end
        WorldMapHook:RefreshPins()
    end)

    self.guideButton = guideBtn
    self.journalButton = guideBtn
    self.fallbackToggleButton = fallbackBtn
    self:UpdateToggleButtonsLayout()
end

function WorldMapHook:UpdateToggleButtonsLayout()
    if not (self.guideButton and WorldMapFrame) then
        return
    end
    local frameLevel = (WorldMapFrame.GetFrameLevel and WorldMapFrame:GetFrameLevel() or 87) + 12
    self.guideButton:SetFrameLevel(frameLevel)
    if self.fallbackToggleButton then
        self.fallbackToggleButton:SetFrameLevel(frameLevel)
    end

    local isWindowed = WORLDMAP_SETTINGS and WORLDMAP_WINDOWED_SIZE and WORLDMAP_SETTINGS.size == WORLDMAP_WINDOWED_SIZE
    local anchorBtn
    if isWindowed and WorldMapFrameSizeUpButton then
        anchorBtn = WorldMapFrameSizeUpButton
    elseif WorldMapFrameSizeDownButton then
        anchorBtn = WorldMapFrameSizeDownButton
    elseif WorldMapFrameCloseButton then
        anchorBtn = WorldMapFrameCloseButton
    end

    self.guideButton:ClearAllPoints()
    if anchorBtn then
        self.guideButton:SetPoint("RIGHT", anchorBtn, "LEFT", -4, 0)
    else
        self.guideButton:SetPoint("TOPRIGHT", WorldMapFrame, "TOPRIGHT", -64, -6)
    end

    if self.fallbackToggleButton then
        self.fallbackToggleButton:ClearAllPoints()
        self.fallbackToggleButton:SetPoint("RIGHT", self.guideButton, "LEFT", -4, 0)
    end
end

function WorldMapHook:ApplyFrameLevels()
    local baseLevel = GetBasePOIFrameLevel()
    if self.fallbackOverlay then
        self.fallbackOverlay:SetFrameLevel(baseLevel + 4)
    end
    if self.pinOverlay then
        self.pinOverlay:SetFrameLevel(baseLevel + 5)
    end
    self:UpdateToggleButtonsLayout()
end

function WorldMapHook:AcquirePin(index)
    self.pins = self.pins or {}
    local pin = self.pins[index]
    if not pin then
        pin = self:CreateBossPin(self.pinOverlay, DEFAULT_PIN_SIZE, {
            useWorldMapTooltip = true,
        })
        self.pins[index] = pin
    end
    return pin
end

function WorldMapHook:HideUnusedPins(fromIndex)
    if not self.pins then
        return
    end
    for i = fromIndex, #self.pins do
        self.pins[i]:Hide()
        self.pins[i].isHighlighted = false
    end
end

function WorldMapHook:SyncPulseDriver()
    if not self.pinOverlay then
        return
    end
    local shown = not (WorldMapFrame and WorldMapFrame.IsShown and not WorldMapFrame:IsShown())
    local needPulse = shown and (self.highlightedBossID ~= nil or self._fallbackActive)
    if needPulse then
        if not self._pulseOnUpdateAttached then
            self._pulseOnUpdateAttached = true
            self.pinOverlay:SetScript("OnUpdate", function()
                WorldMapHook:OnPulseUpdate()
            end)
        end
    elseif self._pulseOnUpdateAttached then
        self._pulseOnUpdateAttached = false
        self.pinOverlay:SetScript("OnUpdate", nil)
    end
end

function WorldMapHook:OnPulseUpdate()
    local now = GetClock()
    if self._fallbackActive and now - (self._lastPlayerPulse or 0) >= 0.05 then
        self._lastPlayerPulse = now
        self:UpdateFallbackPlayerPin()
    end
    if not self.highlightedBossID then
        self:SyncPulseDriver()
        return
    end
    if self.highlightedUntil and now > self.highlightedUntil then
        self.highlightedBossID = nil
        self.highlightedUntil = nil
        if self.pins then
            for _, pin in ipairs(self.pins) do
                if pin:IsShown() and pin.isHighlighted then
                    pin.isHighlighted = false
                    if pin.highlight and not pin._hovered and not pin.isSelected then
                        pin.highlight:Hide()
                        if type(pin.highlight.SetAlpha) == "function" then
                            pin.highlight:SetAlpha(1.0)
                        end
                        if type(pin.highlight.SetScale) == "function" then
                            pin.highlight:SetScale(1.0)
                        end
                    end
                end
            end
        end
        self:SyncPulseDriver()
        return
    end

    local wave = 0.5 + 0.5 * math.sin(now * 6.0)
    if self.pins then
        for _, pin in ipairs(self.pins) do
            if pin:IsShown() and pin.isHighlighted and pin.highlight then
                pin.highlight:Show()
                if type(pin.highlight.SetAlpha) == "function" then
                    pin.highlight:SetAlpha(0.45 + 0.55 * wave)
                end
                if type(pin.highlight.SetScale) == "function" then
                    pin.highlight:SetScale(1.05 + 0.35 * wave)
                end
            end
        end
    end
end

function WorldMapHook:RefreshPins()
    self:EnsureOverlays()
    self:EnsureToggleButtons()
    if not self.pinOverlay then
        return
    end

    local now = GetClock()
    if self.highlightedUntil and now > self.highlightedUntil then
        self.highlightedBossID = nil
        self.highlightedUntil = nil
    end

    local activeInsts = self:ResolveActiveWorldMapInstances()
    local useNativePins = false
    if activeInsts and #activeInsts > 0 then
        for _, inst in ipairs(activeInsts) do
            if self:HasTileMapAvailable(inst) then
                useNativePins = true
                break
            end
        end
    end

    local indoorInst = (not useNativePins) and self:ResolveCurrentDungeonInstance() or nil
    local indoorNeedsFallback = indoorInst and (not self:HasTileMapAvailable(indoorInst))

    local fallbackInst = nil
    local fallbackFloor = 1
    if not useNativePins then
        if self.forcedFallback then
            fallbackInst = ns.Data and ns.Data.InstanceByID and ns.Data.InstanceByID[self.forcedFallback.instanceID]
            fallbackFloor = self.forcedFallback.floor or 1
        elseif indoorNeedsFallback and self.fallbackEnabled then
            fallbackInst = indoorInst
            fallbackFloor = self.indoorFallbackFloor or 1
        end
    end

    if self.guideButton then
        self.guideButton:SetText((ns.L and ns.L:T("ADVENTURE_GUIDE")) or "Adventure Guide")
    end
    if self.fallbackToggleButton then
        if (indoorNeedsFallback or self.forcedFallback) and not useNativePins then
            self.fallbackToggleButton:Show()
            self.fallbackToggleButton:SetText((ns.L and ns.L:T(fallbackInst and "ZONE_MAP" or "DUNGEON_MAP")) or (fallbackInst and "Zone Map" or "Dungeon Map"))
        else
            self.fallbackToggleButton:Hide()
        end
    end

    if fallbackInst then
        local loc = ns.L
        self._fallbackActive = true
        self._activeFallbackInst = fallbackInst
        local wingGroup = self:GetSharedWingGroup(fallbackInst)
        self:UpdateWingBar(wingGroup, fallbackInst)
        local totalFloors = self:GetFloorCount(fallbackInst)
        if fallbackFloor < 1 or fallbackFloor > totalFloors then
            fallbackFloor = 1
        end
        self._activeFallbackFloor = fallbackFloor

        local texPath, isSchematic = self:GetFallbackMapTexturePath(fallbackInst, fallbackFloor)
        self.fallbackOverlay.mapCanvas.mapTex:SetTexture(texPath)
        self.fallbackOverlay.titleText:SetText(((loc and loc:InstName(fallbackInst)) or fallbackInst.name) .. " - " .. self:GetFloorName(fallbackInst, fallbackFloor))
        if isSchematic then
            self.fallbackOverlay.subText:SetText((loc and loc:T("SRC_BLIZZ_PARCHMENT")) or "Parchment Dungeon Layout")
        else
            self.fallbackOverlay.subText:SetText((loc and loc:T("DUNGEON_MAP")) or "Dungeon Map")
        end

        if totalFloors > 1 then
            self.fallbackOverlay.prevBtn:Show()
            self.fallbackOverlay.nextBtn:Show()
        else
            self.fallbackOverlay.prevBtn:Hide()
            self.fallbackOverlay.nextBtn:Hide()
        end
        self.fallbackOverlay:Show()

        local canvas = self.fallbackOverlay.mapCanvas
        local cw = (canvas.GetWidth and canvas:GetWidth()) or 942
        local ch = (canvas.GetHeight and canvas:GetHeight()) or 628
        if cw <= 0 then cw = 942 end
        if ch <= 0 then ch = 628 end

        local hasPlayerPos, isExactPos, posLabel = self:UpdatePlayerArrow(self.fallbackOverlay.playerPin, canvas, fallbackInst, fallbackFloor, cw, ch)
        if hasPlayerPos and not isExactPos and indoorInst and (indoorInst.id == fallbackInst.id or (indoorInst.instanceMapID and fallbackInst.instanceMapID == indoorInst.instanceMapID)) then
            local dmText = (loc and loc:T("DUNGEON_MAP")) or "Dungeon Map"
            self.fallbackOverlay.subText:SetText(dmText .. " |cff66d9ff(" .. tostring(posLabel or "Approx.") .. ")|r")
        elseif not hasPlayerPos and indoorInst and (indoorInst.id == fallbackInst.id or (indoorInst.instanceMapID and fallbackInst.instanceMapID == indoorInst.instanceMapID)) then
            self.fallbackOverlay.subText:SetText((loc and loc:T("DUNGEON_MAP")) or "Dungeon Map")
        end

        local pinScale = (type(RetailJournal335DB) == "table" and tonumber(RetailJournal335DB.mapPinScale)) or 0.90
        local diff = self:ResolveDifficulty(fallbackInst)
        local pinIdx = 0
        if fallbackInst.bosses then
            for _, boss in ipairs(fallbackInst.bosses) do
                local bFloor = boss.floor or 1
                local bx = boss.x or boss.mapX
                local by = boss.y or boss.mapY
                if bFloor == fallbackFloor and bx and by then
                    pinIdx = pinIdx + 1
                    local pin = self:AcquirePin(pinIdx)
                    if type(pin.ApplyPinScale) == "function" then
                        pin:ApplyPinScale(pinScale)
                    end
                    local isHL = (self.highlightedBossID == boss.id)
                    self:ConfigureBossPin(pin, fallbackInst, boss, diff, isHL, false)
                    pin:ClearAllPoints()
                    pin:SetPoint("CENTER", canvas, "TOPLEFT", bx * cw, -by * ch)
                    pin:Show()
                end
            end
        end
        self:HideUnusedPins(pinIdx + 1)
    else
        self._fallbackActive = false
        self._activeFallbackInst = nil
        if self.fallbackOverlay then
            if self.fallbackOverlay.playerPin then
                self.fallbackOverlay.playerPin:Hide()
            end
            self.fallbackOverlay:Hide()
        end

        if useNativePins and activeInsts then
            local selectedWing = self:GetSelectedWingInstance(activeInsts)
            self:UpdateWingBar(activeInsts, selectedWing)
            local currentFloor = (type(GetCurrentMapDungeonLevel) == "function" and GetCurrentMapDungeonLevel()) or 1
            if currentFloor == 0 then
                currentFloor = 1
            end

            local w = (self.pinOverlay.GetWidth and self.pinOverlay:GetWidth()) or 0
            local h = (self.pinOverlay.GetHeight and self.pinOverlay:GetHeight()) or 0
            if w <= 0 and WorldMapDetailFrame and WorldMapDetailFrame.GetWidth then
                w = WorldMapDetailFrame:GetWidth() or 0
            end
            if h <= 0 and WorldMapDetailFrame and WorldMapDetailFrame.GetHeight then
                h = WorldMapDetailFrame:GetHeight() or 0
            end
            if w <= 0 then w = 1002 end
            if h <= 0 then h = 668 end

            local pinScale = (type(RetailJournal335DB) == "table" and tonumber(RetailJournal335DB.mapPinScale)) or 0.90
            local pinIdx = 0
            for _, inst in ipairs(activeInsts) do
                if self:HasTileMapAvailable(inst) and inst.bosses then
                    local diff = self:ResolveDifficulty(inst)
                    for _, boss in ipairs(inst.bosses) do
                        local bFloor = boss.floor or 1
                        local bx = boss.x or boss.mapX
                        local by = boss.y or boss.mapY
                        if bFloor == currentFloor and bx and by then
                            pinIdx = pinIdx + 1
                            local pin = self:AcquirePin(pinIdx)
                            if type(pin.ApplyPinScale) == "function" then
                                pin:ApplyPinScale(pinScale)
                            end
                            local isHL = (self.highlightedBossID == boss.id)
                            self:ConfigureBossPin(pin, inst, boss, diff, isHL, false)
                            pin:ClearAllPoints()
                            pin:SetPoint("CENTER", self.pinOverlay, "TOPLEFT", bx * w, -by * h)
                            pin:Show()
                        end
                    end
                end
            end
            self:HideUnusedPins(pinIdx + 1)
        else
            self:UpdateWingBar(nil, nil)
            self:HideUnusedPins(1)
        end
    end

    if ns.ZonePortalPins and type(ns.ZonePortalPins.RefreshPins) == "function" then
        ns.ZonePortalPins:RefreshPins()
    end
    self:SyncPulseDriver()
end

function WorldMapHook:HighlightBoss(instanceID, bossID)
    local inst = ns.Data and ns.Data.InstanceByID and ns.Data.InstanceByID[instanceID]
    if not inst then
        return
    end
    self._selectedWingByGroup = self._selectedWingByGroup or {}
    local _, gKey = self:GetSharedWingGroup(inst)
    if gKey then
        self._selectedWingByGroup[gKey] = inst.id
    end
    local targetBoss = nil
    if bossID and inst.bosses then
        for _, b in ipairs(inst.bosses) do
            if b.id == bossID then
                targetBoss = b
                break
            end
        end
    end
    if not targetBoss and bossID and ns.Data and ns.Data.BossByID then
        targetBoss = ns.Data.BossByID[bossID]
    end
    local targetFloor = (targetBoss and targetBoss.floor) or inst.defaultFloor or 1

    self.highlightedBossID = bossID
    self.highlightedUntil = GetClock() + HIGHLIGHT_DURATION

    local inCombat = (type(InCombatLockdown) == "function" and InCombatLockdown())
    if WorldMapFrame and not (WorldMapFrame.IsShown and WorldMapFrame:IsShown()) then
        if not inCombat and type(ShowUIPanel) == "function" then
            ShowUIPanel(WorldMapFrame)
        elseif not inCombat and type(WorldMapFrame.Show) == "function" then
            WorldMapFrame:Show()
        end
    end

    local wmaID = self:GetInstanceWorldMapAreaID(inst)
    if self:HasTileMapAvailable(inst) and wmaID and wmaID > 0 and type(SetMapByID) == "function" then
        self.forcedFallback = nil
        SetMapByID(wmaID)
        if type(SetDungeonMapLevel) == "function" then
            local numLevels = (type(GetNumDungeonMapLevels) == "function" and GetNumDungeonMapLevels()) or 0
            if numLevels > 0 then
                SetDungeonMapLevel(targetFloor)
            end
        end
    else
        self._suppressForcedClear = true
        if inst.zoneMapID and inst.zoneMapID > 0 and type(SetMapByID) == "function" then
            SetMapByID(inst.zoneMapID)
        end
        local curArea = self:GetNormalizedMapAreaID()
        local curFile = (type(GetMapInfo) == "function" and GetMapInfo()) or nil
        self.forcedFallback = {
            instanceID = inst.id,
            floor = targetFloor,
            areaID = (curArea and curArea > 0 and curArea) or inst.zoneMapID,
            mapFile = curFile or inst.zoneMapFile,
        }
        self._suppressForcedClear = false
    end

    self:RefreshPins()
end

function WorldMapHook:InstallHooks()
    if self._hooksInstalled then
        return
    end
    if not (WorldMapFrame and WorldMapDetailFrame) then
        return
    end
    self._hooksInstalled = true
    self.fallbackEnabled = true

    self:EnsureOverlays()
    self:EnsureToggleButtons()

    if type(hooksecurefunc) == "function" then
        if type(WorldMapFrame_Update) == "function" then
            hooksecurefunc("WorldMapFrame_Update", function()
                if not WorldMapHook._suppressForcedClear then
                    local active = WorldMapHook:ResolveActiveWorldMapInstances()
                    if active and #active > 0 and WorldMapHook:HasTileMapAvailable(active[1]) then
                        WorldMapHook.forcedFallback = nil
                    elseif WorldMapHook.forcedFallback then
                        local curArea = WorldMapHook:GetNormalizedMapAreaID()
                        local curFile = (type(GetMapInfo) == "function" and GetMapInfo()) or nil
                        local fb = WorldMapHook.forcedFallback
                        local areaMoved = (fb.areaID and fb.areaID > 0 and curArea and curArea > 0 and curArea ~= fb.areaID)
                        local fileMoved = (fb.mapFile and fb.mapFile ~= "" and curFile and curFile ~= "" and curFile ~= fb.mapFile)
                        if areaMoved or fileMoved then
                            WorldMapHook.forcedFallback = nil
                        end
                    end
                end
                WorldMapHook:RefreshPins()
            end)
        end

        if type(WorldMapFrame_ResetFrameLevels) == "function" then
            hooksecurefunc("WorldMapFrame_ResetFrameLevels", function()
                WorldMapHook:ApplyFrameLevels()
            end)
        end

        if type(WorldMap_ToggleSizeUp) == "function" then
            hooksecurefunc("WorldMap_ToggleSizeUp", function()
                WorldMapHook:UpdateToggleButtonsLayout()
            end)
        end

        if type(WorldMap_ToggleSizeDown) == "function" then
            hooksecurefunc("WorldMap_ToggleSizeDown", function()
                WorldMapHook:UpdateToggleButtonsLayout()
            end)
        end
    end

    if type(WorldMapFrame.HookScript) == "function" then
        WorldMapFrame:HookScript("OnShow", function()
            WorldMapHook:UpdateToggleButtonsLayout()
            WorldMapHook:RefreshPins()
        end)
        WorldMapFrame:HookScript("OnHide", function()
            WorldMapHook.forcedFallback = nil
            WorldMapHook.highlightedBossID = nil
            WorldMapHook.highlightedUntil = nil
            WorldMapHook:SyncPulseDriver()
            WorldMapHook:HideBossTooltip(true)
        end)
    end
end

function WorldMapHook:Init()
    if self._initialized then
        return
    end
    self._initialized = true
    self.fallbackEnabled = true

    self:InstallHooks()

    if ns.Events and type(ns.Events.Register) == "function" then
        self._eventsRegistered = true
        ns.Events:Register("LOCKOUT_UPDATED", function()
            if WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown() then
                WorldMapHook:RefreshPins()
            end
        end)
        ns.Events:Register("LOCALE_CHANGED", function()
            if WorldMapHook.guideButton then
                WorldMapHook.guideButton:SetText((ns.L and ns.L:T("ADVENTURE_GUIDE")) or "Adventure Guide")
            end
            if WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown() then
                WorldMapHook:RefreshPins()
            end
        end)
    end

    if type(CreateFrame) == "function" then
        local f = CreateFrame("Frame")
        f:RegisterEvent("PLAYER_LOGIN")
        f:RegisterEvent("PLAYER_ENTERING_WORLD")
        f:RegisterEvent("ZONE_CHANGED_INDOORS")
        f:RegisterEvent("ZONE_CHANGED")
        f:RegisterEvent("PLAYER_TARGET_CHANGED")
        f:SetScript("OnEvent", function(_, event)
            if event == "PLAYER_LOGIN" then
                WorldMapHook:InstallHooks()
                if not WorldMapHook._eventsRegistered and ns.Events and type(ns.Events.Register) == "function" then
                    WorldMapHook._eventsRegistered = true
                    ns.Events:Register("LOCKOUT_UPDATED", function()
                        if WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown() then
                            WorldMapHook:RefreshPins()
                        end
                    end)
                    ns.Events:Register("LOCALE_CHANGED", function()
                        if WorldMapHook.guideButton then
                            WorldMapHook.guideButton:SetText((ns.L and ns.L:T("ADVENTURE_GUIDE")) or "Adventure Guide")
                        end
                        if WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown() then
                            WorldMapHook:RefreshPins()
                        end
                    end)
                end
            elseif event == "PLAYER_ENTERING_WORLD" then
                WorldMapHook.indoorFallbackFloor = 1
                WorldMapHook.fallbackEnabled = true
                WorldMapHook._approxLoc = nil
                WorldMapHook:UpdateApproxLocation(event)
                if WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown() then
                    WorldMapHook:RefreshPins()
                end
            else
                WorldMapHook:UpdateApproxLocation(event)
            end
        end)
    end
end

WorldMapHook:Init()
