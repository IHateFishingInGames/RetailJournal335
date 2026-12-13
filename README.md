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
- **All 61 LFG Dungeons & 23 Raids (Classic, TBC, WotLK)**: Complete Classic dungeon & raid roster (29 dungeons + 5 raids), Burning Crusade (16 dungeons + 9 raids), and Wrath of the Lich King (16 dungeons + 9 raids), with `All / Dungeons / Raids` filters and 84 zone banners.
- **LFG Boss Kill Order Guide (All 61 Dungeons)**: Dedicated **LFG Reward Order** view, roster step badges (`1`, `2`, `LFG`), Dungeon Map step pins, unlock gate/altar/orb notes, and clear **Optional / Heroic / Rare** skippable boss markers showing the fastest route to the Random Dungeon Finder completion reward.
- **Full Multi-Language Support (`enUS` / `ruRU` / `esES` / `esMX`)**: Complete English, Russian, and Spanish UI, instances, bosses, titles, spells, and LFG routes with an instant header language selector (no `/reload` required).
- **Full Multi-Difficulty Raid Support (`10N / 25N / 10H / 25H`)**: Supports Classic 20/40-player raids, TBC 10/25-player raids, WotLK `10N / 25N` raids (Naxxramas, Ulduar with Hard Mode notes, Obsidian Sanctum, Eye of Eternity, Vault of Archavon, Onyxia), and 4-difficulty raids (Trial of the Crusader, Icecrown Citadel, Ruby Sanctum), including dynamic difficulty lockout tracking.
- **Unified Circular Boss Portrait Pins & Boss Icons Scaling**: 459 unified circular boss portraits framed in an antique-gold ring across the Boss Roster, Boss Header, embedded **Dungeon Map** tab, and `WorldMapDetailFrame` (with `Boss icons` `-` / `+` scale controls, multi-floor switching, and defeated badges).
- **World Map Multi-Wing & Hub Selector**: Clustered portal hubs (such as **Blackrock Mountain**, **Dire Maul**, **Scarlet Monastery**, **Maraudon**, **Stratholme**, **Caverns of Time**, **Ahn'Qiraj**, **Hellfire Citadel**, **Coilfang Reservoir**, **Tempest Keep**, **Wyrmrest Temple**, and **Frozen Halls**) open an instance selector menu with `[Raid]` tags and direct `[Map]` preview or Journal jump.
- **Click Boss Portrait -> Loot Table + Role-Badged Buttons**: Clicking any boss portrait opens that boss's difficulty-filtered loot table alongside **Tank / Healer / Damage** role-badged loot filters, role-badged encounter mechanic chips & abilities tab, WotLK talent spec auto-detection (`GetTalentTabInfo`), and optional **Lower Armor** toggle.
- **Parchment Floor Maps + `WDM-patch` Auto-Detection + Clean 3.3.5a Hygiene**: Automatically renders native WotLK/WDM tiles when present and falls back cleanly to 213 bundled BLP2 parchment floor maps (`143` dungeon + `70` raid), with `InCombatLockdown`-safe hooks, zero idle `OnUpdate` polling, zero post-3.3.5 APIs, and zero leaked globals.
- **Safe 3.3.5a Item Cache**: Instant rendering from 6,705 pre-baked Blizzlike item entries with throttled `GameTooltip:SetHyperlink` cache warming (zero `GET_ITEM_INFO_RECEIVED` / `SetItemByID` errors).

## Installation
1. Extract `RetailJournal335-addon.zip` (or copy the addon folder without `tools/` and `tests/`) into:
   `<Your WoW 3.3.5a Folder>\Interface\AddOns\RetailJournal335\`
2. Verify `RetailJournal335.toc` sits at `Interface\AddOns\RetailJournal335\RetailJournal335.toc`.
3. In-game, enable **Retail Journal 335** on the character select AddOns menu.

## Controls & Commands
- **Keybind**: `Shift-J` (configurable in Key Bindings -> *Retail Journal 335*)
- **Minimap Button**: Left-click toggles the Adventure Guide; Right-click jumps to your current dungeon or raid; Drag to reposition.
- **World Map Button**: Click **Adventure Guide** in the top-right corner of the World Map.
- **Slash Commands**:
  - `/ej` or `/rj` or `/journal` — Toggle Adventure Guide
  - `/rj <instance>` — Jump directly to a dungeon or raid
  - `/rj search <item or boss>` — Search across all 6,705 items, 459 bosses, and 84 instances
  - `/rj minimap` — Toggle minimap icon
  - `/rj reset` — Reset frame and minimap positions
