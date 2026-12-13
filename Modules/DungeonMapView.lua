local addonName, ns = ...

local DungeonMapView = {}
ns.DungeonMapView = DungeonMapView

local TILE_COLS = 4
local TILE_ROWS = 3
local NATIVE_WIDTH = 1002
local NATIVE_HEIGHT = 668
local COL_WIDTHS = { 256, 256, 256, 234 }
local ROW_HEIGHTS = { 256, 256, 156 }
local DEFAULT_HOST_WIDTH = 640
local DEFAULT_HOST_HEIGHT = 430
local MAP_PIN_SIZE = 34
local MAX_INLINE_FLOOR_BTNS = 6

local function GetHelper()
    return ns.WorldMapHook
end

local function CreateBorderFrame(parent)
    if type(parent.SetBackdrop) == "function" then
        parent:SetBackdrop({
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true,
            tileSize = 16,
            edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        parent:SetBackdropColor(0.04, 0.05, 0.07, 0.92)
        parent:SetBackdropBorderColor(0.55, 0.45, 0.22, 0.95)
    end
end

function DungeonMapView:Create(parent)
    assert(parent, "DungeonMapView:Create(parent) requires a parent frame")

    local widget = {
        instanceID = nil,
        currentFloor = 1,
        difficulty = nil,
        selectedBossID = nil,
        isTileMode = false,
        pins = {},
        floorButtons = {},
        tiles = {},
    }

    local root = CreateFrame("Frame", nil, parent)
    root:SetAllPoints(parent)
    widget.frame = root

    -- Header bar
    local header = CreateFrame("Frame", nil, root)
    header:SetHeight(34)
    header:SetPoint("TOPLEFT", root, "TOPLEFT", 6, -4)
    header:SetPoint("TOPRIGHT", root, "TOPRIGHT", -6, -4)
    widget.header = header

    local titleText = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    titleText:SetPoint("TOPLEFT", header, "TOPLEFT", 2, -2)
    titleText:SetJustifyH("LEFT")
    widget.titleText = titleText

    local floorText = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    floorText:SetPoint("TOPLEFT", titleText, "BOTTOMLEFT", 0, -2)
    floorText:SetJustifyH("LEFT")
    widget.floorText = floorText

    local showWorldMapBtn = CreateFrame("Button", nil, header, "UIPanelButtonTemplate")
    showWorldMapBtn:SetSize(136, 22)
    showWorldMapBtn:SetPoint("TOPRIGHT", header, "TOPRIGHT", -2, -4)
    showWorldMapBtn:SetText((ns.L and ns.L:T("SHOW_ON_WORLD_MAP")) or "Show on World Map")
    showWorldMapBtn:SetScript("OnClick", function()
        widget:OpenOnWorldMap()
    end)
    widget.showWorldMapBtn = showWorldMapBtn

    -- Floor switcher bar (visible when instance has > 1 floor)
    local floorBar = CreateFrame("Frame", nil, root)
    floorBar:SetHeight(24)
    floorBar:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -2)
    floorBar:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, -2)
    floorBar:Hide()
    widget.floorBar = floorBar

    local prevFloorBtn = CreateFrame("Button", nil, floorBar, "UIPanelButtonTemplate")
    prevFloorBtn:SetSize(22, 20)
    prevFloorBtn:SetPoint("LEFT", floorBar, "LEFT", 0, 0)
    prevFloorBtn:SetText("<")
    prevFloorBtn:SetScript("OnClick", function()
        widget:StepFloor(-1)
    end)
    prevFloorBtn:Hide()
    widget.prevFloorBtn = prevFloorBtn

    local nextFloorBtn = CreateFrame("Button", nil, floorBar, "UIPanelButtonTemplate")
    nextFloorBtn:SetSize(22, 20)
    nextFloorBtn:SetText(">")
    nextFloorBtn:SetScript("OnClick", function()
        widget:StepFloor(1)
    end)
    nextFloorBtn:Hide()
    widget.nextFloorBtn = nextFloorBtn

    -- Footer bar
    local footer = CreateFrame("Frame", nil, root)
    footer:SetHeight(20)
    footer:SetPoint("BOTTOMLEFT", root, "BOTTOMLEFT", 8, 4)
    footer:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", -8, 4)
    widget.footer = footer

    local progressText = footer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    progressText:SetPoint("LEFT", footer, "LEFT", 0, 0)
    widget.progressText = progressText

    -- Boss icon scale control (- 90% +) matching the example Dungeon Map layout
    local scaleLabel = footer:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    scaleLabel:SetPoint("CENTER", footer, "CENTER", -34, 0)
    scaleLabel:SetText((ns.L and ns.L:T("BOSS_ICONS")) or "Boss icons:")
    widget.scaleLabel = scaleLabel

    local scaleMinusBtn = CreateFrame("Button", nil, footer, "UIPanelButtonTemplate")
    scaleMinusBtn:SetSize(20, 18)
    scaleMinusBtn:SetPoint("LEFT", scaleLabel, "RIGHT", 4, 0)
    scaleMinusBtn:SetText("-")
    widget.scaleMinusBtn = scaleMinusBtn

    local scaleValText = footer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    scaleValText:SetWidth(36)
    scaleValText:SetPoint("LEFT", scaleMinusBtn, "RIGHT", 2, 0)
    scaleValText:SetJustifyH("CENTER")
    widget.scaleValText = scaleValText

    local scalePlusBtn = CreateFrame("Button", nil, footer, "UIPanelButtonTemplate")
    scalePlusBtn:SetSize(20, 18)
    scalePlusBtn:SetPoint("LEFT", scaleValText, "RIGHT", 2, 0)
    scalePlusBtn:SetText("+")
    widget.scalePlusBtn = scalePlusBtn

    local function GetPinScale()
        local s = (type(RetailJournal335DB) == "table" and tonumber(RetailJournal335DB.mapPinScale)) or 0.90
        if s < 0.60 then s = 0.60 elseif s > 1.40 then s = 1.40 end
        return s
    end

    local function AdjustPinScale(delta)
        if type(RetailJournal335DB) ~= "table" then
            RetailJournal335DB = {}
        end
        local s = math.floor((GetPinScale() + delta) * 10 + 0.5) / 10
        if s < 0.60 then s = 0.60 elseif s > 1.40 then s = 1.40 end
        RetailJournal335DB.mapPinScale = s
        widget:Refresh()
        if ns.WorldMapHook and type(ns.WorldMapHook.RefreshPins) == "function" and WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown() then
            ns.WorldMapHook:RefreshPins()
        end
    end

    scaleMinusBtn:SetScript("OnClick", function() AdjustPinScale(-0.10) end)
    scalePlusBtn:SetScript("OnClick", function() AdjustPinScale(0.10) end)
    widget.GetPinScale = function() return GetPinScale() end

    local sourceText = footer:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sourceText:SetPoint("RIGHT", footer, "RIGHT", 0, 0)
    widget.sourceText = sourceText

    -- Map viewport host
    local canvasHost = CreateFrame("Frame", nil, root)
    canvasHost:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -4)
    canvasHost:SetPoint("BOTTOMRIGHT", footer, "TOPRIGHT", 0, 4)
    CreateBorderFrame(canvasHost)
    widget.canvasHost = canvasHost

    local mapCanvas = CreateFrame("Frame", nil, canvasHost)
    mapCanvas:SetPoint("CENTER", canvasHost, "CENTER", 0, 0)
    mapCanvas:SetSize(DEFAULT_HOST_WIDTH, math.floor(DEFAULT_HOST_WIDTH * NATIVE_HEIGHT / NATIVE_WIDTH))
    widget.mapCanvas = mapCanvas

    -- 12 detail tiles (4x3 grid) for native WotLK or WDM maps
    for idx = 1, (TILE_COLS * TILE_ROWS) do
        local tile = mapCanvas:CreateTexture(nil, "ARTWORK")
        tile:Hide()
        widget.tiles[idx] = tile
    end

    -- Fallback 512x512 schematic texture for Classic/TBC without WDM-patch
    local fallbackTex = mapCanvas:CreateTexture(nil, "ARTWORK")
    fallbackTex:SetAllPoints(mapCanvas)
    fallbackTex:Hide()
    widget.fallbackTex = fallbackTex

    -- Pin container layered cleanly above map tiles
    local pinLayer = CreateFrame("Frame", nil, mapCanvas)
    pinLayer:SetAllPoints(mapCanvas)
    pinLayer:SetFrameLevel((mapCanvas.GetFrameLevel and mapCanvas:GetFrameLevel() or 1) + 5)
    widget.pinLayer = pinLayer

    local hInit = GetHelper()
    if hInit and type(hInit.CreatePlayerArrow) == "function" then
        local playerPin = hInit:CreatePlayerArrow(pinLayer)
        if playerPin and playerPin.SetFrameLevel then
            playerPin:SetFrameLevel((pinLayer.GetFrameLevel and pinLayer:GetFrameLevel() or 6) + 10)
        end
        widget.playerPin = playerPin
    end

    local emptyText = canvasHost:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    emptyText:SetPoint("CENTER", canvasHost, "CENTER", 0, 0)
    emptyText:SetText((ns.L and ns.L:T("MAP_EMPTY")) or "Select a dungeon to view its map.")
    emptyText:Hide()
    widget.emptyText = emptyText

    function widget:GetFrame()
        return self.frame
    end

    function widget:Show()
        self.frame:Show()
    end

    function widget:Hide()
        self.frame:Hide()
    end

    function widget:IsShown()
        return self.frame:IsShown()
    end

    function widget:SetAllPoints(...)
        self.frame:SetAllPoints(...)
    end

    function widget:ClearAllPoints()
        self.frame:ClearAllPoints()
    end

    function widget:SetPoint(...)
        self.frame:SetPoint(...)
    end

    function widget:GetInstance()
        return self.instanceID, self.currentFloor
    end

    function widget:OpenOnWorldMap()
        if not self.instanceID then
            return
        end
        local inst = ns.Data and ns.Data.InstanceByID and ns.Data.InstanceByID[self.instanceID]
        local targetBossID = self.selectedBossID
        if not targetBossID and inst and inst.bosses then
            for _, b in ipairs(inst.bosses) do
                if (b.floor or 1) == (self.currentFloor or 1) then
                    targetBossID = b.id
                    break
                end
            end
            if not targetBossID and inst.bosses[1] then
                targetBossID = inst.bosses[1].id
            end
        end
        if ns.WorldMapHook and type(ns.WorldMapHook.HighlightBoss) == "function" then
            ns.WorldMapHook:HighlightBoss(self.instanceID, targetBossID)
        end
    end

    function widget:StepFloor(delta)
        local inst = self.instanceID and ns.Data and ns.Data.InstanceByID and ns.Data.InstanceByID[self.instanceID]
        if not inst then
            return
        end
        local h = GetHelper()
        local total = (h and h:GetFloorCount(inst)) or (type(inst.floors) == "table" and math.max(1, #inst.floors)) or (tonumber(inst.floors) or 1)
        local nxt = (self.currentFloor or 1) + delta
        if nxt < 1 then
            nxt = total
        elseif nxt > total then
            nxt = 1
        end
        self:SetFloor(nxt)
    end

    function widget:SetFloor(floorNum)
        local inst = self.instanceID and ns.Data and ns.Data.InstanceByID and ns.Data.InstanceByID[self.instanceID]
        local h = GetHelper()
        local total = (inst and h and h:GetFloorCount(inst)) or (inst and type(inst.floors) == "table" and math.max(1, #inst.floors)) or (inst and tonumber(inst.floors)) or 1
        local f = tonumber(floorNum) or 1
        if f < 1 then f = 1 end
        if f > total then f = total end
        self.currentFloor = f
        self:Refresh()
    end

    function widget:SetDifficulty(difficulty)
        self.difficulty = difficulty
        self:Refresh()
    end

    function widget:SetSelectedBoss(bossID)
        self.selectedBossID = bossID
        if bossID and self.instanceID then
            local inst = ns.Data and ns.Data.InstanceByID and ns.Data.InstanceByID[self.instanceID]
            if inst and inst.bosses then
                for _, b in ipairs(inst.bosses) do
                    if b.id == bossID and b.floor and b.floor ~= self.currentFloor then
                        self.currentFloor = b.floor
                        break
                    end
                end
            end
        end
        self:Refresh()
    end

    function widget:SetEncounter(instanceID, bossID, difficulty)
        self:SetInstance(instanceID, nil, difficulty, bossID)
    end

    -- Supports both SetInstance(instanceID, floorNum, difficulty, selectedBossID)
    -- and UI/InstanceView's SetInstance(instTable, difficulty, selectedBossID, floorNum).
    function widget:SetInstance(arg1, arg2, arg3, arg4)
        local instanceID, floorNum, difficulty, selectedBossID
        local inst
        if type(arg1) == "table" then
            inst = arg1
            instanceID = inst.id
            difficulty = arg2
            selectedBossID = arg3
            floorNum = arg4
        else
            instanceID = arg1
            floorNum = arg2
            difficulty = arg3
            selectedBossID = arg4
            inst = instanceID and ns.Data and ns.Data.InstanceByID and ns.Data.InstanceByID[instanceID]
        end

        self.instanceID = instanceID
        if difficulty ~= nil then
            self.difficulty = difficulty
        end
        if selectedBossID ~= nil then
            self.selectedBossID = selectedBossID
        elseif instanceID ~= self._lastInstanceID then
            self.selectedBossID = nil
        end

        local targetFloor = floorNum
        if not targetFloor and self.selectedBossID and inst and inst.bosses then
            for _, b in ipairs(inst.bosses) do
                if b.id == self.selectedBossID then
                    targetFloor = b.floor or 1
                    break
                end
            end
        end
        if not targetFloor then
            if instanceID == self._lastInstanceID and self.currentFloor then
                targetFloor = self.currentFloor
            else
                targetFloor = (inst and inst.defaultFloor) or 1
            end
        end

        local h = GetHelper()
        local maxFloors = (inst and h and h:GetFloorCount(inst)) or (inst and type(inst.floors) == "table" and math.max(1, #inst.floors)) or (inst and tonumber(inst.floors)) or 1
        if targetFloor < 1 then targetFloor = 1 end
        if targetFloor > maxFloors then targetFloor = maxFloors end
        self.currentFloor = targetFloor
        self._lastInstanceID = instanceID

        if inst and h and h.HasTileMapAvailable and h:HasTileMapAvailable(inst)
            and h.ResolveCurrentDungeonInstance and type(SetMapToCurrentZone) == "function"
            and (type(WorldMapFrame) ~= "table" or not (WorldMapFrame.IsShown and WorldMapFrame:IsShown()))
        then
            local curInst = h:ResolveCurrentDungeonInstance()
            if curInst and (curInst.id == inst.id or (inst.instanceMapID and curInst.instanceMapID == inst.instanceMapID)) then
                local curArea = h.GetNormalizedMapAreaID and h:GetNormalizedMapAreaID() or 0
                if inst.worldMapAreaID and inst.worldMapAreaID > 0 and curArea ~= inst.worldMapAreaID then
                    SetMapToCurrentZone()
                end
            end
        end

        self:Refresh()
    end

    function widget:UpdateFloorButtons(inst, totalFloors)
        if not inst or totalFloors <= 1 then
            self.floorBar:Hide()
            self.prevFloorBtn:Hide()
            self.nextFloorBtn:Hide()
            for _, btn in ipairs(self.floorButtons) do
                btn:Hide()
            end
            self.canvasHost:ClearAllPoints()
            self.canvasHost:SetPoint("TOPLEFT", self.header, "BOTTOMLEFT", 0, -4)
            self.canvasHost:SetPoint("BOTTOMRIGHT", self.footer, "TOPRIGHT", 0, 4)
            return
        end

        self.floorBar:Show()
        self.canvasHost:ClearAllPoints()
        self.canvasHost:SetPoint("TOPLEFT", self.floorBar, "BOTTOMLEFT", 0, -4)
        self.canvasHost:SetPoint("BOTTOMRIGHT", self.footer, "TOPRIGHT", 0, 4)

        local usePaging = totalFloors > MAX_INLINE_FLOOR_BTNS
        local startFloor = 1
        local endFloor = totalFloors
        if usePaging then
            local half = math.floor(MAX_INLINE_FLOOR_BTNS / 2)
            startFloor = math.max(1, self.currentFloor - half)
            endFloor = startFloor + MAX_INLINE_FLOOR_BTNS - 1
            if endFloor > totalFloors then
                endFloor = totalFloors
                startFloor = math.max(1, endFloor - MAX_INLINE_FLOOR_BTNS + 1)
            end
            self.prevFloorBtn:Show()
            self.nextFloorBtn:Show()
        else
            self.prevFloorBtn:Hide()
            self.nextFloorBtn:Hide()
        end

        local anchorLeft = usePaging and self.prevFloorBtn or self.floorBar
        local anchorPoint = usePaging and "RIGHT" or "LEFT"
        local btnIdx = 0

        for f = startFloor, endFloor do
            btnIdx = btnIdx + 1
            local btn = self.floorButtons[btnIdx]
            if not btn then
                btn = CreateFrame("Button", nil, self.floorBar, "UIPanelButtonTemplate")
                btn:SetHeight(20)
                self.floorButtons[btnIdx] = btn
            end
            local loc = ns.L
            local btnText = usePaging
                and (loc and loc:T("FLOOR_SHORT_N", f) or ("F" .. tostring(f)))
                or (loc and loc:T("FLOOR_N", f) or ("Floor " .. tostring(f)))
            btn:SetWidth(usePaging and 54 or 68)
            btn:SetText(btnText)
            btn:ClearAllPoints()
            btn:SetPoint("LEFT", anchorLeft, anchorPoint, btnIdx == 1 and (usePaging and 4 or 0) or 4, 0)

            local isCurrent = (f == self.currentFloor)
            if type(btn.LockHighlight) == "function" and type(btn.UnlockHighlight) == "function" then
                if isCurrent then
                    btn:LockHighlight()
                else
                    btn:UnlockHighlight()
                end
            end
            local fs = btn.GetFontString and btn:GetFontString()
            if fs and type(fs.SetTextColor) == "function" then
                if isCurrent then
                    fs:SetTextColor(1.0, 0.85, 0.15)
                else
                    fs:SetTextColor(0.92, 0.92, 0.92)
                end
            end

            btn._floorTarget = f
            btn:SetScript("OnClick", function(selfBtn)
                widget:SetFloor(selfBtn._floorTarget)
            end)
            btn:Show()
            anchorLeft = btn
            anchorPoint = "RIGHT"
        end

        for i = btnIdx + 1, #self.floorButtons do
            self.floorButtons[i]:Hide()
        end

        if usePaging then
            self.nextFloorBtn:ClearAllPoints()
            self.nextFloorBtn:SetPoint("LEFT", anchorLeft, "RIGHT", 4, 0)
        end
    end

    function widget:UpdateCanvasLayout()
        local hostW = (self.canvasHost.GetWidth and self.canvasHost:GetWidth()) or 0
        local hostH = (self.canvasHost.GetHeight and self.canvasHost:GetHeight()) or 0
        if hostW <= 10 then hostW = DEFAULT_HOST_WIDTH end
        if hostH <= 10 then hostH = DEFAULT_HOST_HEIGHT end

        local availW = math.max(120, hostW - 12)
        local availH = math.max(120, hostH - 12)
        local canvasW, canvasH

        -- Native Blizzard parchment floor maps & bundled parchment schematics share 3:2 aspect (1002:668)
        local targetAspect = NATIVE_WIDTH / NATIVE_HEIGHT
        if (availW / availH) > targetAspect then
            canvasH = availH
            canvasW = canvasH * targetAspect
        else
            canvasW = availW
            canvasH = canvasW / targetAspect
        end

        canvasW = math.floor(canvasW + 0.5)
        canvasH = math.floor(canvasH + 0.5)
        self.mapCanvas:SetSize(canvasW, canvasH)

        if self.isTileMode then
            local sx = canvasW / NATIVE_WIDTH
            local sy = canvasH / NATIVE_HEIGHT
            for row = 1, TILE_ROWS do
                for col = 1, TILE_COLS do
                    local idx = (row - 1) * TILE_COLS + col
                    local tile = self.tiles[idx]
                    tile:SetSize(COL_WIDTHS[col] * sx, ROW_HEIGHTS[row] * sy)
                    tile:SetTexCoord(
                        0,
                        (col == 4) and (234 / 256) or 1,
                        0,
                        (row == 3) and (156 / 256) or 1
                    )
                    tile:ClearAllPoints()
                    if idx == 1 then
                        tile:SetPoint("TOPLEFT", self.mapCanvas, "TOPLEFT", 0, 0)
                    elseif col > 1 then
                        tile:SetPoint("TOPLEFT", self.tiles[idx - 1], "TOPRIGHT", 0, 0)
                    else
                        tile:SetPoint("TOPLEFT", self.tiles[idx - TILE_COLS], "BOTTOMLEFT", 0, 0)
                    end
                end
            end
        end

        -- Reposition visible boss portrait pins cleanly to match canvas size
        for _, pin in ipairs(self.pins) do
            if pin:IsShown() and pin.boss then
                local bx = pin.boss.x or pin.boss.mapX
                local by = pin.boss.y or pin.boss.mapY
                if bx and by then
                    pin:ClearAllPoints()
                    pin:SetPoint("CENTER", self.pinLayer, "TOPLEFT", bx * canvasW, -by * canvasH)
                end
            end
        end
    end

    function widget:AcquirePin(index)
        local pin = self.pins[index]
        if pin then
            return pin
        end
        local h = GetHelper()
        if h and type(h.CreateBossPin) == "function" then
            pin = h:CreateBossPin(self.pinLayer, MAP_PIN_SIZE, {
                useWorldMapTooltip = false,
                onSelectBoss = function(_, boss)
                    widget.selectedBossID = boss and boss.id
                    widget:Refresh()
                end,
            })
        else
            pin = CreateFrame("Button", nil, self.pinLayer)
            pin:SetSize(MAP_PIN_SIZE, MAP_PIN_SIZE)
        end
        self.pins[index] = pin
        return pin
    end

    function widget:UpdatePlayerPin()
        if not self.playerPin then
            return false
        end
        local inst = self.instanceID and ns.Data and ns.Data.InstanceByID and ns.Data.InstanceByID[self.instanceID]
        local h = GetHelper()
        if not (inst and h and type(h.UpdatePlayerArrow) == "function") then
            self.playerPin:Hide()
            return false
        end
        local canvasW = (self.mapCanvas.GetWidth and self.mapCanvas:GetWidth()) or DEFAULT_HOST_WIDTH
        local canvasH = (self.mapCanvas.GetHeight and self.mapCanvas:GetHeight()) or DEFAULT_HOST_HEIGHT
        if canvasW <= 0 then canvasW = DEFAULT_HOST_WIDTH end
        if canvasH <= 0 then canvasH = DEFAULT_HOST_HEIGHT end
        return h:UpdatePlayerArrow(self.playerPin, self.pinLayer, inst, self.currentFloor, canvasW, canvasH)
    end

    function widget:Refresh()
        local loc = ns.L
        if self.showWorldMapBtn then
            self.showWorldMapBtn:SetText((loc and loc:T("SHOW_ON_WORLD_MAP")) or "Show on World Map")
        end
        if self.scaleLabel then
            self.scaleLabel:SetText((loc and loc:T("BOSS_ICONS")) or "Boss icons:")
        end
        if self.emptyText then
            self.emptyText:SetText((loc and loc:T("MAP_EMPTY")) or "Select a dungeon to view its map.")
        end

        local inst = self.instanceID and ns.Data and ns.Data.InstanceByID and ns.Data.InstanceByID[self.instanceID]
        if not inst then
            self.titleText:SetText((loc and loc:T("MAP_HEADER_DEFAULT")) or "Adventure Guide Map")
            self.floorText:SetText("")
            self.progressText:SetText("")
            self.sourceText:SetText("")
            self.showWorldMapBtn:Hide()
            self.floorBar:Hide()
            self.fallbackTex:Hide()
            if self.playerPin then
                self.playerPin:Hide()
            end
            for _, tile in ipairs(self.tiles) do
                tile:Hide()
            end
            for _, pin in ipairs(self.pins) do
                pin:Hide()
            end
            self.emptyText:Show()
            return
        end

        self.emptyText:Hide()
        self.showWorldMapBtn:Show()

        local h = GetHelper()
        local totalFloors = (h and h:GetFloorCount(inst)) or (type(inst.floors) == "table" and math.max(1, #inst.floors)) or (tonumber(inst.floors) or 1)
        if self.currentFloor < 1 or self.currentFloor > totalFloors then
            self.currentFloor = 1
        end

        self.titleText:SetText((loc and loc:InstName(inst)) or inst.name or "Unknown Instance")
        self.floorText:SetText((h and h:GetFloorName(inst, self.currentFloor)) or (loc and loc:FloorName(inst, self.currentFloor)) or ("Floor " .. tostring(self.currentFloor)))
        self:UpdateFloorButtons(inst, totalFloors)

        local useTiles = (h and h:HasTileMapAvailable(inst)) or false
        self.isTileMode = useTiles

        if useTiles then
            self.fallbackTex:Hide()
            for idx = 1, (TILE_COLS * TILE_ROWS) do
                local tile = self.tiles[idx]
                tile:SetTexture(h:GetTileTexturePath(inst, self.currentFloor, idx))
                tile:Show()
            end
            local expId = (ns.Utils and ns.Utils.NormalizeExpansion and ns.Utils.NormalizeExpansion(inst)) or inst.expansion
            if expId == 3 and inst.mapFile ~= "OnyxiasLair" then
                self.sourceText:SetText((loc and loc:T("SRC_NATIVE_WOTLK")) or "Source: Native WotLK WorldMap")
            else
                self.sourceText:SetText((loc and loc:T("SRC_WDM_PATCH")) or "Source: WDM Map Patch")
            end
        else
            for _, tile in ipairs(self.tiles) do
                tile:Hide()
            end
            local fbPath, isSchematic
            if h then
                fbPath, isSchematic = h:GetFallbackMapTexturePath(inst, self.currentFloor)
            else
                fbPath = "Interface\\AddOns\\" .. (addonName or "RetailJournal335") .. "\\Textures\\Maps\\" .. inst.id .. "_" .. tostring(self.currentFloor)
                isSchematic = true
            end
            self.fallbackTex:SetTexture(fbPath)
            self.fallbackTex:Show()
            if isSchematic then
                self.sourceText:SetText((loc and loc:T("SRC_BLIZZ_PARCHMENT")) or "Source: Blizzard Parchment Layout")
            else
                self.sourceText:SetText((loc and loc:T("SRC_PARCHMENT")) or "Source: Parchment Map")
            end
        end

        self:UpdateCanvasLayout()

        local pinScale = self.GetPinScale and self.GetPinScale() or 0.90
        if self.scaleValText then
            self.scaleValText:SetText(string.format("%d%%", math.floor(pinScale * 100 + 0.5)))
        end

        local diff = self.difficulty or (h and h:ResolveDifficulty(inst)) or 1
        local canvasW = (self.mapCanvas.GetWidth and self.mapCanvas:GetWidth()) or DEFAULT_HOST_WIDTH
        local canvasH = (self.mapCanvas.GetHeight and self.mapCanvas:GetHeight()) or DEFAULT_HOST_HEIGHT
        if canvasW <= 0 then canvasW = DEFAULT_HOST_WIDTH end
        if canvasH <= 0 then canvasH = DEFAULT_HOST_HEIGHT end

        local pinIdx = 0
        if inst.bosses then
            for _, boss in ipairs(inst.bosses) do
                local bFloor = boss.floor or 1
                local bx = boss.x or boss.mapX
                local by = boss.y or boss.mapY
                if bFloor == self.currentFloor and bx and by then
                    pinIdx = pinIdx + 1
                    local pin = self:AcquirePin(pinIdx)
                    if type(pin.ApplyPinScale) == "function" then
                        pin:ApplyPinScale(pinScale)
                    end
                    local isSelected = (self.selectedBossID == boss.id)
                    if h and type(h.ConfigureBossPin) == "function" then
                        h:ConfigureBossPin(pin, inst, boss, diff, false, isSelected)
                    end
                    pin:ClearAllPoints()
                    pin:SetPoint("CENTER", self.pinLayer, "TOPLEFT", bx * canvasW, -by * canvasH)
                    pin:Show()
                end
            end
        end
        for i = pinIdx + 1, #self.pins do
            self.pins[i]:Hide()
        end

        if ns.LockoutTracker and ns.LockoutTracker.GetInstanceProgress then
            local def, tot = ns.LockoutTracker:GetInstanceProgress(inst.id, diff)
            self.progressText:SetText(loc and loc:T("BOSSES_DEFEATED_FMT", def, tot) or string.format("Bosses Defeated: %d / %d", def, tot))
        else
            self.progressText:SetText("")
        end
        self:UpdatePlayerPin()
        self:SyncPlayerUpdateDriver()
    end

    function widget:SyncPlayerUpdateDriver()
        local active = false
        if self.frame and self.frame.IsVisible and self.frame:IsVisible() and self.isTileMode and self.instanceID then
            local inst = ns.Data and ns.Data.InstanceByID and ns.Data.InstanceByID[self.instanceID]
            local h = GetHelper()
            if inst and h and h.ResolveCurrentDungeonInstance then
                local curInst = h:ResolveCurrentDungeonInstance()
                if curInst and (curInst.id == inst.id or (inst.instanceMapID and curInst.instanceMapID == inst.instanceMapID)) then
                    active = true
                end
            end
        end
        if active then
            if not self._onUpdateAttached then
                self._onUpdateAttached = true
                root:SetScript("OnUpdate", function(_, elapsed)
                    widget._playerAccum = (widget._playerAccum or 0) + (tonumber(elapsed) or 0.05)
                    if widget._playerAccum >= 0.05 then
                        widget._playerAccum = 0
                        widget:UpdatePlayerPin()
                    end
                end)
            end
        elseif self._onUpdateAttached then
            self._onUpdateAttached = false
            root:SetScript("OnUpdate", nil)
        end
    end

    root:SetScript("OnSizeChanged", function()
        widget:UpdateCanvasLayout()
    end)

    if type(root.HookScript) == "function" then
        root:HookScript("OnShow", function()
            widget:UpdateCanvasLayout()
            widget:Refresh()
        end)
        root:HookScript("OnHide", function()
            if widget._onUpdateAttached then
                widget._onUpdateAttached = false
                root:SetScript("OnUpdate", nil)
            end
        end)
    end

    if ns.Events and type(ns.Events.Register) == "function" then
        ns.Events:Register("LOCKOUT_UPDATED", function()
            if widget.instanceID and widget.frame:IsShown() then
                widget:Refresh()
            end
        end)
        ns.Events:Register("LOCALE_CHANGED", function()
            if widget.frame:IsShown() then
                widget:Refresh()
            end
        end)
        ns.Events:Register("SELECTION_CHANGED", function(instanceID, bossID, difficulty, activeTab)
            if not instanceID then
                return
            end
            if activeTab == "map" or widget.frame:IsShown() then
                widget:SetInstance(instanceID, nil, difficulty, bossID)
            else
                widget.instanceID = instanceID
                widget.selectedBossID = bossID
                widget.difficulty = difficulty
            end
        end)
    end

    return widget
end
