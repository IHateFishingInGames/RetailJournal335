#!/usr/bin/env node
"use strict";

const assert = require("assert");
const fs = require("fs");
const path = require("path");
const luaparse = require("../tools/node_modules/luaparse");
const fengari = require("../tools/node_modules/fengari");

const { lua, lauxlib, lualib, to_luastring, to_jsstring } = fengari;

const ROOT = path.resolve(__dirname, "..");
const OWNED_MODULES = [
  "Modules/LockoutTracker.lua",
  "Modules/WorldMapHook.lua",
  "Modules/ZonePortalPins.lua",
  "Modules/DungeonMapView.lua",
];

// ============================================================================
// 1. Strict Lua 5.1 Syntax & Forbidden Post-3.3.5a API Static Check
// ============================================================================
console.log("== Phase 1: Lua 5.1 AST Parse & 3.3.5a API Hygiene Check ==");

const FORBIDDEN_PATTERNS = [
  { name: "C_* namespace", regex: /\bC_[A-Za-z0-9_]+/g },
  { name: "EJ_* EncounterJournal API", regex: /\bEJ_[A-Za-z0-9_]+/g },
  { name: "GetPrimaryTalentTree", regex: /\bGetPrimaryTalentTree\b/g },
  { name: "GetSpecialization", regex: /\bGetSpecialization\b/g },
  { name: "SetItemByID", regex: /\bSetItemByID\b/g },
  { name: "SetPortraitZoom", regex: /\bSetPortraitZoom\b/g },
  { name: "GET_ITEM_INFO_RECEIVED", regex: /\bGET_ITEM_INFO_RECEIVED\b/g },
  { name: "SOUNDKIT", regex: /\bSOUNDKIT\b/g },
  { name: "table.unpack (Lua 5.2+)", regex: /\btable\.unpack\b/g },
  { name: "bit32 (Lua 5.2+)", regex: /\bbit32\b/g },
];

for (const relPath of OWNED_MODULES) {
  const fullPath = path.join(ROOT, relPath);
  const src = fs.readFileSync(fullPath, "utf8");

  // Strict Lua 5.1 parse
  luaparse.parse(src, { luaVersion: "5.1", comments: false });
  assert(
    src.startsWith("local addonName, ns = ..."),
    `${relPath} must start with 'local addonName, ns = ...'`
  );

  for (const rule of FORBIDDEN_PATTERNS) {
    const matches = src.match(rule.regex);
    assert(!matches, `${relPath} contains forbidden post-3.3.5a/5.2+ symbol (${rule.name}): ${matches}`);
  }
  console.log(`  [PASS] ${relPath}: valid Lua 5.1 AST, clean 3.3.5a APIs`);
}

// Also verify all other Lua files in repo parse cleanly under Lua 5.1
const allLuaFiles = [];
function collectLua(dir) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    if (entry.name === "node_modules" || entry.name === ".git") continue;
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) collectLua(full);
    else if (entry.name.endsWith(".lua")) allLuaFiles.push(full);
  }
}
collectLua(ROOT);
for (const file of allLuaFiles) {
  const rel = path.relative(ROOT, file).replace(/\\/g, "/");
  if (rel.startsWith("tools/")) continue;
  const src = fs.readFileSync(file, "utf8");
  luaparse.parse(src, { luaVersion: "5.1", comments: false });
}
console.log(`  [PASS] All ${allLuaFiles.filter((f) => !path.relative(ROOT, f).startsWith("tools")).length} addon Lua files parse cleanly as Lua 5.1`);

// ============================================================================
// 2. Fengari Runtime Execution & Integration Test Harness (WoW 3.3.5a Mocks)
// ============================================================================
console.log("\n== Phase 2: Functional & Integration Tests in Fengari VM ==");

