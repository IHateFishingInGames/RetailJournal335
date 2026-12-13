#!/usr/bin/env node
/**
 * Runs the full RetailJournal335 .toc load order + test_335_harness.lua inside Fengari Lua VM
 */
'use strict';

const fs = require('fs');
const path = require('path');
const fengari = require('../tools/node_modules/fengari');
const lua = fengari.lua;
const lauxlib = fengari.lauxlib;
const lualib = fengari.lualib;

const ROOT = path.resolve(__dirname, '..');

const L = lauxlib.luaL_newstate();
lualib.luaL_openlibs(L);

// Provide comprehensive WoW 3.3.5a API & Frame Mock Environment
const wowMockLua = `
-- Lua 5.1 bit library shim using standard arithmetic
bit = bit or {}
function bit.band(a, b)
    local r, p = 0, 1
    a = math.floor(a or 0); b = math.floor(b or 0)
    while a > 0 and b > 0 do
        if (a % 2 == 1) and (b % 2 == 1) then r = r + p end
        a = math.floor(a / 2); b = math.floor(b / 2); p = p * 2
    end
    return r
end
function bit.bor(a, b)
    local r, p = 0, 1
    a = math.floor(a or 0); b = math.floor(b or 0)
    while a > 0 or b > 0 do
        if (a % 2 == 1) or (b % 2 == 1) then r = r + p end
        a = math.floor(a / 2); b = math.floor(b / 2); p = p * 2
    end
    return r
end

local _clock = 100.0
function GetTime() return _clock end
function InCombatLockdown() return false end
function IsModifiedClick() return false end
function IsShiftKeyDown() return false end
function IsControlKeyDown() return false end
function UnitLevel() return 80 end
local _mockLocale = "enUS"
function GetLocale() return _mockLocale end
function __MockSetLocale(loc) _mockLocale = loc or "enUS" end
function GetCursorPosition() return 500, 400 end
function geterrorhandler() return function(err) error(err) end end

local _playerClass = "WARRIOR"
local _talentPoints = { 0, 0, 71 }
function __MockSetPlayerSpec(cls, pts)
    _playerClass = cls
    _talentPoints = pts
end
function UnitClass() return _playerClass, _playerClass end
function GetActiveTalentGroup() return 1 end
function GetNumTalentTabs() return 3 end
function GetTalentTabInfo(i) return "Spec"..i, "Interface\\\\Icons\\\\INV_Misc_QuestionMark", _talentPoints[i] or 0 end

-- WorldMap & Instance Context Mocks
local _mapFile, _areaID, _dungeonLevel, _isFullscreen = "Azeroth", 0, 0, true
local _instName, _instDiff, _instMapID, _instType, _instPlayers = "", 1, 0, "party", 5
function __MockSetWorldMap(mapFile, rawAreaID, floorLvl, isFull)
    _mapFile = mapFile
    _areaID = rawAreaID
    _dungeonLevel = floorLvl or 0
    _isFullscreen = (isFull ~= false)
    if WORLDMAP_SETTINGS then
        WORLDMAP_SETTINGS.size = _isFullscreen and WORLDMAP_FULLMAP_SIZE or WORLDMAP_WINDOWED_SIZE
    end
end
function __MockSetInstanceContext(name, diff, mapId, instType, maxPlayers)
    _instName = name or ""
    _instDiff = diff or 1
    _instMapID = mapId or 0
    _instType = instType or "party"
    _instPlayers = maxPlayers or ((_instType == "raid") and 25 or 5)
end
function GetMapInfo() return _mapFile, 1002, 668 end
function GetCurrentMapAreaID() return _areaID end
function GetCurrentMapDungeonLevel() return _dungeonLevel end
function GetNumDungeonMapLevels()
    if _mapFile == "UtgardeKeep" then return 3
    elseif _mapFile == "CoTStratholme" then return 2
    elseif _mapFile == "TheNexus" then return 1
    end
    return 0
end
function SetDungeonMapLevel(lvl) _dungeonLevel = lvl end
function SetMapByID(id) _areaID = id + 1 end
function SetMapToCurrentZone() end
function DungeonUsesTerrainMap() return _mapFile == "CoTStratholme" end
function GetInstanceInfo()
    if _instName == "" then return "", "none", 0, "", 5, 0, false, 0 end
    return _instName, _instType, _instDiff, (_instDiff == 2 and "Heroic" or "Normal"), _instPlayers, 0, false, _instMapID
end
function GetRealZoneText() return _instName end
function GetDungeonDifficulty() return _instDiff end
function GetRaidDifficulty() return (_instType == "raid") and _instDiff or 1 end
function GetInstanceDifficulty() return _instDiff end
function GetNumSavedInstances() return 0 end
function RequestRaidInfo() end
function IsAddOnLoaded() return false end

-- Item & Spell Cache Mocks
local _serverItems = {}
local _cachedItems = {}
function __MockClearItemCache() _cachedItems = {} end
function __MockSeedServerItem(id, name, quality, ilvl, itemType, subClass, equipLoc, icon)
    _serverItems[id] = { name, quality, ilvl, itemType, subClass, equipLoc, icon }
    _cachedItems[id] = true
end
function GetItemInfo(idOrLink)
    local id = tonumber(idOrLink) or tonumber(tostring(idOrLink):match("item:(%d+)"))
    if not id or not _cachedItems[id] then return nil end
    local s = _serverItems[id]
    if not s then return nil end
    local link = "|cffa335ee|Hitem:" .. id .. ":0:0:0:0:0:0:0:80|h[" .. s[1] .. "]|h|r"
    return s[1], link, s[2], s[3], 80, s[4], s[5], 1, s[6], "Interface\\\\Icons\\\\" .. s[7], 0
end
function GetItemIcon(id)
    local s = _serverItems[id]
    if s then return "Interface\\\\Icons\\\\" .. s[7] end
    return nil
end
function GetSpellInfo(id)
    if id and id > 0 then return "Spell " .. id, "", "Interface\\\\Icons\\\\Spell_Shadow_ShadowBolt" end
    return nil
end
function GetSpellLink(id) return "|cff71d5ff|Hspell:" .. id .. "|h[Spell]|h|r" end

-- Bindings & Chat/UI Mocks
local _bindings = {}
function GetBindingAction(key) return _bindings[key] or "" end
function GetBindingKey(action)
    for k, v in pairs(_bindings) do
        if v == action then return k end
    end
    return nil
end
function SetBinding(key, action) _bindings[key] = action; return true end
function SaveBindings() end
function GetCurrentBindingSet() return 1 end
function DressUpItemLink() return true end
function ChatEdit_InsertLink() return true end
function HideUIPanel(f) if f and f.Hide then f:Hide() end end
function ShowUIPanel(f) if f and f.Show then f:Show() end end
function ToggleWorldMap() if WorldMapFrame:IsShown() then WorldMapFrame:Hide() else WorldMapFrame:Show() end end
function SetPortraitToTexture(tex, path)
    assert(tex, "SetPortraitToTexture nil tex")
    assert(type(path) == "string" and path ~= "", "SetPortraitToTexture invalid path")
    -- Enforce 3.3.5a <=64x64 rule for addon UI paths
    assert(not path:find("JournalBg") and not path:find("Textures\\\\Maps\\\\"), "3.3.5a SetPortraitToTexture >64x64 violation: " .. path)
    tex._portraitPath = path
    tex:SetTexture(path)
end

SlashCmdList = {}
UISpecialFrames = {}
WORLDMAP_POI_FRAMELEVEL = 100
WORLDMAP_FULLMAP_SIZE = 1.0
WORLDMAP_WINDOWED_SIZE = 0.573
WORLDMAP_SETTINGS = { size = 1.0 }
ITEM_QUALITY_COLORS = {
    [0] = { r = 0.62, g = 0.62, b = 0.62, hex = "ff9d9d9d" },
    [1] = { r = 1, g = 1, b = 1, hex = "ffffffff" },
    [2] = { r = 0.12, g = 1, b = 0, hex = "ff1eff00" },
    [3] = { r = 0, g = 0.44, b = 0.87, hex = "ff0070dd" },
    [4] = { r = 0.64, g = 0.21, b = 0.93, hex = "ffa335ee" },
    [5] = { r = 1, g = 0.5, b = 0, hex = "ffff8000" },
}
RAID_CLASS_COLORS = {
    WARRIOR = { r = 0.78, g = 0.61, b = 0.43 }, PALADIN = { r = 0.96, g = 0.55, b = 0.73 },
    HUNTER = { r = 0.67, g = 0.83, b = 0.45 }, ROGUE = { r = 1, g = 0.96, b = 0.41 },
    PRIEST = { r = 1, g = 1, b = 1 }, DEATHKNIGHT = { r = 0.77, g = 0.12, b = 0.23 },
    SHAMAN = { r = 0, g = 0.44, b = 0.87 }, MAGE = { r = 0.41, g = 0.80, b = 0.94 },
    WARLOCK = { r = 0.58, g = 0.51, b = 0.79 }, DRUID = { r = 1, g = 0.49, b = 0.04 },
}

-- Frame & Widget Engine
local _allFrames = {}
local _eventFrames = {}
local _secureHooks = {}

function hooksecurefunc(nameOrTbl, nameOrFn, maybeFn)
    if type(nameOrTbl) == "string" then
        _secureHooks[nameOrTbl] = _secureHooks[nameOrTbl] or {}
        table.insert(_secureHooks[nameOrTbl], nameOrFn)
    end
end

local function CreateWidgetBase(kind, name, parent)
    local obj = {
        _kind = kind, _name = name, _parent = parent,
        _shown = true, _width = 100, _height = 100,
        _scripts = {}, _events = {}, _children = {}, _points = {}, _level = 1, _alpha = 1, _scale = 1,
        _lines = {},
    }
    if name and name ~= "" then _G[name] = obj end
    function obj:SetParent(p) self._parent = p end
    function obj:GetParent() return self._parent end
    function obj:Show() self._shown = true; if self._scripts.OnShow then self._scripts.OnShow(self) end end
    function obj:Hide() self._shown = false; if self._scripts.OnHide then self._scripts.OnHide(self) end end
    function obj:IsShown() return self._shown end
    function obj:IsVisible() return self._shown end
    function obj:SetSize(w, h) self._width = w; self._height = h end
    function obj:SetWidth(w) self._width = w end
    function obj:SetHeight(h) self._height = h end
    function obj:GetWidth() return self._width end
    function obj:GetHeight() return self._height end
    function obj:GetCenter() return 500, 500 end
    function obj:GetEffectiveScale() return self._scale end
    function obj:SetScale(s) self._scale = s end
    function obj:SetAlpha(a) self._alpha = a end
    function obj:SetPoint(...) table.insert(self._points, { ... }) end
    function obj:GetPoint() return "CENTER", UIParent, "CENTER", 0, 0 end
    function obj:ClearAllPoints() self._points = {} end
    function obj:SetAllPoints(ref) if ref then self._width = ref._width; self._height = ref._height end end
    function obj:SetFrameStrata() end
    function obj:SetFrameLevel(l) self._level = l end
    function obj:GetFrameLevel() return self._level end
    function obj:SetToplevel() end
    function obj:SetMovable() end
    function obj:SetClampedToScreen() end
    function obj:EnableMouse() end
    function obj:EnableMouseWheel() end
    function obj:SetHighlightTexture() end
    function obj:SetNormalTexture() end
    function obj:SetPushedTexture() end
    function obj:SetDisabledTexture() end
    function obj:GetVerticalScrollRange() return 200 end
    function obj:GetName() return self._name end
    function obj:RegisterForClicks() end
    function obj:RegisterForDrag() end
    function obj:SetBackdrop() end
    function obj:SetBackdropColor() end
    function obj:SetBackdropBorderColor() end
    function obj:Enable() self._disabled = false end
    function obj:Disable() self._disabled = true end
    function obj:SetChecked(v) self._checked = v and true or false end
    function obj:GetChecked() return self._checked end
    function obj:SetText(t) self._text = tostring(t or ""); self._title = self._text end
    function obj:GetText() return self._text or "" end
    function obj:GetFontString() return self.label or CreateWidgetBase("FontString", nil, self) end
    function obj:SetFontObject() end
    function obj:SetAutoFocus() end
    function obj:SetMaxLetters() end
    function obj:SetTextColor() end
    function obj:SetJustifyH() end
    function obj:SetJustifyV() end
    function obj:SetWordWrap() end
    function obj:SetNonSpaceWrap() end
    function obj:GetStringWidth() return #(self._text or "") * 6 end
    function obj:GetStringHeight() return 14 end
    function obj:SetTexture(p)
        if type(p) == "string" and p:find("Interface\\\\WorldMap\\\\Ragefire") then return nil end
        if type(p) == "string" and p:find("Interface\\\\WorldMap\\\\HellfireRamparts") then return nil end
        self._texture = p
        return 1
    end
    function obj:GetTexture() return self._texture end
    function obj:SetTexCoord(...) self._texCoord = { ... } end
    function obj:SetVertexColor() end
    function obj:SetBlendMode() end
    function obj:SetDesaturated() end
    function obj:SetScrollChild(c) self._scrollChild = c end
    function obj:SetVerticalScroll() end
    function obj:GetVerticalScroll() return 0 end
    function obj:SetMinMaxValues() end
    function obj:SetValue() end
    function obj:GetValue() return 0 end
    function obj:SetOrientation() end
    function obj:ClearFocus() end
    function obj:SetFocus() end
    function obj:StartMoving() end
    function obj:StopMovingOrSizing() end
    function obj:LockHighlight() end
    function obj:UnlockHighlight() end
    function obj:ClearModel() end
    function obj:SetCreature() end
    function obj:SetCamera() end
    function obj:SetPosition() end
    function obj:SetFacing() end
    function obj:SetOwner(o) self._owner = o end
    function obj:GetOwner() return self._owner end
    function obj:IsOwned(o) return self._owner == o end
    function obj:ClearLines() self._lines = {} end
    function obj:AddLine(t) table.insert(self._lines, tostring(t or "")) end
    function obj:AddDoubleLine(l, r) table.insert(self._lines, tostring(l or "") .. " | " .. tostring(r or "")) end
    function obj:NumLines() return #self._lines + (self._title and 1 or 0) end
    function obj:SetHyperlink(link)
        local itemID = tonumber(tostring(link):match("^item:(%d+)"))
        if itemID then
            local s = _serverItems[itemID]
            if s then self:SetText(s[1]); self._lines = { "Item " .. itemID } end
        else
            self:SetText(tostring(link))
            self._lines = { tostring(link) }
        end
    end
    function obj:SetScript(ev, fn) self._scripts[ev] = fn end
    function obj:Click(btn)
        if self._scripts.OnClick then self._scripts.OnClick(self, btn or "LeftButton") end
    end
    function obj:HookScript(ev, fn)
        local prev = self._scripts[ev]
        self._scripts[ev] = function(...) if prev then prev(...) end; fn(...) end
    end
    function obj:GetScript(ev) return self._scripts[ev] end
    function obj:RegisterEvent(ev)
        self._events[ev] = true
        _eventFrames[ev] = _eventFrames[ev] or {}
        table.insert(_eventFrames[ev], self)
    end
    function obj:UnregisterEvent(ev) self._events[ev] = nil end
    function obj:CreateTexture(_, _, tmpl) local t = CreateWidgetBase("Texture", nil, self); return t end
    function obj:CreateFontString(_, _, tmpl) local fs = CreateWidgetBase("FontString", nil, self); return fs end
    if kind == "Button" then
        obj.label = obj:CreateFontString()
        obj.Text = obj.label
    end
    table.insert(_allFrames, obj)
    return obj
end

function CreateFrame(kind, name, parent, tmpl)
    local f = CreateWidgetBase(kind, name, parent)
    if name and tmpl and tmpl:find("UIPanelScrollFrame") then
        CreateWidgetBase("Frame", name .. "ScrollBar", f)
    end
    return f
end

UIParent = CreateFrame("Frame", "UIParent")
UIParent:SetSize(1280, 720)
WorldFrame = CreateFrame("Frame", "WorldFrame")
Minimap = CreateFrame("Frame", "Minimap")
Minimap:SetSize(140, 140)
GameTooltip = CreateFrame("GameTooltip", "GameTooltip", UIParent)
WorldMapFrame = CreateFrame("Frame", "WorldMapFrame", UIParent)
WorldMapFrame:SetSize(1024, 768); WorldMapFrame:Hide()
WorldMapDetailFrame = CreateFrame("Frame", "WorldMapDetailFrame", WorldMapFrame)
WorldMapDetailFrame:SetSize(1002, 668)
WorldMapButton = CreateFrame("Button", "WorldMapButton", WorldMapDetailFrame)
WorldMapButton:SetSize(1002, 668)
WorldMapFrameSizeDownButton = CreateFrame("Button", "WorldMapFrameSizeDownButton", WorldMapFrame)
WorldMapFrameSizeUpButton = CreateFrame("Button", "WorldMapFrameSizeUpButton", WorldMapFrame)
WorldMapFrameSizeUpButton:Hide()
WorldMapFrameCloseButton = CreateFrame("Button", "WorldMapFrameCloseButton", WorldMapFrame)
WorldMapTooltip = CreateFrame("GameTooltip", "WorldMapTooltip", WorldMapFrame)

function WorldMapFrame_Update()
    for _, fn in ipairs(_secureHooks["WorldMapFrame_Update"] or {}) do fn() end
end
function WorldMapFrame_ResetFrameLevels()
    for _, fn in ipairs(_secureHooks["WorldMapFrame_ResetFrameLevels"] or {}) do fn() end
end
function WorldMap_ToggleSizeUp()
    for _, fn in ipairs(_secureHooks["WorldMap_ToggleSizeUp"] or {}) do fn() end
end
function WorldMap_ToggleSizeDown()
    for _, fn in ipairs(_secureHooks["WorldMap_ToggleSizeDown"] or {}) do fn() end
end

function __MockFireWoWEvent(ev, ...)
    for _, f in ipairs(_eventFrames[ev] or {}) do
        if f._scripts.OnEvent then f._scripts.OnEvent(f, ev, ...) end
    end
end
function __MockTickItemCache(dt)
    _clock = _clock + (dt or 0.1)
    for _, f in ipairs(_allFrames) do
        if f:IsShown() and f._scripts.OnUpdate then
            f._scripts.OnUpdate(f, dt or 0.1)
        end
    end
end

_G.__RJ335_NS = {}
`;

