local addonName, ns = ...
ns = ns or {}

local AbilitiesPanel = {}
ns.AbilitiesPanel = AbilitiesPanel

local FLAG_COLORS = {
    Deadly    = { 1.00, 0.25, 0.25 },
    Important = { 1.00, 0.68, 0.18 },
    Interrupt = { 0.35, 0.85, 1.00 },
    Magic     = { 0.52, 0.65, 1.00 },
    Curse     = { 0.78, 0.42, 1.00 },
    Poison    = { 0.38, 0.88, 0.38 },
    Disease   = { 0.82, 0.68, 0.35 },
    Heroic    = { 1.00, 0.48, 0.22 },
}

function AbilitiesPanel.ShowSpellTooltip(owner, ability)
    if not GameTooltip or not owner or not ability then
        return
    end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")

    local usedHyperlink = false
    if ability.spellID and ability.spellID > 0 and GetSpellInfo and GetSpellInfo(ability.spellID) then
        local ok = pcall(GameTooltip.SetHyperlink, GameTooltip, "spell:" .. ability.spellID)
        if ok and GameTooltip:NumLines() > 0 then
            usedHyperlink = true
        end
    end

    local loc = ns.L
    if not usedHyperlink then
        GameTooltip:SetText(ability.name or (loc and loc:T("BOSS_MECHANIC")) or "Boss Mechanic", 1, 0.84, 0.36)
    end

    if ability.description and ability.description ~= "" then
        if usedHyperlink then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine((loc and loc:T("ENCOUNTER_GUIDE")) or "Encounter Guide:", 1, 0.82, 0)
        end
        GameTooltip:AddLine(ability.description, 1, 1, 1, true)
    end

    if ability.roleMask and ability.roleMask < 7 then
        local roles = {}
        if ns.Utils.HasAnyBit(ability.roleMask, 1) then table.insert(roles, (loc and loc:T("ROLE_TANK")) or "Tank") end
        if ns.Utils.HasAnyBit(ability.roleMask, 2) then table.insert(roles, (loc and loc:T("ROLE_HEALER")) or "Healer") end
        if ns.Utils.HasAnyBit(ability.roleMask, 4) then table.insert(roles, (loc and loc:T("ROLE_DAMAGE")) or "Damage") end
        if #roles > 0 then
            GameTooltip:AddLine((loc and loc:T("ROLE_FOCUS", table.concat(roles, ", "))) or ("Role Focus: " .. table.concat(roles, ", ")), 0.65, 0.85, 1.0)
        end
    end

    GameTooltip:Show()
end

function AbilitiesPanel.HandleSpellClick(owner, ability)
    if not ability then
        return
    end
    if IsShiftKeyDown and IsShiftKeyDown() and ability.spellID and GetSpellLink then
        local link = GetSpellLink(ability.spellID)
        if link and ChatEdit_InsertLink then
            if ChatEdit_InsertLink(link) then
                return
            end
        end
    end
    AbilitiesPanel.ShowSpellTooltip(owner, ability)
end

local function FormatFlagsText(flags)
    if not flags or #flags == 0 then
        return ""
    end
    local loc = ns.L
    local parts = {}
    for _, f in ipairs(flags) do
        local label = (loc and loc:Flag(f)) or f
        local c = FLAG_COLORS[f]
        if c then
            local hex = string.format("%02x%02x%02x", math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255))
            table.insert(parts, "|cff" .. hex .. "[" .. label .. "]|r")
        else
            table.insert(parts, "|cffc8bea8[" .. label .. "]|r")
        end
    end
    return table.concat(parts, " ")
end

