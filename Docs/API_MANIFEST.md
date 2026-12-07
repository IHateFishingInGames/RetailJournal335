# RetailJournal335 — WoW 3.3.5a (`Interface 30300`) Verified API & Reference Manifest

This document is the verified engineering reference for `RetailJournal335`, audited directly against:
- **Blizzard 3.3.5a FrameXML** (`wowgaming/3.3.5-interface-files`, branch `main`): `WorldMapFrame.xml`, `WorldMapFrameTemplates.xml`, `WorldMapFrame.lua`, `Constants.lua`, `LFGFrame.lua`, `LFGFrame.xml`, `LFDFrame.lua`, `LFDFrame.xml`, `GameTooltip.lua`, `MainMenuBarMicroButtons.lua`, `MainMenuBarMicroButtons.xml`, `VehicleMenuBar.lua`, `RaidFrame.lua`, `PlayerFrame.lua`, `PartyMemberFrame.lua`, `TargetFrame.lua`, `PetPaperDollFrame.lua`, `PetPaperDollFrame.xml`, `AlertFrames.lua`, `UIParent.lua`, `GlobalStrings.lua`.
- **WDM 3.3.5a Addons & DBCs** (`Trimitor/WDM-addons`, branch `main`; `Trimitor/WDM-patch`, branch `master`): `WDM/WDM.lua`, `WDM/_data.lua`, `WDM/atlaspoi.lua`, `WDM/microdungeons.lua`, `LibMapData-1.0/LibMapData-1.0.lua`, `Mapster/InstanceMaps.lua`, `Stable/enUS/DBFilesClient/WorldMapArea.dbc`, `DungeonMap.dbc`.
- **3.3.5a LFG & Loot References**: `warcraft.wiki.gg` (`LfgDungeonID`, API docs), `azerothcore/azerothcore-wotlk` (`lfg_dungeon_template.sql`, `instance_template.sql`), `Gescht/AtlasLoot3.3.5a` (`AtlasLoot/TableRegister/loottables.en.lua`).

---

## 1. WorldMapFrame Hierarchy, Tiles, Sizing, & Safe Hook Points (3.3.5a)

### 1.1 Exact Frame Hierarchy (`WorldMapFrame.xml` & `WorldMapFrame.lua`)

```text
WorldMapFrame (Frame; parent=nil in full/questlist, parent=UIParent in windowed; clampedToScreen=true; ClampRectInsets(0,0,0,-60))
├── Textures (Layer="BACKGROUND"): BlackoutWorld (full-screen black backdrop; hidden in windowed mode)
├── Textures (Layer="ARTWORK"): WorldMapFrameMiniBorderLeft (512x512), WorldMapFrameMiniBorderRight (128x512), WorldMapFrameTexture1..12, WorldMapFrameTitle
├── Textures (Layer="OVERLAY"): WorldMapFrameTexture13..18
├── WorldMapTitleDropDown (UIDropDownMenuTemplate)
├── WorldMapPositioningGuide (Frame; 1024x768 centered in full/questlist, SetAllPoints() in windowed)
├── WorldMapZoneMinimapDropDown (UIDropDownMenuTemplate)
├── WorldMapContinentDropDown (UIDropDownMenuTemplate, id=1)
├── WorldMapZoneDropDown (UIDropDownMenuTemplate, id=2)
├── WorldMapZoomOutButton (Button, UIPanelButtonTemplate)
├── WorldMapLevelDropDown (UIDropDownMenuTemplate, id=2; childKey .header FontString)
├── WorldMapLevelUpButton (Button, 16x16; hidden in windowed mode)
├── WorldMapLevelDownButton (Button, 16x16; hidden in windowed mode)
├── WorldMapMagnifyingGlassButton (Button)
├── WorldMapFrameCloseButton (Button, UIPanelCloseButton)
├── WorldMapFrameSizeDownButton (Button, 32x32)
├── WorldMapFrameSizeUpButton (Button, 32x32; anchored TOPLEFT -> WorldMapFrameSizeDownButton)
├── WorldMapDetailFrame (Frame, 1002x668; scaled by WORLDMAP_SETTINGS.size)
│   ├── Layer="BACKGROUND": WorldMapDetailTile1 .. WorldMapDetailTile12 (each 256x256, 4 cols x 3 rows)
│   ├── Layer="ARTWORK": WorldMapHighlight (128x128 ADD), dynamic WorldMapOverlay1..N
│   └── Layer="OVERLAY": WorldMapZoneInfo, MapFramerateLabel, MapFramerateText
├── WorldMapBlobFrame (QuestPOIFrame, 1002x668; anchored TOPLEFT -> WorldMapDetailFrame; scaled by WORLDMAP_SETTINGS.size)
│   └── Layer="ARTWORK": WorldMapBlobFrameTexture
├── WorldMapButton (Button, 1002x668; anchored TOPLEFT -> WorldMapDetailFrame; scaled by WORLDMAP_SETTINGS.size)
│   ├── WorldMapPlayer (16x16), WorldMapParty1..4, WorldMapRaid1..40, WorldMapFlag1..2
│   ├── WorldMapCorpse, WorldMapDeathRelease, WorldMapPing (Model)
│   ├── WorldMapUnitDropDown (UIDropDownMenuTemplate)
│   ├── WorldMapFrameAreaFrame (400x128; WorldMapFrameAreaLabel, WorldMapFrameAreaDescription; scaled by WORLDMAP_SETTINGS.size)
│   ├── OutlandButton, AzerothButton (cosmic map click targets)
│   └── Dynamic: WorldMapFramePOI1..N, WorldMapDebugObject1..N, WorldMapVehicles1..N
├── WorldMapPOIFrame (Frame, 1002x668; anchored TOPLEFT -> WorldMapDetailFrame; NOT scaled via SetScale!)
│   └── Dynamic numeric/complete quest POI buttons (coordinates multiplied manually by POIscale)
├── WorldMapQuestScrollFrame -> WorldMapQuestScrollChildFrame (WorldMapQuestSelectedFrame, WorldMapQuestHighlightedFrame, WorldMapQuestFrame1..N)
├── WorldMapQuestDetailScrollFrame -> WorldMapQuestDetailScrollChildFrame (scale=0.9)
├── WorldMapQuestRewardScrollFrame -> WorldMapQuestRewardScrollChildFrame (scale=0.9)
├── WorldMapTrackQuest (CheckButton, 24x24)
├── WorldMapQuestShowObjectives (CheckButton, 24x24)
├── WorldMapTitleButton (Button, 544x22; parent=WorldMapFrame; drag-to-move in windowed+unlocked mode)
├── WorldMapTooltip (GameTooltip, frameStrata="TOOLTIP", parent=WorldMapFrame)
└── WorldMapCompareTooltip1..3 (GameTooltip, frameStrata="TOOLTIP", parent=WorldMapFrame)
```

### 1.2 Frame Levels & Alpha Behavior

