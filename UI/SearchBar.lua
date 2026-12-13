local addonName, ns = ...
ns = ns or {}

local SearchBar = {}
ns.SearchBar = SearchBar

local MAX_VISIBLE_RESULTS = 10

local searchIndex = nil
local itemEntriesByID = {}

local function RebuildIndex()
    searchIndex = {}
    itemEntriesByID = {}

    if not ns.Data or not ns.Data.Instances then
        return
    end

    local loc = ns.L
    local toLower = (loc and loc.Utf8Lower) or string.lower
    local expNames = (ns.Schema and ns.Schema.EXPANSION_NAMES) or {}

    for _, inst in ipairs(ns.Data.Instances) do
        local expId = ns.Utils.NormalizeExpansion(inst)
        local expName = (loc and loc:ExpName(expId)) or expNames[expId] or ""
        local instTypeLabel = inst.isRaid and ((loc and loc:T("SEARCH_TAG_RAID")) or "Raid") or ((loc and loc:T("SEARCH_TAG_DUNGEON")) or "Dungeon")
        local instName = (loc and loc:InstName(inst)) or inst.name or ((loc and loc:T("UNKNOWN_INSTANCE")) or "Unknown Instance")
        local instSearchNames = (loc and loc.AllInstanceNames and table.concat(loc:AllInstanceNames(inst), " ")) or instName

        table.insert(searchIndex, {
            kind = "instance",
            isRaid = inst.isRaid and true or false,
            name = instName,
            lowerName = toLower(instSearchNames),
            lowerSub = toLower(expName .. " " .. ns.Utils.GetInstanceZoneLabel(inst) .. " " .. (inst.zoneName or "")),
            instanceID = inst.id,
            icon = ns.Widgets.TEX.PORTAL_DUNGEON,
            subtitle = (expName ~= "" and (expName .. " " .. instTypeLabel)) or instTypeLabel,
        })

        if inst.bosses then
            local diffs = ns.Utils.GetInstanceDifficulties(inst)
            for _, boss in ipairs(inst.bosses) do
                local bossName = (loc and loc:BossName(boss)) or boss.name or ((loc and loc:T("UNKNOWN_BOSS")) or "Unknown Boss")
                local bossSearchNames = (loc and loc.AllBossNames and table.concat(loc:AllBossNames(boss), " ")) or bossName
                table.insert(searchIndex, {
                    kind = "boss",
                    name = bossName,
                    lowerName = toLower(bossSearchNames),
                    lowerSub = toLower(instSearchNames),
                    instanceID = inst.id,
                    bossID = boss.id,
                    icon = ns.Utils.GetBossPortrait(boss),
                    subtitle = (loc and loc:T("SEARCH_SUB_BOSS", instName)) or ("Boss - " .. instName),
                })

                local bossItemSeen = {}
                for _, d in ipairs(diffs) do
                    local lootList = ns.Utils.GetBossLoot(boss, d)
                    for _, lootEntry in ipairs(lootList) do
                        local itemID = lootEntry.itemID
                        if not bossItemSeen[itemID] then
                            local data = ns.ItemCache and ns.ItemCache:GetItemData(itemID)
                            local itemName = (data and data.name) or (loc and loc:T("ITEM_FALLBACK", itemID)) or ("Item #" .. itemID)
                            local diffTag = (#diffs > 1 and (d > 1 or inst.isRaid)) and (" [" .. ns.Utils.GetDifficultyLabel(inst, d, true) .. "]") or ""
                            local entry = {
                                kind = "item",
                                itemID = itemID,
                                name = itemName,
                                lowerName = toLower(itemName),
                                lowerSub = toLower(bossSearchNames .. " " .. instSearchNames),
                                quality = (data and data.quality) or 1,
                                icon = (data and data.icon) or ns.Widgets.TEX.FALLBACK_ICON,
                                instanceID = inst.id,
                                bossID = boss.id,
                                difficulty = d,
                                subtitle = bossName .. " - " .. instName .. diffTag,
                            }
                            bossItemSeen[itemID] = entry
                            table.insert(searchIndex, entry)
                            itemEntriesByID[itemID] = itemEntriesByID[itemID] or {}
                            table.insert(itemEntriesByID[itemID], entry)
                        end
                    end
                end
            end
        end
    end
end

local function QueryMatches(entry, tokens)
    local score = 0
    for i = 1, #tokens do
        local tok = tokens[i]
        local posName = string.find(entry.lowerName, tok, 1, true)
        if posName then
            if posName == 1 then
                score = score + 100
            else
                score = score + 40
            end
        else
            local posSub = string.find(entry.lowerSub, tok, 1, true)
            if posSub then
                score = score + 10
            else
                return nil
            end
        end
    end
    if entry.kind == "instance" then
        score = score + 15
    elseif entry.kind == "boss" then
        score = score + 10
    else
        score = score + (entry.quality or 1)
    end
    return score
end

function SearchBar.Create(parent, controller)
    local W = ns.Widgets
    local container = CreateFrame("Frame", nil, parent)
    container:SetSize(248, 26)

    W.ApplyPanelBackdrop(container, 0.06, 0.05, 0.04, 0.95, 0.54, 0.44, 0.24)

    local searchIcon = container:CreateTexture(nil, "ARTWORK")
    searchIcon:SetTexture(W.TEX.SEARCH_ICON)
    searchIcon:SetSize(16, 16)
    searchIcon:SetPoint("LEFT", container, "LEFT", 7, 0)

    local editBox = CreateFrame("EditBox", nil, container)
    editBox:SetAutoFocus(false)
    editBox:SetMaxLetters(64)
    editBox:SetFontObject(GameFontHighlightSmall)
    editBox:SetPoint("LEFT", searchIcon, "RIGHT", 6, 0)
    editBox:SetPoint("RIGHT", container, "RIGHT", -22, 0)
    editBox:SetHeight(20)

    local placeholder = container:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    placeholder:SetPoint("LEFT", editBox, "LEFT", 2, 0)
    placeholder:SetText((ns.L and ns.L:T("SEARCH_PLACEHOLDER")) or "Search instances, bosses, loot...")

    local clearBtn = CreateFrame("Button", nil, container)
    clearBtn:SetSize(16, 16)
    clearBtn:SetPoint("RIGHT", container, "RIGHT", -5, 0)
    local clearFs = clearBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    clearFs:SetPoint("CENTER", 0, 0)
    clearFs:SetText("x")
    clearFs:SetTextColor(0.75, 0.65, 0.50)
    clearBtn:Hide()

    -- Popup Results Dropdown
    local popup = CreateFrame("Frame", nil, parent)
    popup:SetWidth(340)
    popup:SetPoint("TOPRIGHT", container, "BOTTOMRIGHT", 0, -4)
    popup:SetFrameStrata("DIALOG")
    popup:SetFrameLevel(90)
    W.ApplyPanelBackdrop(popup, 0.08, 0.07, 0.06, 0.98, 0.72, 0.58, 0.28)
    popup:Hide()

    local footerText = popup:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    footerText:SetPoint("BOTTOMLEFT", popup, "BOTTOMLEFT", 10, 7)
    footerText:SetPoint("BOTTOMRIGHT", popup, "BOTTOMRIGHT", -10, 7)
    footerText:SetJustifyH("CENTER")

    local resultRows = {}
    for i = 1, MAX_VISIBLE_RESULTS do
        local row = CreateFrame("Button", nil, popup)
        row:SetHeight(34)
        row:SetPoint("TOPLEFT", popup, "TOPLEFT", 6, -6 - (i - 1) * 35)
        row:SetPoint("TOPRIGHT", popup, "TOPRIGHT", -6, -6 - (i - 1) * 35)

        local bg = row:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetTexture(W.TEX.WHITE8X8)
        bg:SetVertexColor(0.14, 0.12, 0.10, 0.60)

        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetTexture(W.TEX.WHITE8X8)
        hl:SetVertexColor(0.95, 0.78, 0.32, 0.18)

        local icon = row:CreateTexture(nil, "ARTWORK")
        icon:SetSize(26, 26)
        icon:SetPoint("LEFT", row, "LEFT", 5, 0)
        icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        row.icon = icon

        local title = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 7, -1)
        title:SetPoint("RIGHT", row, "RIGHT", -60, 0)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        row.title = title

        local sub = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        sub:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 7, 1)
        sub:SetPoint("RIGHT", row, "RIGHT", -60, 0)
        sub:SetJustifyH("LEFT")
        sub:SetWordWrap(false)
        row.sub = sub

        local tag = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        tag:SetPoint("RIGHT", row, "RIGHT", -7, 0)
        tag:SetJustifyH("RIGHT")
        row.tag = tag

        row:SetScript("OnEnter", function(self)
            if self.entry and self.entry.kind == "item" and ns.ItemCache then
                ns.ItemCache:ShowTooltip(self, self.entry.itemID, "ANCHOR_LEFT")
            end
        end)

        row:SetScript("OnLeave", function(self)
            if self.entry and self.entry.kind == "item" and ns.ItemCache then
                ns.ItemCache:HideTooltip()
            end
        end)

        row:SetScript("OnClick", function(self)
            local entry = self.entry
            if not entry then
                return
            end
            popup:Hide()
            editBox:ClearFocus()
            if entry.kind == "item" and IsShiftKeyDown and IsShiftKeyDown() and ns.ItemCache then
                local data = ns.ItemCache:GetItemData(entry.itemID)
                if data and data.link and ChatEdit_InsertLink then
                    ChatEdit_InsertLink(data.link)
                    return
                end
            end
            if entry.kind == "instance" then
                ns.UI:OpenInstance(entry.instanceID, "bosses")
            elseif entry.kind == "boss" then
                ns.UI:OpenEncounter(entry.instanceID, entry.bossID, "loot")
            elseif entry.kind == "item" then
                if controller and controller.SetDifficulty then
                    controller:SetDifficulty(entry.difficulty, true)
                end
                ns.UI:OpenEncounter(entry.instanceID, entry.bossID, "loot", entry.itemID)
            end
        end)

        row:Hide()
        resultRows[i] = row
    end

    local function RunSearch()
        local query = ns.Utils.Trim(editBox:GetText() or "")
        if query == "" then
            placeholder:Show()
            clearBtn:Hide()
            popup:Hide()
            return
        end
        placeholder:Hide()
        clearBtn:Show()

        if ns.Utils.Utf8Len(query) < 2 then
            popup:Hide()
            return
        end

        if not searchIndex then
            RebuildIndex()
        end

        local tokens = {}
        for tok in string.gmatch(ns.Utils.Utf8Lower(query), "%S+") do
            table.insert(tokens, tok)
        end
        if #tokens == 0 then
            popup:Hide()
            return
        end

        local matches = {}
        for _, entry in ipairs(searchIndex) do
            local score = QueryMatches(entry, tokens)
            if score then
                table.insert(matches, { score = score, entry = entry })
            end
        end

        table.sort(matches, function(a, b)
            if a.score ~= b.score then
                return a.score > b.score
            end
            return a.entry.name < b.entry.name
        end)

        local total = #matches
        local shown = math.min(total, MAX_VISIBLE_RESULTS)

        local loc = ns.L
        if shown == 0 then
            for i = 1, MAX_VISIBLE_RESULTS do
                resultRows[i]:Hide()
            end
            footerText:SetText((loc and loc:T("SEARCH_NO_MATCH", query)) or ("No matches found for \"" .. query .. "\""))
            popup:SetHeight(36)
            popup:Show()
            return
        end

        local warmIds = {}
        for i = 1, MAX_VISIBLE_RESULTS do
            local row = resultRows[i]
            if i <= shown then
                local entry = matches[i].entry
                row.entry = entry
                row.icon:SetTexture(entry.icon or W.TEX.FALLBACK_ICON)

                if entry.kind == "item" then
                    local r, g, b = ns.Utils.GetQualityColor(entry.quality)
                    row.title:SetTextColor(r, g, b)
                    row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
                    row.tag:SetText((loc and loc:T("SEARCH_TAG_ITEM")) or "Item")
                    row.tag:SetTextColor(0.75, 0.72, 0.65)
                    table.insert(warmIds, entry.itemID)
                elseif entry.kind == "boss" then
                    row.title:SetTextColor(1.0, 0.86, 0.45)
                    row.icon:SetTexCoord(0.02, 0.98, 0.02, 0.98)
                    row.tag:SetText((loc and loc:T("SEARCH_TAG_BOSS")) or "Boss")
                    row.tag:SetTextColor(0.95, 0.55, 0.35)
                else
                    row.title:SetTextColor(0.95, 0.92, 0.85)
                    row.icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
                    row.tag:SetText(entry.isRaid and ((loc and loc:T("SEARCH_TAG_RAID")) or "Raid") or ((loc and loc:T("SEARCH_TAG_DUNGEON")) or "Dungeon"))
                    row.tag:SetTextColor(0.45, 0.82, 1.0)
                end
                row.title:SetText(entry.name)
                row.sub:SetText(entry.subtitle or "")
                row:Show()
            else
                row.entry = nil
                row:Hide()
            end
        end

        if #warmIds > 0 and ns.ItemCache then
            ns.ItemCache:WarmList(warmIds)
        end

        if total > shown then
            footerText:SetText((loc and loc:T("SEARCH_SHOWING", shown, total)) or string.format("Showing %d of %d matches", shown, total))
        else
            if loc then
                footerText:SetText(total == 1 and loc:T("SEARCH_ONE") or loc:T("SEARCH_MANY", total))
            else
                footerText:SetText(string.format("%d match%s", total, total == 1 and "" or "es"))
            end
        end

        popup:SetHeight(12 + shown * 35 + 22)
        popup:Show()
    end

    editBox:SetScript("OnTextChanged", RunSearch)

    editBox:SetScript("OnEscapePressed", function(self)
        if popup:IsShown() then
            popup:Hide()
        else
            self:SetText("")
        end
        self:ClearFocus()
    end)

    editBox:SetScript("OnEnterPressed", function(self)
        if popup:IsShown() and resultRows[1] and resultRows[1]:IsShown() then
            resultRows[1]:Click()
        else
            self:ClearFocus()
        end
    end)

    clearBtn:SetScript("OnClick", function()
        editBox:SetText("")
        editBox:ClearFocus()
        popup:Hide()
    end)

    parent:HookScript("OnHide", function()
        popup:Hide()
    end)

    if ns.Events then
        ns.Events:Register("ITEM_CACHED", function(itemID)
            local entries = itemEntriesByID[itemID]
            if not entries or not ns.ItemCache then
                return
            end
            local data = ns.ItemCache:GetItemData(itemID)
            if not data then
                return
            end
            for _, entry in ipairs(entries) do
                entry.name = data.name
                entry.lowerName = ns.Utils.Utf8Lower(data.name)
                entry.quality = data.quality
                entry.icon = data.icon
            end
            if popup:IsShown() then
                RunSearch()
            end
        end)
    end

    function container:ApplyLocalization()
        placeholder:SetText((ns.L and ns.L:T("SEARCH_PLACEHOLDER")) or "Search instances, bosses, loot...")
        searchIndex = nil
        if popup:IsShown() then
            RunSearch()
        end
    end

    if ns.Events then
        ns.Events:Register("LOCALE_CHANGED", function()
            container:ApplyLocalization()
        end)
    end

    function container:SetQuery(q)
        editBox:SetText(q or "")
        RunSearch()
    end

    function container:ClosePopup()
        popup:Hide()
    end

    return container
end