function runLua(code, label) {
    const status = lauxlib.luaL_dostring(L, fengari.to_luastring(code));
    if (status !== lua.LUA_OK) {
        const err = fengari.to_jsstring(lua.lua_tostring(L, -1));
        console.error(`[ERROR in ${label}]:\n${err}`);
        process.exit(1);
    }
}

runLua(wowMockLua, 'wow_335_mock');

// Load every script from RetailJournal335.toc in exact order
const tocFiles = fs.readFileSync(path.join(ROOT, 'RetailJournal335.toc'), 'utf8')
    .split(/\r?\n/)
    .map(l => l.trim())
    .filter(l => l && !l.startsWith('#'));

console.log(`Loading ${tocFiles.length} addon files in .toc order inside Fengari 3.3.5a mock VM...`);
for (const rel of tocFiles) {
    const abs = path.join(ROOT, rel.replace(/\\/g, path.sep));
    let src = fs.readFileSync(abs, 'utf8');
    // Simulate Blizzard 3.3.0+ varargs (addonName, ns = ...)
    src = 'local addonName, ns = "RetailJournal335", _G.__RJ335_NS\n' + src.replace(/^local\s+addonName\s*,\s*ns\s*=\s*\.\.\./m, '');
    runLua(src, rel);
}
console.log('All addon files loaded cleanly!');

// Run end-to-end harness
const harness = fs.readFileSync(path.join(__dirname, 'test_335_harness.lua'), 'utf8');
runLua(harness, 'tests/test_335_harness.lua');