`WorldMapFrame.lua:15` defines `WORLDMAP_POI_FRAMELEVEL = 100`.
`WorldMapFrame_ResetFrameLevels()` (`WorldMapFrame.lua:1420-1428`) sets:
- `WorldMapFrame`: `87` (`WORLDMAP_POI_FRAMELEVEL - 13`)
- `WorldMapDetailFrame`: `88` (`WORLDMAP_POI_FRAMELEVEL - 12`)
- `WorldMapBlobFrame`: `89` (`WORLDMAP_POI_FRAMELEVEL - 11`)
- `WorldMapButton`: `90` (`WORLDMAP_POI_FRAMELEVEL - 10`)
- `WorldMapPOIFrame`: `100` (`WORLDMAP_POI_FRAMELEVEL`)
- `PlayerArrowEffectFrame`: `200` (`WORLDMAP_POI_FRAMELEVEL + 100`)
- In windowed mode (`WorldMap_ToggleSizeDown()`, line `1403`), `WorldMapLevelDropDown` is raised to `102` (`WORLDMAP_POI_FRAMELEVEL + 2`).

`WorldMapFrame_SetOpacity(opacity)` (`WorldMapFrame.lua:2136-2152`) applies:
- `WorldMapDetailFrame:SetAlpha(0.35 + (1.0 - opacity) * 0.65)`
- `WorldMapPOIFrame:SetAlpha(0.45 + (1.0 - opacity) * 0.55)`

> **Important Pin Overlay Rule:** `WorldMapButton` (`level 90`) covers the entire `1002x668` map and handles `OnMouseUp` (`WorldMapButton_OnClick`: left-click zooms in/clicks link, right-click zooms out). Any clickable boss pin parented to `WorldMapDetailFrame` (level `88`) will have its mouse events intercepted by `WorldMapButton` unless the pin or its overlay container is given a higher frame level (e.g., `WORLDMAP_POI_FRAMELEVEL + 5`, i.e., `105`). Note that parenting the overlay container to `WorldMapDetailFrame` (and `SetAllPoints(WorldMapDetailFrame)`) automatically inherits `WorldMapDetailFrame`'s `1002x668` size, scale (`0.573`/`0.691`/`1.0`), and windowed opacity!

### 1.3 Windowed vs. Fullscreen vs. Quest List Modes (`WORLDMAP_SETTINGS.size`)

| Constant (`WorldMapFrame.lua:16-18`) | Value | Trigger | `WorldMapFrame` Parent & Layout | `WorldMapDetailFrame` Anchor & Scale | Notes |
|---|---:|---|---|---|---|
| `WORLDMAP_WINDOWED_SIZE` | `0.573` | CVar `miniWorldMap = "1"` (`WorldMap_ToggleSizeDown`) | `UIParent`; `437` height, `593` width (`advancedWorldMap`) or `623` | `(19,-42)` if advanced else `(37,-66)`; `SetScale(0.573)` | `BlackoutWorld`, Quest scroll frames, Continent/Zone/Minimap dropdowns, and `WorldMapLevelUpButton`/`DownButton` are **hidden**. `WorldMapLevelDropDown` moves to `TOPRIGHT` of `WorldMapPositioningGuide` (`-441, -35`). |
| `WORLDMAP_QUESTLIST_SIZE` | `0.691` | CVar `miniWorldMap = "0"` & `questPOI = "1"` & `numQuests > 0` (`WorldMapFrame_SetQuestMapView`) | `nil`, `SetAllPoints()`; `BlackoutWorld:Show()` | `TOPLEFT` -> `WorldMapPositioningGuide TOP (-726, -99)`; `SetScale(0.691)` | Quest list + detail + reward frames shown on right/bottom. |
| `WORLDMAP_FULLMAP_SIZE` | `1.0` | `questPOI = "0"` or `numQuests == 0` (`WorldMapFrame_SetFullMapView`) | `nil`, `SetAllPoints()`; `BlackoutWorld:Show()` | `TOPLEFT` -> `WorldMapPositioningGuide TOP (-502, -69)`; `SetScale(1.0)` | Quest panels hidden; `WorldMapFrameTexture13..18` shown. |

### 1.4 Tile Naming & Floor Resolution (`Constants.lua:415-418`, `WorldMapFrame.lua:239-271`, `571-620`)

- Tile constants (`Constants.lua:415-418`):
  - `NUM_WORLDMAP_DETAIL_TILES = 12`
  - `NUM_WORLDMAP_PATCH_TILES = 6`
  - `NUM_WORLDMAP_DETAIL_TILE_ROWS = 3`
  - `NUM_WORLDMAP_DETAIL_TILE_COLS = 4`
- Each tile `WorldMapDetailTile1`..`WorldMapDetailTile12` is `256x256` (`1024x768` grid cropped visually to `1002x668` frame bounds).
- Exact tile texture path computation in `WorldMapFrame_Update()` (`WorldMapFrame.lua:240-271`):
  ```lua
  local mapFileName, textureHeight = GetMapInfo()
  local dungeonLevel = GetCurrentMapDungeonLevel()
  if DungeonUsesTerrainMap() then
      dungeonLevel = dungeonLevel - 1
  end
  local completeMapFileName
  if dungeonLevel > 0 then
      completeMapFileName = mapFileName .. dungeonLevel .. "_"
  else
      completeMapFileName = mapFileName
  end
  for i = 1, 12 do
      local texName = "Interface\\WorldMap\\" .. mapFileName .. "\\" .. completeMapFileName .. i
      _G["WorldMapDetailTile" .. i]:SetTexture(texName)
  end
  ```
- Exact floor label lookup in `WorldMapLevelDropDown_Initialize()` (`WorldMapFrame.lua:590-608`):
  ```lua
  local mapname = strupper(GetMapInfo() or "")
  local usesTerrainMap = DungeonUsesTerrainMap()
  for i = 1, GetNumDungeonMapLevels() do
      local floorNum = usesTerrainMap and (i - 1) or i
      local floorname = _G["DUNGEON_FLOOR_" .. mapname .. floorNum]
      -- fallback: string.format(FLOOR_NUMBER, i)
  end
  ```

### 1.5 Critical 3.3.5a API Quirk: `GetCurrentMapAreaID()` `+1` Offset

Verified directly in `WorldMapFrame.lua:11, 209, 1279-1301` and `WorldMapArea.dbc`:
- `WorldMapArea.dbc` assigns `ID = 501` to `LakeWintergrasp`, `ID = 520` to `TheNexus`, `ID = 521` to `CoTStratholme`, etc.
- In client build `3.3.5a (12340)`, **`GetCurrentMapAreaID()` returns `WorldMapArea.dbc ID + 1`** (and `0` when no `WorldMapArea` entry applies):
  - `WorldMapFrame.lua:11`: `WORLDMAP_WINTERGRASP_ID = 502;` (actual DBC ID is `501`).
  - `WorldMapFrame.lua:1279-1301`: `WorldMapFrame_ToggleWindowSize()` explicitly subtracts `1` (`local mapID = GetCurrentMapAreaID() - 1; ... SetMapByID(mapID);`).
  - Conversely, `SetMapByID(worldMapAreaID)` and `GetQuestWorldMapAreaID(questID)` (`WorldMapFrame.lua:1967-1969`) use the **unshifted `WorldMapArea.dbc` ID** directly!
