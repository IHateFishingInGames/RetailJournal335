local addonName, ns = ...
ns = ns or {}

local Widgets = {}
ns.Widgets = Widgets

Widgets.TEX = {
    JOURNAL_BG      = "Interface\\AddOns\\RetailJournal335\\Textures\\UI\\JournalBg",
    CARD_FRAME      = "Interface\\AddOns\\RetailJournal335\\Textures\\UI\\CardFrame",
    CARD_BORDER     = "Interface\\AddOns\\RetailJournal335\\Textures\\UI\\InstanceCardBorder",
    BOSS_RING       = "Interface\\AddOns\\RetailJournal335\\Textures\\UI\\BossPinRing",
    BOSS_HIGHLIGHT  = "Interface\\AddOns\\RetailJournal335\\Textures\\UI\\BossPinHighlight",
    DEFEATED_BADGE  = "Interface\\AddOns\\RetailJournal335\\Textures\\UI\\BossDefeatedBadge",
    PORTAL_DUNGEON  = "Interface\\AddOns\\RetailJournal335\\Textures\\UI\\PortalDungeon",
    ROLE_RING       = "Interface\\AddOns\\RetailJournal335\\Textures\\UI\\RoleRing",
    SEARCH_ICON     = "Interface\\AddOns\\RetailJournal335\\Textures\\UI\\SearchIcon",
    LFG_ROLES       = "Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES",
    LFG_HEROIC      = "Interface\\LFGFrame\\UI-LFG-ICON-HEROIC",
    WHITE8X8        = "Interface\\Buttons\\WHITE8X8",
    TOOLTIP_BORDER  = "Interface\\Tooltips\\UI-Tooltip-Border",
    FALLBACK_ICON   = "Interface\\Icons\\INV_Misc_QuestionMark",
}

Widgets.ROLE_ORDER = {
    { mask = 7, key = "ALL",     label = "All",    texCoord = { 0, 19/64, 1/64, 20/64 },    color = { 0.92, 0.78, 0.35 } },
    { mask = 1, key = "TANK",    label = "Tank",   texCoord = { 0, 19/64, 22/64, 41/64 },   color = { 0.35, 0.68, 1.00 } },
    { mask = 2, key = "HEALER",  label = "Healer", texCoord = { 20/64, 39/64, 1/64, 20/64 }, color = { 0.25, 0.92, 0.45 } },
    { mask = 4, key = "DAMAGER", label = "Damage", texCoord = { 20/64, 39/64, 22/64, 41/64 }, color = { 1.00, 0.35, 0.32 } },
}

local scrollCounter = 0
local openDropdownMenu = nil

function Widgets.CloseAllDropdowns()
    if openDropdownMenu and openDropdownMenu:IsShown() then
        openDropdownMenu:Hide()
    end
    openDropdownMenu = nil
end