function AbilitiesPanel.Create(parent, controller)
    local W = ns.Widgets
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints(parent)

    -- Role-Badged Mechanic Filter Bar
    local filterBar = CreateFrame("Frame", nil, frame)
    filterBar:SetHeight(32)
    filterBar:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    filterBar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    W.ApplyPanelBackdrop(filterBar, 0.10, 0.08, 0.07, 0.88, 0.44, 0.36, 0.20)

    local selectedRole = 7

    local roleGroup = W.CreateRoleFilterGroup(filterBar, function(newMask)
        selectedRole = newMask
        frame:Refresh()
    end, { height = 22, iconSize = 15, spacing = 4 })
    roleGroup:SetPoint("LEFT", filterBar, "LEFT", 6, 0)

    local countText = filterBar:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    countText:SetPoint("RIGHT", filterBar, "RIGHT", -10, 0)
    countText:SetJustifyH("RIGHT")

    local scroll, scrollChild = W.CreateScrollArea(frame)
    scroll:SetPoint("TOPLEFT", filterBar, "BOTTOMLEFT", 0, -6)
    scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)

    local emptyText = frame:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    emptyText:SetPoint("CENTER", scroll, "CENTER", 0, 10)
    emptyText:SetText("No boss abilities match the selected role filter.")
    emptyText:Hide()

    local cards = {}
    local currentBoss = nil
    local currentDifficulty = 1

    local function AcquireCard(index)
        if cards[index] then
            return cards[index]
        end

        local card = CreateFrame("Button", nil, scrollChild)
        W.ApplyPanelBackdrop(card, 0.12, 0.10, 0.08, 0.90, 0.40, 0.33, 0.20)

        local hl = card:CreateTexture(nil, "HIGHLIGHT")
        hl:SetTexture(W.TEX.WHITE8X8)
        hl:SetVertexColor(0.95, 0.78, 0.32, 0.10)
        hl:SetPoint("TOPLEFT", 3, -3)
        hl:SetPoint("BOTTOMRIGHT", -3, 3)

        local iconBtn = CreateFrame("Button", nil, card)
        iconBtn:SetSize(28, 28)
        iconBtn:SetPoint("TOPLEFT", card, "TOPLEFT", 8, -8)

        local iconTex = iconBtn:CreateTexture(nil, "ARTWORK")
        iconTex:SetAllPoints()
        iconTex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        card.iconTex = iconTex
        card.iconBtn = iconBtn

        local iconBorder = iconBtn:CreateTexture(nil, "OVERLAY")
        iconBorder:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
        iconBorder:SetBlendMode("ADD")
        iconBorder:SetVertexColor(0.85, 0.70, 0.35, 0.75)
        iconBorder:SetSize(46, 46)
        iconBorder:SetPoint("CENTER", iconBtn, "CENTER", 0, 0)

        local roleStrip = W.CreateRoleBadgeStrip(card, 14)
        roleStrip:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -10)
        card.roleStrip = roleStrip

        local title = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOPLEFT", iconBtn, "TOPRIGHT", 8, -1)
        title:SetPoint("RIGHT", roleStrip, "LEFT", -6, 0)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetTextColor(1.0, 0.85, 0.42)
        card.title = title

        local flagsFs = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        flagsFs:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
        flagsFs:SetPoint("RIGHT", card, "RIGHT", -10, 0)
        flagsFs:SetJustifyH("LEFT")
        card.flagsFs = flagsFs

        local desc = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        desc:SetPoint("TOPLEFT", flagsFs, "BOTTOMLEFT", 0, -4)
        desc:SetPoint("RIGHT", card, "RIGHT", -10, 0)
        desc:SetJustifyH("LEFT")
        desc:SetJustifyV("TOP")
        desc:SetWordWrap(true)
        desc:SetTextColor(0.90, 0.88, 0.82)
        card.desc = desc

        local function OnAbilityEnter(self)
            local ab = card.ability
            if ab then
                AbilitiesPanel.ShowSpellTooltip(self, ab)
            end
        end
        local function OnAbilityLeave()
            GameTooltip:Hide()
        end
        local function OnAbilityClick(self)
            local ab = card.ability
            if ab then
                AbilitiesPanel.HandleSpellClick(self, ab)
            end
        end

        card:SetScript("OnEnter", OnAbilityEnter)
        card:SetScript("OnLeave", OnAbilityLeave)
        card:SetScript("OnClick", OnAbilityClick)
        iconBtn:SetScript("OnEnter", OnAbilityEnter)
        iconBtn:SetScript("OnLeave", OnAbilityLeave)
        iconBtn:SetScript("OnClick", OnAbilityClick)

        cards[index] = card
        return card
    end

    local function FlattenAbilities(list, out, indent)
        for _, ab in ipairs(list) do
            local matches = (selectedRole == 7) or ns.Utils.HasAnyBit(ab.roleMask, selectedRole)
            if matches then
                table.insert(out, { ability = ab, indent = indent })
            end
            if ab.children and #ab.children > 0 then
                FlattenAbilities(ab.children, out, indent + 1)
            end
        end
    end

    function frame:SetData(boss, difficulty)
        currentBoss = boss
        currentDifficulty = tonumber(difficulty) or 1
        self:Refresh()
    end

    function frame:SetRoleFilter(mask)
        selectedRole = tonumber(mask) or 7
        roleGroup:SetRoleMask(selectedRole)
        self:Refresh()
    end

    function frame:Refresh()
        local loc = ns.L
        if roleGroup and roleGroup.UpdateLabels then
            roleGroup:UpdateLabels()
        end
        for i = 1, #cards do
            cards[i]:Hide()
        end

        if not currentBoss then
            emptyText:SetText((loc and loc:T("SELECT_BOSS_AB")) or "Select a boss from the roster to view encounter mechanics.")
            emptyText:Show()
            countText:SetText((loc and loc:T("MECH_ZERO")) or "0 Mechanics")
            scrollChild:SetHeight(10)
            return
        end

        local allAbilities = ns.Utils.GetBossAbilities(currentBoss, currentDifficulty)
        local visible = {}
        FlattenAbilities(allAbilities, visible, 0)

        if #allAbilities == 0 then
            emptyText:SetText((loc and loc:T("NO_AB_DETAILS")) or "Overview encounter details not available for this boss.")
            emptyText:Show()
            countText:SetText((loc and loc:T("MECH_ZERO")) or "0 Mechanics")
            scrollChild:SetHeight(10)
            return
        elseif #visible == 0 then
            emptyText:SetText((loc and loc:T("NO_AB_MATCH")) or "No boss abilities match the selected role filter.")
            emptyText:Show()
            countText:SetText((loc and loc:T("MECH_OF", 0, #allAbilities)) or string.format("0 of %d Mechanics", #allAbilities))
            scrollChild:SetHeight(10)
            return
        end

        emptyText:Hide()
        if selectedRole == 7 then
            if loc then
                countText:SetText(#visible == 1 and loc:T("MECH_COUNT_ONE", 1) or loc:T("MECH_COUNT", #visible))
            else
                countText:SetText(string.format("%d Mechanic%s", #visible, #visible == 1 and "" or "s"))
            end
        else
            countText:SetText((loc and loc:T("MECH_OF", #visible, #allAbilities)) or string.format("%d of %d Mechanics", #visible, #allAbilities))
        end

        local contentWidth = math.max(520, scrollChild:GetWidth())
        local y = 0

        for idx, pack in ipairs(visible) do
            local ab = pack.ability
            local indentPx = pack.indent * 16
            local card = AcquireCard(idx)
            card.ability = ab

            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", indentPx, -y)
            card:SetPoint("TOPRIGHT", scrollChild, "TOPRIGHT", 0, -y)

            card.iconTex:SetTexture(ab.icon or W.TEX.FALLBACK_ICON)
            card.title:SetText(ab.name or ((loc and loc:T("ABILITY_FALLBACK")) or "Ability"))
            card.roleStrip:SetRoleMask(ab.roleMask)

            local flagsLine = FormatFlagsText(ab.flags)
            if ab.phase then
                local phaseTxt = (loc and loc:T("PHASE_FMT", tostring(ab.phase))) or ("Phase " .. tostring(ab.phase))
                flagsLine = "|cffe0c470[" .. phaseTxt .. "]|r " .. flagsLine
            end

            card.desc:ClearAllPoints()
            if flagsLine ~= "" then
                card.flagsFs:SetText(flagsLine)
                card.flagsFs:Show()
                card.desc:SetPoint("TOPLEFT", card.flagsFs, "BOTTOMLEFT", 0, -4)
            else
                card.flagsFs:Hide()
                card.desc:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -4)
            end
            card.desc:SetPoint("RIGHT", card, "RIGHT", -10, 0)

            local descText = ab.description or ""
            card.desc:SetWidth(math.max(180, contentWidth - indentPx - 58))
            card.desc:SetText(descText)

            local descHeight = (descText ~= "" and card.desc:GetStringHeight()) or 0
            local headerHeight = (flagsLine ~= "" and 38) or 22
            local totalHeight = math.max(46, 12 + headerHeight + descHeight + 8)
            card:SetHeight(totalHeight)
            card:Show()

            y = y + totalHeight + 6
        end

        scrollChild:SetHeight(math.max(10, y))
        scroll:SetVerticalScroll(0)
    end

    scroll:HookScript("OnSizeChanged", function()
        if frame:IsVisible() and currentBoss then
            frame:Refresh()
        end
    end)

    return frame
end