- **Recommendation:** Never compare `GetCurrentMapAreaID()` directly against `WorldMapAreaID` constants. Always resolve the active map via **`GetMapInfo()`** (returns the exact `mapFileName` string, e.g., `"TheNexus"`), or normalize via `GetCurrentMapAreaID() - 1` when round-tripping through `SetMapByID()`.

### 1.6 Safe Hook Points & Non-Tainting UI Placement

- **Safe Hooks (never overwrite globals directly):**
  - `hooksecurefunc("WorldMapFrame_Update", handler)` — runs whenever map zone/floor/tiles refresh (`WorldMapFrame.lua:233`).
  - `hooksecurefunc("WorldMapFrame_ResetFrameLevels", handler)` — re-applies pin overlay `SetFrameLevel(WORLDMAP_POI_FRAMELEVEL + 5)` after Blizzard resets map levels (`WorldMapFrame.lua:1420`).
  - `hooksecurefunc("WorldMap_ToggleSizeUp", handler)` and `hooksecurefunc("WorldMap_ToggleSizeDown", handler)` — repositions any custom toggle button on `WorldMapFrame` when switching between fullscreen/questlist and windowed mode (`WorldMapFrame.lua:1310, 1362`).
  - Also hook `WorldMapFrame:HookScript("OnShow", ...)` and `WorldMapFrame:HookScript("OnHide", ...)` instead of replacing `OnShow`/`OnHide`.
  - **Combat taint avoidance:** Never modify `UIPanelWindows["WorldMapFrame"]` attributes or call `ShowUIPanel(WorldMapFrame)` / `SetMapByID()` from tainted combat paths; if switching maps programmatically via `ns.WorldMapHook:HighlightBoss()`, guard or defer if `InCombatLockdown()` and `WorldMapFrame` is protected in the calling context, and never mutate `WorldMapBlobFrame` or `WorldMapQuestFrame*`.
- **Non-Tainting Button Placement:**
  - **Avoid inserting into `MainMenuBarArtFrame` microbuttons:** `VehicleMenuBar_MoveMicroButtons()` (`VehicleMenuBar.lua:701-751`) hardcodes `MicroButtons = { CharacterMicroButton, ..., HelpMicroButton }` and repeatedly calls `ClearAllPoints()`/`SetPoint()` on `CharacterMicroButton` and `SocialsMicroButton` on vehicle enter/exit, while `UpdateMicroButtons()` (`MainMenuBarMicroButtons.lua:20-111`) controls state across all 10 microbuttons. Modifying that chain causes layout breakage or taint.
  - **Recommended non-tainting entry points:**
    1. **Minimap Button** anchored to `Minimap` (free of Blizzard managed frame layout).
    2. **WorldMapFrame Header/Corner Button** parented to `WorldMapFrame` (e.g., anchored relative to `WorldMapFrameSizeDownButton` `TOPLEFT` or `WorldMapPositioningGuide` `TOPRIGHT`, adjusted cleanly in `WorldMap_ToggleSizeUp` / `WorldMap_ToggleSizeDown` hooks) — OR if parented to `WorldMapDetailFrame`/`WorldMapButton`, apply `button:SetScale(WorldMapFrame:GetEffectiveScale() / parent:GetEffectiveScale())` (matching `WDM_WorldMapButton` in `WDM/atlaspoi.lua:616-642`).
    3. **Slash commands** (`/rj`, `/retailjournal`).

---

## 2. LFG Role Icon Paths & TexCoords in 3.3.5a

### 2.1 `Interface\LFGFrame\UI-LFG-ICON-PORTRAITROLES` (`64x64`)

Verified in `PlayerFrame.lua:247-264`, `PartyMemberFrame.lua:219-237`, `TargetFrame.lua:119-120`, `LFDFrame.xml:389-401`, `LFGFrame.lua:44-46`, and `LFDFrame.lua:1097-1099`.
*(Note: `GetTexCoordsForRoleSmallCircle` does **not** exist in 3.3.5a; coordinates are used directly.)*

| Role | Pixel Bounds (`64x64`) | Normalized `SetTexCoord(left, right, top, bottom)` | Embedded FontString / Chat Tag |
|---|---|---|---|
| `GUIDE` (Leader) | `0, 19, 1, 20` | `0, 19/64, 1/64, 20/64` (`0, 0.296875, 0.015625, 0.3125`) | `\|TInterface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES.blp:16:16:0:0:64:64:0:19:1:20\|t` |
| `TANK` | `0, 19, 22, 41` | `0, 19/64, 22/64, 41/64` (`0, 0.296875, 0.34375, 0.640625`) | `\|TInterface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES.blp:16:16:0:%d:64:64:0:19:22:41\|t` |
| `HEALER` | `20, 39, 1, 20` | `20/64, 39/64, 1/64, 20/64` (`0.3125, 0.609375, 0.015625, 0.3125`) | `\|TInterface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES.blp:16:16:0:%d:64:64:20:39:1:20\|t` |
| `DAMAGER` | `20, 39, 22, 41` | `20/64, 39/64, 22/64, 41/64` (`0.3125, 0.609375, 0.34375, 0.640625`) | `\|TInterface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES.blp:16:16:0:%d:64:64:20:39:22:41\|t` |

### 2.2 `Interface\LFGFrame\UI-LFG-ICON-ROLES` (`256x256`, `67x67` Grid)

Verified in `LFGFrame.lua:324-339` (`GetTexCoordsForRole(role)`) and `UIParent.lua:3554-3558` (`GetTexCoordsByGrid`).

| Role | `GetTexCoordsByGrid` Call (`256x256`, `67x67`) | Normalized `SetTexCoord(left, right, top, bottom)` |
|---|---|---|
| `GUIDE` | `GetTexCoordsByGrid(1, 1, 256, 256, 67, 67)` | `0, 67/256, 0, 67/256` (`0, 0.26171875, 0, 0.26171875`) |
| `TANK` | `GetTexCoordsByGrid(1, 2, 256, 256, 67, 67)` | `0, 67/256, 67/256, 134/256` (`0, 0.26171875, 0.26171875, 0.5234375`) |
| `HEALER` | `GetTexCoordsByGrid(2, 1, 256, 256, 67, 67)` | `67/256, 134/256, 0, 67/256` (`0.26171875, 0.5234375, 0, 0.26171875`) |
| `DAMAGER` | `GetTexCoordsByGrid(2, 2, 256, 256, 67, 67)` | `67/256, 134/256, 67/256, 134/256` (`0.26171875, 0.5234375, 0.26171875, 0.5234375`) |

