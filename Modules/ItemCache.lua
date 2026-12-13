local addonName, ns = ...
ns = ns or {}

local ItemCache = {}
ns.ItemCache = ItemCache

local QUERY_INTERVAL = 0.09 -- >= 0.08s throttle for 3.3.5a server item queries
local VERIFY_INTERVAL = 0.06
local VERIFY_TIMEOUT = 1.6
local MAX_RETRIES = 2
local MAX_ITEM_ID = 999999

local queue = {}
local queuedSet = {}
local pendingVerify = {}
local attempts = {}
local badIds = {}
local cachedNotified = {}

local queryTimer = 0
local verifyTimer = 0
local totalElapsed = 0

local activeTooltipOwner = nil
local activeTooltipItemID = nil
local activeTooltipAnchor = "ANCHOR_RIGHT"

-- Hidden scanning tooltip (3.3.5a safe: SetHyperlink("item:"..id) only)
local scanTooltip = nil
local function GetScanTooltip()
    if scanTooltip then
        return scanTooltip
    end
    if CreateFrame then
        scanTooltip = CreateFrame("GameTooltip", "RetailJournal335ScanTooltip", UIParent, "GameTooltipTemplate")
        scanTooltip:SetOwner(WorldFrame or UIParent, "ANCHOR_NONE")
        scanTooltip:Hide()
    end
    return scanTooltip
end

local function IsValidItemID(itemID)
    local id = tonumber(itemID)
    if not id or id <= 0 or id > MAX_ITEM_ID or math.floor(id) ~= id then
        return nil
    end
    return id
end

local function NormalizeIconPath(icon)
    if type(icon) ~= "string" or icon == "" then
        return nil
    end
    if string.find(icon, "[\\/]") then
        return icon
    end
    return "Interface\\Icons\\" .. icon
end

local function ReadMeta(itemID)
    local metaTable = ns.Data and ns.Data.ItemMeta
    if not metaTable then
        return nil
    end
    local raw = metaTable[itemID]
    if type(raw) ~= "table" then
        return nil
    end
    -- Support both keyed fields and compact array-tuple { name, quality, icon, ilvl, equipLoc, subClass, classMask, roleMask }
    if raw.name ~= nil or raw.quality ~= nil or raw.icon ~= nil or raw.equipLoc ~= nil then
        return {
            name = raw.name,
            quality = raw.quality,
            icon = NormalizeIconPath(raw.icon),
            ilvl = raw.ilvl,
            equipLoc = raw.equipLoc,
            subClass = raw.subClass,
            classMask = raw.classMask,
            roleMask = raw.roleMask,
        }
    end
    return {
        name = raw[1],
        quality = raw[2],
        icon = NormalizeIconPath(raw[3]),
        ilvl = raw[4],
        equipLoc = raw[5],
        subClass = raw[6],
        classMask = raw[7],
        roleMask = raw[8],
    }
end

function ItemCache:GetItemData(itemID)
    local id = IsValidItemID(itemID)
    if not id then
        return nil
    end

    local liveName, liveLink, liveQuality, liveIlvl, liveReqLevel, liveType, liveSubClass, _, liveEquipLoc, liveIcon
    if GetItemInfo then
        liveName, liveLink, liveQuality, liveIlvl, liveReqLevel, liveType, liveSubClass, _, liveEquipLoc, liveIcon = GetItemInfo(id)
    end

    local meta = ReadMeta(id)
    local fallbackIcon = nil
    if not liveIcon and GetItemIcon then
        fallbackIcon = GetItemIcon(id)
    end

    local name = liveName or (meta and meta.name) or (ns.L and ns.L:T("ITEM_FALLBACK", id)) or ("Item #" .. id)
    local quality = liveQuality
    if quality == nil then
        quality = (meta and meta.quality) or 1
    end
    local icon = liveIcon or fallbackIcon or (meta and meta.icon) or "Interface\\Icons\\INV_Misc_QuestionMark"
    local ilvl = liveIlvl or (meta and meta.ilvl) or 0
    local equipLoc = (liveEquipLoc and liveEquipLoc ~= "" and liveEquipLoc) or (meta and meta.equipLoc) or ""
    local canonicalSubClass = (meta and meta.subClass)
        or (ns.L and ns.L.CanonicalSubClass and ns.L:CanonicalSubClass(liveSubClass))
        or liveSubClass
        or ""
    local subClass = (ns.L and ns.L.SubClass and ns.L:SubClass(canonicalSubClass, liveSubClass))
        or ((liveSubClass and liveSubClass ~= "" and liveSubClass) or canonicalSubClass)
    local classMask = (meta and meta.classMask) or (ns.Schema and ns.Schema.CLASS_BIT and ns.Schema.CLASS_BIT.ALL) or 1023
    local roleMask = (meta and meta.roleMask) or (ns.Schema and ns.Schema.ROLE and ns.Schema.ROLE.ALL) or 7

    return {
        id = id,
        name = name,
        link = liveLink,
        quality = quality,
        icon = icon,
        ilvl = ilvl,
        reqLevel = liveReqLevel,
        itemType = liveType,
        equipLoc = equipLoc,
        subClass = subClass,
        canonicalSubClass = canonicalSubClass,
        classMask = classMask,
        roleMask = roleMask,
        cached = (liveName ~= nil),
    }
