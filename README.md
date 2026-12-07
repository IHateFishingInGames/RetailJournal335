# RetailJournal335 (WoW 3.3.5a Adventure Guide & Dungeon Map)

Retail-style Adventure Guide (Encounter Journal) and interactive Dungeon Map Boss Portrait Pins for **World of Warcraft 3.3.5a** (`## Interface: 30300`, Build `12340`, pure Blizzlike data).

## Screenshots

### Dungeon Browser (Classic, TBC & WotLK)
![Dungeon Browser](Docs/screenshots/01_browse_view.jpg)

### Boss Loot Tables, Abilities & Role Filters
![Boss Loot & Role Filters](Docs/screenshots/02_boss_loot.jpg)

### Global Search (Dungeons, Bosses & Items)
![Global Search](Docs/screenshots/03_search.png)

### Interactive Dungeon Map & Boss Pins
![Dungeon Map](Docs/screenshots/04_dungeon_map.jpg)

### World Map Multi-Wing Portal Selector
![World Map Hub Selector](Docs/screenshots/05_worldmap_hub.jpg)

## Features
- **All 61 LFG Dungeons (Classic, TBC, WotLK)**: Complete Classic dungeon & wing roster (29 entries), all 16 Burning Crusade dungeons (Normal & Heroic), and all 16 Wrath of the Lich King dungeons (Normal & Heroic), displayed as a 2-column browse grid with 61 dungeon photo banners.
- **Unified Circular Boss Portrait Pins & Boss Icons Scaling**: 306 unified circular boss portraits framed in an antique-gold ring across the Boss Roster, Boss Header (with a `[3D]` `PlayerModel:SetCreature` toggle), embedded **Dungeon Map** tab, and `WorldMapDetailFrame` (with `Boss icons` `-` / `+` scale controls, multi-floor switching, and defeated badges).
- **World Map Multi-Wing & Hub Selector**: Clustered portal hubs (such as **Dire Maul**, **Scarlet Monastery**, **Maraudon**, **Blackrock Mountain**, **Stratholme**, **Caverns of Time**, **Hellfire Citadel**, **Coilfang Reservoir**, and **Frozen Halls**) open a wing/dungeon selector menu with direct `[Map]` preview or Journal jump, paired with a top-left World Map wing switcher bar on shared dungeon maps.
- **Click Boss Portrait -> Loot Table + Role-Badged Buttons**: Clicking any boss portrait opens that boss's Normal/Heroic loot table alongside **Tank / Healer / Damage** role-badged loot filters, role-badged encounter mechanic chips & abilities tab, WotLK talent spec auto-detection (`GetTalentTabInfo`), and optional **Lower Armor** toggle.
- **Parchment Dungeon Floor Maps + `WDM-patch` Auto-Detection**: Automatically renders native WotLK/WDM tiles when present and falls back seamlessly to 143 bundled 512x512 parchment floor maps (3:2 canvas) across Classic, TBC, and WotLK dungeons on stock 3.3.5a clients.
- **Safe 3.3.5a Item Cache**: Instant rendering from 2,373 pre-baked Blizzlike item entries with throttled `GameTooltip:SetHyperlink` cache warming (zero `GET_ITEM_INFO_RECEIVED` / `SetItemByID` errors).

## Installation
1. Extract `RetailJournal335-addon.zip` (or copy the addon folder without `tools/` and `tests/`) into:
   `<Your WoW 3.3.5a Folder>\Interface\AddOns\RetailJournal335\`
2. Verify `RetailJournal335.toc` sits at `Interface\AddOns\RetailJournal335\RetailJournal335.toc`.
3. In-game, enable **Retail Journal 335** on the character select AddOns menu.

## Controls & Commands
- **Keybind**: `Shift-J` (configurable in Key Bindings -> *Retail Journal 335*)
- **Minimap Button**: Left-click toggles the Adventure Guide; Right-click jumps to your current dungeon; Drag to reposition.
- **World Map Button**: Click **Adventure Guide** in the top-right corner of the World Map.
- **Slash Commands**:
  - `/ej` or `/rj` or `/journal` — Toggle Adventure Guide
  - `/rj <dungeon>` — Jump directly to a dungeon
  - `/rj search <item or boss>` — Search across all 2,373 items, 306 bosses, and 61 dungeons
  - `/rj minimap` — Toggle minimap icon
  - `/rj reset` — Reset frame and minimap positions
