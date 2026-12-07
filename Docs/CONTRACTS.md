# RetailJournal335 Shared Architecture Contracts (WoW 3.3.5a / Interface 30300)

All Lua files MUST be valid **Lua 5.1** and start with:
```lua
local addonName, ns = ...
```
Never use APIs introduced after Patch 3.3.5a (`GET_ITEM_INFO_RECEIVED`, `GetPrimaryTalentTree`, `GetSpecialization`, `GameTooltip:SetItemByID`, `SetPortraitZoom`, `EJ_*`, `C_*`).

## 1. Cross-Module API Contracts

### `ns.Events` (defined in `Core.lua`)
- `ns.Events:Register(eventName, callback)`
- `ns.Events:Fire(eventName, ...)`
- Standard internal events:
  - `"ITEM_CACHED"` `(itemID)`
  - `"LOCKOUT_UPDATED"` `()`
  - `"SELECTION_CHANGED"` `(instanceID, bossID, difficulty, activeTab)`

### `ns.ItemCache` (defined in `Modules/ItemCache.lua`)
- `ns.ItemCache:GetItemData(itemID)` -> returns `{ id, name, link, quality, icon, ilvl, equipLoc, subClass, classMask, roleMask, cached }` (merges live `GetItemInfo(itemID)` over `ns.Data.ItemMeta[itemID]` fallback so UI never renders blank!).
- `ns.ItemCache:WarmItem(itemID)` / `ns.ItemCache:WarmList(itemIDList)` -> rate-limited hidden `GameTooltip:SetHyperlink("item:"..id)` queue (guarded against invalid IDs, max 1 query per 0.08s).
- `ns.ItemCache:ShowTooltip(ownerFrame, itemID, anchor)` -> safely sets `GameTooltip` using cached hyperlink or fallback metadata while warming uncached item and refreshing when ready.

### `ns.SpecFilter` (defined in `Modules/SpecFilter.lua`)
- `ns.SpecFilter:GetPlayerClassAndSpec()` -> returns `classToken, tabIndex` via `UnitClass("player")` + `GetTalentTabInfo(i, false, false, GetActiveTalentGroup())`.
- `ns.SpecFilter:MatchesItem(itemMeta, filterState)` -> `filterState = { roleMask, classToken, specTab, slotKey, includeLowerArmor }`.

### `ns.LockoutTracker` (defined in `Modules/LockoutTracker.lua`)
- `ns.LockoutTracker:IsBossDefeated(instanceID, bossID, difficulty)` -> boolean.
- `ns.LockoutTracker:GetInstanceProgress(instanceID, difficulty)` -> `defeatedCount, totalCount`.
- Uses `GetSavedInstanceInfo` / `GetSavedInstanceEncounterInfo` (if populated by server) + `COMBAT_LOG_EVENT_UNFILTERED` (`UNIT_DIED` matching `boss.npcID`) stored in `RetailJournal335DB`.

### `ns.WorldMapHook` (defined in `Modules/WorldMapHook.lua`)
- `ns.WorldMapHook:HasWDM()` -> boolean (checks if Classic/TBC dungeon maps exist natively via `WDM-patch` or custom client files).
- `ns.WorldMapHook:RefreshPins()` -> updates boss portrait pins on `WorldMapDetailFrame` for active map & floor.
- `ns.WorldMapHook:HighlightBoss(instanceID, bossID)` -> switches WorldMap to instance + floor and pulses that boss portrait pin.

### `ns.DungeonMapView` (defined in `Modules/DungeonMapView.lua`)
- `ns.DungeonMapView:Create(parent)` -> returns embedded map widget matching `WorldMap` interaction, supporting native WotLK `Interface\WorldMap\<mapFile>\<mapFile><floor>_1..12` tiles, WDM tiles if present, or bundled `Textures/Maps/*.tga` fallback floor schematics, with circular **boss portrait pins** (`SetPortraitToTexture` + `BossPinRing.tga`). Clicking any boss portrait pin calls `ns.UI:OpenEncounter(instanceID, bossID, "loot")`.

### `ns.UI` (defined in `Core.lua` / `UI/MainFrame.lua`)
- `ns.UI:Open()` / `ns.UI:Close()` / `ns.UI:Toggle()`
- `ns.UI:OpenInstance(instanceID, tab)`
- `ns.UI:OpenEncounter(instanceID, bossID, tab, highlightItemID)` -> opens Journal, selects instance & boss, shows Loot table + **Role-Badged buttons** (`Tank`, `Healer`, `Damage`, `All`), and optionally highlights an item from Search.

## 2. ItemMeta Compact Format (`Data/ItemMeta.lua`)
`ns.Data.ItemMeta[itemID] = { name, quality, icon, ilvl, equipLoc, subClass, classMask, roleMask }`
- `quality`: `0=Poor, 1=Common, 2=Uncommon, 3=Rare, 4=Epic, 5=Legendary`
- `icon`: filename under `Interface\Icons\` (e.g. `"INV_Sword_122"`)
- `roleMask`: bitmask of `1=Tank, 2=Healer, 4=Damage` (combinable, e.g., `7` for mounts/tokens/all).

## 3. Texture Paths (`Textures/`)
All custom textures must be uncompressed **32-bit RGBA `.tga`** with **power-of-two dimensions** (`64x64`, `128x128`, `256x256`, `512x512`, `1024x512`):
- `Textures/UI/BossPinRing` (64x64 circular gold/silver portrait frame)
- `Textures/UI/BossPinHighlight` (64x64 circular golden hover/selected glow)
- `Textures/UI/BossDefeatedBadge` (32x32 green check / skull X badge)
- `Textures/UI/PortalDungeon` (64x64 blue swirl dungeon entrance pin)
- `Textures/UI/JournalBg` (512x512 dark parchment/slate panel texture)
- `Textures/UI/InstanceCardBorder` (256x128 instance browse card frame)
- `Textures/Maps/<instance_id>_<floor>` (512x512 or 1024x512 crisp dungeon layout floor textures for Classic & TBC fallback maps)