end

function ItemCache:IsCached(itemID)
    local id = IsValidItemID(itemID)
    if not id or not GetItemInfo then
        return false
    end
    return GetItemInfo(id) ~= nil
end

local function FormatRoleList(roleMask)
    local loc = ns.L
    if not roleMask or roleMask >= 7 then
        return loc and loc:T("ALL_ROLES") or "All Roles"
    end
    local roles = {}
    if ns.Utils.HasAnyBit(roleMask, 1) then table.insert(roles, loc and loc:T("ROLE_TANK") or "Tank") end
    if ns.Utils.HasAnyBit(roleMask, 2) then table.insert(roles, loc and loc:T("ROLE_HEALER") or "Healer") end
    if ns.Utils.HasAnyBit(roleMask, 4) then table.insert(roles, loc and loc:T("ROLE_DAMAGE") or "Damage") end
    if #roles == 0 then
        return loc and loc:T("ALL_ROLES") or "All Roles"
    end
    return table.concat(roles, ", ")
end

local function RenderTooltipForItem(ownerFrame, id, anchor)
    if not GameTooltip or not ownerFrame then
        return
    end
    GameTooltip:SetOwner(ownerFrame, anchor or "ANCHOR_RIGHT")

    if GetItemInfo and GetItemInfo(id) then
        local ok = pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. id .. ":0:0:0:0:0:0:0")
        if ok then
            GameTooltip:Show()
            if IsShiftKeyDown and IsShiftKeyDown() and GameTooltip_ShowCompareItem then
                GameTooltip_ShowCompareItem(GameTooltip)
            else
                if ShoppingTooltip1 then ShoppingTooltip1:Hide() end
                if ShoppingTooltip2 then ShoppingTooltip2:Hide() end
            end
            return
        end
    end

    local data = ItemCache:GetItemData(id)
    if data then
        local loc = ns.L
        local r, g, b = ns.Utils.GetQualityColor(data.quality)
        GameTooltip:SetText(data.name, r, g, b)
        if data.ilvl and data.ilvl > 0 then
            GameTooltip:AddLine(loc and loc:T("ITEM_LEVEL_FMT", data.ilvl) or string.format("Item Level %d", data.ilvl), 1, 0.82, 0)
        end
        local slotText = nil
        if data.equipLoc ~= "" then
            slotText = (loc and loc:EquipLoc(data.equipLoc)) or _G[data.equipLoc]
        end
        if slotText and data.subClass ~= "" and GameTooltip.AddDoubleLine then
            GameTooltip:AddDoubleLine(slotText, data.subClass, 1, 1, 1, 1, 1, 1)
        elseif slotText then
            GameTooltip:AddLine(slotText, 1, 1, 1)
        elseif data.subClass ~= "" then
            GameTooltip:AddLine(data.subClass, 1, 1, 1)
        end
        GameTooltip:AddLine(loc and loc:T("ROLES_LINE", FormatRoleList(data.roleMask)) or ("Roles: " .. FormatRoleList(data.roleMask)), 0.75, 0.85, 1)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(loc and loc:T("ITEM_LOADING") or "Loading full item details from server...", 0.7, 0.7, 0.7)
        GameTooltip:AddLine(loc and loc:T("ITEM_ID_FMT", id) or ("Item ID: " .. id), 0.5, 0.5, 0.5)
        GameTooltip:Show()
    end
end

function ItemCache:ShowTooltip(ownerFrame, itemID, anchor)
    local id = IsValidItemID(itemID)
    if not id or not ownerFrame then
        return
    end
    activeTooltipOwner = ownerFrame
    activeTooltipItemID = id
    activeTooltipAnchor = anchor or "ANCHOR_RIGHT"

    RenderTooltipForItem(ownerFrame, id, activeTooltipAnchor)

    if not self:IsCached(id) then
        self:WarmItem(id, true)
    end
end

function ItemCache:HideTooltip()
    activeTooltipOwner = nil
    activeTooltipItemID = nil
    if GameTooltip then
        GameTooltip:Hide()
    end
    if ShoppingTooltip1 then ShoppingTooltip1:Hide() end
    if ShoppingTooltip2 then ShoppingTooltip2:Hide() end
end

local workerFrame = nil