### 2.3 Additional 3.3.5a LFG Textures

- **Role Backgrounds:** `Interface\LFGFrame\UI-LFG-ICONS-ROLEBACKGROUNDS` (`256x128`, `75x75` cells via `GetBackgroundTexCoordsForRole(role)`, `LFGFrame.lua:341-354`):
  - `HEALER`: `(1, 1)` -> `0, 75/256, 0, 75/128`
  - `TANK`: `(2, 1)` -> `75/256, 150/256, 0, 75/128`
  - `DAMAGER`: `(3, 1)` -> `150/256, 225/256, 0, 75/128`
- **Heroic Skull Badge:** `Interface\LFGFrame\UI-LFG-ICON-HEROIC` (`32x32`; `LFRFrame.lua:17` uses `:16:13:-5:-3:32:32:0:16:0:20`).
- **Lock / Reward Ring:** `Interface\LFGFrame\UI-LFG-ICON-LOCK`, `Interface\LFGFrame\UI-LFG-ICON-REWARDRING`.

---

## 3. Detecting `WDM-patch` & Native vs. Fallback Map Handling

Stock WoW 3.3.5a clients ship `Interface\WorldMap\<mapFile>` tiles **only** for WotLK instances/raids (plus Dalaran, continents, zones, and battlegrounds). Classic and TBC dungeons/raids have **no** native `WorldMapArea.dbc` entries or `.blp` map tiles unless `Trimitor/WDM-patch` (`patch-<locale>-M.MPQ`) or equivalent client patch is installed.

### 3.1 Reliable Detection (`ns.WorldMapHook:HasWDM()`)

1. **Zero-Side-Effect Texture Probe (Recommended Primary Check):**
   In 3.3.5a, `Texture:SetTexture(path)` returns `1` if the texture exists in client MPQs/Data and `nil` if missing:
   ```lua
   local probeFrame = CreateFrame("Frame")
   local probeTex = probeFrame:CreateTexture(nil, "BACKGROUND")
   local hasWDMTextures = probeTex:SetTexture("Interface\\WorldMap\\Ragefire\\Ragefire1_1") ~= nil
   ```
   This does **not** touch `WorldMapFrame` or fire `WORLD_MAP_UPDATE`. Checking both `"Interface\\WorldMap\\Ragefire\\Ragefire1_1"` and `"Interface\\WorldMap\\HellfireRamparts\\HellfireRamparts1_1"` confirms both Classic and TBC WDM tile sets are present.
2. **Optional DBC Verification (Only when `WorldMapFrame` is hidden):**
   If needed to confirm `WorldMapArea.dbc` also includes WDM IDs (so `SetMapByID(680)` works on the Blizzard World Map):
   ```lua
   -- Only run when not WorldMapFrame:IsShown()
   local prevArea = GetCurrentMapAreaID() - 1
   local prevCont, prevZone = GetCurrentMapContinent(), GetCurrentMapZone()
   SetMapByID(680) -- Ragefire Chasm in WDM WorldMapArea.dbc
   local hasWDMDBC = (GetMapInfo() == "Ragefire")
   if prevArea > 0 then
       SetMapByID(prevArea)
   elseif prevCont and prevCont ~= 0 then
       SetMapZoom(prevCont, prevZone)
   else
       SetMapToCurrentZone()
   end
   ```
3. **Optional Addon Check:** `IsAddOnLoaded("WDM")` detects the companion addon (`Trimitor/WDM-addons`), though `WDM-patch` MPQ can be installed without the `WDM` addon.

### 3.2 Native & WDM Tile Resolution Rules (`DungeonMapView` & `WorldMapHook`)

- **WotLK Dungeons (`WorldMapAreaID` `520`–`603`):** Always available natively in stock 3.3.5a (`Interface\WorldMap\<mapFile>\<mapFile><floor>_1..12`), except `CoTStratholme` (`521`, `DungeonUsesTerrainMap`) where Floor 1 is `CoTStratholme1..12` and Floor 2 is `CoTStratholme1_1..12`, and `Ulduar` (`529`) where Floor 1 is `Ulduar1..12` and Floors 2–6 are `Ulduar1_1..12`–`Ulduar5_1..12`, and `TheRubySanctum` (`609`, 0 `DungeonMap` rows) which uses `TheRubySanctum1..12`.
- **Classic & TBC Dungeons:**
  - If `HasWDM()` is `true`: use `Interface\WorldMap\<mapFile>\<mapFile><floor>_1..12` (or `<mapFile>1..12` for 0-floor terrain maps `ZulFarrak`, `CoTHillsbradFoothills`, `CoTTheBlackMorass`, and `0` floor of `SunwellPlateau`/`BlackTemple`).
  - If `HasWDM()` is `false`: render bundled `Interface\AddOns\RetailJournal335\Textures\Maps\<instance_id>_<floor>` schematics (`512x512` 32-bit RGBA `.tga` per `Docs/TEXTURES.md`).

---

## 4. Complete Canonical List of 3.3.5a LFG Dungeons (Classic, TBC, WotLK)

All `MapID`s, `WorldMapAreaID`s, `mapFile` strings, and floor counts below are verified against `Trimitor/WDM-patch` (`WorldMapArea.dbc`, `DungeonMap.dbc`), `Trimitor/WDM-addons` (`LibMapData-1.0.lua`, `WDM/_data.lua`, `Mapster/InstanceMaps.lua`), `wowgaming/3.3.5-interface-files/GlobalStrings.lua`, `azerothcore/azerothcore-wotlk` (`lfg_dungeon_template.sql`, `instance_template.sql`), and `warcraft.wiki.gg/wiki/LfgDungeonID`.

- **Floor Count Convention:** `Floors` = total navigable floors in `DungeonMap.dbc` (+1 when `DungeonUsesTerrainMap` (`defFloor=-1`) applies). Note that `LibMapData-1.0:MapFloors()` returns `0` for 1-floor dungeons (`if fl == 1 then fl = 0 end`), whereas `GetCurrentMapDungeonLevel()` returns `1` (tile `<mapFile>1_1..12`) whenever `DungeonMap.dbc` has 1 row, and `0` (tile `<mapFile>1..12`) when `DungeonMap.dbc` has 0 rows (`ZulFarrak`, `CoTHillsbradFoothills`, `CoTTheBlackMorass`, `TheRubySanctum`).
- **Portal `(x, y)`:** Normalized `0..1` top-left origin coordinates inside the listed `Outdoor Zone (WorldMapAreaID, mapFile)` computed from `WDM/_data.lua` + `WorldMapArea.dbc` / `DungeonMap.dbc`.

### 4.1 Classic 5-Player LFG Dungeons (27 Main Wing Entries + UBRS & Events)

*(Stock 3.3.5a has **no** native `WorldMapAreaID` for Classic dungeons; `WDM WMA ID` applies when `WDM-patch` is installed.)*

