local addonName, ns = ...

local ZonePortalPins = {}
ns.ZonePortalPins = ZonePortalPins

local PORTAL_PIN_SIZE = 32
local CLUSTER_RADIUS_SQ = 0.032 * 0.032
local ADDON_BASE = "Interface\\AddOns\\" .. (addonName or "RetailJournal335") .. "\\"

local ZONE_FILE_ALIASES = {
    Ogrimmar = "Orgrimmar",
    Orgrimmar = "Ogrimmar",
}

local function GetBasePOIFrameLevel()
    return WORLDMAP_POI_FRAMELEVEL or 100
end

local function NormalizeZoneFile(mapFile)
    if type(mapFile) ~= "string" or mapFile == "" then
        return nil
    end
    return ZONE_FILE_ALIASES[mapFile] or mapFile
end

local function ExtractXY(coord)
    if type(coord) ~= "table" then
        return nil, nil, nil
    end
    local x = tonumber(coord.x or coord[1])
    local y = tonumber(coord.y or coord[2])
    local floorNum = tonumber(coord.floor)
    if not x or not y then
        return nil, nil, nil
    end
    return x, y, floorNum
end

local function CloseFullscreenWorldMap()
    if ns.WorldMapHook and type(ns.WorldMapHook.CloseFullscreenMapIfNeeded) == "function" then
        ns.WorldMapHook:CloseFullscreenMapIfNeeded()
        return
    end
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

function ZonePortalPins:AddPortalEntry(zoneFile, zoneID, inst, x, y, floorNum, label)
    if not (inst and x and y) then
        return
    end
    local entry = {
        inst = inst,
        x = x,
        y = y,
        floor = floorNum,
        label = label or inst.name,
    }
    if zoneFile and zoneFile ~= "" then
        local normFile = NormalizeZoneFile(zoneFile)
        self._byZoneFile[zoneFile] = self._byZoneFile[zoneFile] or {}
        table.insert(self._byZoneFile[zoneFile], entry)
        if normFile and normFile ~= zoneFile then
            self._byZoneFile[normFile] = self._byZoneFile[normFile] or {}
            table.insert(self._byZoneFile[normFile], entry)
        end
    end
    if zoneID and zoneID > 0 then
        self._byZoneID[zoneID] = self._byZoneID[zoneID] or {}
        table.insert(self._byZoneID[zoneID], entry)
    end
end

function ZonePortalPins:BuildPortalIndex()
    local instances = ns.Data and ns.Data.Instances
    local count = instances and #instances or 0
    if self._indexedCount == count and self._byZoneFile and self._byZoneID then
        return
    end
    self._indexedCount = count
    self._byZoneFile = {}
    self._byZoneID = {}

    if not instances then
        return
    end

    for _, inst in ipairs(instances) do
        local px, py, pFloor = ExtractXY(inst.portalCoord)
        if px and py then
            self:AddPortalEntry(inst.zoneMapFile, inst.zoneMapID, inst, px, py, pFloor, inst.name)
        end

        if type(inst.portal) == "table" then
            local spx, spy, spFloor = ExtractXY(inst.portal)
            if spx and spy then
                self:AddPortalEntry(
                    inst.portal.zoneMapFile or inst.zoneMapFile,
                    inst.portal.zoneMapID or inst.zoneMapID,
                    inst,
                    spx,
                    spy,
                    spFloor,
                    inst.portal.label or inst.name
                )
            end
        end

        for _, key in ipairs({ "portals", "extraPortals" }) do
            local list = inst[key]
            if type(list) == "table" then
                for _, p in ipairs(list) do
                    local ex, ey, eFloor = ExtractXY(p)
                    if ex and ey then
                        self:AddPortalEntry(
                            p.zoneMapFile or inst.zoneMapFile,
                            p.zoneMapID or inst.zoneMapID,
                            inst,
                            ex,
                            ey,
                            eFloor,
                            p.label or inst.name
                        )
                    end
                end
            end
        end
    end
end