local function EnsureWorkerRunning()
    if workerFrame then
        workerFrame:Show()
    end
end

function ItemCache:WarmItem(itemID, highPriority)
    local id = IsValidItemID(itemID)
    if not id then
        return
    end
    if self:IsCached(id) or badIds[id] then
        return
    end
    if pendingVerify[id] then
        return
    end
    if queuedSet[id] then
        if highPriority then
            for i = 1, #queue do
                if queue[i] == id then
                    table.remove(queue, i)
                    table.insert(queue, 1, id)
                    break
                end
            end
        end
        return
    end

    queuedSet[id] = true
    if highPriority then
        table.insert(queue, 1, id)
    else
        table.insert(queue, id)
    end
    EnsureWorkerRunning()
end

function ItemCache:WarmList(itemIDList)
    if type(itemIDList) ~= "table" then
        return
    end
    for i = 1, #itemIDList do
        self:WarmItem(itemIDList[i], false)
    end
end

local function OnItemCached(id)
    pendingVerify[id] = nil
    queuedSet[id] = nil
    if not cachedNotified[id] then
        cachedNotified[id] = true
        if ns.Events then
            ns.Events:Fire("ITEM_CACHED", id)
        end
    end
    if GameTooltip and GameTooltip:IsShown() and activeTooltipItemID == id and activeTooltipOwner then
        if GameTooltip:GetOwner() == activeTooltipOwner then
            RenderTooltipForItem(activeTooltipOwner, id, activeTooltipAnchor)
        end
    end
end

local function ProcessPendingVerify()
    local hasPending = false
    for id, info in pairs(pendingVerify) do
        if GetItemInfo and GetItemInfo(id) then
            OnItemCached(id)
        elseif (totalElapsed - info.sentAt) >= VERIFY_TIMEOUT then
            pendingVerify[id] = nil
            local tries = (attempts[id] or 0) + 1
            attempts[id] = tries
            if tries < MAX_RETRIES then
                queuedSet[id] = true
                table.insert(queue, id)
            else
                badIds[id] = true
            end
        else
            hasPending = true
        end
    end
    return hasPending
end

local function ProcessNextQuery()
    while #queue > 0 do
        local id = table.remove(queue, 1)
        queuedSet[id] = nil
        if not badIds[id] then
            if GetItemInfo and GetItemInfo(id) then
                OnItemCached(id)
            else
                local tt = GetScanTooltip()
                if tt then
                    tt:SetOwner(WorldFrame or UIParent, "ANCHOR_NONE")
                    pcall(tt.SetHyperlink, tt, "item:" .. id)
                    tt:Hide()
                end
                -- Some local items populate immediately after SetHyperlink
                if GetItemInfo and GetItemInfo(id) then
                    OnItemCached(id)
                else
                    pendingVerify[id] = { sentAt = totalElapsed }
                end
                return true
            end
        end
    end
    return false
end

if CreateFrame then
    workerFrame = CreateFrame("Frame")
    workerFrame:Hide()
    workerFrame:SetScript("OnUpdate", function(self, elapsed)
        totalElapsed = totalElapsed + (elapsed or 0)
        queryTimer = queryTimer + (elapsed or 0)
        verifyTimer = verifyTimer + (elapsed or 0)

        local hasPending = false
        if verifyTimer >= VERIFY_INTERVAL then
            verifyTimer = 0
            hasPending = ProcessPendingVerify()
        else
            if next(pendingVerify) ~= nil then
                hasPending = true
            end
        end

        if queryTimer >= QUERY_INTERVAL and #queue > 0 then
            queryTimer = 0
            ProcessNextQuery()
            if next(pendingVerify) ~= nil then
                hasPending = true
            end
        end

        if #queue == 0 and not hasPending then
            self:Hide()
        end
    end)

    -- Refresh Shift-compare tooltips live when Shift key toggles while hovering an item
    local modFrame = CreateFrame("Frame")
    modFrame:RegisterEvent("MODIFIER_STATE_CHANGED")
    modFrame:SetScript("OnEvent", function(_, _, key)
        if (key == "LSHIFT" or key == "RSHIFT") and activeTooltipOwner and activeTooltipItemID then
            if GameTooltip and GameTooltip:IsShown() and GameTooltip:GetOwner() == activeTooltipOwner then
                RenderTooltipForItem(activeTooltipOwner, activeTooltipItemID, activeTooltipAnchor)
            end
        end
    end)

    if GameTooltip and GameTooltip.HookScript then
        GameTooltip:HookScript("OnHide", function()
            activeTooltipOwner = nil
            activeTooltipItemID = nil
            if ShoppingTooltip1 then ShoppingTooltip1:Hide() end
            if ShoppingTooltip2 then ShoppingTooltip2:Hide() end
        end)
    end
end