function Widgets.ApplyPanelBackdrop(frame, bgR, bgG, bgB, bgA, borderR, borderG, borderB)
    frame:SetBackdrop({
        bgFile = Widgets.TEX.WHITE8X8,
        edgeFile = Widgets.TEX.TOOLTIP_BORDER,
        tile = true,
        tileSize = 16,
        edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    frame:SetBackdropColor(bgR or 0.08, bgG or 0.07, bgB or 0.06, bgA or 0.92)
    frame:SetBackdropBorderColor(borderR or 0.56, borderG or 0.44, borderB or 0.24, 0.95)
end

function Widgets.CreateJournalButton(parent, width, height, text)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(width or 96, height or 24)
    Widgets.ApplyPanelBackdrop(btn, 0.16, 0.13, 0.10, 0.95, 0.62, 0.48, 0.24)

    local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("CENTER", 0, 0)
    fs:SetText(text or "")
    fs:SetTextColor(0.95, 0.85, 0.58)
    btn.label = fs

    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetTexture(Widgets.TEX.WHITE8X8)
    hl:SetVertexColor(0.95, 0.78, 0.35, 0.16)
    hl:SetPoint("TOPLEFT", 3, -3)
    hl:SetPoint("BOTTOMRIGHT", -3, 3)

    btn._selected = false
    btn._disabled = false

    function btn:SetSelected(selected)
        self._selected = selected and true or false
        if self._disabled then
            self:SetBackdropColor(0.10, 0.09, 0.08, 0.70)
            self:SetBackdropBorderColor(0.32, 0.28, 0.22, 0.65)
            self.label:SetTextColor(0.45, 0.43, 0.40)
        elseif self._selected then
            self:SetBackdropColor(0.32, 0.24, 0.12, 0.98)
            self:SetBackdropBorderColor(0.95, 0.78, 0.32, 1.0)
            self.label:SetTextColor(1.0, 0.94, 0.72)
        else
            self:SetBackdropColor(0.16, 0.13, 0.10, 0.95)
            self:SetBackdropBorderColor(0.62, 0.48, 0.24, 0.90)
            self.label:SetTextColor(0.88, 0.78, 0.56)
        end
    end

    function btn:SetEnabledState(enabled)
        self._disabled = not enabled
        if enabled then
            self:Enable()
        else
            self:Disable()
        end
        self:SetSelected(self._selected)
    end

    function btn:SetLabelText(t)
        self.label:SetText(t or "")
    end

    return btn
end

function Widgets.CreateTabButton(parent, width, height, text)
    local btn = Widgets.CreateJournalButton(parent, width or 130, height or 26, text)
    local bar = btn:CreateTexture(nil, "OVERLAY")
    bar:SetTexture(Widgets.TEX.WHITE8X8)
    bar:SetVertexColor(0.98, 0.80, 0.28, 1.0)
    bar:SetHeight(2)
    bar:SetPoint("BOTTOMLEFT", 4, 2)
    bar:SetPoint("BOTTOMRIGHT", -4, 2)
    bar:Hide()
    btn.activeBar = bar

    local origSetSelected = btn.SetSelected
    function btn:SetSelected(selected)
        origSetSelected(self, selected)
        if selected and not self._disabled then
            self.activeBar:Show()
        else
            self.activeBar:Hide()
        end
    end

    return btn
end

-- Role-Badged Filter Button Strip ([All | Tank | Healer | Damage])
function Widgets.CreateRoleFilterGroup(parent, onChanged, options)
    options = options or {}
    local showLabels = (options.showLabels ~= false)
    local btnHeight = options.height or 24
    local iconSize = options.iconSize or 16
    local spacing = options.spacing or 4

    local container = CreateFrame("Frame", nil, parent)
    container:SetHeight(btnHeight)

    local buttons = {}
    local currentMask = 7
    local totalWidth = 0

    local function UpdateButtonSizes()
        local loc = ns.L
        totalWidth = 0
        for idx, btn in ipairs(buttons) do
            local role = btn.roleDef
            local text = (loc and loc:RoleName(role.key)) or role.label
            local charLen = (loc and loc.Utf8Len and loc.Utf8Len(text)) or string.len(text)
            local labelWidth = showLabels and (charLen * 6.8 + 10) or 4
            local w = iconSize + labelWidth + 10
            btn:SetWidth(w)
            btn:ClearAllPoints()
            if idx == 1 then
                btn:SetPoint("LEFT", container, "LEFT", 0, 0)
            else
                btn:SetPoint("LEFT", buttons[idx - 1], "RIGHT", spacing, 0)
            end
            if btn.label then
                btn.label:SetText(text)
            end
            totalWidth = totalWidth + w + (idx > 1 and spacing or 0)
        end
        container:SetWidth(totalWidth)
    end

    for idx, role in ipairs(Widgets.ROLE_ORDER) do
        local labelWidth = showLabels and (string.len(role.label) * 6.4 + 8) or 4
        local w = iconSize + labelWidth + 10
        local btn = CreateFrame("Button", nil, container)
        btn:SetSize(w, btnHeight)
        if idx == 1 then
            btn:SetPoint("LEFT", container, "LEFT", 0, 0)
        else
            btn:SetPoint("LEFT", buttons[idx - 1], "RIGHT", spacing, 0)
        end
        totalWidth = totalWidth + w + (idx > 1 and spacing or 0)

        Widgets.ApplyPanelBackdrop(btn, 0.12, 0.10, 0.08, 0.92, 0.45, 0.37, 0.22)

        local ring = btn:CreateTexture(nil, "ARTWORK")
        ring:SetTexture(Widgets.TEX.ROLE_RING)
        ring:SetSize(iconSize + 4, iconSize + 4)
        ring:SetPoint("LEFT", btn, "LEFT", 5, 0)
        ring:SetVertexColor(role.color[1], role.color[2], role.color[3], 0.95)
        btn.ring = ring

        local icon = btn:CreateTexture(nil, "OVERLAY")
        icon:SetTexture(Widgets.TEX.LFG_ROLES)
        icon:SetTexCoord(role.texCoord[1], role.texCoord[2], role.texCoord[3], role.texCoord[4])
        icon:SetSize(iconSize - 2, iconSize - 2)
        icon:SetPoint("CENTER", ring, "CENTER", 0, 0)
        btn.icon = icon

        if showLabels then
            local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            fs:SetPoint("LEFT", ring, "RIGHT", 3, 0)
            fs:SetText(role.label)
            btn.label = fs
        end

        local hl = btn:CreateTexture(nil, "HIGHLIGHT")
        hl:SetTexture(Widgets.TEX.WHITE8X8)
        hl:SetVertexColor(role.color[1], role.color[2], role.color[3], 0.18)
        hl:SetPoint("TOPLEFT", 2, -2)
        hl:SetPoint("BOTTOMRIGHT", -2, 2)

        btn.roleDef = role

        btn:SetScript("OnClick", function()
            container:SetRoleMask(role.mask)
            if onChanged then
                onChanged(role.mask)
            end
        end)

        btn:SetScript("OnEnter", function(self)
            local loc = ns.L
            local rLabel = (loc and loc:RoleName(role.key)) or role.label
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText((loc and loc:T("ROLE_FILTER_TT", rLabel)) or ("Role Filter: " .. rLabel), role.color[1], role.color[2], role.color[3])
            if role.mask == 7 then
                GameTooltip:AddLine((loc and loc:T("ROLE_FILTER_ALL_DESC")) or "Show entries for all roles.", 1, 1, 1)
            else
                GameTooltip:AddLine((loc and loc:T("ROLE_FILTER_ONE_DESC", rLabel)) or ("Filter to " .. rLabel .. " role entries."), 1, 1, 1)
            end
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)

        table.insert(buttons, btn)
    end

    container.buttons = buttons
    container.UpdateLabels = UpdateButtonSizes
    UpdateButtonSizes()

    function container:SetRoleMask(mask)
        currentMask = tonumber(mask) or 7
        for _, btn in ipairs(self.buttons) do
            local active = (btn.roleDef.mask == currentMask)
            local c = btn.roleDef.color
            if active then
                btn:SetBackdropColor(c[1] * 0.25 + 0.10, c[2] * 0.25 + 0.08, c[3] * 0.25 + 0.06, 0.98)
                btn:SetBackdropBorderColor(c[1], c[2], c[3], 1.0)
                if btn.label then
                    btn.label:SetTextColor(1, 0.96, 0.85)
                end
            else
                btn:SetBackdropColor(0.12, 0.10, 0.08, 0.88)
                btn:SetBackdropBorderColor(0.42, 0.35, 0.22, 0.80)
                if btn.label then
                    btn.label:SetTextColor(0.75, 0.70, 0.60)
                end
            end
        end
    end

    function container:GetRoleMask()
        return currentMask
    end

    container:SetRoleMask(7)
    return container
end

-- Compact inline role badges (Tank / Healer / Damage) for Loot & Ability rows
function Widgets.CreateRoleBadgeStrip(parent, iconSize)
    iconSize = iconSize or 15
    local strip = CreateFrame("Frame", nil, parent)
    strip:SetSize(iconSize * 3 + 6, iconSize)

    local badges = {}
    local roles = {
        { mask = 1, coord = { 0, 19/64, 22/64, 41/64 },     name = "Tank" },
        { mask = 2, coord = { 20/64, 39/64, 1/64, 20/64 },  name = "Healer" },
        { mask = 4, coord = { 20/64, 39/64, 22/64, 41/64 }, name = "Damage" },
    }
    for i = 1, 3 do
        local tex = strip:CreateTexture(nil, "ARTWORK")
        tex:SetTexture(Widgets.TEX.LFG_ROLES)
        tex:SetTexCoord(roles[i].coord[1], roles[i].coord[2], roles[i].coord[3], roles[i].coord[4])
        tex:SetSize(iconSize, iconSize)
        tex.roleMask = roles[i].mask
        tex:Hide()
        badges[i] = tex
    end
    strip.badges = badges

    function strip:SetRoleMask(roleMask)
        local mask = tonumber(roleMask) or 7
        -- Place active badges aligned right-to-left
        local shown = 0
        for i = 3, 1, -1 do
            local tex = self.badges[i]
            if ns.Utils.HasAnyBit(mask, tex.roleMask) then
                tex:ClearAllPoints()
                tex:SetPoint("RIGHT", self, "RIGHT", -(shown * (iconSize + 2)), 0)
                tex:Show()
                shown = shown + 1
            else
                tex:Hide()
            end
        end
        self:SetWidth(math.max(1, shown * (iconSize + 2) - (shown > 0 and 2 or 0)))
    end

    return strip
end

-- Circular Boss Portrait Button using pre-masked uniform Portraits or SetPortraitToTexture fallback + BossPinRing
function Widgets.CreateBossPortrait(parent, size)
    size = size or 40
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(size, size)

    local portrait = btn:CreateTexture(nil, "ARTWORK")
    portrait:SetSize(size * 0.90, size * 0.90)
    portrait:SetPoint("CENTER", 0, 0)
    btn.portrait = portrait

    local ring = btn:CreateTexture(nil, "OVERLAY")
    ring:SetTexture(Widgets.TEX.BOSS_RING)
    ring:SetSize(size, size)
    ring:SetPoint("CENTER", 0, 0)
    btn.ring = ring

    local hl = btn:CreateTexture(nil, "OVERLAY")
    hl:SetTexture(Widgets.TEX.BOSS_HIGHLIGHT)
    hl:SetBlendMode("ADD")
    hl:SetSize(size * 1.28, size * 1.28)
    hl:SetPoint("CENTER", 0, 0)
    hl:Hide()
    btn.highlight = hl

    local defeated = btn:CreateTexture(nil, "OVERLAY")
    defeated:SetTexture(Widgets.TEX.DEFEATED_BADGE)
    defeated:SetSize(math.max(12, math.floor(size * 0.42)), math.max(12, math.floor(size * 0.42)))
    defeated:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 2, -2)
    defeated:Hide()
    btn.defeatedBadge = defeated

    local lfgBadge = CreateFrame("Frame", nil, btn)
    lfgBadge:SetHeight(13)
    lfgBadge:SetWidth(14)
    lfgBadge:SetPoint("TOPLEFT", btn, "TOPLEFT", -3, 3)
    if type(lfgBadge.SetFrameLevel) == "function" and type(btn.GetFrameLevel) == "function" then
        lfgBadge:SetFrameLevel((btn:GetFrameLevel() or 1) + 4)
    end
    local lfgBorder = lfgBadge:CreateTexture(nil, "BACKGROUND")
    lfgBorder:SetAllPoints()
    lfgBorder:SetTexture(Widgets.TEX.WHITE8X8)
    lfgBorder:SetVertexColor(0.95, 0.74, 0.22, 0.95)
    lfgBadge.border = lfgBorder

    local lfgBg = lfgBadge:CreateTexture(nil, "BORDER")
    lfgBg:SetPoint("TOPLEFT", 1, -1)
    lfgBg:SetPoint("BOTTOMRIGHT", -1, 1)
    lfgBg:SetTexture(Widgets.TEX.WHITE8X8)
    lfgBg:SetVertexColor(0.16, 0.11, 0.04, 0.96)
    lfgBadge.bg = lfgBg

    local lfgText = lfgBadge:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    lfgText:SetPoint("CENTER", 0, 0)
    lfgText:SetText("")
    lfgBadge.text = lfgText
    lfgBadge:Hide()
    btn.lfgBadge = lfgBadge

    btn._selected = false

    btn:SetScript("OnEnter", function(self)
        self.highlight:Show()
    end)
    btn:SetScript("OnLeave", function(self)
        if not self._selected then
            self.highlight:Hide()
        end
    end)

    function btn:SetBossVisual(portraitPath, isDefeated, isSelected, inst, boss)
        local path = portraitPath or Widgets.TEX.FALLBACK_ICON
        if type(path) == "string" and path:find("Textures[\\/]Portraits") then
            self.portrait:SetTexture(path)
            if self.portrait.SetTexCoord then
                self.portrait:SetTexCoord(0.02, 0.98, 0.02, 0.98)
            end
        elseif SetPortraitToTexture then
            local ok = pcall(SetPortraitToTexture, self.portrait, path)
            if not ok then
                self.portrait:SetTexture(Widgets.TEX.FALLBACK_ICON)
            end
        else
            self.portrait:SetTexture(path)
        end
        if isDefeated then
            self.defeatedBadge:Show()
        else
            self.defeatedBadge:Hide()
        end
        if self.lfgBadge then
            if inst and boss and ns.LfgGuide and ns.LfgGuide.ApplyBadgeVisual then
                ns.LfgGuide:ApplyBadgeVisual(self.lfgBadge, inst, boss)
            else
                self.lfgBadge:Hide()
            end
        end
        self._selected = isSelected and true or false
        if self._selected then
            self.highlight:Show()
            self.ring:SetVertexColor(1, 0.92, 0.65)
        else
            self.highlight:Hide()
            self.ring:SetVertexColor(1, 1, 1)
        end
    end

    return btn
end

-- Scrollable container with automatic child width & mousewheel
function Widgets.CreateScrollArea(parent, name)
    scrollCounter = scrollCounter + 1
    local frameName = name or ("RetailJournal335Scroll" .. scrollCounter)

    local scroll = CreateFrame("ScrollFrame", frameName, parent, "UIPanelScrollFrameTemplate")
    scroll:EnableMouseWheel(true)

    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(520, 100)
    scroll:SetScrollChild(child)
    scroll.child = child

    local sb = _G[frameName .. "ScrollBar"]
    if sb then
        sb:ClearAllPoints()
        sb:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", -2, -16)
        sb:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT", -2, 16)
    end

    local function SyncChildWidth(self)
        local w = self:GetWidth()
        if w and w > 30 then
            self.child:SetWidth(w - 24)
        end
    end

    scroll:SetScript("OnSizeChanged", function(self, w)
        if w and w > 30 then
            self.child:SetWidth(w - 24)
        end
    end)
    scroll:HookScript("OnShow", SyncChildWidth)

    return scroll, child
end

-- Taint-free custom Dropdown control (never touches Blizzard UIDROPDOWNMENU globals)
function Widgets.CreateSimpleDropdown(parent, width, height)
    width = width or 160
    height = height or 24

    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(width, height)
    Widgets.ApplyPanelBackdrop(btn, 0.12, 0.10, 0.08, 0.95, 0.56, 0.44, 0.24)

    local text = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("LEFT", btn, "LEFT", 8, 0)
    text:SetPoint("RIGHT", btn, "RIGHT", -22, 0)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    btn.text = text

    local arrow = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    arrow:SetPoint("RIGHT", btn, "RIGHT", -7, 0)
    arrow:SetText("v")
    arrow:SetTextColor(0.95, 0.80, 0.35)

    local menu = CreateFrame("Frame", nil, UIParent)
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:SetFrameLevel(120)
    menu:SetClampedToScreen(true)
    Widgets.ApplyPanelBackdrop(menu, 0.09, 0.08, 0.07, 0.98, 0.72, 0.58, 0.28)
    menu:Hide()

    local scroll, scrollChild = Widgets.CreateScrollArea(menu)
    scroll:SetPoint("TOPLEFT", menu, "TOPLEFT", 6, -6)
    scroll:SetPoint("BOTTOMRIGHT", menu, "BOTTOMRIGHT", -6, 6)

    local rows = {}
    local options = {}
    local onSelectCallback = nil
    local selectedValue = nil

    menu:SetScript("OnHide", function()
        if openDropdownMenu == menu then
            openDropdownMenu = nil
        end
    end)

    parent:HookScript("OnHide", function()
        if menu:IsShown() then
            menu:Hide()
        end
    end)

    local function RebuildMenuRows()
        for i = 1, #rows do
            rows[i]:Hide()
        end
        local menuWidth = math.max(width + 30, 195)
        local rowHeight = 20
        local y = 0
        local rowIdx = 0

        scrollChild:SetWidth(menuWidth - 32)

        for _, opt in ipairs(options) do
            rowIdx = rowIdx + 1
            local row = rows[rowIdx]
            if not row then
                row = CreateFrame("Button", nil, scrollChild)
                row:SetHeight(rowHeight)
                local rbg = row:CreateTexture(nil, "BACKGROUND")
                rbg:SetAllPoints()
                rbg:SetTexture(Widgets.TEX.WHITE8X8)
                rbg:SetVertexColor(0.95, 0.78, 0.30, 0.20)
                rbg:Hide()
                row.selectedBg = rbg

                local rhl = row:CreateTexture(nil, "HIGHLIGHT")
                rhl:SetAllPoints()
                rhl:SetTexture(Widgets.TEX.WHITE8X8)
                rhl:SetVertexColor(0.95, 0.80, 0.35, 0.16)

                local rfs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                rfs:SetPoint("LEFT", row, "LEFT", 6, 0)
                rfs:SetPoint("RIGHT", row, "RIGHT", -6, 0)
                rfs:SetJustifyH("LEFT")
                rfs:SetWordWrap(false)
                row.label = rfs
                rows[rowIdx] = row
            end

            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 0, -y)
            row:SetPoint("TOPRIGHT", scrollChild, "TOPRIGHT", 0, -y)

            local indent = (opt.indent or 0) * 10
            row.label:ClearAllPoints()
            row.label:SetPoint("LEFT", row, "LEFT", 6 + indent, 0)
            row.label:SetPoint("RIGHT", row, "RIGHT", -6, 0)
            row.label:SetText(opt.label or "")

            if opt.isHeader then
                row:Disable()
                row.selectedBg:Hide()
                row.label:SetTextColor(0.95, 0.78, 0.32)
            else
                row:Enable()
                if opt.color then
                    row.label:SetTextColor(opt.color[1], opt.color[2], opt.color[3])
                else
                    row.label:SetTextColor(0.92, 0.90, 0.86)
                end
                if selectedValue ~= nil and opt.value == selectedValue then
                    row.selectedBg:Show()
                else
                    row.selectedBg:Hide()
                end
                row:SetScript("OnClick", function()
                    selectedValue = opt.value
                    btn.text:SetText(opt.displayLabel or opt.label or "")
                    menu:Hide()
                    if onSelectCallback then
                        onSelectCallback(opt.value, opt)
                    end
                end)
            end
            row:Show()
            y = y + rowHeight
        end

        scrollChild:SetHeight(math.max(10, y))
        local maxHeight = math.min(280, y + 14)
        menu:SetSize(menuWidth, maxHeight)
        scroll:SetVerticalScroll(0)
    end

    btn:SetScript("OnClick", function()
        if menu:IsShown() then
            menu:Hide()
            return
        end
        Widgets.CloseAllDropdowns()
        RebuildMenuRows()
        menu:ClearAllPoints()
        menu:SetPoint("TOPLEFT", btn, "BOTTOMLEFT", 0, -2)
        menu:Show()
        openDropdownMenu = menu
    end)

    function btn:SetOptions(opts)
        options = opts or {}
    end

    function btn:SetSelected(value, displayText)
        selectedValue = value
        if displayText then
            self.text:SetText(displayText)
        else
            for _, opt in ipairs(options) do
                if not opt.isHeader and opt.value == value then
                    self.text:SetText(opt.displayLabel or opt.label or "")
                    return
                end
            end
        end
    end

    function btn:SetOnSelect(cb)
        onSelectCallback = cb
    end

    btn.menu = menu
    return btn
end