function ZonePortalPins:ResolveZonePortals()
    self:BuildPortalIndex()

    local areaID = 0
    if type(GetCurrentMapAreaID) == "function" then
        local raw = GetCurrentMapAreaID() or 0
        if raw > 0 then
            areaID = raw - 1
        end
    end
    local mapFile = (type(GetMapInfo) == "function" and GetMapInfo()) or nil
    local normMapFile = NormalizeZoneFile(mapFile)
    local currentFloor = (type(GetCurrentMapDungeonLevel) == "function" and GetCurrentMapDungeonLevel()) or 0

    local rawEntries = nil
    if areaID > 0 and self._byZoneID[areaID] then
        rawEntries = self._byZoneID[areaID]
    elseif mapFile and self._byZoneFile[mapFile] then
        rawEntries = self._byZoneFile[mapFile]
    elseif normMapFile and self._byZoneFile[normMapFile] then
        rawEntries = self._byZoneFile[normMapFile]
    end

    if not rawEntries then
        return nil
    end

    local clusters = {}
    local seenInstInCluster = {}
    for _, entry in ipairs(rawEntries) do
        local floorMatches = (not entry.floor) or (currentFloor == 0) or (entry.floor == currentFloor)
        if floorMatches then
            local targetCluster = nil
            for idx, cluster in ipairs(clusters) do
                local dx = cluster.x - entry.x
                local dy = cluster.y - entry.y
                if (dx * dx + dy * dy) <= CLUSTER_RADIUS_SQ then
                    targetCluster = cluster
                    if not seenInstInCluster[idx][entry.inst.id] then
                        seenInstInCluster[idx][entry.inst.id] = true
                        table.insert(cluster.entries, entry)
                    end
                    break
                end
            end
            if not targetCluster then
                local newCluster = {
                    x = entry.x,
                    y = entry.y,
                    entries = { entry },
                }
                table.insert(clusters, newCluster)
                seenInstInCluster[#clusters] = { [entry.inst.id] = true }
            end
        end
    end
    return clusters
end

function ZonePortalPins:EnsureOverlay()
    if not WorldMapDetailFrame or self.overlay then
        return
    end
    local overlay = CreateFrame("Frame", "RetailJournal335ZonePortalOverlay", WorldMapDetailFrame)
    overlay:SetAllPoints(WorldMapDetailFrame)
    overlay:Show()

    self.overlay = overlay
    self.pins = self.pins or {}
    self:ApplyFrameLevels()
end

function ZonePortalPins:ApplyHubMenuFrameLevels()
    local menu = self.hubMenu
    if not menu then
        return
    end
    local baseLevel = 20
    if type(menu.SetFrameStrata) == "function" then
        menu:SetFrameStrata("FULLSCREEN_DIALOG")
    end
    if type(menu.SetFrameLevel) == "function" then
        menu:SetFrameLevel(baseLevel)
    end
    if menu.closeBtn then
        if type(menu.closeBtn.SetFrameStrata) == "function" then
            menu.closeBtn:SetFrameStrata("FULLSCREEN_DIALOG")
        end
        if type(menu.closeBtn.SetFrameLevel) == "function" then
            menu.closeBtn:SetFrameLevel(baseLevel + 2)
        end
    end
    for _, row in ipairs(menu.buttons or {}) do
        if type(row.SetFrameStrata) == "function" then
            row:SetFrameStrata("FULLSCREEN_DIALOG")
        end
        if type(row.SetFrameLevel) == "function" then
            row:SetFrameLevel(baseLevel + 2)
        end
        if row.mapBtn then
            if type(row.mapBtn.SetFrameStrata) == "function" then
                row.mapBtn:SetFrameStrata("FULLSCREEN_DIALOG")
            end
            if type(row.mapBtn.SetFrameLevel) == "function" then
                row.mapBtn:SetFrameLevel(baseLevel + 4)
            end
        end
    end
end

function ZonePortalPins:ApplyFrameLevels()
    if self.overlay then
        local level = GetBasePOIFrameLevel() + 5
        if WorldMapButton and type(WorldMapButton.GetFrameLevel) == "function" then
            level = math.max(level, (WorldMapButton:GetFrameLevel() or 0) + 5)
        end
        if WorldMapPOIFrame and type(WorldMapPOIFrame.GetFrameLevel) == "function" then
            level = math.max(level, (WorldMapPOIFrame:GetFrameLevel() or 0) + 5)
        end
        self.overlay:SetFrameLevel(level)
    end
    self:ApplyHubMenuFrameLevels()
end

function ZonePortalPins:HideHubMenu()
    self._menuOwner = nil
    self._menuMapKey = nil
    if self.hubMenu and self.hubMenu:IsShown() then
        self.hubMenu:Hide()
    end
end

function ZonePortalPins:GetCurrentMapKey()
    local areaID = 0
    if type(GetCurrentMapAreaID) == "function" then
        local raw = GetCurrentMapAreaID() or 0
        if raw > 0 then
            areaID = raw - 1
        end
    end
    local mapFile = (type(GetMapInfo) == "function" and GetMapInfo()) or ""
    local floorLevel = (type(GetCurrentMapDungeonLevel) == "function" and GetCurrentMapDungeonLevel()) or 0
    return tostring(areaID) .. ":" .. tostring(mapFile) .. ":" .. tostring(floorLevel)
end

function ZonePortalPins:EnsureHubMenu()
    if self.hubMenu then
        return self.hubMenu
    end
    local menuParent = WorldMapFrame or self.overlay or UIParent
    local menu = CreateFrame("Frame", "RetailJournal335PortalHubMenu", menuParent)
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:SetFrameLevel(20)
    menu:SetSize(296, 72)
    if type(menu.SetClampedToScreen) == "function" then
        menu:SetClampedToScreen(true)
    end
    if type(menu.EnableMouse) == "function" then
        menu:EnableMouse(true)
    end
    if type(menu.SetBackdrop) == "function" then
        menu:SetBackdrop({
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true,
            tileSize = 16,
            edgeSize = 14,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        menu:SetBackdropColor(0.08, 0.06, 0.05, 0.97)
        menu:SetBackdropBorderColor(0.82, 0.66, 0.28, 1.0)
    end

    local header = menu:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    header:SetPoint("TOPLEFT", menu, "TOPLEFT", 10, -8)
    if type(header.SetTextColor) == "function" then
        header:SetTextColor(1.0, 0.85, 0.36)
    end
    header:SetText((ns.L and ns.L:T("HUB_HEADER_DEFAULT")) or "Select Dungeon / Wing")
    menu.header = header

    local closeBtn = CreateFrame("Button", nil, menu, "UIPanelCloseButton")
    closeBtn:SetSize(20, 20)
    closeBtn:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -3, -3)
    closeBtn:SetScript("OnClick", function()
        ZonePortalPins:HideHubMenu()
    end)
    menu.closeBtn = closeBtn

    menu.buttons = {}
    menu:Hide()

    self.hubMenu = menu
    return menu
end

function ZonePortalPins:OpenHubMenu(pin, entries)
    local menu = self:EnsureHubMenu()
    menu:ClearAllPoints()
    local cx = pin and pin.clusterX or 0.5
    local cy = pin and pin.clusterY or 0.5
    if cy > 0.65 and cx > 0.70 then
        menu:SetPoint("BOTTOMRIGHT", pin, "TOPLEFT", -4, 4)
    elseif cy > 0.65 then
        menu:SetPoint("BOTTOMLEFT", pin, "TOPRIGHT", 4, 4)
    elseif cx > 0.70 then
        menu:SetPoint("TOPRIGHT", pin, "BOTTOMLEFT", -4, 4)
    else
        menu:SetPoint("TOPLEFT", pin, "BOTTOMRIGHT", 4, 4)
    end

    self._menuMapKey = self:GetCurrentMapKey()
    if menu.header then
        menu.header:SetText((ns.L and ns.L:T("HUB_HEADER_COUNT", #entries)) or ("Select Dungeon (" .. tostring(#entries) .. ")"))
    end

    local rowHeight = 26
    for i, entry in ipairs(entries) do
        local row = menu.buttons[i]
        if not row then
            row = CreateFrame("Button", nil, menu)
            row:SetHeight(rowHeight)
            if type(row.EnableMouse) == "function" then
                row:EnableMouse(true)
            end
            if type(row.RegisterForClicks) == "function" then
                row:RegisterForClicks("LeftButtonUp")
            end

            local bg = row:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints(row)
            bg:SetTexture(0.14, 0.11, 0.08, 0.75)
            row.bg = bg

            local hl = row:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints(row)
            hl:SetTexture(0.95, 0.78, 0.30, 0.22)

            local text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            text:SetPoint("LEFT", row, "LEFT", 6, 0)
            text:SetPoint("RIGHT", row, "RIGHT", -52, 0)
            if type(text.SetJustifyH) == "function" then
                text:SetJustifyH("LEFT")
            end
            if type(text.SetWordWrap) == "function" then
                text:SetWordWrap(false)
            end
            row.text = text

            local mapBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
            mapBtn:SetSize(44, 20)
            mapBtn:SetPoint("RIGHT", row, "RIGHT", -2, 0)
            mapBtn:SetText((ns.L and ns.L:T("MAP_BTN")) or "Map")
            if type(mapBtn.EnableMouse) == "function" then
                mapBtn:EnableMouse(true)
            end
            row.mapBtn = mapBtn

            menu.buttons[i] = row
        end

        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", menu, "TOPLEFT", 8, -28 - (i - 1) * (rowHeight + 2))
        row:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -8, -28 - (i - 1) * (rowHeight + 2))

        local loc = ns.L
        local inst = entry.inst
        if row.mapBtn then
            row.mapBtn:SetText((loc and loc:T("MAP_BTN")) or "Map")
        end
        local label = (loc and loc:InstName(inst)) or inst.name or entry.label
        if inst.isRaid then
            label = ((loc and loc:T("HUB_RAID_PREFIX")) or "[Raid] ") .. label
        end
        if inst.minLevel and inst.maxLevel then
            label = label .. string.format(" (%d-%d)", inst.minLevel, inst.maxLevel)
        end
        if ns.LockoutTracker and ns.LockoutTracker.GetInstanceProgress then
            local def, tot = ns.LockoutTracker:GetInstanceProgress(inst.id)
            if tot > 0 then
                label = label .. string.format(" [%d/%d]", def, tot)
            end
        end
        row.text:SetText(label)
        row._targetInst = inst

        row:SetScript("OnClick", function(selfBtn)
            ZonePortalPins:HideHubMenu()
            CloseFullscreenWorldMap()
            if selfBtn._targetInst and ns.UI and type(ns.UI.OpenInstance) == "function" then
                ns.UI:OpenInstance(selfBtn._targetInst.id, "bosses")
            end
        end)
        if row.mapBtn then
            row.mapBtn._targetInst = inst
            row.mapBtn:SetScript("OnClick", function(selfMapBtn)
                local target = selfMapBtn._targetInst
                ZonePortalPins:HideHubMenu()
                if target and ns.WorldMapHook and type(ns.WorldMapHook.HighlightBoss) == "function" then
                    ns.WorldMapHook:HighlightBoss(target.id, nil)
                elseif target and ns.UI and type(ns.UI.OpenInstance) == "function" then
                    CloseFullscreenWorldMap()
                    ns.UI:OpenInstance(target.id, "map")
                end
            end)
        end
        row:Show()
    end

    for i = #entries + 1, #menu.buttons do
        menu.buttons[i]:Hide()
    end

    menu:SetHeight(36 + #entries * (rowHeight + 2))
    self:ApplyHubMenuFrameLevels()
    menu:Show()
end

function ZonePortalPins:ShowPortalTooltip(pin)
    local entries = pin and pin.entries
    if not entries or #entries == 0 then
        return
    end
    local tooltip = WorldMapTooltip or GameTooltip
    if not tooltip or type(tooltip.SetOwner) ~= "function" then
        return
    end

    tooltip:SetOwner(pin, "ANCHOR_RIGHT")
    tooltip:ClearLines()

    local loc = ns.L
    if #entries == 1 then
        local inst = entries[1].inst
        local titleStr = (loc and loc:InstName(inst)) or inst.name
            or (inst.isRaid and ((loc and loc:T("RAID_ENTRANCE")) or "Raid Entrance") or ((loc and loc:T("DUNGEON_ENTRANCE")) or "Dungeon Entrance"))
        tooltip:SetText(titleStr, inst.isRaid and 1.0 or 0.38, inst.isRaid and 0.68 or 0.80, inst.isRaid and 0.20 or 1.0)
        if inst.isRaid then
            tooltip:AddLine((loc and loc:T("RAID_INSTANCE")) or "Raid Instance", 1.0, 0.72, 0.28)
        end
        local expId = (ns.Utils and ns.Utils.NormalizeExpansion and ns.Utils.NormalizeExpansion(inst)) or inst.expansion
        local expName = (loc and expId and loc:ExpName(expId))
            or (ns.Schema and ns.Schema.EXPANSION_NAMES and expId and ns.Schema.EXPANSION_NAMES[expId])
        if expName then
            tooltip:AddLine(expName, 0.85, 0.85, 0.85)
        end
        if ns.LockoutTracker and ns.LockoutTracker.GetInstanceProgress then
            local def, tot = ns.LockoutTracker:GetInstanceProgress(inst.id)
            if tot > 0 then
                tooltip:AddLine((loc and loc:T("BOSSES_DEFEATED_FMT", def, tot)) or string.format("Bosses Defeated: %d / %d", def, tot), 0.25, 0.90, 0.40)
            end
        end
        tooltip:AddLine((loc and loc:T("CLICK_OPEN_GUIDE")) or "Click to open Adventure Guide", 1.0, 0.82, 0.0)
    else
        tooltip:SetText((loc and loc:T("INSTANCE_HUB_COUNT", #entries)) or ("Instance Hub (" .. tostring(#entries) .. " Entrances)"), 0.38, 0.80, 1.0)
        for _, entry in ipairs(entries) do
            local inst = entry.inst
            local line = (loc and loc:InstName(inst)) or inst.name or entry.label
            if inst.isRaid then
                line = ((loc and loc:T("HUB_RAID_PREFIX")) or "[Raid] ") .. line
            end
            if ns.LockoutTracker and ns.LockoutTracker.GetInstanceProgress then
                local def, tot = ns.LockoutTracker:GetInstanceProgress(inst.id)
                if tot > 0 then
                    line = line .. string.format(" (%d/%d)", def, tot)
                end
            end
            tooltip:AddLine(" - " .. line, 0.92, 0.92, 0.92)
        end
        tooltip:AddLine((loc and loc:T("CLICK_SELECT_INST")) or "Click to select instance", 1.0, 0.82, 0.0)
    end

    tooltip:Show()
end

function ZonePortalPins:AcquirePin(index)
    self.pins = self.pins or {}
    local pin = self.pins[index]
    if pin then
        return pin
    end

    pin = CreateFrame("Button", nil, self.overlay)
    pin:SetSize(PORTAL_PIN_SIZE, PORTAL_PIN_SIZE)
    if type(pin.EnableMouse) == "function" then
        pin:EnableMouse(true)
    end
    if type(pin.RegisterForClicks) == "function" then
        pin:RegisterForClicks("LeftButtonUp")
    end

    local glow = pin:CreateTexture(nil, "BACKGROUND")
    glow:SetTexture(ADDON_BASE .. "Textures\\UI\\BossPinHighlight")
    if type(glow.SetBlendMode) == "function" then
        glow:SetBlendMode("ADD")
    end
    if type(glow.SetVertexColor) == "function" then
        glow:SetVertexColor(0.30, 0.78, 1.0, 0.90)
    end
    glow:SetSize(PORTAL_PIN_SIZE * 1.30, PORTAL_PIN_SIZE * 1.30)
    glow:SetPoint("CENTER", pin, "CENTER", 0, 0)
    glow:Hide()
    pin.glow = glow

    local icon = pin:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ADDON_BASE .. "Textures\\UI\\PortalDungeon")
    icon:SetAllPoints(pin)
    pin.icon = icon

    local countBadge = pin:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    if countBadge and countBadge.SetPoint then
        countBadge:SetPoint("BOTTOMRIGHT", pin, "BOTTOMRIGHT", 2, -2)
        if type(countBadge.SetTextColor) == "function" then
            countBadge:SetTextColor(1.0, 0.90, 0.35)
        end
        countBadge:Hide()
    end
    pin.countBadge = countBadge

    pin:SetScript("OnEnter", function(selfPin)
        if selfPin.glow then
            selfPin.glow:Show()
        end
        ZonePortalPins:ShowPortalTooltip(selfPin)
    end)

    pin:SetScript("OnLeave", function(selfPin)
        if selfPin.glow then
            selfPin.glow:Hide()
        end
        local tooltip = WorldMapTooltip or GameTooltip
        if tooltip and type(tooltip.Hide) == "function" then
            tooltip:Hide()
        end
    end)

    pin:SetScript("OnClick", function(selfPin)
        local entries = selfPin.entries
        if not entries or #entries == 0 then
            return
        end
        if #entries == 1 then
            ZonePortalPins:HideHubMenu()
            CloseFullscreenWorldMap()
            if ns.UI and type(ns.UI.OpenInstance) == "function" then
                ns.UI:OpenInstance(entries[1].inst.id, "map")
            end
        else
            if ZonePortalPins.hubMenu and ZonePortalPins.hubMenu:IsShown() and ZonePortalPins._menuOwner == selfPin then
                ZonePortalPins:HideHubMenu()
            else
                ZonePortalPins._menuOwner = selfPin
                ZonePortalPins:OpenHubMenu(selfPin, entries)
            end
        end
    end)

    self.pins[index] = pin
    return pin
end

function ZonePortalPins:RefreshPins()
    self:EnsureOverlay()
    if not self.overlay then
        return
    end
    self:ApplyFrameLevels()

    local curMapKey = self:GetCurrentMapKey()
    if self._menuMapKey and self._menuMapKey ~= curMapKey then
        self:HideHubMenu()
    end

    if ns.WorldMapHook and type(ns.WorldMapHook.IsFallbackActive) == "function" and ns.WorldMapHook:IsFallbackActive() then
        self:HideHubMenu()
        for _, pin in ipairs(self.pins or {}) do
            pin:Hide()
        end
        return
    end

    local clusters = self:ResolveZonePortals()
    if not clusters or #clusters == 0 then
        self:HideHubMenu()
        for _, pin in ipairs(self.pins or {}) do
            pin:Hide()
        end
        return
    end

    local w = (self.overlay.GetWidth and self.overlay:GetWidth()) or 0
    local h = (self.overlay.GetHeight and self.overlay:GetHeight()) or 0
    if w <= 0 and WorldMapDetailFrame and WorldMapDetailFrame.GetWidth then
        w = WorldMapDetailFrame:GetWidth() or 0
    end
    if h <= 0 and WorldMapDetailFrame and WorldMapDetailFrame.GetHeight then
        h = WorldMapDetailFrame:GetHeight() or 0
    end
    if w <= 0 then w = 1002 end
    if h <= 0 then h = 668 end

    for idx, cluster in ipairs(clusters) do
        local pin = self:AcquirePin(idx)
        pin.entries = cluster.entries
        pin.clusterX = cluster.x
        pin.clusterY = cluster.y
        if pin.countBadge then
            if #cluster.entries > 1 then
                pin.countBadge:SetText(tostring(#cluster.entries))
                pin.countBadge:Show()
            else
                pin.countBadge:Hide()
            end
        end
        pin:ClearAllPoints()
        pin:SetPoint("CENTER", self.overlay, "TOPLEFT", cluster.x * w, -cluster.y * h)
        pin:Show()
    end

    for idx = #clusters + 1, #(self.pins or {}) do
        self.pins[idx]:Hide()
    end
end

function ZonePortalPins:InstallHooks()
    if self._hooksInstalled then
        return
    end
    if not (WorldMapFrame and WorldMapDetailFrame) then
        return
    end
    self._hooksInstalled = true

    self:EnsureOverlay()

    if type(hooksecurefunc) == "function" then
        if type(WorldMapFrame_Update) == "function" then
            hooksecurefunc("WorldMapFrame_Update", function()
                ZonePortalPins:RefreshPins()
            end)
        end
        if type(WorldMapFrame_ResetFrameLevels) == "function" then
            hooksecurefunc("WorldMapFrame_ResetFrameLevels", function()
                ZonePortalPins:ApplyFrameLevels()
            end)
        end
    end

    if type(WorldMapFrame.HookScript) == "function" then
        WorldMapFrame:HookScript("OnShow", function()
            ZonePortalPins:RefreshPins()
        end)
        WorldMapFrame:HookScript("OnHide", function()
            ZonePortalPins:HideHubMenu()
        end)
    end
end

function ZonePortalPins:Init()
    if self._initialized then
        return
    end
    self._initialized = true

    self:InstallHooks()

    if ns.Events and type(ns.Events.Register) == "function" then
        self._eventsRegistered = true
        ns.Events:Register("LOCKOUT_UPDATED", function()
            if WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown() then
                ZonePortalPins:RefreshPins()
            end
        end)
        ns.Events:Register("LOCALE_CHANGED", function()
            if WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown() then
                ZonePortalPins:RefreshPins()
            end
        end)
    end

    if type(CreateFrame) == "function" then
        local f = CreateFrame("Frame")
        f:RegisterEvent("PLAYER_LOGIN")
        f:SetScript("OnEvent", function()
            ZonePortalPins:InstallHooks()
            if not ZonePortalPins._eventsRegistered and ns.Events and type(ns.Events.Register) == "function" then
                ZonePortalPins._eventsRegistered = true
                ns.Events:Register("LOCKOUT_UPDATED", function()
                    if WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown() then
                        ZonePortalPins:RefreshPins()
                    end
                end)
                ns.Events:Register("LOCALE_CHANGED", function()
                    if WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown() then
                        ZonePortalPins:RefreshPins()
                    end
                end)
            end
        end)
    end
end

ZonePortalPins:Init()