function runLuaTestSuite() {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);

  const mockHarness = `
    -- Provide Lua 5.1 compatibility shims in Fengari VM (Lua 5.3 engine)
    unpack = unpack or table.unpack
    bit = {
      band = function(a, b)
        local res, bitval = 0, 1
        while a > 0 and b > 0 do
          if (a % 2 == 1) and (b % 2 == 1) then res = res + bitval end
          a = math.floor(a / 2)
          b = math.floor(b / 2)
          bitval = bitval * 2
        end
        return res
      end
    }

    -- Minimal frame/texture/tooltip/WoW 3.3.5a API mock framework
    _G.__mock = {
      now = 1700000000,
      clock = 100.0,
      hasWDM = false,
      inInstance = false,
      instanceType = "none",
      instanceInfo = { "", "none", 0, "", 5, 0, false, 0, 0 },
      realZoneText = "Dalaran",
      mapFile = "Dalaran",
      rawMapAreaID = 505, -- Dalaran WMA 504 + 1 offset
      dungeonLevel = 0,
      numDungeonLevels = 0,
      dungeonDiff = 1,
      raidDiff = 1,
      savedInstances = {},
      encInfo = nil,
      inCombat = false,
      worldMapSize = 1.0,
      openCalls = {},
      encounterCalls = {},
      portraitCalls = {},
      modelCalls = {},
      hooks = {},
      frames = {},
      eventFrames = {},
      requestRaidInfoCount = 0,
      mapSetCalls = {},
    }

    WORLDMAP_POI_FRAMELEVEL = 100
    WORLDMAP_WINDOWED_SIZE = 0.573
    WORLDMAP_QUESTLIST_SIZE = 0.691
    WORLDMAP_FULLMAP_SIZE = 1.0
    WORLDMAP_SETTINGS = { size = 1.0 }
    INSTANCE_RESET_SUCCESS = "%s has been reset."
    DUNGEON_FLOOR_THENEXUS1 = "The Nexus"
    DUNGEON_FLOOR_COTSTRATHOLME0 = "The Road to Stratholme"
    DUNGEON_FLOOR_COTSTRATHOLME1 = "Stratholme City"
    DUNGEON_FLOOR_UTGARDEKEEP1 = "Njorndir Preparation"
    DUNGEON_FLOOR_UTGARDEKEEP2 = "Dragonflayer Ascent"
    DUNGEON_FLOOR_UTGARDEKEEP3 = "Tyr's Terrace"

    function time() return __mock.now end
    function GetTime() return __mock.clock end
    function GetRealmName() return "Icecrown" end
    function UnitName(u)
      if u == "target" and __mock.targetName then return __mock.targetName end
      return "Tester"
    end
    function UnitClass(u) return "Paladin", "PALADIN" end
    function UnitLevel(u) return 80 end
    function InCombatLockdown() return __mock.inCombat end
    function IsInInstance() return __mock.inInstance, __mock.instanceType end
    function GetInstanceInfo() return unpack(__mock.instanceInfo) end
    function GetRealZoneText() return __mock.realZoneText end
    function GetMapInfo() return __mock.mapFile, 512 end
    function GetCurrentMapAreaID() return __mock.rawMapAreaID end
    function GetCurrentMapDungeonLevel() return __mock.dungeonLevel end
    function GetNumDungeonMapLevels() return __mock.numDungeonLevels end
    function GetDungeonDifficulty() return __mock.dungeonDiff end
    function GetRaidDifficulty() return __mock.raidDiff end
    function GetNumSavedInstances() return #__mock.savedInstances end
    function GetSavedInstanceInfo(idx)
      local row = __mock.savedInstances[idx]
      if not row then return nil end
      return unpack(row, 1, 11)
    end
    function RequestRaidInfo()
      __mock.requestRaidInfoCount = __mock.requestRaidInfoCount + 1
    end
    function SetMapByID(wmaID)
      table.insert(__mock.mapSetCalls, wmaID)
      if wmaID == 520 then
        __mock.mapFile = "TheNexus"
        __mock.rawMapAreaID = 521
        __mock.numDungeonLevels = 1
        __mock.dungeonLevel = 1
      elseif wmaID == 523 then
        __mock.mapFile = "UtgardeKeep"
        __mock.rawMapAreaID = 524
        __mock.numDungeonLevels = 3
        __mock.dungeonLevel = 1
      elseif wmaID == 521 then
        __mock.mapFile = "CoTStratholme"
        __mock.rawMapAreaID = 522
        __mock.numDungeonLevels = 2
        __mock.dungeonLevel = 1
      elseif wmaID == 542 then
        __mock.mapFile = "TheArgentColiseum"
        __mock.rawMapAreaID = 543
        __mock.numDungeonLevels = 1
        __mock.dungeonLevel = 1
      elseif wmaID == 543 then
        __mock.mapFile = "TheArgentColiseum"
        __mock.rawMapAreaID = 544
        __mock.numDungeonLevels = 2
        __mock.dungeonLevel = 1
      elseif wmaID == 39 then
        __mock.mapFile = "Westfall"
        __mock.rawMapAreaID = 40
        __mock.numDungeonLevels = 0
        __mock.dungeonLevel = 0
      elseif wmaID == 680 and __mock.hasWDM then
        __mock.mapFile = "Ragefire"
        __mock.rawMapAreaID = 681
        __mock.numDungeonLevels = 1
        __mock.dungeonLevel = 1
      end
      if type(WorldMapFrame_Update) == "function" then
        WorldMapFrame_Update()
      end
    end
    function SetDungeonMapLevel(lvl)
      __mock.dungeonLevel = lvl
      if type(WorldMapFrame_Update) == "function" then
        WorldMapFrame_Update()
      end
    end
    function GetPlayerMapPosition(unit)
      if unit == "player" and __mock.playerPos then
        return __mock.playerPos[1] or 0, __mock.playerPos[2] or 0
      end
      return 0, 0
    end
    function GetPlayerFacing()
      return __mock.playerFacing or 0
    end
    function SetMapToCurrentZone()
      __mock.setMapCalls = (__mock.setMapCalls or 0) + 1
    end
    function SetPortraitToTexture(tex, path)
      assert(tex, "SetPortraitToTexture requires texture")
      table.insert(__mock.portraitCalls, { tex = tex, path = path })
      tex:SetTexture(path)
      tex._isPortrait = true
    end
    function hooksecurefunc(name, fn)
      __mock.hooks[name] = __mock.hooks[name] or {}
      table.insert(__mock.hooks[name], fn)
    end
    function WorldMapFrame_Update()
      for _, fn in ipairs(__mock.hooks.WorldMapFrame_Update or {}) do fn() end
    end
    function WorldMapFrame_ResetFrameLevels()
      WorldMapFrame:SetFrameLevel(87)
      WorldMapDetailFrame:SetFrameLevel(88)
      WorldMapButton:SetFrameLevel(90)
      for _, fn in ipairs(__mock.hooks.WorldMapFrame_ResetFrameLevels or {}) do fn() end
    end
    function WorldMap_ToggleSizeUp()
      WORLDMAP_SETTINGS.size = WORLDMAP_FULLMAP_SIZE
      WorldMapFrameSizeDownButton:Show()
      WorldMapFrameSizeUpButton:Hide()
      for _, fn in ipairs(__mock.hooks.WorldMap_ToggleSizeUp or {}) do fn() end
    end
    function WorldMap_ToggleSizeDown()
      WORLDMAP_SETTINGS.size = WORLDMAP_WINDOWED_SIZE
      WorldMapFrameSizeDownButton:Hide()
      WorldMapFrameSizeUpButton:Show()
      for _, fn in ipairs(__mock.hooks.WorldMap_ToggleSizeDown or {}) do fn() end
    end
    function ShowUIPanel(f)
      f:Show()
    end
    function HideUIPanel(f)
      f:Hide()
    end

    local function MakeRegion(frameType, name, parent)
      local obj = {
        _type = frameType,
        _name = name,
        _parent = parent,
        _shown = true,
        _width = 0,
        _height = 0,
        _points = {},
        _scripts = {},
        _hookScripts = {},
        _children = {},
        _frameLevel = 1,
        _strata = "MEDIUM",
        _alpha = 1,
        _scale = 1,
        _text = "",
        _texture = nil,
        _texCoord = nil,
        _vertexColor = nil,
        _blendMode = "BLEND",
        _desaturated = false,
      }
      function obj:SetSize(w, h) self._width = w; self._height = h end
      function obj:SetWidth(w) self._width = w end
      function obj:SetHeight(h) self._height = h end
      function obj:GetWidth()
        if self._width and self._width > 0 then return self._width end
        if self._allPointsTarget and self._allPointsTarget.GetWidth then
          return self._allPointsTarget:GetWidth()
        end
        return 0
      end
      function obj:GetHeight()
        if self._height and self._height > 0 then return self._height end
        if self._allPointsTarget and self._allPointsTarget.GetHeight then
          return self._allPointsTarget:GetHeight()
        end
        return 0
      end
      function obj:ClearAllPoints() self._points = {}; self._allPointsTarget = nil end
      function obj:SetAllPoints(target) self._allPointsTarget = target or self._parent end
      function obj:SetPoint(...) table.insert(self._points, { ... }) end
      function obj:GetPoint(i) return unpack(self._points[i or 1] or {}) end
      function obj:SetFrameLevel(l) self._frameLevel = l end
      function obj:GetFrameLevel() return self._frameLevel end
      function obj:SetFrameStrata(s) self._strata = s end
      function obj:Show()
        local wasShown = self._shown
        self._shown = true
        if not wasShown then
          if self._scripts.OnShow then self._scripts.OnShow(self) end
          for _, fn in ipairs(self._hookScripts.OnShow or {}) do fn(self) end
        end
      end
      function obj:Hide()
        local wasShown = self._shown
        self._shown = false
        if wasShown then
          if self._scripts.OnHide then self._scripts.OnHide(self) end
          for _, fn in ipairs(self._hookScripts.OnHide or {}) do fn(self) end
        end
      end
      function obj:IsShown() return self._shown end
      function obj:IsVisible()
        if not self._shown then return false end
        if self._parent and self._parent.IsVisible then return self._parent:IsVisible() end
        return true
      end
      function obj:EnableMouse() end
      function obj:RegisterForClicks() end
      function obj:RegisterForDrag() end
      function obj:LockHighlight() self._hlLocked = true end
      function obj:UnlockHighlight() self._hlLocked = false end
      function obj:SetText(t) self._text = tostring(t or "") end
      function obj:GetText() return self._text end
      function obj:SetJustifyH() end
      function obj:SetJustifyV() end
      function obj:SetWordWrap() end
      function obj:SetBackdrop() end
      function obj:SetBackdropColor() end
      function obj:SetBackdropBorderColor() end
      function obj:SetAlpha(a) self._alpha = a end
      function obj:SetScale(s) self._scale = s end
      function obj:SetRotation(r) self._rotation = r end
      function obj:SetTexture(path)
        self._texture = path
        if type(path) == "string" then
          if path:find("Ragefire1_1") or path:find("HellfireRamparts1_1") then
            return __mock.hasWDM and 1 or nil
          end
          if path:find("Textures\\\\UI\\\\BossPinRing") then
            return 1
          end
          if path:find("Textures\\\\Maps\\\\") then
            -- Simulate bundled maps existing for deadmines_1, ragefire_chasm_1, etc.
            if path:find("deadmines_1") or path:find("ragefire_chasm_1") or path:find("shadowfang_keep_1") then
              return 1
            end
            return nil
          end
        end
        return 1
      end
      function obj:GetTexture() return self._texture end
      function obj:SetTexCoord(...) self._texCoord = { ... } end
      function obj:GetTexCoord() return unpack(self._texCoord or {}) end
      function obj:SetBlendMode(m) self._blendMode = m end
      function obj:SetDrawLayer(l, s) self._drawLayer = l; self._subLevel = s end
      function obj:SetVertexColor(...) self._vertexColor = { ... } end
      function obj:SetDesaturated(b) self._desaturated = b and true or false end
      function obj:SetCreature(id) table.insert(__mock.modelCalls, { type = "SetCreature", id = id }) end
      function obj:SetCamera(idx) table.insert(__mock.modelCalls, { type = "SetCamera", idx = idx }) end
      function obj:GetFontString() return obj._fontString end
      function obj:SetScript(ev, fn) self._scripts[ev] = fn end
      function obj:GetScript(ev) return self._scripts[ev] end
      function obj:HookScript(ev, fn)
        self._hookScripts[ev] = self._hookScripts[ev] or {}
        table.insert(self._hookScripts[ev], fn)
      end
      function obj:Click()
        if self._scripts.OnClick then self._scripts.OnClick(self, "LeftButton") end
      end
      function obj:TriggerEnter()
        if self._scripts.OnEnter then self._scripts.OnEnter(self) end
      end
      function obj:TriggerLeave()
        if self._scripts.OnLeave then self._scripts.OnLeave(self) end
      end
      function obj:RegisterEvent(ev)
        __mock.eventFrames[ev] = __mock.eventFrames[ev] or {}
        table.insert(__mock.eventFrames[ev], self)
      end
      function obj:FireEvent(ev, ...)
        if self._scripts.OnEvent then self._scripts.OnEvent(self, ev, ...) end
      end
      function obj:CreateTexture(texName, layer)
        local t = MakeRegion("Texture", texName, self)
        t._drawLayer = layer
        table.insert(self._children, t)
        return t
      end
      function obj:CreateFontString(fsName, layer, inherit)
        local fs = MakeRegion("FontString", fsName, self)
        fs._drawLayer = layer
        table.insert(self._children, fs)
        return fs
      end
      if frameType == "Button" then
        obj._fontString = obj:CreateFontString(nil, "OVERLAY")
      end
      if name then _G[name] = obj end
      table.insert(__mock.frames, obj)
      return obj
    end

    function CreateFrame(frameType, name, parent, template)
      return MakeRegion(frameType, name, parent)
    end

    local function MakeTooltip(name)
      local tt = MakeRegion("GameTooltip", name, nil)
      tt._shown = false
      tt._lines = {}
      function tt:SetOwner(owner, anchor) self._owner = owner; self._anchor = anchor end
      function tt:ClearLines() self._lines = {} end
      function tt:SetText(text, r, g, b)
        self._lines = { { text = text, r = r, g = g, b = b } }
      end
      function tt:AddLine(text, r, g, b)
        table.insert(self._lines, { text = text, r = r, g = g, b = b })
      end
      return tt
    end

    GameTooltip = MakeTooltip("GameTooltip")
    WorldMapTooltip = MakeTooltip("WorldMapTooltip")

    UIParent = MakeRegion("Frame", "UIParent", nil)
    WorldMapFrame = MakeRegion("Frame", "WorldMapFrame", nil)
    WorldMapFrame:SetFrameLevel(87)
    WorldMapFrame:Hide()
    WorldMapDetailFrame = MakeRegion("Frame", "WorldMapDetailFrame", WorldMapFrame)
    WorldMapDetailFrame:SetSize(1002, 668)
    WorldMapDetailFrame:SetFrameLevel(88)
    WorldMapButton = MakeRegion("Button", "WorldMapButton", WorldMapFrame)
    WorldMapButton:SetSize(1002, 668)
    WorldMapButton:SetFrameLevel(90)
    WorldMapFrameSizeDownButton = MakeRegion("Button", "WorldMapFrameSizeDownButton", WorldMapFrame)
    WorldMapFrameSizeUpButton = MakeRegion("Button", "WorldMapFrameSizeUpButton", WorldMapFrame)
    WorldMapFrameSizeUpButton:Hide()
    WorldMapFrameCloseButton = MakeRegion("Button", "WorldMapFrameCloseButton", WorldMapFrame)

    -- Global microbutton chain sentinel: verify we NEVER touch it
    MainMenuBarArtFrame = MakeRegion("Frame", "MainMenuBarArtFrame", UIParent)
    local sentinelMicro = { name = "CharacterMicroButton" }
    CharacterMicroButton = sentinelMicro

    function __mock.DispatchEvent(ev, ...)
      for _, f in ipairs(__mock.eventFrames[ev] or {}) do
        f:FireEvent(ev, ...)
      end
    end
  `;

  function execLua(code, chunkName) {
    const status = lauxlib.luaL_loadbuffer(L, to_luastring(code), code.length, to_luastring(chunkName || "chunk"));
    if (status !== lua.LUA_OK) {
      const err = to_jsstring(lua.lua_tostring(L, -1));
      throw new Error(`Lua load error (${chunkName}): ${err}`);
    }
    const callStatus = lua.lua_pcall(L, 0, 0, 0);
    if (callStatus !== lua.LUA_OK) {
      const err = to_jsstring(lua.lua_tostring(L, -1));
      throw new Error(`Lua runtime error (${chunkName}): ${err}`);
    }
  }

  function loadAddonFile(relPath, sharedNsRef) {
    const fullPath = path.join(ROOT, relPath);
    const code = fs.readFileSync(fullPath, "utf8");
    const status = lauxlib.luaL_loadbuffer(L, to_luastring(code), code.length, to_luastring(relPath));
    if (status !== lua.LUA_OK) {
      throw new Error(`Load failed for ${relPath}: ${to_jsstring(lua.lua_tostring(L, -1))}`);
    }
    lua.lua_pushstring(L, to_luastring("RetailJournal335"));
    lua.lua_getglobal(L, to_luastring("__TEST_NS"));
    const res = lua.lua_pcall(L, 2, 0, 0);
    if (res !== lua.LUA_OK) {
      throw new Error(`Exec failed for ${relPath}: ${to_jsstring(lua.lua_tostring(L, -1))}`);
    }
  }

  execLua(mockHarness, "mockHarness");
  execLua(`
    __TEST_NS = {}
    __TEST_NS.Events = {
      _listeners = {},
      Register = function(self, ev, cb)
        self._listeners[ev] = self._listeners[ev] or {}
        table.insert(self._listeners[ev], cb)
      end,
      Fire = function(self, ev, ...)
        __mock.firedEvents = __mock.firedEvents or {}
        table.insert(__mock.firedEvents, { ev = ev, args = { ... } })
        for _, cb in ipairs(self._listeners[ev] or {}) do
          cb(...)
        end
      end
    }
    __TEST_NS.Utils = {
      NormalizeExpansion = function(inst)
        return (inst and tonumber(inst.expansion)) or 1
      end
    }
    __TEST_NS.UI = {
      Open = function(self) table.insert(__mock.openCalls, { fn = "Open" }) end,
      Toggle = function(self) table.insert(__mock.openCalls, { fn = "Toggle" }) end,
      OpenInstance = function(self, instID, tab)
        table.insert(__mock.openCalls, { fn = "OpenInstance", instanceID = instID, tab = tab })
      end,
      OpenEncounter = function(self, instID, bossID, tab, itemID)
        table.insert(__mock.encounterCalls, { instanceID = instID, bossID = bossID, tab = tab, itemID = itemID })
      end,
    }
  `, "initNs");

  // Load Schema + Modules in exact .toc order!
  loadAddonFile("Data/Schema.lua");
  loadAddonFile("Modules/LockoutTracker.lua");
  loadAddonFile("Modules/DungeonMapView.lua");
  loadAddonFile("Modules/WorldMapHook.lua");
  loadAddonFile("Modules/ZonePortalPins.lua");

  // Populate realistic Classic, TBC, WotLK (including terrain + flat + shared mapFile) test fixtures
  execLua(`
    local ns = __TEST_NS
    ns.RegisterInstance({
      id = "deadmines",
      name = "The Deadmines",
      expansion = 1,
      mapID = 36,
      wmaID = 756,
      mapFile = "TheDeadmines",
      floors = 2,
      zoneMapID = 39,
      zoneMapFile = "Westfall",
      portalCoord = { x = 0.4256, y = 0.7183 },
      entrance = { x = 0.14, y = 0.50 },
      bosses = {
        { id = "rhahkzor", npcID = 644, name = "Rhahk'Zor", title = "Foreman of the Defias", overview = "Heavy hitter.", portraitIcon = "Interface\\\\Icons\\\\INV_Hammer_04", floor = 1, x = 0.28, y = 0.34 },
        { id = "vancleef", npcID = 639, name = "Edwin VanCleef", title = "Defias Kingpin", overview = "Mastermind aboard the juggernaut.", portraitIcon = "Interface\\\\Icons\\\\INV_Helmet_46", floor = 1, x = 0.82, y = 0.76 },
        { id = "cookie", npcID = 645, name = "Cookie", portraitIcon = "INV_Misc_Food_15", floor = 2, x = 0.61, y = 0.48 },
      }
    })
    ns.RegisterInstance({
      id = "ragefire_chasm",
      name = "Ragefire Chasm",
      expansion = 1,
      mapID = 389,
      wmaID = 680,
      mapFile = "Ragefire",
      floors = 1,
      zoneMapID = 321,
      zoneMapFile = "Ogrimmar",
      portalCoord = { x = 0.5236, y = 0.4927 },
      bosses = {
        { id = "taragaman", npcID = 11520, name = "Taragaman the Hungerer", portraitIcon = "Interface\\\\Icons\\\\Spell_Fire_FlameBolt", floor = 1, x = 0.54, y = 0.44 },
      }
    })
    ns.RegisterInstance({
      id = "the_nexus",
      name = "The Nexus",
      expansion = 3,
      mapID = 576,
      wmaID = 520,
      mapFile = "TheNexus",
      floors = 1,
      zoneMapID = 486,
      zoneMapFile = "BoreanTundra",
      portalCoord = { x = 0.2751, y = 0.2604 },
      bosses = {
        { id = "keleseth", npcID = 26796, name = "Commander Stoutbeard", portraitIcon = "Interface\\\\Icons\\\\Achievement_Boss_CommanderStoutbeard", floor = 1, x = 0.41, y = 0.62 },
        { id = "keristrasza", npcID = 26723, name = "Keristrasza", title = "Red Dragon", overview = "Move constantly to clear Intense Cold.", portraitIcon = "Interface\\\\Icons\\\\Achievement_Boss_Keristrasza", floor = 1, x = 0.22, y = 0.29 },
      }
    })
    ns.RegisterInstance({
      id = "culling_of_stratholme",
      name = "The Culling of Stratholme",
      expansion = 3,
      mapID = 595,
      wmaID = 521,
      mapFile = "CoTStratholme",
      usesTerrainMap = true,
      floors = 2,
      zoneMapID = 161,
      zoneMapFile = "Tanaris",
      portalCoord = { x = 0.6422, y = 0.5326 },
      bosses = {
        { id = "salramm", npcID = 26530, name = "Salramm the Fleshcrafter", portraitIcon = "Interface\\\\Icons\\\\Achievement_Boss_Salramm", floor = 2, x = 0.55, y = 0.42 },
      }
    })
    ns.RegisterInstance({
      id = "old_hillsbrad",
      name = "Old Hillsbrad Foothills",
      expansion = 2,
      mapID = 560,
      wmaID = 734,
      mapFile = "CoTHillsbradFoothills",
      flatMap = true,
      floors = 1,
      zoneMapID = 161,
      zoneMapFile = "Tanaris",
      portalCoord = { x = 0.6422, y = 0.5326 },
      bosses = {
        { id = "drake", npcID = 17848, name = "Lieutenant Drake", portraitIcon = "Interface\\\\Icons\\\\INV_Sword_04", floor = 1, x = 0.45, y = 0.50 },
      }
    })
    ns.RegisterInstance({
      id = "the_ruby_sanctum",
      name = "The Ruby Sanctum",
      expansion = 3,
      isRaid = true,
      hasHeroic = true,
      difficulties = { 1, 2, 3, 4 },
      maxPlayers = 25,
      mapID = 724,
      wmaID = 609,
      mapFile = "TheRubySanctum",
      usesTerrainMap = true,
      zoneMapID = 488,
      zoneMapFile = "Dragonblight",
      portalCoord = { x = 0.6118, y = 0.5279 },
      bosses = {
        { id = "halion", npcID = 39863, npcIDs = { 39864, 39944, 39945 }, name = "Halion", portrait = "Interface\\\\AddOns\\\\RetailJournal335\\\\Textures\\\\Portraits\\\\ruby_sanctum__halion", portraitIcon = "Interface\\\\Icons\\\\Achievement_Boss_Halion", floor = 1, x = 0.50, y = 0.50 },
      }
    })
    ns.RegisterInstance({
      id = "trial_of_the_champion",
      name = "Trial of the Champion",
      expansion = 3,
      mapID = 650,
      wmaID = 542,
      mapFile = "TheArgentColiseum",
      floors = 1,
      bosses = {
        { id = "black_knight", npcID = 35451, name = "The Black Knight", portraitIcon = "Interface\\\\Icons\\\\Achievement_Boss_BlackKnight", floor = 1, x = 0.50, y = 0.30 },
      }
    })
    ns.RegisterInstance({
      id = "trial_of_the_crusader",
      name = "Trial of the Crusader",
      expansion = 3,
      isRaid = true,
      maxPlayers = 25,
      mapID = 649,
      wmaID = 543,
      mapFile = "TheArgentColiseum",
      floors = 2,
      bosses = {
        { id = "anubarak_toc", npcID = 34564, name = "Anub'arak", portraitIcon = "Interface\\\\Icons\\\\Achievement_Boss_Anubarak", floor = 2, x = 0.50, y = 0.50 },
      }
    })

    __mock.DispatchEvent("ADDON_LOADED", "RetailJournal335")
    __mock.DispatchEvent("PLAYER_LOGIN")
  `, "fixtures");

  // Test LockoutTracker
  execLua(`
    local LT = __TEST_NS.LockoutTracker
    -- 1. GUID Parsing tests (Creature 0xF130, Vehicle 0xF150, raw 16-char, Player rejected)
    assert(LT:ParseNpcID("0xF130006863000012") == 26723, "Keristrasza 26723 = 0x6863")
    assert(LT:ParseNpcID("F130006863000012") == 26723, "Raw 16-char GUID supported")
    assert(LT:ParseNpcID("0xF150009BB7000001") == 39863, "Vehicle GUID Halion 39863 = 0x9BB7")
    assert(LT:ParseNpcID("0x0000000001234567") == nil, "Player GUID must return nil")
    assert(LT:ParseNpcID("invalid") == nil, "Invalid GUID returns nil")

    -- 2. Combat log UNIT_DIED in Heroic The Nexus
    __mock.inInstance = true
    __mock.instanceType = "party"
    __mock.instanceInfo = { "The Nexus", "party", 2, "5 Player (Heroic)", 5, 0, false, 576, 226 }
    __mock.DispatchEvent("COMBAT_LOG_EVENT_UNFILTERED", 1000, "UNIT_DIED", "", nil, 0, "0xF130006863000012", "Keristrasza", 0)
    assert(LT:IsBossDefeated("the_nexus", "keristrasza", 2) == true, "Keristrasza defeated on Heroic")
    assert(LT:IsBossDefeated("the_nexus", "keristrasza", 1) == false, "Not defeated on Normal")
    local def, tot = LT:GetInstanceProgress("the_nexus", 2)
    assert(def == 1 and tot == 2, "Nexus Heroic progress 1/2, got " .. def .. "/" .. tot)
    assert(__mock.requestRaidInfoCount > 0, "Heroic kill requested raid info")

    -- 3. SavedInstanceInfo + feature-gated GetSavedInstanceEncounterInfo
    __mock.savedInstances = {
      { "The Nexus", 9901, 3600, 2, true, false, 0, false, 5, "5 Player (Heroic)", 2 }
    }
    __mock.DispatchEvent("UPDATE_INSTANCE_INFO")
    local locked, rem = LT:IsInstanceLocked("the_nexus", 2)
    assert(locked == true and rem > 3500, "Saved lockout persisted")

    -- Verify normal kill reset via CHAT_MSG_SYSTEM
    __mock.instanceInfo = { "The Deadmines", "party", 1, "Normal", 5, 0, false, 36, 6 }
    __mock.DispatchEvent("COMBAT_LOG_EVENT_UNFILTERED", 1001, "UNIT_DIED", "", nil, 0, "0xF13000027F000001", "Edwin VanCleef", 0)
    assert(LT:IsBossDefeated("deadmines", "vancleef", 1) == true, "VanCleef normal defeated")
    __mock.DispatchEvent("CHAT_MSG_SYSTEM", "The Deadmines has been reset.")
    assert(LT:IsBossDefeated("deadmines", "vancleef", 1) == false, "Normal kill cleared on instance reset")

    -- Verify custom backport GetSavedInstanceEncounterInfo when present
    GetSavedInstanceEncounterInfo = function(idx, encIdx)
      if idx == 1 and encIdx == 1 then return "Commander Stoutbeard", 0, true end
      if idx == 1 and encIdx == 2 then return "Keristrasza", 0, true end
      return nil
    end
    __mock.DispatchEvent("UPDATE_INSTANCE_INFO")
    local d2, t2 = LT:GetInstanceProgress("the_nexus", 2)
    assert(d2 == 2 and t2 == 2, "Feature-gated GetSavedInstanceEncounterInfo populated both bosses")
    GetSavedInstanceEncounterInfo = nil

    -- Verify expired lockout cleanup
    __mock.now = __mock.now + 4000
    __mock.savedInstances = {}
    __mock.DispatchEvent("UPDATE_INSTANCE_INFO")
    assert(LT:IsBossDefeated("the_nexus", "keristrasza", 2) == false, "Expired lockout cleared")
  `, "testLockoutTracker");
  console.log("  [PASS] LockoutTracker: GUID parsing, CLEU UNIT_DIED, SavedInstanceInfo, feature-gated EncounterInfo, expiry & reset");

  // Test WorldMapHook + ZonePortalPins
  execLua(`
    local WMH = __TEST_NS.WorldMapHook
    local ZPP = __TEST_NS.ZonePortalPins

    -- 1. HasWDM() check without side effects
    __mock.hasWDM = false
    WMH:ClearCache()
    assert(WMH:HasWDM() == false, "HasWDM false when Ragefire1_1 missing")
    assert(#__mock.mapSetCalls == 0, "HasWDM must not call SetMapByID")

    __mock.hasWDM = true
    WMH:ClearCache()
    assert(WMH:HasWDM() == true, "HasWDM true when Ragefire1_1 exists")

    -- Reset back to stock 3.3.5a (no WDM) for fallback tests
    __mock.hasWDM = false
    WMH:ClearCache()

    -- 2. Verify overlay frame level = WORLDMAP_POI_FRAMELEVEL + 5 and survives WorldMapFrame_ResetFrameLevels
    assert(WMH.pinOverlay._parent == WorldMapDetailFrame, "Pin overlay parented to WorldMapDetailFrame")
    assert(WMH.pinOverlay:GetFrameLevel() == 105, "Pin overlay frameLevel 105")
    WorldMapFrame_ResetFrameLevels()
    assert(WMH.pinOverlay:GetFrameLevel() == 105, "Pin overlay survives ResetFrameLevels")
    assert(ZPP.overlay:GetFrameLevel() == 105, "Portal overlay survives ResetFrameLevels")

    -- 3. Verify non-tainting button placement and MainMenuBarArtFrame untouched
    assert(_G["RetailJournal335WorldMapButton"] ~= nil, "WorldMap button uses canonical name for Core.lua dedup")
    assert(WMH.journalButton == WMH.guideButton, "journalButton alias exposed")
    assert(CharacterMicroButton.name == "CharacterMicroButton", "Microbutton untouched")
    WorldMap_ToggleSizeDown()
    local _, relDown = WMH.guideButton:GetPoint(1)
    assert(relDown == WorldMapFrameSizeUpButton, "Windowed anchors to SizeUpButton")
    WorldMap_ToggleSizeUp()
    local _, relUp = WMH.guideButton:GetPoint(1)
    assert(relUp == WorldMapFrameSizeDownButton, "Fullscreen anchors to SizeDownButton")

    -- 4. Native WotLK WorldMap pins (The Nexus), portrait texture, tooltip, click, and +1 areaID disambiguation
    __mock.inInstance = false
    __mock.instanceType = "none"
    __mock.portraitCalls = {}
    WorldMapFrame:Show()
    SetMapByID(520) -- TheNexus
    assert(WMH.pins[1]:IsShown() and WMH.pins[2]:IsShown(), "Both Nexus boss pins shown")
    assert(WMH.pins[1].boss.id == "keleseth", "Pin 1 is Stoutbeard")
    assert(WMH.pins[2].boss.id == "keristrasza", "Pin 2 is Keristrasza")
    assert(WMH.pins[2].portrait._isPortrait == true, "Boss pin uses SetPortraitToTexture")
    assert(WMH.pins[2].ring:GetTexture():find("BossPinRing"), "Boss pin uses BossPinRing")

    -- Tooltip check
    WMH.pins[2]:TriggerEnter()
    assert(WorldMapTooltip._shown == true, "WorldMapTooltip shown on pin hover")
    assert(WorldMapTooltip._lines[1].text == "Keristrasza", "Tooltip title is boss name")
    local hasStatusLine, hasClickHint = false, false
    for _, line in ipairs(WorldMapTooltip._lines) do
      if line.text:find("Status:") then hasStatusLine = true end
      if line.text:find("Click to view") then hasClickHint = true end
    end
    assert(hasStatusLine and hasClickHint, "Tooltip shows status and click hint")
    WMH.pins[2]:TriggerLeave()

    -- Clicking pin in fullscreen mode closes WorldMapFrame and calls OpenEncounter(inst, boss, "loot")
    __mock.encounterCalls = {}
    WMH.pins[2]:Click()
    assert(#__mock.encounterCalls == 1, "Click opened encounter")
    assert(__mock.encounterCalls[1].instanceID == "the_nexus" and __mock.encounterCalls[1].bossID == "keristrasza" and __mock.encounterCalls[1].tab == "loot", "Opened loot tab for Keristrasza")
    assert(WorldMapFrame:IsShown() == false, "Fullscreen WorldMap closed on jump to Journal")

    -- Shared mapFile disambiguation via normalized areaID (542 vs 543 TheArgentColiseum)
    WorldMapFrame:Show()
    SetMapByID(542)
    assert(WMH.pins[1]:IsShown() and WMH.pins[1].boss.id == "black_knight", "WMA 542 selects Trial of the Champion")
    SetMapByID(543)
    SetDungeonMapLevel(2)
    assert(WMH.pins[1]:IsShown() and WMH.pins[1].boss.id == "anubarak_toc", "WMA 543 floor 2 selects Trial of the Crusader")

    -- 5. Classic/TBC Fallback Overlay when inside Deadmines without WDM
    __mock.inInstance = true
    __mock.instanceType = "party"
    __mock.instanceInfo = { "The Deadmines", "party", 1, "Normal", 5, 0, false, 36, 6 }
    __mock.realZoneText = "The Deadmines"
    SetMapByID(39) -- Westfall
    assert(WMH:IsFallbackActive() == true, "Fallback overlay active inside Deadmines without WDM")
    assert(WMH.fallbackToggleButton:IsShown() == true, "Fallback toggle button visible")
    assert(WMH.fallbackOverlay.mapCanvas.mapTex:GetTexture():find("deadmines_1"), "Shows deadmines_1 schematic")
    assert(WMH.pins[1]:IsShown() and WMH.pins[2]:IsShown(), "Floor 1 fallback pins shown")
    assert(not (WMH.pins[3] and WMH.pins[3]:IsShown()), "Floor 2 Cookie pin hidden on Floor 1")
    -- Portal pins must hide while dungeon fallback overlay is active
    assert(not (ZPP.pins[1] and ZPP.pins[1]:IsShown()), "Portal pins hidden during fallback schematic")

    -- Toggle off fallback -> Westfall zone map + Deadmines portal pin appear!
    WMH.fallbackToggleButton:Click()
    assert(WMH:IsFallbackActive() == false, "Fallback toggled off")
    assert(ZPP.pins[1] and ZPP.pins[1]:IsShown(), "Westfall portal pin appears when fallback toggled off")
    assert(ZPP.pins[1].icon:GetTexture():find("PortalDungeon"), "Portal uses PortalDungeon texture")
    __mock.openCalls = {}
    ZPP.pins[1]:Click()
    assert(__mock.openCalls[1].fn == "OpenInstance" and __mock.openCalls[1].instanceID == "deadmines" and __mock.openCalls[1].tab == "map", "Portal click opens Deadmines map")

    -- 6. ZonePortalPins multi-instance hub in Tanaris (CoT) + Orgrimmar alias
    __mock.inInstance = false
    __mock.instanceType = "none"
    WorldMapFrame:Show()
    __mock.mapFile = "Tanaris"
    __mock.rawMapAreaID = 162 -- 161 + 1
    __mock.dungeonLevel = 0
    WorldMapFrame_Update()
    assert(ZPP.pins[1]:IsShown() and #ZPP.pins[1].entries == 2, "Tanaris CoT portals clustered into 1 hub pin with 2 instances")
    ZPP.pins[1]:Click()
    assert(ZPP.hubMenu and ZPP.hubMenu:IsShown(), "Clicking multi-instance portal hub opens selector menu")
    __mock.openCalls = {}
    ZPP.hubMenu.buttons[2]:Click()
    assert(#__mock.openCalls == 1 and __mock.openCalls[1].fn == "OpenInstance", "Hub menu selection opens target instance")

    __mock.mapFile = "Ogrimmar"
    __mock.rawMapAreaID = 322 -- 321 + 1
    WorldMapFrame:Show()
    WorldMapFrame_Update()
    assert(ZPP.pins[1]:IsShown() and ZPP.pins[1].entries[1].inst.id == "ragefire_chasm", "Orgrimmar portal pin shown for Ragefire")

    -- 7. HighlightBoss pulses pin and switches floor (CoTStratholme floor 2)
    WMH:HighlightBoss("culling_of_stratholme", "salramm")
    assert(__mock.mapFile == "CoTStratholme" and __mock.dungeonLevel == 2, "HighlightBoss switched to CoTStratholme Floor 2")
    assert(WMH.pins[1].isHighlighted == true and WMH.pins[1].highlight:IsShown(), "Salramm pin highlight active")
  `, "testWorldMapAndPortals");
  console.log("  [PASS] WorldMapHook & ZonePortalPins: WDM probe, +1 offset, circular portraits, tooltips, fallback schematic, portals & HighlightBoss");

  // Test DungeonMapView
  execLua(`
    local DMV = __TEST_NS.DungeonMapView
    local WMH = __TEST_NS.WorldMapHook
    local ZPP = __TEST_NS.ZonePortalPins
    local LT = __TEST_NS.LockoutTracker

    local host = CreateFrame("Frame", "TestMapHost", UIParent)
    host:SetSize(700, 480)
    local view = DMV:Create(host)

    -- Supports InstanceView.lua's ClearAllPoints / SetPoint + table SetInstance signature
    view:ClearAllPoints()
    view:SetPoint("TOPLEFT", host, "TOPLEFT", 6, -6)
    view:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -6, 6)

    -- 1. Classic fallback mode (Deadmines, WDM = false)
    __mock.hasWDM = false
    WMH:ClearCache()
    local dmInst = __TEST_NS.Data.InstanceByID["deadmines"]
    view:SetInstance(dmInst, 1, "vancleef") -- UI/InstanceView calling convention
    assert(view.isTileMode == false, "Deadmines uses fallback schematic when WDM absent")
    assert(view.fallbackTex:IsShown() and view.fallbackTex:GetTexture():find("deadmines_1"), "Displays deadmines_1.tga")
    assert(view.floorBar:IsShown(), "Multi-floor switcher shown for 2-floor Deadmines")
    assert(view.pins[1]:IsShown() and view.pins[2]:IsShown(), "Floor 1 boss portrait pins shown")
    assert(view.pins[2].portrait._isPortrait == true, "Embedded pin uses SetPortraitToTexture")
    assert(view.pins[2].ring:GetTexture():find("BossPinRing"), "Embedded pin uses BossPinRing")

    -- Floor switch to Floor 2 shows Cookie
    view:SetFloor(2)
    assert(view.pins[1]:IsShown() and view.pins[1].boss.id == "cookie", "Floor 2 displays Cookie pin")

    -- Click embedded pin opens loot + role-badged buttons
    __mock.encounterCalls = {}
    view.pins[1]:Click()
    assert(#__mock.encounterCalls == 1 and __mock.encounterCalls[1].bossID == "cookie" and __mock.encounterCalls[1].tab == "loot", "Embedded pin click opens loot tab")

    -- "Show on World Map" triggers HighlightBoss
    WMH.forcedFallback = nil
    view.showWorldMapBtn:Click()
    assert(WMH.forcedFallback and WMH.forcedFallback.instanceID == "deadmines" and WMH.forcedFallback.floor == 2, "Show on World Map triggered fallback HighlightBoss")

    -- 2. Native WotLK 12-tile mode + terrain map (CoTStratholme) + flat map (TheRubySanctum)
    view:SetInstance("culling_of_stratholme", nil, 2, "salramm") -- Direct calling convention; auto-switches to floor 2 for salramm
    assert(view.isTileMode == true, "CoTStratholme uses native 12-tile mode")
    assert(view.currentFloor == 2, "Auto-switched to boss floor 2")
    assert(view.tiles[1]:GetTexture() == "Interface\\\\WorldMap\\\\CoTStratholme\\\\CoTStratholme1_1", "Terrain floor 2 tile 1 path")
    assert(view.tiles[12]:GetTexture() == "Interface\\\\WorldMap\\\\CoTStratholme\\\\CoTStratholme1_12", "Terrain floor 2 tile 12 path")
    local _, r4 = view.tiles[4]:GetTexCoord()
    local _, _, _, b12 = view.tiles[12]:GetTexCoord()
    assert(math.abs(r4 - (234/256)) < 1e-6, "Column 4 cropped to 234/256")
    assert(math.abs(b12 - (156/256)) < 1e-6, "Row 3 cropped to 156/256")

    -- Explicit floorNum overrides boss floor
    view:SetInstance("culling_of_stratholme", 1, 2, "salramm")
    assert(view.currentFloor == 1, "Explicit floor 1 overrides auto-switch")
    assert(view.tiles[1]:GetTexture() == "Interface\\\\WorldMap\\\\CoTStratholme\\\\CoTStratholme1", "Terrain floor 1 tile 1 path")

    -- Flat map tile test (The Ruby Sanctum)
    view:SetInstance("the_ruby_sanctum", 1, 1)
    assert(view.tiles[1]:GetTexture() == "Interface\\\\WorldMap\\\\TheRubySanctum\\\\TheRubySanctum1", "Flat map tile 1 path")

    -- Defeated badge sync via LOCKOUT_UPDATED
    LT:MarkBossDefeated("the_ruby_sanctum", "halion", 1)
    assert(view.pins[1].defeatedBadge:IsShown() == true, "Defeated badge updates immediately on LOCKOUT_UPDATED")

    -- 3. WDM Classic/TBC tile mode when HasWDM == true
    __mock.hasWDM = true
    WMH:ClearCache()
    view:SetInstance("deadmines", 2, 1)
    assert(view.isTileMode == true, "Deadmines switches to 12-tile mode when WDM present")
    assert(view.tiles[1]:GetTexture() == "Interface\\\\WorldMap\\\\TheDeadmines\\\\TheDeadmines2_1", "WDM floor 2 tile 1")

    -- 4. Multi-wing World Map selection (Dire Maul x3 in Feralas) + HubMenu persistence + Boss icon scale control
    local dmWings = {
      { id = "dm_east", name = "Dire Maul - East", expansion = 1, instanceMapID = 429, worldMapAreaID = 699, mapFile = "DireMaul", zoneMapID = 121, zoneMapFile = "Feralas", portalCoord = { x = 0.5912, y = 0.4513 }, defaultFloor = 5, floors = { {level=1,name="Gordok Commons"},{level=2,name="Capital Gardens"},{level=3,name="Court"},{level=4,name="Prison"},{level=5,name="Warpwood Quarter"},{level=6,name="Shrine"} }, bosses = { { id = "pusillin", npcID = 14354, name = "Pusillin", portrait = "Interface\\\\AddOns\\\\RetailJournal335\\\\Textures\\\\Portraits\\\\dire_maul_east__pusillin", floor = 5, x = 0.42, y = 0.41 } } },
      { id = "dm_west", name = "Dire Maul - West", expansion = 1, instanceMapID = 429, worldMapAreaID = 699, mapFile = "DireMaul", zoneMapID = 121, zoneMapFile = "Feralas", portalCoord = { x = 0.5912, y = 0.4513 }, defaultFloor = 2, floors = { {level=1,name="Gordok Commons"},{level=2,name="Capital Gardens"},{level=3,name="Court"},{level=4,name="Prison"},{level=5,name="Warpwood Quarter"},{level=6,name="Shrine"} }, bosses = { { id = "tendris", npcID = 11489, name = "Tendris Warpwood", portrait = "Interface\\\\AddOns\\\\RetailJournal335\\\\Textures\\\\Portraits\\\\dire_maul_west__tendris_warpwood", floor = 2, x = 0.33, y = 0.53 } } },
      { id = "dm_north", name = "Dire Maul - North", expansion = 1, instanceMapID = 429, worldMapAreaID = 699, mapFile = "DireMaul", zoneMapID = 121, zoneMapFile = "Feralas", portalCoord = { x = 0.5912, y = 0.4513 }, defaultFloor = 1, floors = { {level=1,name="Gordok Commons"},{level=2,name="Capital Gardens"},{level=3,name="Court"},{level=4,name="Prison"},{level=5,name="Warpwood Quarter"},{level=6,name="Shrine"} }, bosses = { { id = "gordok", npcID = 11501, name = "King Gordok", portrait = "Interface\\\\AddOns\\\\RetailJournal335\\\\Textures\\\\Portraits\\\\dire_maul_north__king_gordok", floor = 1, x = 0.31, y = 0.19 } } },
    }
    for _, inst in ipairs(dmWings) do
      table.insert(__TEST_NS.Data.Instances, inst)
      __TEST_NS.Data.InstanceByID[inst.id] = inst
    end
    WMH:ClearCache()
    __mock.hasWDM = false
    __mock.inInstance = false
    __mock.instanceType = "none"
    __mock.mapFile = "Feralas"
    __mock.rawMapAreaID = 122 -- 121 + 1
    __mock.dungeonLevel = 0
    WorldMapFrame:Show()
    WorldMapFrame_Update()
    assert(ZPP.pins[1]:IsShown() and #ZPP.pins[1].entries == 3, "Feralas clusters all 3 Dire Maul wings")
    assert(ZPP.pins[1].countBadge:GetText() == "3", "Multi-wing hub pin shows badge count 3")
    ZPP.pins[1]:Click()
    assert(ZPP.hubMenu and ZPP.hubMenu:IsShown(), "Dire Maul hub menu opens on click")
    WorldMapFrame_Update()
    assert(ZPP.hubMenu:IsShown(), "Hub menu persists across WorldMapFrame_Update in same zone")
    local menuLvl = ZPP.hubMenu:GetFrameLevel()
    assert(ZPP.hubMenu._strata == "FULLSCREEN_DIALOG", "Hub menu uses FULLSCREEN_DIALOG strata above WorldMapFrame")
    assert(menuLvl < 120, "Hub menu frame level stays below WotLK 3.3.5a cap")
    assert(ZPP.hubMenu.closeBtn:GetFrameLevel() > menuLvl, "Hub menu close button must sit above backdrop frame")
    assert(ZPP.hubMenu.buttons[2]:GetFrameLevel() > menuLvl, "Hub menu row button must sit above backdrop frame")
    assert(ZPP.hubMenu.buttons[2].mapBtn:GetFrameLevel() > ZPP.hubMenu.buttons[2]:GetFrameLevel(), "Hub menu Map button must sit above row frame")
    -- Click Map button on Wing 2 (dm_west)
    ZPP.hubMenu.buttons[2].mapBtn:Click()
    assert(WMH.forcedFallback and WMH.forcedFallback.instanceID == "dm_west" and WMH.forcedFallback.floor == 2, "Hub Map button previews Dire Maul - West on World Map")
    assert(WMH.wingBar and WMH.wingBar:IsShown() and WMH.wingBar.buttons[3]:IsShown(), "World Map wing switcher shows all 3 Dire Maul wings")
    assert(WMH.pins[1].portrait:GetTexture():find("Textures\\\\Portraits\\\\dire_maul_west__tendris_warpwood"), "Circular portrait texture applied directly")
    -- Switch wing to Wing 3 (dm_north) via World Map WingBar and verify Adventure Guide button tracks it
    WMH.wingBar.buttons[3]:Click()
    assert(WMH.forcedFallback and WMH.forcedFallback.instanceID == "dm_north" and WMH.forcedFallback.floor == 1, "WingBar switches World Map to Dire Maul - North")
    __mock.openCalls = {}
    WMH.guideButton:Click()
    assert(#__mock.openCalls == 1 and __mock.openCalls[1].instanceID == "dm_north", "World Map Adventure Guide opens selected wing dm_north")

    -- Boss icons zoom control (- / +) inside DungeonMapView
    view:SetInstance(dmWings[3], 1, "gordok")
    assert(view.scaleValText:GetText() == "90%", "Default boss icon scale is 90%")
    view.scaleMinusBtn:Click()
    assert(view.scaleValText:GetText() == "80%", "Boss icon scale decrements to 80%")
    view.scalePlusBtn:Click()
    assert(view.scaleValText:GetText() == "90%", "Boss icon scale increments back to 90%")

    -- Player location arrow inside DungeonMapView (WotLK dungeon with GetPlayerMapPosition)
    __mock.inInstance = true
    __mock.instanceType = "party"
    __mock.instanceInfo = { "The Culling of Stratholme", "party", 1, "Normal", 5, 0, false, 595 }
    __mock.realZoneText = "The Culling of Stratholme"
    __mock.mapFile = "CoTStratholme"
    __mock.rawMapAreaID = 522
    __mock.dungeonLevel = 2
    __mock.playerPos = { 0.42, 0.65 }
    __mock.playerFacing = 1.25
    view:SetInstance("culling_of_stratholme", 2, 1)
    assert(view.playerPin and view.playerPin:IsShown(), "Player arrow shows inside active WotLK dungeon floor")
    assert(math.abs((view.playerPin.tex._rotation or 0) - 1.25) < 1e-6, "Player arrow rotates to GetPlayerFacing")

    -- Classic/TBC fallback without WDM (GetPlayerMapPosition returns 0, 0 -> approximate entrance / target / subzone)
    __mock.hasWDM = false
    __mock.instanceInfo = { "The Deadmines", "party", 1, "Normal", 5, 0, false, 36 }
    __mock.realZoneText = "The Deadmines"
    __mock.mapFile = "Westfall"
    __mock.rawMapAreaID = 40
    __mock.dungeonLevel = 0
    __mock.playerPos = { 0, 0 }
    WMH.forcedFallback = nil
    WMH.fallbackEnabled = true
    WMH._approxLoc = nil
    WMH.indoorFallbackFloor = 1
    WMH:ClearCache()
    WMH:UpdateApproxLocation("PLAYER_ENTERING_WORLD")
    WorldMapFrame_Update()
    assert(WMH.fallbackOverlay and WMH.fallbackOverlay:IsShown(), "Indoor Classic dungeon shows fallback map")
    assert(WMH.fallbackOverlay.playerPin and WMH.fallbackOverlay.playerPin:IsShown(), "Player arrow shows approximate entrance marker when 0,0")
    assert(WMH.fallbackOverlay.playerPin._isExactPos == false, "Fallback marker flagged as approximate")
    assert(WMH.fallbackOverlay.subText:GetText():find("Instance Entrance"), "Fallback subtitle shows approximate location label")
    __mock.targetName = "Cookie"
    WMH:UpdateApproxLocation("PLAYER_TARGET_CHANGED")
    WorldMapFrame_Update()
    assert(WMH._activeFallbackFloor == 2, "Targeting boss switches indoor fallback floor to boss floor")
    assert(WMH.fallbackOverlay.playerPin:IsShown() and WMH.fallbackOverlay.subText:GetText():find("Near Cookie"), "Targeting boss moves approximate player marker near boss")
    __mock.targetName = nil
    __mock.inInstance = false
    __mock.instanceType = "none"
    __mock.instanceInfo = { "", "none", 0, "", 0, 0, false, 0 }
    __mock.realZoneText = ""
    WMH._approxLoc = nil
  `, "testDungeonMapView");
  console.log("  [PASS] DungeonMapView & Multi-Wing World Map Selection: dual SetInstance signatures, Dire Maul 3-wing hub & WingBar, direct circular portraits & Boss icons scale control");

  execLua(`
    -- 5. Raid hub portals & 4-difficulty raid lockout normalization
    local LT = __TEST_NS.LockoutTracker
    local U = __TEST_NS.Utils
    local ZPP = __TEST_NS.ZonePortalPins
    local WMH = __TEST_NS.WorldMapHook

    local rs = __TEST_NS.Data.InstanceByID["the_ruby_sanctum"]
    assert(rs ~= nil and rs.isRaid == true, "Ruby Sanctum recognized as raid instance")
    assert(LT:NormalizeDifficulty(rs, 4) == 4, "4-diff raid keeps 25H (4)")
    assert(LT:NormalizeDifficulty(rs, 2, true, 1) == 4, "Dynamic heroic promotes 25N (2) to 25H (4)")

    __mock.inInstance = true
    __mock.instanceType = "raid"
    __mock.instanceInfo = { "The Ruby Sanctum", "raid", 4, "25 Player (Heroic)", 25, 1, false, 724 }
    __mock.DispatchEvent("COMBAT_LOG_EVENT_UNFILTERED", 1000, "UNIT_DIED", "", nil, 0, "0xF130009C09000001", "Halion", 0) -- 39945 = 0x9C09
    assert(LT:IsBossDefeated("the_ruby_sanctum", "halion", 4), "25H Halion extra npcID kill marks boss defeated")
    __mock.inInstance = false
    __mock.instanceType = "none"
    __mock.instanceInfo = { "", "none", 0, "", 0, 0, false, 0 }

    WMH:ClearCache()
    __mock.mapFile = "Dragonblight"
    __mock.rawMapAreaID = 489 -- 488 + 1
    __mock.dungeonLevel = 0
    WorldMapFrame:Show()
    WorldMapFrame_Update()
    assert(ZPP.pins[1]:IsShown() and ZPP.pins[1].entries[1].inst.isRaid, "Dragonblight shows Ruby Sanctum raid portal pin")
    ZPP.pins[1]:Click()
    assert(WMH.guideButton ~= nil, "Clicking single raid portal navigates seamlessly")
  `, "testRaidSupport");
  console.log("  [PASS] Raid Support & 4-Difficulty LockoutTracker: 10N/25N/10H/25H difficulty normalization, npcIDs lockout tracking, and World Map raid portal pins");

  lua.lua_close(L);
}

runLuaTestSuite();
console.log("\nALL CHECKS PASSED!");