| Dungeon / Wing Name | `LFGDungeonID` | `MapID` | `WDM WMA ID` | `mapFile` (`GetMapInfo`) | WDM Floors | Tile Naming (`1..12`) | Outdoor Zone (`WMA ID`, `mapFile`, Portal `x, y`) |
|---|---:|---:|---:|---|---:|---|---|
| **Ragefire Chasm** | `4` | `389` | `680` | `Ragefire` | `1` | `Ragefire1_<1..12>` | Orgrimmar (`321`, `Ogrimmar`, `0.5236, 0.4927`) |
| **Wailing Caverns** | `1` | `43` | `749` | `WailingCaverns` | `1` | `WailingCaverns1_<1..12>` | The Barrens (`11`, `Barrens`, `0.4772, 0.3485`) |
| **The Deadmines** | `6` | `36` | `756` | `TheDeadmines` | `2` | `TheDeadmines<1..2>_<1..12>` | Westfall (`39`, `Westfall`, `0.4256, 0.7183`) |
| **Shadowfang Keep** | `8` (Event: `288`) | `33` | `764` | `ShadowfangKeep` | `7` | `ShadowfangKeep<1..7>_<1..12>` | Silverpine Forest (`21`, `Silverpine`, `0.4481, 0.6785`) |
| **Blackfathom Deeps** | `10` | `48` | `688` | `BlackfathomDeeps` | `3` | `BlackfathomDeeps<1..3>_<1..12>` | Ashenvale (`43`, `Ashenvale`, `0.1413, 0.1384`) |
| **Stormwind Stockade** *(The Stockade)* | `12` | `34` | `690` | `TheStockade` | `1` | `TheStockade1_<1..12>` | Stormwind City (`301`, `Stormwind`, `0.5116, 0.6770`); Elwynn (`30`, `0.2021, 0.3631`) |
| **Gnomeregan** | `14` | `90` | `691` | `Gnomeregan` | `4` | `Gnomeregan<1..4>_<1..12>` | Dun Morogh (`27`, `DunMorogh`, `0.1777, 0.3916`) |
| **Razorfen Kraul** | `16` | `47` | `761` | `RazorfenKraul` | `1` | `RazorfenKraul1_<1..12>` | The Barrens (`11`, `Barrens`, `0.4244, 0.9003`) |
| **Scarlet Monastery - Graveyard** | `18` | `189` | `762` | `ScarletMonastery` | `4` *(fl 1)* | `ScarletMonastery1_<1..12>` | Tirisfal Glades (`20`, `Tirisfal`, `0.8404, 0.3203`) |
| **Scarlet Monastery - Library** | `165` | `189` | `762` | `ScarletMonastery` | `4` *(fl 2)* | `ScarletMonastery2_<1..12>` | Tirisfal Glades (`20`, `Tirisfal`, `0.8404, 0.3203`) |
| **Scarlet Monastery - Armory** | `163` | `189` | `762` | `ScarletMonastery` | `4` *(fl 3)* | `ScarletMonastery3_<1..12>` | Tirisfal Glades (`20`, `Tirisfal`, `0.8404, 0.3203`) |
| **Scarlet Monastery - Cathedral** | `164` (Event: `285`) | `189` | `762` | `ScarletMonastery` | `4` *(fl 4)* | `ScarletMonastery4_<1..12>` | Tirisfal Glades (`20`, `Tirisfal`, `0.8404, 0.3203`) |
| **Razorfen Downs** | `20` | `129` | `760` | `RazorfenDowns` | `1` | `RazorfenDowns1_<1..12>` | The Barrens (`11`, `Barrens`, `0.5074, 0.9280`) |
| **Uldaman** | `22` | `70` | `692` | `Uldaman` | `2` | `Uldaman<1..2>_<1..12>` | Badlands (`17`, `Badlands`, main `0.4438, 0.1218`, back `0.6532, 0.4350`) |
| **Zul'Farrak** | `24` | `209` | `686` | `ZulFarrak` | `0` *(flat)* | `zulfarrak<1..12>` | Tanaris (`161`, `Tanaris`, `0.3874, 0.1996`) |
| **Maraudon - Orange Crystals** *(Foulspore Cavern)* | `26` | `349` | `750` | `Maraudon` | `2` | `Maraudon<1..2>_<1..12>` | Desolace (`101`, `Desolace`, `0.2910, 0.6255`) |
| **Maraudon - Purple Crystals** *(Wicked Grotto)* | `272` | `349` | `750` | `Maraudon` | `2` | `Maraudon<1..2>_<1..12>` | Desolace (`101`, `Desolace`, `0.2910, 0.6255`) |
| **Maraudon - Pristine Waters** *(Earth Song Falls)* | `273` | `349` | `750` | `Maraudon` | `2` | `Maraudon<1..2>_<1..12>` | Desolace (`101`, `Desolace`, `0.2910, 0.6255`) |
| **Sunken Temple** *(Temple of Atal'Hakkar)* | `28` | `109` | `687` | `TheTempleOfAtalHakkar` | `3` | `TheTempleOfAtalHakkar<1..3>_<1..12>` | Swamp of Sorrows (`38`, `SwampOfSorrows`, `0.6967, 0.5409`) |
| **Blackrock Depths - Prison** *(Detention Block)* | `30` (Event: `287`) | `230` | `704` | `BlackrockDepths` | `2` *(fl 1)* | `BlackrockDepths1_<1..12>` | Searing Gorge (`28`, `0.3559, 0.9412`) / Burning Steppes (`29`, `0.2903, 0.2719`) |
| **Blackrock Depths - Upper City** | `276` | `230` | `704` | `BlackrockDepths` | `2` *(fl 2)* | `BlackrockDepths2_<1..12>` | Searing Gorge (`28`, `0.3559, 0.9412`) / Burning Steppes (`29`, `0.2903, 0.2719`) |
| **Lower Blackrock Spire** | `32` | `229` | `721` | `BlackrockSpire` | `7` | `BlackrockSpire<1..7>_<1..12>` | Burning Steppes (`29`, `0.2903, 0.2719`) / Searing Gorge (`28`, `0.3559, 0.9412`) |
| **Upper Blackrock Spire** *(10-player DBC entry)* | `44` | `229` | `721` | `BlackrockSpire` | `7` | `BlackrockSpire<1..7>_<1..12>` | Burning Steppes (`29`, `0.2903, 0.2719`) / Searing Gorge (`28`, `0.3559, 0.9412`) |
| **Dire Maul - East** *(Warpwood Quarter)* | `34` | `429` | `699` | `DireMaul` | `6` *(fl 5)* | `DireMaul5_<1..12>` | Feralas (`121`, `Feralas`, `0.5912, 0.4513`) |
| **Dire Maul - West** *(Capital Gardens)* | `36` | `429` | `699` | `DireMaul` | `6` *(fl 2-4)* | `DireMaul<2..4>_<1..12>` | Feralas (`121`, `Feralas`, `0.5912, 0.4513`) |
| **Dire Maul - North** *(Gordok Commons)* | `38` | `429` | `699` | `DireMaul` | `6` *(fl 1)* | `DireMaul1_<1..12>` | Feralas (`121`, `Feralas`, `0.5912, 0.4513`) |
| **Scholomance** | `2` | `289` | `763` | `Scholomance` | `4` | `Scholomance<1..4>_<1..12>` | Western Plaguelands (`22`, `WesternPlaguelands`, `0.6913, 0.7314`) |
| **Stratholme - Main Gate** | `40` | `329` | `765` | `Stratholme` | `2` | `Stratholme<1..2>_<1..12>` | Eastern Plaguelands (`23`, `EasternPlaguelands`, `0.2708, 0.1221`) |
| **Stratholme - Service Entrance** | `274` | `329` | `765` | `Stratholme` | `2` | `Stratholme<1..2>_<1..12>` | Eastern Plaguelands (`23`, `EasternPlaguelands`, `0.2708, 0.1221`) |

- **Random Classic Dungeon:** `LFGDungeonID = 258` (`TYPEID_RANDOM`, Normal).
- **Holiday Event Dungeons (Classic maps):** `285` = *The Headless Horseman* (`MapID 189`, Scarlet Monastery), `287` = *Coren Direbrew* (`MapID 230`, Blackrock Depths), `288` = *The Crown Chemical Co.* (`MapID 33`, Shadowfang Keep).

---

### 4.2 The Burning Crusade 5-Player LFG Dungeons (All 16 Dungeons)

*(Stock 3.3.5a has **no** native `WorldMapAreaID` for TBC dungeons; `WDM WMA ID` applies when `WDM-patch` is installed.)*

| Dungeon Name | Normal `LFGDungeonID` | Heroic `LFGDungeonID` | `MapID` | `WDM WMA ID` | `mapFile` (`GetMapInfo`) | WDM Floors | Tile Naming (`1..12`) | Outdoor Zone (`WMA ID`, `mapFile`, Portal `x, y`) |
|---|---:|---:|---:|---:|---|---:|---|---|
| **Hellfire Ramparts** | `136` | `188` | `543` | `797` | `HellfireRamparts` | `1` | `HellfireRamparts1_<1..12>` | Hellfire Peninsula (`465`, `Hellfire`, `0.4764, 0.5355`) |
| **The Blood Furnace** | `137` | `187` | `542` | `725` | `TheBloodFurnace` | `1` | `TheBloodFurnace1_<1..12>` | Hellfire Peninsula (`465`, `Hellfire`, `0.4598, 0.5181`) |
| **The Shattered Halls** | `138` | `189` | `540` | `710` | `TheShatteredHalls` | `1` | `TheShatteredHalls1_<1..12>` | Hellfire Peninsula (`465`, `Hellfire`, `0.4782, 0.5196`) |
| **The Slave Pens** | `140` | `184` *(Event: `286`)* | `547` | `728` | `TheSlavePens` | `1` | `TheSlavePens1_<1..12>` | Zangarmarsh (`467`, `Zangarmarsh`, `0.4905, 0.4142`) |
| **The Underbog** | `146` | `186` | `546` | `726` | `TheUnderbog` | `1` | `TheUnderbog1_<1..12>` | Zangarmarsh (`467`, `Zangarmarsh`, `0.5172, 0.4088`) |
| **The Steamvault** | `147` | `185` | `545` | `727` | `TheSteamvault` | `2` | `TheSteamvault<1..2>_<1..12>` | Zangarmarsh (`467`, `Zangarmarsh`, `0.5014, 0.3961`) |
| **Mana-Tombs** | `148` | `179` | `557` | `732` | `ManaTombs` | `1` | `ManaTombs1_<1..12>` | Terokkar Forest (`478`, `TerokkarForest`, `0.3967, 0.6011`) |
| **Auchenai Crypts** | `149` | `178` | `558` | `722` | `AuchenaiCrypts` | `2` | `AuchenaiCrypts<1..2>_<1..12>` | Terokkar Forest (`478`, `TerokkarForest`, `0.3599, 0.6561`) |
| **Sethekk Halls** | `150` | `180` | `556` | `723` | `SethekkHalls` | `2` | `SethekkHalls<1..2>_<1..12>` | Terokkar Forest (`478`, `TerokkarForest`, `0.4332, 0.6564`) |
| **Shadow Labyrinth** | `151` | `181` | `555` | `724` | `ShadowLabyrinth` | `1` | `ShadowLabyrinth1_<1..12>` | Terokkar Forest (`478`, `TerokkarForest`, `0.3964, 0.7100`) |
| **Old Hillsbrad Foothills** *(Escape From Durnholde)* | `170` | `183` | `560` | `734` | `CoTHillsbradFoothills` | `0` *(flat)* | `CoTHillsbradFoothills<1..12>` | Tanaris (`161`, `Tanaris`, `0.6422, 0.5326`) |
| **The Black Morass** *(Opening of the Dark Portal)* | `171` | `182` | `269` | `733` | `CoTTheBlackMorass` | `0` *(flat)* | `CoTTheBlackMorass<1..12>` | Tanaris (`161`, `Tanaris`, `0.6422, 0.5326`) |
| **The Mechanar** | `172` | `192` | `554` | `730` | `TheMechanar` | `2` | `TheMechanar<1..2>_<1..12>` | Netherstorm (`479`, `Netherstorm`, `0.7062, 0.6980`) |
| **The Botanica** | `173` | `191` | `553` | `729` | `TheBotanica` | `1` | `TheBotanica1_<1..12>` | Netherstorm (`479`, `Netherstorm`, `0.7175, 0.5496`) |
| **The Arcatraz** | `174` | `190` | `552` | `731` | `TheArcatraz` | `3` | `TheArcatraz<1..3>_<1..12>` | Netherstorm (`479`, `Netherstorm`, `0.7438, 0.5775`) |
| **Magisters' Terrace** | `198` | `201` | `585` | `798` | `MagistersTerrace` | `2` | `MagistersTerrace<1..2>_<1..12>` | Isle of Quel'Danas (`499`, `Sunwell`, `0.6122, 0.3091`) |

- **Random TBC Dungeons:** `259` = *Random Burning Crusade Dungeon* (Normal), `260` = *Random Burning Crusade Heroic* (Heroic).
- **Holiday Event (TBC):** `286` = *The Frost Lord Ahune* (`MapID 547`, The Slave Pens).

---

### 4.3 Wrath of the Lich King 5-Player LFG Dungeons (All 16 Dungeons)

*(All 16 WotLK dungeons have native `WorldMapAreaID`s and native `Interface\WorldMap\*` tiles in stock 3.3.5a!)*

| Dungeon Name | Normal `LFGDungeonID` | Heroic `LFGDungeonID` | `MapID` | Native `WMA ID` | `mapFile` (`GetMapInfo`) | Floors | `DUNGEON_FLOOR_*` (`GlobalStrings.lua`) | Outdoor Zone (`WMA ID`, `mapFile`, Portal `x, y`) |
|---|---:|---:|---:|---:|---|---:|---|---|
| **Utgarde Keep** | `202` | `242` | `574` | `523` | `UtgardeKeep` | `3` | `UTGARDEKEEP1..3` | Howling Fjord (`491`, `HowlingFjord`, `0.5730, 0.4685`) |
| **The Nexus** | `225` | `226` | `576` | `520` | `TheNexus` | `1` | `THENEXUS1` | Borean Tundra (`486`, `BoreanTundra`, `0.2751, 0.2604`) |
| **Azjol-Nerub** | `204` | `241` | `601` | `533` | `AzjolNerub` | `3` | `AZJOLNERUB1..3` | Dragonblight (`488`, `Dragonblight`, `0.2593, 0.5086`) |
| **Ahn'kahet: The Old Kingdom** | `218` | `219` | `619` | `522` | `Ahnkahet` | `1` | `AHNKAHET1` | Dragonblight (`488`, `Dragonblight`, `0.2848, 0.5174`) |
| **Drak'Tharon Keep** | `214` | `215` | `600` | `534` | `DrakTharonKeep` | `2` | `DRAKTHARONKEEP1..2` | Grizzly Hills (`490`, `0.1748, 0.2122`) / Zul'Drak (`496`, `0.2860, 0.8695`) |
| **The Violet Hold** | `220` | `221` | `608` | `536` | `VioletHold` | `1` | `VIOLETHOLD1` | Dalaran (`504`, `Dalaran`, fl 1 `0.6681, 0.6825`) / Crystalsong (`510`, `0.3473, 0.4481`) |
| **Gundrak** | `216` | `217` | `604` | `530` | `Gundrak` | `1` | `GUNDRAK1` | Zul'Drak (`496`, `ZulDrak`, N `0.7614, 0.2099`, S `0.8131, 0.2904`) |
| **Halls of Stone** | `208` | `213` | `599` | `526` | `Ulduar77` | `1` | `ULDUAR771` | The Storm Peaks (`495`, `TheStormPeaks`, `0.3953, 0.2691`) |
| **Halls of Lightning** | `207` | `212` | `602` | `525` | `HallsofLightning` | `2` | `HALLSOFLIGHTNING1..2` | The Storm Peaks (`495`, `TheStormPeaks`, `0.4537, 0.2140`) |
| **The Oculus** | `206` | `211` | `578` | `528` | `Nexus80` | `4` | `NEXUS801..4` | Borean Tundra (`486`, `BoreanTundra`, `0.2728, 0.2320`) |
| **The Culling of Stratholme** | `209` | `210` | `595` | `521` | `CoTStratholme` | `2` *(Terrain)* | `COTSTRATHOLME0..1` | Tanaris (`161`, `Tanaris`, `0.6422, 0.5326`) |
| **Utgarde Pinnacle** | `203` | `205` | `575` | `524` | `UtgardePinnacle` | `2` | `UTGARDEPINNACLE1..2` | Howling Fjord (`491`, `HowlingFjord`, `0.5725, 0.4663`) |
| **Trial of the Champion** | `245` | `249` | `650` | `542` | `TheArgentColiseum` | `1` | `THEARGENTCOLISEUM1` | Icecrown (`492`, `IcecrownGlacier`, `0.7418, 0.2007`) |
| **The Forge of Souls** | `251` | `252` | `632` | `601` | `TheForgeofSouls` | `1` | `THEFORGEOFSOULS1` | Icecrown (`492`, `IcecrownGlacier`, `0.5487, 0.8982`) |
| **Pit of Saron** | `253` | `254` | `658` | `602` | `PitofSaron` | `1` | `PITOFSARON1` | Icecrown (`492`, `IcecrownGlacier`, `0.5476, 0.9172`) |
| **Halls of Reflection** | `255` | `256` | `668` | `603` | `HallsofReflection` | `1` | `HALLSOFREFLECTION1` | Icecrown (`492`, `IcecrownGlacier`, `0.5533, 0.9084`) |

- **Terrain Map Note (`CoTStratholme`, `WMA 521`):** `DungeonUsesTerrainMap()` is `true` (`defFloor = -1`). Floor 1 tiles are `CoTStratholme1..12` (`DUNGEON_FLOOR_COTSTRATHOLME0 = "The Road to Stratholme"`); Floor 2 tiles are `CoTStratholme1_1..12` (`DUNGEON_FLOOR_COTSTRATHOLME1 = "Stratholme City"`).
- **Random WotLK Dungeons:** `261` = *Random Lich King Dungeon* (Normal), `262` = *Random Lich King Heroic* (Heroic).

---

### 4.4 Reference Table: Classic, TBC, & WotLK Raids (`LFGDungeons` / `WorldMapArea` / `WDM`)

| Expansion | Raid Name | `LFGDungeonID`s | `MapID` | `WMA ID` *(WDM / Native)* | `mapFile` | Floors | Outdoor Zone (`WMA ID`, Portal `x, y`) |
|---|---|---|---:|---:|---|---:|---|
| Classic | **Molten Core** | `48` (40) | `409` | `696` *(WDM)* | `MoltenCore` | `1` | Burning Steppes (`29`, `0.2903, 0.2719`) |
| Classic | **Zul'Gurub** | `42` (20) | `309` | `697` *(WDM)* | `ZulGurub` | `0` *(flat)* | Stranglethorn Vale (`37`, `0.5391, 0.1757`) |
| Classic | **Blackwing Lair** | `50` (40) | `469` | `755` *(WDM)* | `BlackwingLair` | `4` | Burning Steppes (`29`, `0.2903, 0.2719`) |
| Classic | **Ruins of Ahn'Qiraj** | `160` (20) | `509` | `717` *(WDM)* | `RuinsofAhnQiraj` | `0` *(flat)* | Silithus (`261`, `0.29, 0.92`) |
| Classic | **Temple of Ahn'Qiraj** | `161` (40) | `531` | `766` *(WDM)* | `AhnQiraj` | `3` | Silithus (`261`, `0.29, 0.92`) |
| TBC | **Karazhan** | `175` (10) | `532` | `799` *(WDM)* | `Karazhan` | `17` | Deadwind Pass (`32`, `0.4689, 0.7475`) |
| TBC | **Gruul's Lair** | `177` (25) | `565` | `776` *(WDM)* | `GruulsLair` | `1` | Blade's Edge Mountains (`475`, `0.6857, 0.2429`) |
| TBC | **Magtheridon's Lair** | `176` (25) | `544` | `779` *(WDM)* | `MagtheridonsLair` | `1` | Hellfire Peninsula (`465`, `0.4671, 0.5274`) |
| TBC | **Serpentshrine Cavern** | `194` (25) | `548` | `780` *(WDM)* | `CoilfangReservoir` | `1` | Zangarmarsh (`467`, `0.5041, 0.4137`) |
| TBC | **Tempest Keep (The Eye)** | `193` (25) | `550` | `782` *(WDM)* | `TempestKeep` | `1` | Netherstorm (`479`, `0.7371, 0.6375`) |
| TBC | **Hyjal Summit** | `195` (25) | `534` | `775` *(WDM)* | `CoTMountHyjal` | `0` *(flat)* | Tanaris (`161`, `0.6422, 0.5326`) |
| TBC | **Black Temple** | `196` (25) | `564` | `796` *(WDM)* | `BlackTemple` | `8` *(Terrain)* | Shadowmoon Valley (`473`, `0.7105, 0.4642`) |
| TBC | **Zul'Aman** | `197` (10) | `568` | `781` *(WDM)* | `ZulAman` | `0` *(flat)* | Ghostlands (`463`, `0.7832, 0.6276`) |
| TBC | **Sunwell Plateau** | `199` (25) | `580` | `789` *(WDM)* | `SunwellPlateau` | `2` *(Terrain)* | Isle of Quel'Danas (`499`, `0.4424, 0.4567`) |
| WotLK | **Naxxramas** | `159` (10), `227` (25) | `533` | `535` *(Native)* | `Naxxramas` | `6` | Dragonblight (`488`, `0.8728, 0.5099`) |
| WotLK | **The Obsidian Sanctum** | `224` (10), `238` (25) | `615` | `531` *(Native)* | `TheObsidianSanctum` | `1` | Dragonblight (`488`, `0.6001, 0.5688`) |
| WotLK | **The Eye of Eternity** | `223` (10), `237` (25) | `616` | `527` *(Native)* | `TheEyeofEternity` | `1` | Borean Tundra (`486`, `0.2748, 0.2687`) |
| WotLK | **Vault of Archavon** | `239` (10), `240` (25) | `624` | `532` *(Native)* | `VaultofArchavon` | `1` | Wintergrasp (`501`, `0.5009, 0.1183`) |
| WotLK | **Ulduar** | `243` (10), `244` (25) | `603` | `529` *(Native)* | `Ulduar` | `6` *(Terrain)* | The Storm Peaks (`495`, `0.4157, 0.1798`) |
| WotLK | **Trial of the Crusader** | `246` (10N), `247` (10H), `248` (25N), `250` (25H) | `649` | `543` *(Native)* | `TheArgentColiseum` | `2` | Icecrown (`492`, `0.7542, 0.2181`) |
| WotLK | **Onyxia's Lair** | `46` (10), `257` (25) | `249` | `718` *(WDM)* | `OnyxiasLair` | `1` | Dustwallow Marsh (`141`, `0.5259, 0.7672`) |
| WotLK | **Icecrown Citadel** | `279` (10), `280` (25) | `631` | `604` *(Native)* | `IcecrownCitadel` | `8` | Icecrown (`492`, `0.5315, 0.8498`) |
| WotLK | **The Ruby Sanctum** | `293` (10), `294` (25) | `724` | `609` *(Native)* | `TheRubySanctum` | `0` *(flat)* | Dragonblight (`488`, `0.6118, 0.5279`) |

---

## 5. Verification of Core 3.3.5a APIs (`SetPortraitToTexture`, `PlayerModel`, `GameTooltip`, `SavedInstances`)

| API / Method | 3.3.5a Status | Verified Evidence & Critical Constraints |
|---|---|---|
| **`SetPortraitToTexture(texture, path)`** | **Verified Present** | Used in `LFDFrame.lua:601, 609`, `AlertFrames.lua:90, 144`, `MailFrame.lua:227`, `ContainerFrame.lua:504`. Accepts a `Texture` object or global texture frame name string. **CRITICAL LIMIT:** Texture files **must be `<= 64x64` pixels**; larger textures throw `"Texture is not 64x64 pixels"`. Also note **`SetPortraitZoom()` does NOT exist in 3.3.5a** (post-3.3.5a). |
| **`PlayerModel:SetCreature(creatureID)`** | **Verified Present** | Verified in `PetPaperDollFrame.lua:444` (`CompanionModelFrame:SetCreature(creatureID)` where `CompanionModelFrame` is `<DressUpModel>`, inheriting `<PlayerModel>` -> `<Model>`). Takes **1 argument** `(creatureID)` in 3.3.5a. *(Note: `SetDisplayInfo(displayID)` and optional 2nd arg `displayID` on `SetCreature` were added later; `SetUnit()` / `SetCreature()` are the 3.3.5a model setters.)* |
| **`Model:SetCamera(cameraIndex)`** | **Verified Present** | Defined on `Model` (inherited by `PlayerModel`): `0` = facial portrait camera (non-rotatable), `1` = frontal full-body view (rotatable), `2` = movable camera (`0,0,0`). Pair with `Model_OnLoad` / `SetRotation(rad)` / `SetPosition(z,x,y)` / `SetFacing(rad)` (`UIParent.lua:2824-2865`). |
| **`GameTooltip:SetHyperlink(link)`** | **Verified Present** | Used in `PetPaperDollFrame.lua:336` (`"spell:"..id`), `WatchFrame.lua:512` (quest link), `StaticPopup.xml:291` (`self.link`), `ItemRef.lua:183`. Supports `"item:"..itemID` or full `"item:id:0:0:0:0:0:0:0"` strings. Calling `SetHyperlink("item:"..id)` on a hidden tooltip triggers server cache population for `GetItemInfo(id)`. **CRITICAL:** `GameTooltip:SetItemByID()` and `GET_ITEM_INFO_RECEIVED` do **NOT** exist in 3.3.5a; always validate item IDs and throttle queries (e.g., `>= 0.08s` interval) so invalid IDs are never spammed to the server. |
| **`GetSavedInstanceEncounterInfo(idx, encIdx)`** | **NOT in Stock 3.3.5a** *(Added Patch 4.0.1)* | Absent from all 406 files in `wowgaming/3.3.5-interface-files`; `warcraft.wiki.gg` confirms **Added in Patch 4.0.1**. Stock 3.3.5a `RaidFrame.lua:131` only calls `GetNumSavedInstances()` and 10-return `GetSavedInstanceInfo(index)` (`instanceName, instanceID, instanceReset, instanceDifficulty, locked, extended, instanceIDMostSig, isRaid, maxPlayers, difficultyName`; returns 11 & 12 `numEncounters, encounterProgress` were also added in 4.0.1). Likewise, `GetLFGDungeonEncounterInfo` was added in **4.3.0** (`3.3.5a` only has `GetLFGProposalEncounter(i)` in `LFDFrame.lua:658`). **Implementation Rule:** Always feature-gate `if type(GetSavedInstanceEncounterInfo) == "function"` (only populated if a custom server/backport provides it) and use `GetSavedInstanceInfo()` + `COMBAT_LOG_EVENT_UNFILTERED` (`UNIT_DIED` matching `boss.npcID`) persisted in `RetailJournal335DB`. |
