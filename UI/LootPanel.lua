local addonName, ns = ...
ns = ns or {}

local LootPanel = {}
ns.LootPanel = LootPanel

local ROW_HEIGHT = 44
local ROW_SPACING = 3

local function FormatSlotAndSubClass(data)
    local loc = ns.L
    local parts = {}
    if data.equipLoc and data.equipLoc ~= "" then
        local locLabel = (loc and loc:EquipLoc(data.equipLoc)) or _G[data.equipLoc] or data.equipLoc
        table.insert(parts, locLabel)
    end
    if data.subClass and data.subClass ~= "" then
        if #parts == 0 or parts[1] ~= data.subClass then
            table.insert(parts, data.subClass)
        end
    end
    if data.ilvl and data.ilvl > 0 then
        table.insert(parts, (loc and loc:T("ILVL_FMT", data.ilvl)) or ("iLvl " .. data.ilvl))
    end
    return table.concat(parts, " | ")
end

function LootPanel.Create(parent, controller)
    local W = ns.Widgets
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints(parent)

    -- Load persisted filter preferences
    local savedFilter = (RetailJournal335DB and RetailJournal335DB.filterState) or {}
    local filterState = {
        roleMask = savedFilter.roleMask or 7,
        classToken = savedFilter.classToken or "ALL",
        specTab = savedFilter.specTab,
        slotKey = savedFilter.slotKey or "ALL",
        includeLowerArmor = savedFilter.includeLowerArmor and true or false,
    }

    local function SaveFilterState()
        if RetailJournal335DB then
            RetailJournal335DB.filterState = {
                roleMask = filterState.roleMask,
                classToken = filterState.classToken,
                specTab = filterState.specTab,
                slotKey = filterState.slotKey,
                includeLowerArmor = filterState.includeLowerArmor,
            }
        end
    end

    -- Top Filter Container
    local filterBox = CreateFrame("Frame", nil, frame)
    filterBox:SetHeight(58)
    filterBox:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    filterBox:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    W.ApplyPanelBackdrop(filterBox, 0.10, 0.08, 0.07, 0.88, 0.44, 0.36, 0.20)

    -- Row 1: Role-Badged Filter Buttons + Count
    local roleGroup = W.CreateRoleFilterGroup(filterBox, function(newMask)
        filterState.roleMask = newMask
        SaveFilterState()
        frame:Refresh()
    end, { height = 22, iconSize = 15, spacing = 4 })
    roleGroup:SetPoint("TOPLEFT", filterBox, "TOPLEFT", 6, -5)
    roleGroup:SetRoleMask(filterState.roleMask)

    local countText = filterBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    countText:SetPoint("RIGHT", filterBox, "TOPRIGHT", -10, -16)
    countText:SetJustifyH("RIGHT")

    -- Row 2: Class/Spec Dropdown + Slot Dropdown + Lower Armor Checkbox + Reset
    local classDropdown = W.CreateSimpleDropdown(filterBox, 174, 22)
    classDropdown:SetPoint("TOPLEFT", roleGroup, "BOTTOMLEFT", 0, -4)

    local slotDropdown = W.CreateSimpleDropdown(filterBox, 134, 22)
    slotDropdown:SetPoint("LEFT", classDropdown, "RIGHT", 6, 0)

    local lowerArmorCheck = CreateFrame("CheckButton", nil, filterBox, "UICheckButtonTemplate")
    lowerArmorCheck:SetSize(22, 22)
    lowerArmorCheck:SetPoint("LEFT", slotDropdown, "RIGHT", 8, 0)
    lowerArmorCheck:SetChecked(filterState.includeLowerArmor)

    local lowerArmorLabel = filterBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lowerArmorLabel:SetPoint("LEFT", lowerArmorCheck, "RIGHT", 2, 0)
    lowerArmorLabel:SetText((ns.L and ns.L:T("LOWER_ARMOR")) or "Lower Armor")

    lowerArmorCheck:SetScript("OnClick", function(self)
        filterState.includeLowerArmor = self:GetChecked() and true or false
        SaveFilterState()
        frame:Refresh()
    end)
    lowerArmorCheck:SetScript("OnEnter", function(self)
        local loc = ns.L
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText((loc and loc:T("LOWER_ARMOR_TT_TITLE")) or "Include Lower Armor Tiers", 1, 0.82, 0)
        GameTooltip:AddLine((loc and loc:T("LOWER_ARMOR_TT_DESC")) or "Include equippable lower armor classes (for example, Cloth/Leather/Mail spell gear for Plate and Mail healers or casters).", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    lowerArmorCheck:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    local resetBtn = W.CreateJournalButton(filterBox, 64, 22, (ns.L and ns.L:T("RESET")) or "Reset")
    resetBtn:SetPoint("RIGHT", filterBox, "BOTTOMRIGHT", -6, 15)

    -- Populate Class/Spec Dropdown
    local function BuildClassDropdownOptions()
        local loc = ns.L
        local opts = {}
        local pClass, pTab = "WARRIOR", 1
        if ns.SpecFilter and ns.SpecFilter.GetPlayerClassAndSpec then
            pClass, pTab = ns.SpecFilter:GetPlayerClassAndSpec()
        end
        local pClassName = (ns.SpecFilter and ns.SpecFilter:GetClassName(pClass)) or pClass
        local pSpecInfo = ns.SpecFilter and ns.SpecFilter:GetSpecInfo(pClass, pTab)
        local pSpecRaw = (pSpecInfo and pSpecInfo.name) or "Spec"
        local pSpecName = (loc and pSpecInfo and loc:SpecName(pSpecRaw, pTab)) or pSpecRaw

        table.insert(opts, {
            value = "MY_SPEC",
            label = (loc and loc:T("MY_SPEC_OPT", pClassName, pSpecName)) or string.format("My Spec: %s (%s)", pClassName, pSpecName),
            displayLabel = (loc and loc:T("MY_SPEC_SHORT", pClassName, pSpecName)) or string.format("My: %s (%s)", pClassName, pSpecName),
            classToken = pClass,
            specTab = pTab,
            roleMask = (pSpecInfo and pSpecInfo.role) or 7,
            color = { 0.45, 0.92, 0.55 },
        })
        table.insert(opts, {
            value = "ALL",
            label = (loc and loc:T("ALL_CLASSES")) or "All Classes",
            displayLabel = (loc and loc:T("ALL_CLASSES")) or "All Classes",
            classToken = "ALL",
            specTab = nil,
            roleMask = 7,
        })

        if ns.Schema and ns.Schema.CLASS_ORDER then
            for _, cls in ipairs(ns.Schema.CLASS_ORDER) do
                local clsName = (ns.SpecFilter and ns.SpecFilter:GetClassName(cls)) or cls
                local rc = RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
                local colorTbl = rc and { rc.r, rc.g, rc.b } or { 0.92, 0.88, 0.78 }

                table.insert(opts, {
                    isHeader = true,
                    label = clsName,
                })
                table.insert(opts, {
                    value = cls .. ":ALL",
                    label = (loc and loc:T("CLASS_ALL_SPECS", clsName)) or (clsName .. " (All Specs)"),
                    displayLabel = (loc and loc:T("CLASS_ALL_SHORT", clsName)) or (clsName .. " (All)"),
                    classToken = cls,
                    specTab = nil,
                    roleMask = 7,
                    indent = 1,
                    color = colorTbl,
                })
                local specs = ns.Schema.CLASS_SPECS and ns.Schema.CLASS_SPECS[cls]
                if specs then
                    for _, sp in ipairs(specs) do
                        local spName = (loc and loc:SpecName(sp.name, sp.tab)) or sp.name
                        table.insert(opts, {
                            value = cls .. ":" .. sp.tab,
                            label = spName,
                            displayLabel = clsName .. ": " .. spName,
                            classToken = cls,
                            specTab = sp.tab,
                            roleMask = sp.role,
                            indent = 1,
                            color = colorTbl,
                        })
                    end
                end
            end
        end
        return opts
    end

    local function SyncClassDropdownDisplay()
        local loc = ns.L
        if not filterState.classToken or filterState.classToken == "ALL" then
            classDropdown:SetSelected("ALL", (loc and loc:T("ALL_CLASSES")) or "All Classes")
            return
        end
        local clsName = (ns.SpecFilter and ns.SpecFilter:GetClassName(filterState.classToken)) or filterState.classToken
        if filterState.specTab then
            local sp = ns.SpecFilter and ns.SpecFilter:GetSpecInfo(filterState.classToken, filterState.specTab)
            local spName = (sp and ((loc and loc:SpecName(sp.name, filterState.specTab)) or sp.name))
                or ((loc and loc:T("SPEC_N", filterState.specTab)) or ("Spec " .. filterState.specTab))
            classDropdown:SetSelected(filterState.classToken .. ":" .. filterState.specTab, clsName .. ": " .. spName)
        else
            classDropdown:SetSelected(filterState.classToken .. ":ALL", (loc and loc:T("CLASS_ALL_SHORT", clsName)) or (clsName .. " (All)"))
        end
    end

    local function SyncSlotDropdown()
        local loc = ns.L
        local slotOpts = {}
        local selLabel = nil
        if ns.Schema and ns.Schema.SLOT_FILTERS then
            for _, slot in ipairs(ns.Schema.SLOT_FILTERS) do
                local lbl = (loc and loc:SlotLabel(slot.key, slot.label)) or slot.label
                table.insert(slotOpts, {
                    value = slot.key,
                    label = lbl,
                    displayLabel = lbl,
                })
                if slot.key == filterState.slotKey then
                    selLabel = lbl
                end
            end
        end
        slotDropdown:SetOptions(slotOpts)
        slotDropdown:SetSelected(filterState.slotKey, selLabel)
    end

    classDropdown:SetOptions(BuildClassDropdownOptions())
    classDropdown:SetOnSelect(function(_, opt)
        filterState.classToken = opt.classToken or "ALL"
        filterState.specTab = opt.specTab
        if opt.roleMask then
            local mask = opt.roleMask
            -- Hybrid specs with roleMask=5 (Tank+Damage) default to Tank/Damage or All button highlight
            filterState.roleMask = mask
            roleGroup:SetRoleMask((mask == 1 or mask == 2 or mask == 4) and mask or 7)
        end
        SaveFilterState()
        frame:Refresh()
    end)
    SyncClassDropdownDisplay()

    SyncSlotDropdown()
    slotDropdown:SetOnSelect(function(val)
        filterState.slotKey = val or "ALL"
        SaveFilterState()
        frame:Refresh()
    end)

    resetBtn:SetScript("OnClick", function()
        local loc = ns.L
        filterState.roleMask = 7
        filterState.classToken = "ALL"
        filterState.specTab = nil
        filterState.slotKey = "ALL"
        filterState.includeLowerArmor = false
        roleGroup:SetRoleMask(7)
        lowerArmorCheck:SetChecked(false)
        slotDropdown:SetSelected("ALL", (loc and loc:T("ALL_SLOTS")) or "All Slots")
        SyncClassDropdownDisplay()
        SaveFilterState()
        frame:Refresh()
    end)

    -- Scrollable Loot List
    local scroll, scrollChild = W.CreateScrollArea(frame)
    scroll:SetPoint("TOPLEFT", filterBox, "BOTTOMLEFT", 0, -6)
    scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)

    local emptyText = frame:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    emptyText:SetPoint("CENTER", scroll, "CENTER", 0, 10)
    emptyText:SetText("No loot items match your current filters.")
    emptyText:Hide()

    local rows = {}
    local activeRowsByItemID = {}
    local currentInstance = nil
    local currentBoss = nil
    local currentDifficulty = 1
    local currentHighlightItemID = nil

    local function UpdateRowVisuals(row, entry, data, isAllBossMode, isHighlighted)
        local r, g, b = ns.Utils.GetQualityColor(data.quality)
        row.icon:SetTexture(data.icon or W.TEX.FALLBACK_ICON)
        row.iconBorder:SetVertexColor(r, g, b, 0.95)
        row.title:SetText(data.name)
        row.title:SetTextColor(r, g, b)

        local subStr = FormatSlotAndSubClass(data)
        if isAllBossMode and entry.bossName then
            local dispBoss = (ns.L and ns.L:BossName({ name = entry.bossName })) or entry.bossName
            if subStr ~= "" then
                subStr = dispBoss .. " | " .. subStr
            else
                subStr = dispBoss
            end
        end
        row.sub:SetText(subStr)
        row.roleStrip:SetRoleMask(data.roleMask)

        if ns.Utils.IsHeroicDifficulty(currentInstance, entry.difficulty or currentDifficulty) then
            row.heroicBadge:Show()
        else
            row.heroicBadge:Hide()
        end

        if isHighlighted then
            row.bg:SetVertexColor(0.36, 0.27, 0.08, 0.92)
            row.highlightBorder:Show()
        else
            row.bg:SetVertexColor(0.13, 0.11, 0.09, 0.85)
            row.highlightBorder:Hide()
        end
    end

    local function AcquireRow(index)
        if rows[index] then
            return rows[index]
        end

        local row = CreateFrame("Button", nil, scrollChild)
        row:SetHeight(ROW_HEIGHT)

        local bg = row:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetTexture(W.TEX.WHITE8X8)
        bg:SetVertexColor(0.13, 0.11, 0.09, 0.85)
        row.bg = bg

        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetTexture(W.TEX.WHITE8X8)
        hl:SetVertexColor(0.95, 0.78, 0.30, 0.14)

        local highlightBorder = CreateFrame("Frame", nil, row)
        highlightBorder:SetAllPoints()
        highlightBorder:SetBackdrop({
            edgeFile = W.TEX.TOOLTIP_BORDER,
            edgeSize = 12,
        })
        highlightBorder:SetBackdropBorderColor(1.0, 0.82, 0.20, 1.0)
        highlightBorder:Hide()
        row.highlightBorder = highlightBorder

        local icon = row:CreateTexture(nil, "ARTWORK")
        icon:SetSize(34, 34)
        icon:SetPoint("LEFT", row, "LEFT", 6, 0)
        icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        row.icon = icon

        local iconBorder = row:CreateTexture(nil, "OVERLAY")
        iconBorder:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
        iconBorder:SetBlendMode("ADD")
        iconBorder:SetSize(56, 56)
        iconBorder:SetPoint("CENTER", icon, "CENTER", 0, 0)
        row.iconBorder = iconBorder

        local roleStrip = W.CreateRoleBadgeStrip(row, 15)
        roleStrip:SetPoint("RIGHT", row, "RIGHT", -10, 0)
        row.roleStrip = roleStrip

        local heroicBadge = row:CreateTexture(nil, "OVERLAY")
        heroicBadge:SetTexture(W.TEX.LFG_HEROIC)
        heroicBadge:SetTexCoord(0, 16/32, 0, 20/32)
        heroicBadge:SetSize(13, 16)
        heroicBadge:SetPoint("RIGHT", roleStrip, "LEFT", -6, 0)
        heroicBadge:Hide()
        row.heroicBadge = heroicBadge

        local title = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 8, -2)
        title:SetPoint("RIGHT", heroicBadge, "LEFT", -6, 0)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        row.title = title

        local sub = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        sub:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 8, 2)
        sub:SetPoint("RIGHT", heroicBadge, "LEFT", -6, 0)
        sub:SetJustifyH("LEFT")
        sub:SetWordWrap(false)
        row.sub = sub

        row:SetScript("OnEnter", function(self)
            if self.entry and ns.ItemCache then
                ns.ItemCache:ShowTooltip(self, self.entry.itemID, "ANCHOR_RIGHT")
            end
        end)

        row:SetScript("OnLeave", function()
            if ns.ItemCache then
                ns.ItemCache:HideTooltip()
            end
        end)

        row:SetScript("OnClick", function(self)
            if not self.entry or not ns.ItemCache then
                return
            end
            local itemID = self.entry.itemID
            local data = ns.ItemCache:GetItemData(itemID)
            local wantChat = (IsModifiedClick and IsModifiedClick("CHATLINK")) or (IsShiftKeyDown and IsShiftKeyDown())
            local wantDress = (IsModifiedClick and IsModifiedClick("DRESSUP")) or (IsControlKeyDown and IsControlKeyDown())

            if wantChat then
                if data and data.link and ChatEdit_InsertLink then
                    ChatEdit_InsertLink(data.link)
                else
                    ns.ItemCache:WarmItem(itemID, true)
                    if ns.Print then
                        ns.Print((ns.L and ns.L:T("ITEM_FETCH_LINK")) or "Fetching item link from server; Shift-Click again in a moment.")
                    end
                end
            elseif wantDress then
                if data and data.link and DressUpItemLink then
                    DressUpItemLink(data.link)
                elseif data and DressUpItemLink then
                    ns.ItemCache:WarmItem(itemID, true)
                    if ns.Print then
                        ns.Print((ns.L and ns.L:T("ITEM_FETCH_MODEL")) or "Fetching item model from server; Ctrl-Click again in a moment.")
                    end
                end
            elseif self.isAllBossMode and self.entry.bossID and currentInstance then
                ns.UI:OpenEncounter(currentInstance.id, self.entry.bossID, "loot", itemID)
            end
        end)

        rows[index] = row
        return row
    end

    function frame:SetData(inst, boss, difficulty, highlightItemID)
        currentInstance = inst
        currentBoss = boss
        currentDifficulty = ns.Utils.NormalizeDifficulty(inst, difficulty)
        currentHighlightItemID = tonumber(highlightItemID)

        -- Refresh My Spec entry in class dropdown dynamically
        classDropdown:SetOptions(BuildClassDropdownOptions())
        SyncClassDropdownDisplay()

        self:Refresh()
    end

    function frame:ApplyLocalization()
        local loc = ns.L
        if roleGroup and roleGroup.UpdateLabels then
            roleGroup:UpdateLabels()
        end
        lowerArmorLabel:SetText((loc and loc:T("LOWER_ARMOR")) or "Lower Armor")
        resetBtn:SetLabelText((loc and loc:T("RESET")) or "Reset")
        resetBtn:SetWidth(math.max(58, ((loc and loc.Utf8Len and loc.Utf8Len(resetBtn.label:GetText() or "")) or 5) * 6.8 + 16))
        emptyText:SetText((loc and loc:T("NO_LOOT_MATCH")) or "No loot items match your current filters.")
        classDropdown:SetOptions(BuildClassDropdownOptions())
        SyncClassDropdownDisplay()
        SyncSlotDropdown()
    end

    function frame:Refresh()
        local loc = ns.L
        for i = 1, #rows do
            rows[i]:Hide()
        end
        activeRowsByItemID = {}

        if not currentInstance then
            emptyText:SetText((loc and loc:T("NO_LOOT_MATCH")) or "No loot items match your current filters.")
            emptyText:Show()
            countText:SetText((loc and loc:T("ITEMS_ZERO")) or "0 items")
            return
        end

        local rawEntries = {}
        local isAllBossMode = (currentBoss == nil)
        if currentBoss then
            rawEntries = ns.Utils.GetBossLoot(currentBoss, currentDifficulty)
        else
            if currentInstance.bosses then
                for _, b in ipairs(currentInstance.bosses) do
                    local bLoot = ns.Utils.GetBossLoot(b, currentDifficulty)
                    for _, entry in ipairs(bLoot) do
                        table.insert(rawEntries, entry)
                    end
                end
            end
        end

        local filtered = {}
        local warmIds = {}
        local highlightIndex = nil

        for _, entry in ipairs(rawEntries) do
            local data = ns.ItemCache and ns.ItemCache:GetItemData(entry.itemID)
            if data then
                if not data.cached then
                    table.insert(warmIds, entry.itemID)
                end
                local passes = true
                if ns.SpecFilter and ns.SpecFilter.MatchesItem then
                    passes = ns.SpecFilter:MatchesItem(data, filterState)
                end
                -- Always keep explicitly highlighted item from Search visible so user sees what they clicked
                if passes or (currentHighlightItemID and entry.itemID == currentHighlightItemID) then
                    table.insert(filtered, { entry = entry, data = data })
                    if currentHighlightItemID and entry.itemID == currentHighlightItemID then
                        highlightIndex = #filtered
                    end
                end
            end
        end

        if #warmIds > 0 and ns.ItemCache then
            ns.ItemCache:WarmList(warmIds)
        end

        countText:SetText((loc and loc:T("SHOWING_ITEMS", #filtered, #rawEntries)) or string.format("Showing %d of %d items", #filtered, #rawEntries))

        if #filtered == 0 then
            emptyText:Show()
            scrollChild:SetHeight(10)
            return
        end
        emptyText:Hide()

        for idx, itemPack in ipairs(filtered) do
            local row = AcquireRow(idx)
            local y = (idx - 1) * (ROW_HEIGHT + ROW_SPACING)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 0, -y)
            row:SetPoint("TOPRIGHT", scrollChild, "TOPRIGHT", 0, -y)

            row.entry = itemPack.entry
            row.isAllBossMode = isAllBossMode
            local isHl = (currentHighlightItemID ~= nil and itemPack.entry.itemID == currentHighlightItemID)
            UpdateRowVisuals(row, itemPack.entry, itemPack.data, isAllBossMode, isHl)
            row:Show()

            activeRowsByItemID[itemPack.entry.itemID] = activeRowsByItemID[itemPack.entry.itemID] or {}
            table.insert(activeRowsByItemID[itemPack.entry.itemID], row)
        end

        scrollChild:SetHeight(math.max(10, #filtered * (ROW_HEIGHT + ROW_SPACING)))
        if highlightIndex then
            local targetOffset = math.max(0, (highlightIndex - 2) * (ROW_HEIGHT + ROW_SPACING))
            scroll:SetVerticalScroll(targetOffset)
        else
            scroll:SetVerticalScroll(0)
        end
    end

    if ns.Events then
        ns.Events:Register("LOCALE_CHANGED", function()
            frame:ApplyLocalization()
            if frame:IsVisible() then
                frame:Refresh()
            end
        end)
        ns.Events:Register("ITEM_CACHED", function(itemID)
            if not frame:IsVisible() then
                return
            end
            local matchingRows = activeRowsByItemID[itemID]
            if not matchingRows or not ns.ItemCache then
                return
            end
            local data = ns.ItemCache:GetItemData(itemID)
            if not data then
                return
            end
            for _, row in ipairs(matchingRows) do
                if row:IsShown() and row.entry then
                    local isHl = (currentHighlightItemID ~= nil and itemID == currentHighlightItemID)
                    UpdateRowVisuals(row, row.entry, data, row.isAllBossMode, isHl)
                end
            end
        end)
    end

    return frame
end
