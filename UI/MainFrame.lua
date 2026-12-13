local addonName, ns = ...
ns = ns or {}

local function GetDefaultExpansionForPlayer()
    if RetailJournal335DB and RetailJournal335DB.lastExpansion then
        return RetailJournal335DB.lastExpansion
    end
    local level = (UnitLevel and UnitLevel("player")) or 80
    if level >= 68 then
        return 3
    elseif level >= 58 then
        return 2
    end
    return 1
end

local function BuildMainFrame()
    local W = ns.Widgets

    local main = CreateFrame("Frame", "RetailJournal335Frame", UIParent)
    main:SetSize(830, 520)
    main:SetFrameStrata("HIGH")
    main:SetToplevel(true)
    main:SetMovable(true)
    main:EnableMouse(true)
    main:SetClampedToScreen(true)
    main:Hide()

    -- Restore saved position or center
    local function ApplySavedPosition()
        main:ClearAllPoints()
        local pos = RetailJournal335DB and RetailJournal335DB.framePos
        if pos and pos.point and pos.x and pos.y then
            main:SetPoint(pos.point, UIParent, pos.relPoint or pos.point, pos.x, pos.y)
        else
            main:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
        end
    end
    ApplySavedPosition()

    -- Register Escape-to-close cleanly via UISpecialFrames
    if UISpecialFrames then
        local alreadyRegistered = false
        for _, name in ipairs(UISpecialFrames) do
            if name == "RetailJournal335Frame" then
                alreadyRegistered = true
                break
            end
        end
        if not alreadyRegistered then
            table.insert(UISpecialFrames, "RetailJournal335Frame")
        end
    end

    W.ApplyPanelBackdrop(main, 0.06, 0.05, 0.04, 0.96, 0.72, 0.56, 0.28)

    local bgArt = main:CreateTexture(nil, "BACKGROUND")
    bgArt:SetTexture(W.TEX.JOURNAL_BG)
    bgArt:SetPoint("TOPLEFT", main, "TOPLEFT", 4, -4)
    bgArt:SetPoint("BOTTOMRIGHT", main, "BOTTOMRIGHT", -4, 4)

    -- Header Bar (Draggable)
    local header = CreateFrame("Frame", nil, main)
    header:SetHeight(42)
    header:SetPoint("TOPLEFT", main, "TOPLEFT", 6, -4)
    header:SetPoint("TOPRIGHT", main, "TOPRIGHT", -6, -4)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")

    header:SetScript("OnDragStart", function()
        main:StartMoving()
    end)
    header:SetScript("OnDragStop", function()
        main:StopMovingOrSizing()
        local point, _, relPoint, x, y = main:GetPoint(1)
        if RetailJournal335DB and point then
            RetailJournal335DB.framePos = { point = point, relPoint = relPoint, x = x, y = y }
        end
    end)

    local headerBg = header:CreateTexture(nil, "BACKGROUND")
    headerBg:SetTexture(W.TEX.WHITE8X8)
    headerBg:SetVertexColor(0.05, 0.04, 0.03, 0.65)
    headerBg:SetAllPoints()

    local headerDivider = header:CreateTexture(nil, "ARTWORK")
    headerDivider:SetTexture(W.TEX.WHITE8X8)
    headerDivider:SetVertexColor(0.68, 0.53, 0.25, 0.75)
    headerDivider:SetHeight(1)
    headerDivider:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 4, 0)
    headerDivider:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", -4, 0)

    local emblemIcon = header:CreateTexture(nil, "ARTWORK")
    emblemIcon:SetSize(28, 28)
    emblemIcon:SetPoint("LEFT", header, "LEFT", 10, 0)
    if SetPortraitToTexture then
        SetPortraitToTexture(emblemIcon, "Interface\\Icons\\INV_Misc_Book_09")
    else
        emblemIcon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
    end

    local emblemRing = header:CreateTexture(nil, "OVERLAY")
    emblemRing:SetTexture(W.TEX.BOSS_RING)
    emblemRing:SetSize(34, 34)
    emblemRing:SetPoint("CENTER", emblemIcon, "CENTER", 0, 0)

    local loc = ns.L
    local titleText = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    titleText:SetPoint("LEFT", emblemIcon, "RIGHT", 10, 1)
    titleText:SetText((loc and loc:T("ADDON_TITLE")) or "Dungeon Journal")
    titleText:SetTextColor(1.0, 0.85, 0.36)

    local closeBtn = CreateFrame("Button", nil, header, "UIPanelCloseButton")
    closeBtn:SetPoint("RIGHT", header, "RIGHT", 2, 0)
    closeBtn:SetScript("OnClick", function()
        main:Hide()
    end)

    -- Controller state & object
    local controller = {}
    local activeExpansion = GetDefaultExpansionForPlayer()
    local activeDifficulty = (RetailJournal335DB and RetailJournal335DB.lastDifficulty) or 1
    local activeView = "browse" -- "browse" or "instance"
    local activeInstance = nil
    local activeBossID = nil
    local activeTab = "loot"

    -- Compact Header Language Selector Dropdown (Auto / English / Русский / Español)
    local langDropdown = W.CreateSimpleDropdown(header, 96, 22)
    langDropdown:SetPoint("RIGHT", closeBtn, "LEFT", -6, 0)
    langDropdown:SetScript("OnEnter", function(self)
        local lObj = ns.L
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText((lObj and lObj:T("LANG_TT_TITLE")) or "Language", 1, 0.82, 0)
        GameTooltip:AddLine((lObj and lObj:T("LANG_TT_DESC")) or "Switch interface and journal language immediately.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    langDropdown:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    local function SyncLanguageDropdown()
        local lObj = ns.L
        if not lObj then
            langDropdown:SetSelected("enUS", "English")
            return
        end
        local pref = lObj:GetPreferredLocale()
        local active = lObj:GetActiveLocale()
        local clientName = lObj:GetLocaleNativeName(lObj:GetClientLocale())
        langDropdown:SetOptions({
            { value = "auto", label = lObj:T("LANG_AUTO_FULL", clientName), displayLabel = lObj:GetLocaleNativeName(active) },
            { value = "enUS", label = "English", displayLabel = "English" },
            { value = "ruRU", label = "Русский", displayLabel = "Русский" },
            { value = "esES", label = "Español", displayLabel = "Español" },
        })
        langDropdown:SetSelected(pref, lObj:GetLocaleNativeName(active))
    end

    langDropdown:SetOnSelect(function(val)
        if ns.L and ns.L.SetLocale then
            ns.L:SetLocale(val)
        end
    end)
    SyncLanguageDropdown()

    -- Global Search Bar
    local searchBar = ns.SearchBar.Create(header, controller)
    searchBar:SetPoint("RIGHT", langDropdown, "LEFT", -8, 0)

    -- Expansion Tabs Row
    local tabRow = CreateFrame("Frame", nil, main)
    tabRow:SetHeight(30)
    tabRow:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 8, -4)
    tabRow:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", -8, -4)

    local expansionTabs = {}
    local expDefs = {
        { id = 1, label = "Classic",                 width = 110 },
        { id = 2, label = "The Burning Crusade",     width = 174 },
        { id = 3, label = "Wrath of the Lich King",  width = 190 },
    }
    local prevTab = nil
    for _, ed in ipairs(expDefs) do
        local tb = W.CreateTabButton(tabRow, ed.width, 26, (loc and loc:ExpName(ed.id)) or ed.label)
        if not prevTab then
            tb:SetPoint("LEFT", tabRow, "LEFT", 0, 0)
        else
            tb:SetPoint("LEFT", prevTab, "RIGHT", 6, 0)
        end
        tb.expansionID = ed.id
        tb:SetScript("OnClick", function()
            controller:OpenBrowse(ed.id)
        end)
        expansionTabs[ed.id] = tb
        prevTab = tb
    end

    -- Breadcrumb Bar
    local crumbBar = CreateFrame("Frame", nil, main)
    crumbBar:SetHeight(22)
    crumbBar:SetPoint("TOPLEFT", tabRow, "BOTTOMLEFT", 0, -2)
    crumbBar:SetPoint("TOPRIGHT", tabRow, "BOTTOMRIGHT", 0, -2)
    W.ApplyPanelBackdrop(crumbBar, 0.06, 0.05, 0.04, 0.72, 0.36, 0.30, 0.18)

    local crumbButtons = {}
    local crumbSeps = {}
    for i = 1, 4 do
        local btn = CreateFrame("Button", nil, crumbBar)
        btn:SetHeight(18)
        local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetPoint("LEFT", btn, "LEFT", 2, 0)
        btn.label = fs
        btn:Hide()
        crumbButtons[i] = btn

        if i < 4 then
            local sep = crumbBar:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            sep:SetText(">")
            sep:Hide()
            crumbSeps[i] = sep
        end
    end

    local function UpdateBreadcrumbs()
        for i = 1, 4 do
            crumbButtons[i]:Hide()
            if crumbSeps[i] then
                crumbSeps[i]:Hide()
            end
        end

        local lObj = ns.L
        local items = {}
        table.insert(items, {
            text = (lObj and lObj:T("HOME")) or "Home",
            onClick = function()
                controller:OpenBrowse(activeExpansion)
            end,
        })

        local expName = (lObj and lObj:ExpName(activeExpansion))
            or (ns.Schema and ns.Schema.EXPANSION_NAMES and ns.Schema.EXPANSION_NAMES[activeExpansion])
            or "Dungeons"
        table.insert(items, {
            text = expName,
            onClick = function()
                controller:OpenBrowse(activeExpansion)
            end,
        })

        if activeView == "instance" and activeInstance then
            table.insert(items, {
                text = (lObj and lObj:InstName(activeInstance)) or activeInstance.name or "Instance",
                onClick = function()
                    controller:OpenInstance(activeInstance.id, "bosses")
                end,
            })

            if activeBossID ~= nil and activeInstance.bosses then
                local bossName = nil
                for _, b in ipairs(activeInstance.bosses) do
                    if b.id == activeBossID then
                        bossName = (lObj and lObj:BossName(b)) or b.name
                        break
                    end
                end
                if bossName then
                    table.insert(items, {
                        text = bossName,
                        onClick = nil,
                    })
                end
            elseif activeBossID == nil and activeTab == "lfg" then
                table.insert(items, {
                    text = (lObj and lObj:T("LFG_ROSTER_BTN_TITLE")) or "LFG Reward Order",
                    onClick = nil,
                })
            elseif activeBossID == nil and activeTab ~= "map" then
                table.insert(items, {
                    text = (lObj and lObj:T("ALL_LOOT")) or "All Loot",
                    onClick = nil,
                })
            end
        end

        local x = 8
        for i, item in ipairs(items) do
            local btn = crumbButtons[i]
            local isLast = (i == #items)
            btn.label:SetText(item.text)
            local w = math.max(24, (btn.label:GetStringWidth() or 40) + 6)
            btn:SetWidth(w)
            btn:ClearAllPoints()
            btn:SetPoint("LEFT", crumbBar, "LEFT", x, 0)

            if isLast or not item.onClick then
                btn:Disable()
                btn.label:SetTextColor(1.0, 0.85, 0.38)
                btn:SetScript("OnClick", nil)
            else
                btn:Enable()
                btn.label:SetTextColor(0.75, 0.82, 0.92)
                btn:SetScript("OnClick", item.onClick)
            end
            btn:Show()
            x = x + w + 2

            if not isLast and crumbSeps[i] then
                local sep = crumbSeps[i]
                sep:ClearAllPoints()
                sep:SetPoint("LEFT", crumbBar, "LEFT", x, 0)
                sep:Show()
                x = x + 14
            end
        end
    end

    -- Content Host
    local contentHost = CreateFrame("Frame", nil, main)
    contentHost:SetPoint("TOPLEFT", crumbBar, "BOTTOMLEFT", -8, -4)
    contentHost:SetPoint("BOTTOMRIGHT", main, "BOTTOMRIGHT", 0, 0)

    local browseView = ns.BrowseView.Create(contentHost, controller)
    local instanceView = ns.InstanceView.Create(contentHost, controller)
    instanceView:Hide()

    local function UpdateExpansionTabs()
        for id, tb in pairs(expansionTabs) do
            tb:SetSelected(id == activeExpansion)
        end
    end

    function controller:SetDifficulty(diff, skipRefresh)
        activeDifficulty = tonumber(diff) or 1
        if RetailJournal335DB then
            RetailJournal335DB.lastDifficulty = activeDifficulty
        end
        if not skipRefresh then
            if activeView == "browse" then
                browseView:Refresh()
            elseif activeView == "instance" and activeInstance then
                instanceView:SetSelection(activeInstance, activeBossID, activeTab, activeDifficulty, nil)
            end
        end
    end

    function controller:GetDifficulty()
        return activeDifficulty
    end

    function controller:OpenBrowse(expansionID)
        activeExpansion = tonumber(expansionID) or activeExpansion or GetDefaultExpansionForPlayer()
        if RetailJournal335DB then
            RetailJournal335DB.lastExpansion = activeExpansion
        end
        activeView = "browse"
        activeInstance = nil
        activeBossID = nil

        UpdateExpansionTabs()
        UpdateBreadcrumbs()
        instanceView:Hide()
        browseView:Show()
        browseView:SetExpansion(activeExpansion)
        main:Show()

        if ns.Events then
            ns.Events:Fire("SELECTION_CHANGED", nil, nil, activeDifficulty, "browse")
        end
    end

    function controller:OpenInstance(instanceID, tab)
        local inst = ns.Data and ns.Data.InstanceByID and ns.Data.InstanceByID[instanceID]
        if not inst then
            self:OpenBrowse(activeExpansion)
            return
        end

        activeInstance = inst
        activeExpansion = ns.Utils.NormalizeExpansion(inst)
        activeView = "instance"
        activeTab = tab or "bosses"
        if tab == "all_loot" or tab == "lfg" then
            activeBossID = nil
        elseif inst.bosses and #inst.bosses > 0 then
            activeBossID = inst.bosses[1].id
        else
            activeBossID = nil
        end

        if RetailJournal335DB then
            RetailJournal335DB.lastExpansion = activeExpansion
            RetailJournal335DB.lastInstanceID = inst.id
        end

        UpdateExpansionTabs()
        UpdateBreadcrumbs()
        browseView:Hide()
        instanceView:Show()
        instanceView:SetSelection(inst, activeBossID, activeTab, activeDifficulty, nil)
        main:Show()

        if ns.Events then
            ns.Events:Fire("SELECTION_CHANGED", inst.id, activeBossID, activeDifficulty, activeTab)
        end
    end

    function controller:OpenEncounter(instanceID, bossID, tab, highlightItemID)
        local inst = ns.Data and ns.Data.InstanceByID and ns.Data.InstanceByID[instanceID]
        if not inst and bossID and ns.Data and ns.Data.BossByID and ns.Data.BossByID[bossID] then
            local b = ns.Data.BossByID[bossID]
            inst = ns.Data.InstanceByID and ns.Data.InstanceByID[b.instanceID]
        end
        if not inst then
            self:OpenBrowse(activeExpansion)
            return
        end

        activeInstance = inst
        activeExpansion = ns.Utils.NormalizeExpansion(inst)
        activeView = "instance"
        activeBossID = bossID
        activeTab = tab or "loot"

        if RetailJournal335DB then
            RetailJournal335DB.lastExpansion = activeExpansion
            RetailJournal335DB.lastInstanceID = inst.id
        end

        UpdateExpansionTabs()
        UpdateBreadcrumbs()
        browseView:Hide()
        instanceView:Show()
        instanceView:SetSelection(inst, bossID, activeTab, activeDifficulty, highlightItemID)
        main:Show()

        if ns.Events then
            ns.Events:Fire("SELECTION_CHANGED", inst.id, activeBossID, activeDifficulty, activeTab)
        end
    end

    function controller:OpenSearch(query)
        if not main:IsShown() then
            self:Open()
        end
        searchBar:SetQuery(query or "")
    end

    function controller:Open()
        if activeView == "instance" and activeInstance then
            main:Show()
            instanceView:Refresh()
            return
        end
        local curInst, curDiff = ns.Utils.FindCurrentPlayerInstance()
        if curInst then
            activeDifficulty = curDiff
            self:OpenInstance(curInst.id, "bosses")
            return
        end
        self:OpenBrowse(activeExpansion)
    end

    function controller:Close()
        main:Hide()
    end

    function controller:Toggle()
        if main:IsShown() then
            self:Close()
        else
            self:Open()
        end
    end

    function controller:ResetPosition()
        ApplySavedPosition()
    end

    main:SetScript("OnMouseDown", function()
        W.CloseAllDropdowns()
    end)

    main:SetScript("OnHide", function()
        W.CloseAllDropdowns()
        searchBar:ClosePopup()
        if ns.ItemCache then
            ns.ItemCache:HideTooltip()
        end
    end)

    function controller:ApplyLocalization()
        local lObj = ns.L
        titleText:SetText((lObj and lObj:T("ADDON_TITLE")) or "Dungeon Journal")
        for _, def in ipairs(expDefs) do
            if expansionTabs[def.id] and expansionTabs[def.id].SetLabelText then
                expansionTabs[def.id]:SetLabelText((lObj and lObj:ExpName(def.id)) or def.label)
            end
        end
        SyncLanguageDropdown()
        searchBar:ApplyLocalization()
        UpdateBreadcrumbs()
        if activeView == "browse" and browseView and browseView.Refresh then
            browseView:Refresh()
        elseif activeView == "instance" and instanceView and instanceView.Refresh then
            instanceView:Refresh()
        end
    end

    if ns.Events and type(ns.Events.Register) == "function" then
        ns.Events:Register("LOCALE_CHANGED", function()
            controller:ApplyLocalization()
        end)
    end

    controller.frame = main
    return controller
end

ns.UI._BuildMainFrame = BuildMainFrame
