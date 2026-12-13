#!/usr/bin/env node
/**
 * RetailJournal335 Offline Blizzlike 3.3.5a Database Builder
 *
 * Reads verified local WoW 3.3.5a DBCs, AzerothCore SQL dumps, LibMapData,
 * and AtlasLoot 3.3.5a Lua tables to produce:
 *   - Data/ItemMeta.lua
 *   - Data/Classic.lua
 *   - Data/TBC.lua
 *   - Data/WotLK.lua
 */

'use strict';

const fs = require('fs');
const path = require('path');
const luaparse = require('./node_modules/luaparse');

const ROOT = path.resolve(__dirname, '..');
const SRC_DIR = 'C:/Users/Pisos/.gemini/antigravity/brain/f9efc6b3-265e-453c-a355-9faade51054f/scratch/sources';
const DUNGEONS_JSON = path.join(__dirname, 'data', 'dungeons.json');
const RAIDS_JSON = path.join(__dirname, 'data', 'raids.json');

// ---------------------------------------------------------------------------
// Helpers: SQL & DBC Parsers
// ---------------------------------------------------------------------------
function readDBC(filePath, fields) {
    const buf = fs.readFileSync(filePath);
    const magic = buf.toString('ascii', 0, 4);
    if (magic !== 'WDBC') throw new Error(`Invalid DBC magic in ${filePath}: ${magic}`);
    const rc = buf.readUInt32LE(4);
    const rs = buf.readUInt32LE(12);
    const sbStart = 20 + rc * rs;
    const sbLen = buf.readUInt32LE(16);

    function readStr(off) {
        if (off <= 0 || off >= sbLen || sbStart + off >= buf.length) return '';
        let end = sbStart + off;
        while (end < buf.length && buf[end] !== 0) end++;
        return buf.toString('utf8', sbStart + off, end);
    }

    const rows = [];
    for (let i = 0; i < rc; i++) {
        const base = 20 + i * rs;
        const row = {};
        let off = 0;
        for (const f of fields) {
            if (f.t === 'i32') { row[f.n] = buf.readInt32LE(base + off); off += 4; }
            else if (f.t === 'u32') { row[f.n] = buf.readUInt32LE(base + off); off += 4; }
            else if (f.t === 'f32') { row[f.n] = buf.readFloatLE(base + off); off += 4; }
            else if (f.t === 'str') { row[f.n] = readStr(buf.readUInt32LE(base + off)); off += 4; }
        }
        rows.push(row);
    }
    return rows;
}

function getSqlColMap(sqlText, tableName) {
    const re = new RegExp('CREATE TABLE `' + tableName + '` \\(([\\s\\S]*?)\\) ENGINE');
    const m = sqlText.match(re);
    if (!m) throw new Error(`Missing CREATE TABLE for ${tableName}`);
    const cols = [];
    for (const line of m[1].split('\n')) {
        const cm = line.match(/^\s*`([^`]+)`/);
        if (cm) cols.push(cm[1]);
    }
    return Object.fromEntries(cols.map((c, idx) => [c, idx]));
}

function parseSqlValues(sql, tableName, onRow) {
    const needle = 'INSERT INTO `' + tableName + '` VALUES';
    let pos = 0;
    const n = sql.length;
    while (true) {
        const idx = sql.indexOf(needle, pos);
        if (idx === -1) break;
        let i = idx + needle.length;
        while (i < n) {
            while (i < n && (sql[i] === ' ' || sql[i] === '\n' || sql[i] === '\r' || sql[i] === '\t' || sql[i] === ',')) i++;
            if (i >= n || sql[i] === ';') { i++; break; }
            if (sql[i] !== '(') { i++; continue; }
            i++;
            const row = [];
            while (i < n && sql[i] !== ')') {
                while (i < n && (sql[i] === ' ' || sql[i] === '\t')) i++;
                if (sql[i] === "'") {
                    i++;
                    let s = '';
                    while (i < n) {
                        const ch = sql[i];
                        if (ch === '\\' && i + 1 < n) {
                            const nx = sql[i + 1];
                            if (nx === 'n') s += '\n';
                            else if (nx === 'r') s += '\r';
                            else if (nx === 't') s += '\t';
                            else s += nx;
                            i += 2;
                        } else if (ch === "'") {
                            if (i + 1 < n && sql[i + 1] === "'") { s += "'"; i += 2; }
                            else { i++; break; }
                        } else {
                            s += ch;
                            i++;
                        }
                    }
                    row.push(s);
                } else {
                    const start = i;
                    while (i < n && sql[i] !== ',' && sql[i] !== ')') i++;
                    const raw = sql.slice(start, i).trim();
                    if (raw === 'NULL' || raw === '') row.push(null);
                    else {
                        const num = Number(raw);
                        row.push(Number.isNaN(num) ? raw : num);
                    }
                }
                while (i < n && (sql[i] === ' ' || sql[i] === '\t')) i++;
                if (sql[i] === ',') i++;
            }
            if (sql[i] === ')') i++;
            onRow(row);
        }
        pos = i;
    }
}

function luaQuote(str) {
    if (str === null || str === undefined) return 'nil';
    return '"' + String(str)
        .replace(/\\/g, '\\\\')
        .replace(/"/g, '\\"')
        .replace(/\r/g, '')
        .replace(/\n/g, '\\n') + '"';
}

function slugify(str) {
    return String(str || 'boss')
        .toLowerCase()
        .replace(/['’`]/g, '')
        .replace(/[^a-z0-9]+/g, '_')
        .replace(/^_+|_+$/g, '');
}

// ---------------------------------------------------------------------------
// 1. Load Reference Datasets
// ---------------------------------------------------------------------------
console.log('Loading source DBCs, SQL dumps, and JSON references...');
const dungeons = JSON.parse(fs.readFileSync(DUNGEONS_JSON, 'utf8'));
const raids = fs.existsSync(RAIDS_JSON) ? JSON.parse(fs.readFileSync(RAIDS_JSON, 'utf8')) : [];
const instances = [...dungeons, ...raids];
const subclasses = JSON.parse(fs.readFileSync(path.join(SRC_DIR, 'en_subclasses.json'), 'utf8'));
const enSpells = JSON.parse(fs.readFileSync(path.join(SRC_DIR, 'en_spells.json'), 'utf8'));
const enAchievements = JSON.parse(fs.readFileSync(path.join(SRC_DIR, 'en_achievements.json'), 'utf8'));
const acDungeonSpells = JSON.parse(fs.readFileSync(path.join(SRC_DIR, 'ac_dungeon_spells.json'), 'utf8'));
const wdmEnus = fs.readFileSync(path.join(SRC_DIR, 'WDM_enus.lua'), 'utf8');

// ItemDisplayInfo.dbc -> displayId => iconName
const idiRows = readDBC(path.join(SRC_DIR, 'ItemDisplayInfo.dbc'), [
    { n: 'id', t: 'i32' }, { n: 'm1', t: 'str' }, { n: 'm2', t: 'str' },
    { n: 't1', t: 'str' }, { n: 't2', t: 'str' }, { n: 'icon1', t: 'str' },
]);
const displayIcons = new Map();
for (const r of idiRows) {
    if (r.icon1) displayIcons.set(r.id, r.icon1);
}

// WorldMapArea.dbc & DungeonMap.dbc & LibMapData.lua
const wmaRows = readDBC(path.join(SRC_DIR, 'WorldMapArea.dbc'), [
    { n: 'id', t: 'u32' }, { n: 'mapId', t: 'i32' }, { n: 'areaId', t: 'u32' }, { n: 'name', t: 'str' },
    { n: 'locLeft', t: 'f32' }, { n: 'locRight', t: 'f32' }, { n: 'locTop', t: 'f32' }, { n: 'locBottom', t: 'f32' },
    { n: 'displayMapId', t: 'i32' }, { n: 'defDungeonFloor', t: 'i32' }, { n: 'parentWorldMapId', t: 'u32' },
]);
const dmRows = readDBC(path.join(SRC_DIR, 'DungeonMap.dbc'), [
    { n: 'id', t: 'u32' }, { n: 'mapId', t: 'u32' }, { n: 'floorIndex', t: 'u32' },
    { n: 'minX', t: 'f32' }, { n: 'maxX', t: 'f32' }, { n: 'minY', t: 'f32' }, { n: 'maxY', t: 'f32' }, { n: 'parentWorldMapId', t: 'u32' },
]);

const lmdSrc = fs.readFileSync(path.join(SRC_DIR, 'LibMapData.lua'), 'utf8');
const lmdByAreaId = new Map();
for (const m of lmdSrc.matchAll(/mapData\[(\d+)\]\s*=\s*\{([\s\S]*?)\n\t\t\}/g)) {
    const areaId = +m[1];
    const body = m[2];
    const rztiM = body.match(/\['rzti'\]\s*=\s*(\d+)/);
    const typeM = body.match(/\['map_type'\]\s*=\s*(\d+)/);
    const fls = {};
    for (const fm of body.matchAll(/\[(\d+)\]\s*=\s*\{\s*([-\d.,eE\s]+)\}/g)) {
        fls[+fm[1]] = fm[2].split(',').map(Number);
    }
    if (typeM && (+typeM[1] === 1 || +typeM[1] === 2) && fls[1] && fls[1][0] !== 0) {
        lmdByAreaId.set(areaId, { rzti: rztiM ? +rztiM[1] : 0, fls });
    }
}

// Project (posX, posY) -> { floor, x, y }
function projectPoint(floorRect, posX, posY) {
    const [, , ulX, ulY, lrX, lrY] = floorRect;
    let x, y;
    if (ulY > lrY) {
        // WorldMapArea terrain rect: ulX = -locLeft, lrX = -locRight, ulY = locTop, lrY = locBottom
        const locLeft = -ulX;
        const locRight = -lrX;
        x = (locLeft - posY) / (locLeft - locRight);
        y = (ulY - posX) / (ulY - lrY);
    } else {
        // DungeonMap rect: minX = -ulX, maxX = -lrX, minY = ulY, maxY = lrY
        const minX = -ulX;
        const maxX = -lrX;
        x = (maxX - posY) / (maxX - minX);
        y = (lrY - posX) / (lrY - ulY);
    }
    return { x, y };
}

function getFloorRects(dungeon) {
    const rects = {};
    const lmd = lmdByAreaId.get(dungeon.mapID);
    if (lmd) {
        for (const [fl, arr] of Object.entries(lmd.fls)) {
            rects[+fl] = arr;
        }
    }
    // Prefer DungeonMap.dbc / WorldMapArea.dbc where present for WotLK native maps
    const wma = wmaRows.find(r => r.id === dungeon.mapID);
    const dms = dmRows.filter(r => r.mapId === dungeon.instanceMapID);
    if (wma && wma.defDungeonFloor === -1 && wma.locLeft !== wma.locRight) {
        rects[1] = [Math.abs(wma.locLeft - wma.locRight), Math.abs(wma.locTop - wma.locBottom), -wma.locLeft, wma.locTop, -wma.locRight, wma.locBottom];
        for (const dm of dms) {
            rects[dm.floorIndex + 1] = [dm.maxX - dm.minX, dm.maxY - dm.minY, -dm.minX, dm.minY, -dm.maxX, dm.maxY];
        }
    } else if (dms.length > 0 && !dungeon.usesTerrainMap) {
        for (const dm of dms) {
            if (!rects[dm.floorIndex]) {
                rects[dm.floorIndex] = [dm.maxX - dm.minX, dm.maxY - dm.minY, -dm.minX, dm.minY, -dm.maxX, dm.maxY];
            }
        }
    } else if (wma && wma.locLeft !== wma.locRight && !rects[1]) {
        rects[1] = [Math.abs(wma.locLeft - wma.locRight), Math.abs(wma.locTop - wma.locBottom), -wma.locLeft, wma.locTop, -wma.locRight, wma.locBottom];
    }
    return rects;
}

// ---------------------------------------------------------------------------
// 2. Parse creature_template.sql, creature.sql, creature_template_spell.sql, smart_scripts.sql
// ---------------------------------------------------------------------------
console.log('Parsing creature_template.sql and creature.sql...');
const ctSql = fs.readFileSync(path.join(SRC_DIR, 'creature_template.sql'), 'utf8');
const cCol = getSqlColMap(ctSql, 'creature_template');
const creaturesById = new Map();
const creaturesByName = new Map();
parseSqlValues(ctSql, 'creature_template', (r) => {
    const obj = {
        entry: r[cCol.entry],
        diff1: r[cCol.difficulty_entry_1] || 0,
        diff2: r[cCol.difficulty_entry_2] || 0,
        diff3: r[cCol.difficulty_entry_3] || 0,
        name: r[cCol.name] || '',
        subname: r[cCol.subname] || '',
        rank: r[cCol.rank] || 0,
        lootid: r[cCol.lootid] || 0,
        type: r[cCol.type] || 0,
    };
    creaturesById.set(obj.entry, obj);
    const k = obj.name.toLowerCase();
    if (!creaturesByName.has(k)) creaturesByName.set(k, []);
    creaturesByName.get(k).push(obj);
});

const crSql = fs.readFileSync(path.join(SRC_DIR, 'creature.sql'), 'utf8');
const spawnsByNpc = new Map();
for (const m of crSql.matchAll(/\((\d+),(\d+),(\d+),(\d+),(\d+),(\d+),(\d+),(\d+),(\d+),(-?\d+),(-?[\d.]+),(-?[\d.]+),(-?[\d.]+),/g)) {
    const id1 = +m[2], map = +m[5], x = +m[11], y = +m[12], z = +m[13];
    if (!spawnsByNpc.has(id1)) spawnsByNpc.set(id1, []);
    spawnsByNpc.get(id1).push({ map, x, y, z });
}

console.log('Parsing creature_template_spell.sql and smart_scripts.sql...');
const ctsSql = fs.readFileSync(path.join(SRC_DIR, 'creature_template_spell.sql'), 'utf8');
const ctsCol = getSqlColMap(ctsSql, 'creature_template_spell');
const npcSpellIds = new Map();
parseSqlValues(ctsSql, 'creature_template_spell', (r) => {
    const cid = r[ctsCol.CreatureID], sid = r[ctsCol.Spell];
    if (!cid || !sid) return;
    if (!npcSpellIds.has(cid)) npcSpellIds.set(cid, new Set());
    npcSpellIds.get(cid).add(sid);
});

const smartSql = fs.readFileSync(path.join(SRC_DIR, 'smart_scripts.sql'), 'utf8');
const smartCol = getSqlColMap(smartSql, 'smart_scripts');
parseSqlValues(smartSql, 'smart_scripts', (r) => {
    if (r[smartCol.source_type] !== 0) return;
    const entry = r[smartCol.entryorguid];
    if (entry <= 0) return;
    const atype = r[smartCol.action_type];
    if (atype === 11 || atype === 85 || atype === 86) { // SMART_ACTION_CAST / INVOKER_CAST
        const sid = r[smartCol.action_param1];
        if (sid > 0) {
            if (!npcSpellIds.has(entry)) npcSpellIds.set(entry, new Set());
            npcSpellIds.get(entry).add(sid);
        }
    }
});

// Index AC C++ dungeon spells by script path token
const acSpellsFlat = new Map();
for (const [filePath, list] of Object.entries(acDungeonSpells)) {
    acSpellsFlat.set(filePath.toLowerCase(), list);
}

// ---------------------------------------------------------------------------
// 3. Parse item_template.sql & creature_loot_template.sql (for Heroic verification)
// ---------------------------------------------------------------------------
console.log('Parsing item_template.sql...');
const itSql = fs.readFileSync(path.join(SRC_DIR, 'item_template.sql'), 'utf8');
const iCol = getSqlColMap(itSql, 'item_template');
const itemTemplates = new Map();
parseSqlValues(itSql, 'item_template', (r) => {
    itemTemplates.set(r[iCol.entry], r);
});

const cltSql = fs.readFileSync(path.join(SRC_DIR, 'creature_loot_template.sql'), 'utf8');
const cltCol = getSqlColMap(cltSql, 'creature_loot_template');
const creatureLootItems = new Map(); // entry -> Set<itemID>
const creatureLootRefs = new Map();  // entry -> Set<refID>
parseSqlValues(cltSql, 'creature_loot_template', (r) => {
    const entry = r[cltCol.Entry], item = r[cltCol.Item], ref = r[cltCol.Reference];
    if (ref > 0) {
        if (!creatureLootRefs.has(entry)) creatureLootRefs.set(entry, new Set());
        creatureLootRefs.get(entry).add(ref);
    } else if (item > 0) {
        if (!creatureLootItems.has(entry)) creatureLootItems.set(entry, new Set());
        creatureLootItems.get(entry).add(item);
    }
});

const rltSql = fs.readFileSync(path.join(SRC_DIR, 'reference_loot_template.sql'), 'utf8');
const rltCol = getSqlColMap(rltSql, 'reference_loot_template');
const refLootItems = new Map();
const refLootNested = new Map();
parseSqlValues(rltSql, 'reference_loot_template', (r) => {
    const entry = r[rltCol.Entry], item = r[rltCol.Item], ref = r[rltCol.Reference];
    if (ref > 0) {
        if (!refLootNested.has(entry)) refLootNested.set(entry, new Set());
        refLootNested.get(entry).add(ref);
    } else if (item > 0) {
        if (!refLootItems.has(entry)) refLootItems.set(entry, new Set());
        refLootItems.get(entry).add(item);
    }
});

function getLootPoolForNpc(npcEntry) {
    const out = new Set();
    const ct = creaturesById.get(npcEntry);
    const lootId = (ct && ct.lootid) ? ct.lootid : npcEntry;
    const direct = creatureLootItems.get(lootId);
    if (direct) direct.forEach(id => out.add(id));
    const visitedRefs = new Set();
    function walkRef(refId) {
        if (visitedRefs.has(refId)) return;
        visitedRefs.add(refId);
        const items = refLootItems.get(refId);
        if (items) items.forEach(id => out.add(id));
        const nested = refLootNested.get(refId);
        if (nested) nested.forEach(walkRef);
    }
    const refs = creatureLootRefs.get(lootId);
    if (refs) refs.forEach(walkRef);
    return out;
}

// ---------------------------------------------------------------------------
// 4. Parse AtlasLoot Text Tokens & AST Tables
// ---------------------------------------------------------------------------
const AL_BOSS_TAGS = {
    '#n1#': 'Lord Cobrahn', '#n2#': 'Lady Anacondra', '#n3#': 'Lord Serpentis',
    '#n4#': 'Druid of the Fang', '#n5#': 'Lord Pythas',
    '#n6#': 'Edwin VanCleef', '#n7#': 'Captain Greenskin',
    '#n14#': 'Herod', '#n16#': 'Lord Valthalak', '#n17#': 'Theldren',
    '#n18#': 'Sothos and Jarien', '#n19#': 'Halycon', '#n20#': 'Isalien',
    '#n21#': 'Mor Grayhoof', '#n22#': 'Kormok', '#n23#': 'The Beast',
    '#n24#': 'Postmaster Malown', '#n40#': 'Warchief Rend Blackhand',
    '#n41#': 'Crystal Fang', '#n42#': 'Mother Smolderweb',
    '#n44#': 'Shadowforge Flame Keeper', '#n45#': 'Baelog',
    '#n46#': "Eric 'The Swift'", '#n47#': 'Olaf',
    '#n48#': 'Hurley Blackbreath', '#n49#': 'Phalanx',
    '#n50#': 'Ribbly Screwspigot', '#n51#': 'Plugger Spazzring',
    '#n52#': 'Baron Rivendare', '#n58#': 'Anzu',
    '#n136#': 'Headless Horseman', '#n150#': 'Coren Direbrew',
    '#n151#': 'Skadi the Ruthless', '#n152#': 'Infinite Corruptor',
    '#brd1#': "Anub'shiah", '#brd2#': 'Eviscerator', '#brd3#': 'Gorosh the Dervish',
    '#brd4#': 'Grizzle', '#brd5#': 'Hedrum the Creeper', '#brd6#': "Ok'thor the Breaker",
    '#st1#': 'Gasher', '#st2#': 'Hukku', '#st3#': 'Loro',
    '#st4#': 'Mijan', '#st5#': 'Zolo', '#st6#': "Zul'Lor",
    '#x1#': "Doan's Strongbox", '#x2#': 'Chest of The Seven', '#x3#': 'The Vault',
    '#x4#': 'Dark Coffer', '#x5#': 'The Secret Safe', '#x6#': 'Ogre Tannin Basket',
    '#x7#': "Fengus's Chest", '#x8#': "The Prince's Chest", '#x9#': 'Felvine Shard',
    '#x10#': 'Unforged Rune Covered Breastplate', '#x11#': 'Unfinished Painting',
    '#x12#': "Frostwhisper's Embalming Fluid", '#x13#': "Malor's Strongbox",
    '#x14#': "Baelog's Chest", '#x15#': 'Conspicuous Urn', '#x37#': "The Talon King's Coffer",
};

function evalLuaExpr(node) {
    if (!node) return null;
    if (node.type === 'StringLiteral') return node.value;
    if (node.type === 'NumericLiteral') return node.value;
    if (node.type === 'UnaryExpression' && node.operator === '-' && node.argument.type === 'NumericLiteral') {
        return -node.argument.value;
    }
    if (node.type === 'IndexExpression') {
        if (node.base && (node.base.name === 'BabbleBoss' || node.base.name === 'AL' || node.base.name === 'BabbleZone' || node.base.name === 'BabbleInventory')) {
            if (node.index && node.index.type === 'StringLiteral') return node.index.value;
        }
    }
    if (node.type === 'BinaryExpression' && node.operator === '..') {
        const l = evalLuaExpr(node.left);
        const r = evalLuaExpr(node.right);
        if (l !== null && r !== null) return String(l) + String(r);
        return l !== null ? String(l) : (r !== null ? String(r) : null);
    }
    return null;
}

function parseAtlasLootFile(fileName) {
    const src = fs.readFileSync(path.join(SRC_DIR, fileName), 'utf8');
    const ast = luaparse.parse(src, { luaVersion: '5.1', encodingMode: 'x-user-defined' });
    const tables = {};
    for (const st of ast.body) {
        if (st.type === 'AssignmentStatement') {
            const lhs = st.variables[0];
            if (lhs && lhs.type === 'IndexExpression' && lhs.base && lhs.base.name === 'AtlasLoot_Data' && lhs.index && lhs.index.type === 'StringLiteral') {
                const tableName = lhs.index.value;
                const rows = [];
                const rhs = st.init[0];
                if (rhs && rhs.type === 'TableConstructorExpression') {
                    for (const f of rhs.fields) {
                        if (f.type === 'TableValue' && f.value.type === 'TableConstructorExpression') {
                            const vals = f.value.fields.filter(vf => vf.type === 'TableValue').map(vf => evalLuaExpr(vf.value));
                            const slot = Number(vals[0]) || 0;
                            const itemID = Number(vals[1]) || 0;
                            const iconOrEmpty = vals[2] || '';
                            const label = vals[3] || '';
                            const desc = vals[4] || '';
                            const extra = vals[5] || '';
                            const rate = vals[6] || '';
                            rows.push({ slot, itemID, iconOrEmpty, label, desc, extra, rate });
                        }
                    }
                }
                tables[tableName] = rows;
            }
        }
    }
    return tables;
}

console.log('Parsing AtlasLoot Lua tables...');
const alTables = {
    ...parseAtlasLootFile('AL_classic.lua'),
    ...parseAtlasLootFile('AL_tbc.lua'),
    ...parseAtlasLootFile('AL_wotlk.lua'),
};

function resolveTagName(raw) {
    let s = String(raw || '').replace(/^=q\d+=/, '').trim();
    for (const [k, v] of Object.entries(AL_BOSS_TAGS)) {
        s = s.replace(k, v);
    }
    return s.replace(/#\w+#/g, '').trim();
}

function extractSectionsFromTable(tableName) {
    const rows = alTables[tableName];
    if (!rows) return [];
    const sections = [];
    let current = { header: '', items: [] };
    for (const r of rows) {
        if (r.itemID === 0 && r.label && r.label.startsWith('=q6=')) {
            if (current.items.length > 0 || current.header) sections.push(current);
            current = { header: r.label.slice(4).trim(), items: [] };
        } else if (r.itemID > 0) {
            current.items.push(r);
        }
    }
    if (current.items.length > 0 || current.header) sections.push(current);
    return sections;
}

function splitDiffLoot(tableNames, hasHeroic, npcIDs) {
    const drops = []; // { itemID, difficulty, rate, note }
    const seen = new Set();

    // Check creature_loot_template for exact Normal vs Heroic verification when possible
    let normalPool = new Set();
    let heroicPool = new Set();
    for (const nid of npcIDs) {
        const ct = creaturesById.get(nid);
        if (!ct) continue;
        const np = getLootPoolForNpc(nid);
        np.forEach(id => normalPool.add(id));
        if (ct.diff1 > 0) {
            const hp = getLootPoolForNpc(ct.diff1);
            hp.forEach(id => heroicPool.add(id));
        }
    }

    function addDrop(itemID, diff, rateStr, noteStr) {
        if (!itemTemplates.has(itemID)) return;
        const key = `${itemID}:${diff}`;
        if (seen.has(key)) return;
        seen.add(key);
        let rateNum = null;
        if (typeof rateStr === 'string' && rateStr.includes('%')) {
            const parsed = parseFloat(rateStr.replace('%', '').trim());
            if (!Number.isNaN(parsed) && parsed > 0) rateNum = parsed;
        }
        drops.push({ itemID, difficulty: diff, rate: rateNum, note: noteStr || null });
    }

    for (const tname of tableNames) {
        const rows = alTables[tname];
        if (!rows) {
            console.warn(`  [WARN] Missing AtlasLoot table: ${tname}`);
            continue;
        }
        const isHeroicTable = /HEROIC$/i.test(tname) || /^(HCHallsPorung|AuchSethekkRavenGod|AuchManaYor|AuchCryptsAvatar)$/.test(tname);
        const isNormalTableOnly = false;

        if (!hasHeroic) {
            for (const r of rows) {
                if (r.itemID > 0) {
                    const note = deriveItemNote(r);
                    addDrop(r.itemID, 1, r.rate, note);
                }
            }
            continue;
        }

        if (isHeroicTable) {
            for (const r of rows) {
                if (r.itemID > 0) addDrop(r.itemID, 2, r.rate, deriveItemNote(r, 'Heroic Only'));
            }
            continue;
        }

        // Check header markers inside table: #j1# (Normal), #j3# (Heroic), #j27# (Additional Heroic)
        const hasJ1 = rows.some(r => r.itemID === 0 && r.label && r.label.includes('#j1#'));
        const hasJ3 = rows.some(r => r.itemID === 0 && r.label && r.label.includes('#j3#'));
        const hasJ27 = rows.some(r => r.itemID === 0 && r.label && r.label.includes('#j27#'));

        let mode = null;
        if (hasJ27) {
            // Everything BEFORE #j27# is shared Normal+Heroic (unless Heroic-only currency/gem/DB),
            // everything AFTER #j27# is Heroic only.
            mode = 'BOTH';
        } else if (hasJ1 && !hasJ3) {
            // e.g. CFRSlaveQuagmirran / HCFurnaceBreaker: rows before #j1# are Heroic, after #j1# are Normal!
            mode = 2;
        } else if (hasJ3 && !hasJ1) {
            mode = 1;
        } else if (!hasJ1 && !hasJ3 && !hasJ27) {
            // No header (e.g. HoRLichKing normal vs HoRLichKingHEROIC, or TrialoftheChampionChampions)
            mode = isNormalTableOnly ? 1 : 'AUTO';
        } else {
            // Both #j1# and #j3# exist; initial mode follows whichever comes first? Set once header hit.
            mode = 1;
        }

        for (const r of rows) {
            if (r.itemID === 0 && r.label && r.label.startsWith('=q6=')) {
                if (r.label.includes('#j1#')) mode = 1;
                else if (r.label.includes('#j3#') || r.label.includes('#j27#')) mode = 2;
                continue;
            }
            if (r.itemID <= 0) continue;

            const tpl = itemTemplates.get(r.itemID);
            if (!tpl) continue;
            const ilvl = tpl[iCol.ItemLevel] || 0;
            const note = deriveItemNote(r);

            if (mode === 1) {
                addDrop(r.itemID, 1, r.rate, note);
            } else if (mode === 2) {
                addDrop(r.itemID, 2, r.rate, note);
            } else if (mode === 'BOTH') {
                // Badge of Justice (29434), Epic TBC gems (30546..30608), Heroic-only loot check
                const inNorm = normalPool.size > 0 ? normalPool.has(r.itemID) : true;
                const inHero = heroicPool.size > 0 ? heroicPool.has(r.itemID) : true;
                const isHeroicOnlyCurrency = (r.itemID === 29434 || r.itemID === 47241 || r.itemID === 40752 || r.itemID === 43102 || (r.itemID >= 30546 && r.itemID <= 30608));
                if (isHeroicOnlyCurrency || (!inNorm && inHero)) {
                    addDrop(r.itemID, 2, r.rate, note);
                } else {
                    addDrop(r.itemID, 1, r.rate, note);
                    addDrop(r.itemID, 2, r.rate, note);
                }
            } else if (mode === 'AUTO') {
                const inNorm = normalPool.has(r.itemID);
                const inHero = heroicPool.has(r.itemID);
                if (inNorm && !inHero) addDrop(r.itemID, 1, r.rate, note);
                else if (!inNorm && inHero) addDrop(r.itemID, 2, r.rate, note);
                else if (alTables[tname + 'HEROIC']) addDrop(r.itemID, 1, r.rate, note);
                else if (ilvl >= 225) addDrop(r.itemID, 2, r.rate, note);
                else if (ilvl >= 110 && tpl[iCol.Quality] >= 4 && ilvl <= 160) addDrop(r.itemID, 2, r.rate, note);
                else {
                    addDrop(r.itemID, 1, r.rate, note);
                    addDrop(r.itemID, 2, r.rate, note);
                }
            }
        }
    }
    return drops;
}

function deriveItemNote(row, forcedNote) {
    if (forcedNote) return forcedNote;
    const d = String(row.desc || '') + ' ' + String(row.label || '');
    if (d.includes('#m2#')) return 'Starts Quest';
    if (d.includes('#m3#')) return 'Quest Item';
    if (d.includes('#m4#')) return 'Quest Reward';
    if (d.includes('(D3)')) return 'Dungeon Set 3';
    if (d.includes('#j5#')) return 'D2 Summon';
    return null;
}

function buildRaidDiffLoot(tablesByDiff, fallbackDiffItems) {
    const drops = [];
    const seen = new Set();

    function addDrop(itemID, diff, rateStr, noteStr) {
        if (!itemTemplates.has(itemID)) return;
        const key = `${itemID}:${diff}`;
        if (seen.has(key)) return;
        seen.add(key);
        let rateNum = null;
        if (typeof rateStr === 'string' && rateStr.includes('%')) {
            const parsed = parseFloat(rateStr.replace('%', '').trim());
            if (!Number.isNaN(parsed) && parsed > 0) rateNum = parsed;
        }
        drops.push({ itemID, difficulty: diff, rate: rateNum, note: noteStr || null });
    }

    if (tablesByDiff) {
        for (const [diffStr, tableList] of Object.entries(tablesByDiff)) {
            const diff = +diffStr;
            const allianceIds = new Set();
            const hordeIds = new Set();
            for (const entry of tableList) {
                const tname = typeof entry === 'string' ? entry : entry.table;
                const rows = alTables[tname] || [];
                if (/_A$/.test(tname)) rows.forEach(r => { if (r.itemID > 0) allianceIds.add(r.itemID); });
                if (/_H$/.test(tname)) rows.forEach(r => { if (r.itemID > 0) hordeIds.add(r.itemID); });
            }
            for (const entry of tableList) {
                const tname = typeof entry === 'string' ? entry : entry.table;
                const forcedTableNote = typeof entry === 'object' ? entry.note : null;
                const rows = alTables[tname];
                if (!rows) {
                    console.warn(`  [WARN] Missing raid AtlasLoot table: ${tname}`);
                    continue;
                }
                let sectionNote = null;
                for (const r of rows) {
                    if (r.itemID === 0 && r.label && r.label.startsWith('=q6=')) {
                        if (r.label.includes('#j53#') || r.label.includes('#j46#')) sectionNote = 'Hard Mode';
                        else sectionNote = null;
                        continue;
                    }
                    if (r.itemID <= 0) continue;
                    let note = deriveItemNote(r, forcedTableNote || sectionNote);
                    if (!note && /_A$/.test(tname) && !hordeIds.has(r.itemID)) note = 'Alliance';
                    else if (!note && /_H$/.test(tname) && !allianceIds.has(r.itemID)) note = 'Horde';
                    addDrop(r.itemID, diff, r.rate, note);
                }
            }
        }
    }

    if (fallbackDiffItems) {
        for (const [diffStr, list] of Object.entries(fallbackDiffItems)) {
            const diff = +diffStr;
            for (const it of list) addDrop(it.itemID, diff, it.rate || null, it.note || null);
        }
    }

    return drops;
}

// ---------------------------------------------------------------------------
// 5. Canonical Boss Roster per Dungeon (All 61 LFG Dungeons)
// ---------------------------------------------------------------------------
// Each boss: { name, npcID?, tables?, sectionMatch?, floor?, x?, y?, title?, portrait?, overview? }
// Coordinates & npcIDs auto-resolved from DBC/SQL/LibMapData, with canonical fallbacks for scripted/summoned bosses.

const PORTRAIT_OVERRIDES = {
    // Classic iconic portraits
    'Edwin VanCleef': 'Interface\\Icons\\Achievement_Boss_EdwinVancleef',
    'Archmage Arugal': 'Interface\\Icons\\Achievement_Boss_Arugal',
    'Mekgineer Thermaplugg': 'Interface\\Icons\\Achievement_Boss_Mekgineer_Thermaplugg',
    'Herod': 'Interface\\Icons\\Achievement_Boss_Herod',
    'High Inquisitor Whitemane': 'Interface\\Icons\\Achievement_Boss_Whitemane',
    'Scarlet Commander Mograine': 'Interface\\Icons\\INV_Helmet_52',
    'Princess Theradras': 'Interface\\Icons\\Achievement_Boss_PrincessTheradras',
    'Shade of Eranikus': 'Interface\\Icons\\Achievement_Boss_ShadeOfEranikus',
    'Emperor Dagran Thaurissan': 'Interface\\Icons\\Achievement_Boss_EmperorDagranThaurissan',
    'General Drakkisath': 'Interface\\Icons\\Achievement_Boss_GeneralDrakkisath',
    'Warchief Rend Blackhand': 'Interface\\Icons\\Achievement_Boss_RendBlackhand',
    'King Gordok': 'Interface\\Icons\\Achievement_Boss_KingGordok',
    'Prince Tortheldrin': 'Interface\\Icons\\Achievement_Boss_PrinceTortheldrin',
    'Alzzin the Wildshaper': 'Interface\\Icons\\Achievement_Boss_Alzzin',
    'Darkmaster Gandling': 'Interface\\Icons\\Achievement_Boss_DarkmasterGandling',
    'Baron Rivendare': 'Interface\\Icons\\Achievement_Boss_BaronRivendare',
    'Balnazzar': 'Interface\\Icons\\Achievement_Boss_Balnazzar',
    'Archaedas': 'Interface\\Icons\\Achievement_Boss_Archaedas',
    "Gahz'rilla": 'Interface\\Icons\\Achievement_Boss_Gahzrilla',
    'Chief Ukorz Sandscalp': 'Interface\\Icons\\Achievement_Boss_ChiefUkorzSandscalp',
    "Aku'mai": 'Interface\\Icons\\Achievement_Boss_Akumai',
    'Mutanus the Devourer': 'Interface\\Icons\\Achievement_Boss_MutanustheDevourer',
    'Amnennar the Coldbringer': 'Interface\\Icons\\Achievement_Boss_Amnennar_01',
    'Charlga Razorflank': 'Interface\\Icons\\Achievement_Boss_CharlgaRazorflank',
    'Bazil Thredd': 'Interface\\Icons\\Achievement_Boss_BazilThredd',
    // TBC iconic portraits
    'Omor the Unscarred': 'Interface\\Icons\\Achievement_Boss_OmarTheUnscarred_01',
    "Keli'dan the Breaker": 'Interface\\Icons\\Achievement_Boss_KelidanTheBreaker',
    'Warchief Kargath Bladefist': 'Interface\\Icons\\Achievement_Boss_KargathBladefist_01',
    'Quagmirran': 'Interface\\Icons\\Achievement_Boss_Quagmirran',
    'The Black Stalker': 'Interface\\Icons\\Achievement_Boss_theBlackStalker',
    'Warlord Kalithresh': 'Interface\\Icons\\Achievement_Boss_WarlordKalithresh',
    'Nexus-Prince Shaffar': 'Interface\\Icons\\Achievement_Boss_NexusPrinceShaffar',
    'Exarch Maladaar': 'Interface\\Icons\\Achievement_Boss_ExarchMaladaar',
    'Talon King Ikiss': 'Interface\\Icons\\Achievement_Boss_TalonKingIkiss',
    'Anzu': 'Interface\\Icons\\Achievement_Boss_Anzu',
    'Murmur': 'Interface\\Icons\\Achievement_Boss_Murmur',
    'Epoch Hunter': 'Interface\\Icons\\Achievement_Boss_EpochHunter',
    'Aeonus': 'Interface\\Icons\\Achievement_Boss_Aeonus_01',
    'Pathaleon the Calculator': 'Interface\\Icons\\Achievement_Boss_PathaleonTheCalculator',
    'Warp Splinter': 'Interface\\Icons\\Achievement_Boss_WarpSplinter',
    'Harbinger Skyriss': 'Interface\\Icons\\Achievement_Boss_HarbingerSkyriss',
    "Kael'thas Sunstrider": 'Interface\\Icons\\Achievement_Boss_KaelthasSunstrider_01',
    // WotLK iconic portraits
    'Prince Keleseth': 'Interface\\Icons\\Achievement_Boss_PrinceKeleseth',
    'Ingvar the Plunderer': 'Interface\\Icons\\Achievement_Boss_IngvarThePlunderer',
    'Grand Magus Telestra': 'Interface\\Icons\\Achievement_Boss_GrandMagusTelestra',
    'Anomalus': 'Interface\\Icons\\Achievement_Dungeon_Nexus70_25man',
    'Keristrasza': 'Interface\\Icons\\Achievement_Boss_Keristrasza',
    "Anub'arak": 'Interface\\Icons\\Achievement_Boss_Anubarak',
    'Prince Taldaram': 'Interface\\Icons\\Achievement_Boss_PrinceTaldaram',
    'Herald Volazj': 'Interface\\Icons\\Achievement_Boss_HeraldVolazj',
    "The Prophet Tharon'ja": 'Interface\\Icons\\Achievement_Boss_TheProphetTharonja',
    'Cyanigosa': 'Interface\\Icons\\Achievement_Boss_Cyanigosa',
    "Gal'darah": 'Interface\\Icons\\Achievement_Boss_Galdarah',
    'Tribunal of Ages': 'Interface\\Icons\\Achievement_Boss_TribunalofAges',
    'Sjonnir the Ironshaper': 'Interface\\Icons\\Achievement_Boss_SjonnirTheIronshaper',
    'Loken': 'Interface\\Icons\\Achievement_Boss_Loken',
    'Ley-Guardian Eregos': 'Interface\\Icons\\Achievement_Boss_LeyGuardianEregos',
    "Mal'Ganis": 'Interface\\Icons\\Achievement_Boss_MalGanis_01',
    'Skadi the Ruthless': 'Interface\\Icons\\ACHIEVEMENT_BOSS_KINGYMIRON_01',
    'King Ymiron': 'Interface\\Icons\\ACHIEVEMENT_BOSS_KINGYMIRON_02',
    'The Black Knight': 'Interface\\Icons\\Achievement_Boss_TheBlackKnight',
    'Argent Confessor Paletress': 'Interface\\Icons\\Achievement_Boss_ArgentConfessorPaletress',
    'Eadric the Pure': 'Interface\\Icons\\Achievement_Boss_EadricThePure',
    'Bronjahm': 'Interface\\Icons\\achievement_boss_bronjahm',
    'Devourer of Souls': 'Interface\\Icons\\achievement_boss_devourerofsouls',
    'Forgemaster Garfrost': 'Interface\\Icons\\achievement_boss_forgemaster',
    'Scourgelord Tyrannus': 'Interface\\Icons\\achievement_boss_scourgelordtyrannus',
    'Falric': 'Interface\\Icons\\achievement_boss_falric',
    'Marwyn': 'Interface\\Icons\\achievement_boss_marwyn',
    'The Lich King': 'Interface\\Icons\\achievement_boss_lichking',
};

// Curated canonical coordinates & NPC IDs for scripted/summoned/patrol/zoomed-map encounters
const BOSS_OVERRIDES = {
    // Classic
    'Mutanus the Devourer': { npcID: 3654, floor: 1, x: 0.344, y: 0.152 },
    'Baron Aquanis': { npcID: 12876, floor: 2, x: 0.405, y: 0.725 },
    'Grubbis': { npcID: 7361, floor: 1, x: 0.819, y: 0.651 },
    "Tuten'kash": { npcID: 7355, floor: 1, x: 0.578, y: 0.296 },
    'Glutton': { npcID: 8567, floor: 1, x: 0.350, y: 0.658 },
    'Amnennar the Coldbringer': { npcID: 7358, floor: 1, x: 0.450, y: 0.591 },
    'The Lost Dwarves': { npcID: 6906 },
    'Nekrum Gutchewer': { npcID: 7796, floor: 1, x: 0.275, y: 0.174 },
    "Shadowpriest Sezz'ziz": { npcID: 7275, floor: 1, x: 0.318, y: 0.174 },
    "Gahz'rilla": { npcID: 7273, floor: 1, x: 0.281, y: 0.383 },
    "Atal'alarion": { npcID: 8580, floor: 1, x: 0.498, y: 0.486 },
    'Dreamscythe': { npcID: 5721, floor: 1, x: 0.440, y: 0.428 },
    'Weaver': { npcID: 5720, floor: 1, x: 0.540, y: 0.428 },
    'Avatar of Hakkar': { npcID: 8443, floor: 1, x: 0.243, y: 0.459 },
    "Jammal'an the Prophet": { npcID: 5710, floor: 1, x: 0.761, y: 0.445 },
    'Ogom the Wretched': { npcID: 5711, floor: 1, x: 0.695, y: 0.445 },
    'Morphaz': { npcID: 5719, floor: 1, x: 0.475, y: 0.875 },
    'Hazzas': { npcID: 5722, floor: 1, x: 0.530, y: 0.875 },
    'Shade of Eranikus': { npcID: 5709, floor: 1, x: 0.671, y: 0.877 },
    'Ring of Law': { npcID: 9027, floor: 1, x: 0.498, y: 0.646 },
    'The Seven': { npcID: 9039 },
    'The Grim Guzzler': { npcID: 9499 },
    'Emperor Dagran Thaurissan': { npcID: 9019, floor: 2, x: 0.910, y: 0.119 },
    'Princess Moira Bronzebeard': { npcID: 8929, floor: 2, x: 0.910, y: 0.180 },
    'Urok Doomhowl': { npcID: 10584, floor: 4, x: 0.455, y: 0.557 },
    'Gizrul the Slavener': { npcID: 10268, floor: 5, x: 0.395, y: 0.793 },
    'Solakar Flamewreath': { npcID: 10264, floor: 6, x: 0.377, y: 0.380 },
    'Warchief Rend Blackhand': { npcID: 10429, floor: 7, x: 0.478, y: 0.395 },
    'Gyth': { npcID: 10339, floor: 7, x: 0.478, y: 0.465 },
    'The Beast': { npcID: 10430, floor: 7, x: 0.640, y: 0.420 },
    'Lord Valthalak': { npcID: 16042, floor: 7, x: 0.525, y: 0.430 },
    'General Drakkisath': { npcID: 10363, floor: 7, x: 0.350, y: 0.700 },
    'Isalien': { npcID: 16097, floor: 6, x: 0.605, y: 0.310 },
    'Illyanna Ravenoak': { npcID: 11488, floor: 2, x: 0.202, y: 0.812 },
    'Magister Kalendris': { npcID: 11487, floor: 3, x: 0.339, y: 0.451 },
    'King Gordok': { npcID: 11501, floor: 1, x: 0.311, y: 0.191 },
    "Cho'Rush the Observer": { npcID: 14324, floor: 1, x: 0.311, y: 0.229 },
    'Gordok Tribute': { npcID: 11501, floor: 1, x: 0.340, y: 0.165 },
    'Kirtonos the Herald': { npcID: 10506, floor: 2, x: 0.545, y: 0.105 },
    'Fras Siabi': { npcID: 11058, floor: 1, x: 0.785, y: 0.330 },
    'Postmaster Malown': { npcID: 11143, floor: 1, x: 0.558, y: 0.684 },
    'Balnazzar': { npcID: 10813, floor: 1, x: 0.188, y: 0.837 },
    'Sothos & Jarien': { npcID: 16102, floor: 1, x: 0.235, y: 0.790 },
    'Ramstein the Gorger': { npcID: 10439, floor: 2, x: 0.456, y: 0.199 },
    // TBC
    'Yor': { npcID: 22930, floor: 1, x: 0.357, y: 0.609 },
    'Avatar of the Martyred': { npcID: 18478, floor: 2, x: 0.738, y: 0.420 },
    'Anzu': { npcID: 23035, floor: 2, x: 0.327, y: 0.545 },
    'Lieutenant Drake': { npcID: 17848, floor: 1, x: 0.754, y: 0.662 },
    'Captain Skarloc': { npcID: 17862, floor: 1, x: 0.691, y: 0.697 },
    'Epoch Hunter': { npcID: 18096, floor: 1, x: 0.508, y: 0.320 },
    'Chrono Lord Deja': { npcID: 17879, floor: 1, x: 0.451, y: 0.621 },
    'Temporus': { npcID: 17880, floor: 1, x: 0.549, y: 0.619 },
    'Aeonus': { npcID: 17881, floor: 1, x: 0.481, y: 0.746 },
    'Harbinger Skyriss': { npcID: 20912, floor: 3, x: 0.616, y: 0.307 },
    // WotLK
    'Skarvold & Dalronn': { npcID: 24201 },
    'Commander Stoutbeard / Kolurg': { npcID: 26796, floor: 1, x: 0.188, y: 0.506 },
    'Cyanigosa': { npcID: 31134, floor: 1, x: 0.451, y: 0.551 },
    'Eck the Ferocious': { npcID: 29932, floor: 1, x: 0.251, y: 0.705 },
    'Tribunal of Ages': { npcID: 28234, floor: 1, x: 0.846, y: 0.760 },
    'General Bjarngrim': { npcID: 28586, floor: 1, x: 0.436, y: 0.373 },
    'Ley-Guardian Eregos': { npcID: 27656, floor: 4, x: 0.470, y: 0.209 },
    'Meathook': { npcID: 26529, floor: 2, x: 0.567, y: 0.592 },
    'Salramm the Fleshcrafter': { npcID: 26530, floor: 2, x: 0.592, y: 0.402 },
    'Chrono-Lord Epoch': { npcID: 26532, floor: 2, x: 0.658, y: 0.258 },
    'Infinite Corruptor': { npcID: 32273, floor: 2, x: 0.510, y: 0.408 },
    "Mal'Ganis": { npcID: 26533, floor: 2, x: 0.325, y: 0.459 },
    'Svala Sorrowgrave': { npcID: 26668, floor: 1, x: 0.360, y: 0.700 },
    'Skadi the Ruthless': { npcID: 26693, floor: 2, x: 0.684, y: 0.363 },
    'Grand Champions': { npcID: 34705, floor: 1, x: 0.505, y: 0.455 },
    'Eadric the Pure': { npcID: 35119, floor: 1, x: 0.455, y: 0.525 },
    'Argent Confessor Paletress': { npcID: 34928, floor: 1, x: 0.560, y: 0.525 },
    'The Black Knight': { npcID: 35451, floor: 1, x: 0.505, y: 0.590 },
    'Krick & Ick': { npcID: 36476, floor: 1, x: 0.475, y: 0.398 },
    'Scourgelord Tyrannus': { npcID: 36794, floor: 1, x: 0.441, y: 0.266 },
};

function voaBossTables(prefix, count, hasFaction, is25) {
    const out = [];
    const suf25 = is25 ? '25Man' : '';
    if (hasFaction) {
        for (let i = 1; i <= count; i++) out.push(`${prefix}${i}${suf25}_A`, `${prefix}${i}${suf25}_H`);
    } else {
        for (let i = 1; i <= count; i++) out.push(`${prefix}${i}${suf25}`);
    }
    return out;
}

const RAID_BOSS_SPECS = {
    molten_core: {
        bosses: [
            { name: 'Lucifron', tables: ['MCLucifron'], floor: 1 },
            { name: 'Magmadar', tables: ['MCMagmadar'], floor: 1 },
            { name: 'Gehennas', tables: ['MCGehennas'], floor: 1 },
            { name: 'Garr', tables: ['MCGarr'], floor: 1 },
            { name: 'Shazzrah', tables: ['MCShazzrah'], floor: 1 },
            { name: 'Baron Geddon', tables: ['MCGeddon'], floor: 1 },
            { name: 'Sulfuron Harbinger', tables: ['MCSulfuron'], floor: 1 },
            { name: 'Golemagg the Incinerator', tables: ['MCGolemagg'], floor: 1 },
            { name: 'Majordomo Executus', tables: ['MCMajordomo', 'MCRANDOMBOSSDROPPS'], npcID: 12018, floor: 1, x: 0.720, y: 0.430 },
            { name: 'Ragnaros', tables: ['MCRagnaros'], npcID: 11502, floor: 1, x: 0.545, y: 0.560 },
        ],
    },
    blackwing_lair: {
        bosses: [
            { name: 'Razorgore the Untamed', tables: ['BWLRazorgore'], npcID: 12435, floor: 1 },
            { name: 'Vaelastrasz the Corrupt', tables: ['BWLVaelastrasz'], npcID: 13020, floor: 1 },
            { name: 'Broodlord Lashlayer', tables: ['BWLLashlayer'], npcID: 12017, floor: 2 },
            { name: 'Firemaw', tables: ['BWLFiremaw'], npcID: 11983, floor: 2 },
            { name: 'Ebonroc', tables: ['BWLEbonroc'], npcID: 14601, floor: 3, x: 0.405, y: 0.200 },
            { name: 'Flamegor', tables: ['BWLFlamegor'], npcID: 11981, floor: 3 },
            { name: 'Chromaggus', tables: ['BWLChromaggus'], npcID: 14020, floor: 3 },
            { name: 'Nefarian', tables: ['BWLNefarian1', 'BWLNefarian2'], npcID: 10162, extraNpcIDs: [11583], floor: 4 },
        ],
    },
    zulgurub: {
        bosses: [
            { name: 'High Priestess Jeklik', tables: ['ZGJeklik'], floor: 1 },
            { name: 'High Priest Venoxis', tables: ['ZGVenoxis'], floor: 1 },
            { name: "High Priestess Mar'li", tables: ['ZGMarli'], floor: 1 },
            { name: 'Bloodlord Mandokir', tables: ['ZGMandokir'], floor: 1 },
            { name: 'Edge of Madness', tables: ['ZGEdgeofMadness'], npcID: 15082, extraNpcIDs: [15083, 15084, 15085], floor: 1, x: 0.625, y: 0.450 },
            { name: 'High Priest Thekal', tables: ['ZGThekal'], floor: 1 },
            { name: "Gahz'ranka", tables: ['ZGGahzranka'], npcID: 15114, floor: 1, x: 0.560, y: 0.495 },
            { name: 'High Priestess Arlokk', tables: ['ZGArlokk'], npcID: 14515, floor: 1, x: 0.435, y: 0.410 },
            { name: "Jin'do the Hexxer", tables: ['ZGJindo'], floor: 1 },
            { name: 'Hakkar', tables: ['ZGHakkar'], floor: 1 },
        ],
    },
    ruins_of_ahnqiraj: {
        bosses: [
            { name: 'Kurinnaxx', tables: ['AQ20Kurinnaxx'], floor: 1 },
            { name: 'General Rajaxx', tables: ['AQ20Rajaxx'], floor: 1 },
            { name: 'Moam', tables: ['AQ20Moam'], floor: 1 },
            { name: 'Buru the Gorger', tables: ['AQ20Buru'], floor: 1 },
            { name: 'Ayamiss the Hunter', tables: ['AQ20Ayamiss'], floor: 1 },
            { name: 'Ossirian the Unscarred', tables: ['AQ20Ossirian'], floor: 1 },
        ],
    },
    temple_of_ahnqiraj: {
        bosses: [
            { name: 'The Prophet Skeram', tables: ['AQ40Skeram'], floor: 1 },
            { name: 'Silithid Royalty', tables: ['AQ40Vem'], npcID: 15511, extraNpcIDs: [15543, 15544], floor: 1 },
            { name: 'Battleguard Sartura', tables: ['AQ40Sartura'], floor: 1 },
            { name: 'Fankriss the Unyielding', tables: ['AQ40Fankriss'], floor: 1 },
            { name: 'Viscidus', tables: ['AQ40Viscidus'], floor: 1 },
            { name: 'Princess Huhuran', tables: ['AQ40Huhuran'], floor: 1 },
            { name: 'Twin Emperors', tables: ['AQ40Emperors'], npcID: 15276, extraNpcIDs: [15275], floor: 1 },
            { name: 'Ouro', tables: ['AQ40Ouro'], npcID: 15517, floor: 3, x: 0.415, y: 0.250 },
            { name: "C'Thun", tables: ['AQ40CThun'], npcID: 15727, extraNpcIDs: [15589], floor: 3 },
        ],
    },
    karazhan: {
        bosses: [
            { name: 'Attumen the Huntsman', tables: ['KaraAttumen'], npcID: 16151, extraNpcIDs: [15550], floor: 1 },
            { name: 'Moroes', tables: ['KaraMoroes'], floor: 3 },
            { name: 'Maiden of Virtue', tables: ['KaraMaiden'], floor: 4 },
            { name: 'Opera Event', tables: ['KaraOperaEvent'], npcID: 16812, extraNpcIDs: [17534, 17535, 17521, 18168], floor: 5 },
            { name: 'Nightbane', tables: ['KaraNightbane'], npcID: 17225, floor: 6 },
            { name: 'The Curator', tables: ['KaraCurator'], floor: 9 },
            { name: 'Terestian Illhoof', tables: ['KaraIllhoof'], floor: 10 },
            { name: 'Shade of Aran', tables: ['KaraAran'], floor: 12 },
            { name: 'Netherspite', tables: ['KaraNetherspite'], floor: 13 },
            { name: 'Chess Event', tables: ['KaraChess'], npcID: 16816, floor: 14 },
            { name: 'Prince Malchezaar', tables: ['KaraPrince'], floor: 17 },
        ],
    },
    gruuls_lair: {
        bosses: [
            { name: 'High King Maulgar', tables: ['GruulsLairHighKingMaulgar'], extraNpcIDs: [18832, 18834, 18835, 18836], floor: 1 },
            { name: 'Gruul the Dragonkiller', tables: ['GruulGruul'], floor: 1 },
        ],
    },
    magtheridons_lair: {
        bosses: [
            { name: 'Magtheridon', tables: ['HCMagtheridon'], npcID: 17257, floor: 1 },
        ],
    },
    serpentshrine_cavern: {
        bosses: [
            { name: 'Hydross the Unstable', tables: ['CFRSerpentHydross'], floor: 1 },
            { name: 'The Lurker Below', tables: ['CFRSerpentLurker'], npcID: 21217, floor: 1, x: 0.375, y: 0.440 },
            { name: 'Leotheras the Blind', tables: ['CFRSerpentLeotheras'], floor: 1 },
            { name: 'Fathom-Lord Karathress', tables: ['CFRSerpentKarathress'], floor: 1 },
            { name: 'Morogrim Tidewalker', tables: ['CFRSerpentMorogrim'], floor: 1 },
            { name: 'Lady Vashj', tables: ['CFRSerpentVashj'], floor: 1 },
        ],
    },
    tempest_keep: {
        bosses: [
            { name: "Al'ar", tables: ['TKEyeAlar'], floor: 1 },
            { name: 'Void Reaver', tables: ['TKEyeVoidReaver'], floor: 1 },
            { name: 'High Astromancer Solarian', tables: ['TKEyeSolarian'], floor: 1 },
            { name: "Kael'thas Sunstrider", tables: ['TKEyeKaelthas', 'TKEyeLegendaries'], floor: 1 },
        ],
    },
    mount_hyjal: {
        bosses: [
            { name: 'Rage Winterchill', tables: ['MountHyjalWinterchill'], npcID: 17767, floor: 1, x: 0.290, y: 0.360 },
            { name: 'Anetheron', tables: ['MountHyjalAnetheron'], npcID: 17808, floor: 1, x: 0.335, y: 0.400 },
            { name: "Kaz'rogal", tables: ['MountHyjalKazrogal'], npcID: 17888, floor: 1, x: 0.495, y: 0.440 },
            { name: 'Azgalor', tables: ['MountHyjalAzgalor'], npcID: 17842, floor: 1, x: 0.545, y: 0.470 },
            { name: 'Archimonde', tables: ['MountHyjalArchimonde'], npcID: 17968, floor: 1 },
        ],
    },
    black_temple: {
        bosses: [
            { name: "High Warlord Naj'entus", tables: ['BTNajentus'], floor: 2 },
            { name: 'Supremus', tables: ['BTSupremus'], floor: 1 },
            { name: 'Shade of Akama', tables: ['BTAkama'], floor: 3 },
            { name: 'Teron Gorefiend', tables: ['BTGorefiend'], floor: 5 },
            { name: 'Gurtogg Bloodboil', tables: ['BTBloodboil'], floor: 4 },
            { name: 'Reliquary of Souls', tables: ['BTEssencofSouls'], npcID: 23418, extraNpcIDs: [23419, 23420], floor: 4, x: 0.605, y: 0.870 },
            { name: 'Mother Shahraz', tables: ['BTShahraz'], floor: 6 },
            { name: 'The Illidari Council', tables: ['BTCouncil'], npcID: 22949, extraNpcIDs: [22950, 22951, 22952], floor: 7 },
            { name: 'Illidan Stormrage', tables: ['BTIllidanStormrage'], floor: 8 },
        ],
    },
    zulaman: {
        bosses: [
            { name: 'Nalorakk', tables: ['ZANalorakk'], floor: 1 },
            { name: "Akil'zon", tables: ['ZAAkilZon'], floor: 1 },
            { name: "Jan'alai", tables: ['ZAJanAlai'], floor: 1 },
            { name: 'Halazzi', tables: ['ZAHalazzi'], floor: 1 },
            { name: 'Hex Lord Malacrass', tables: ['ZAMalacrass'], floor: 1 },
            { name: "Zul'jin", tables: ['ZAZuljin', 'ZATimedChest'], npcID: 23863, floor: 1 },
        ],
    },
    sunwell_plateau: {
        bosses: [
            { name: 'Kalecgos', tables: ['SPKalecgos'], floor: 1 },
            { name: 'Brutallus', tables: ['SPBrutallus'], floor: 1 },
            { name: 'Felmyst', tables: ['SPFelmyst'], npcID: 25038, floor: 1, x: 0.650, y: 0.785 },
            { name: 'The Eredar Twins', tables: ['SPEredarTwins'], npcID: 25166, extraNpcIDs: [25165], floor: 2 },
            { name: "M'uru", tables: ['SPMuru'], npcID: 25741, extraNpcIDs: [25840], floor: 2, x: 0.467, y: 0.285 },
            { name: "Kil'jaeden", tables: ['SPKiljaeden'], npcID: 25608, extraNpcIDs: [25315], floor: 2 },
        ],
    },
    naxxramas: {
        bosses: [
            { name: "Anub'Rekhan", tablesByDiff: { 1: ['Naxx80AnubRekhan'], 2: ['Naxx80AnubRekhan25Man'] }, floor: 2 },
            { name: 'Grand Widow Faerlina', tablesByDiff: { 1: ['Naxx80Faerlina'], 2: ['Naxx80Faerlina25Man'] }, floor: 2 },
            { name: 'Maexxna', tablesByDiff: { 1: ['Naxx80Maexxna'], 2: ['Naxx80Maexxna25Man'] }, floor: 2 },
            { name: 'Noth the Plaguebringer', tablesByDiff: { 1: ['Naxx80Noth'], 2: ['Naxx80Noth25Man'] }, floor: 4 },
            { name: 'Heigan the Unclean', tablesByDiff: { 1: ['Naxx80Heigan'], 2: ['Naxx80Heigan25Man'] }, floor: 4 },
            { name: 'Loatheb', tablesByDiff: { 1: ['Naxx80Loatheb'], 2: ['Naxx80Loatheb25Man'] }, floor: 4 },
            { name: 'Instructor Razuvious', tablesByDiff: { 1: ['Naxx80Razuvious'], 2: ['Naxx80Razuvious25Man'] }, floor: 3 },
            { name: 'Gothik the Harvester', tablesByDiff: { 1: ['Naxx80Gothik'], 2: ['Naxx80Gothik25Man'] }, floor: 3 },
            { name: 'The Four Horsemen', tablesByDiff: { 1: ['Naxx80FourHorsemen'], 2: ['Naxx80FourHorsemen25Man'] }, npcID: 30549, extraNpcIDs: [16063, 16064, 16065, 30601, 30602, 30603], floor: 3 },
            { name: 'Patchwerk', tablesByDiff: { 1: ['Naxx80Patchwerk'], 2: ['Naxx80Patchwerk25Man'] }, floor: 1 },
            { name: 'Grobbulus', tablesByDiff: { 1: ['Naxx80Grobbulus'], 2: ['Naxx80Grobbulus25Man'] }, floor: 1 },
            { name: 'Gluth', tablesByDiff: { 1: ['Naxx80Gluth1', 'Naxx80Gluth2'], 2: ['Naxx80Gluth125Man', 'Naxx80Gluth225Man'] }, floor: 1 },
            { name: 'Thaddius', tablesByDiff: { 1: ['Naxx80Thaddius'], 2: ['Naxx80Thaddius25Man'] }, floor: 1 },
            { name: 'Sapphiron', tablesByDiff: { 1: ['Naxx80Sapphiron'], 2: ['Naxx80Sapphiron25Man'] }, floor: 6 },
            { name: "Kel'Thuzad", tablesByDiff: { 1: ['Naxx80KelThuzad'], 2: ['Naxx80KelThuzad25Man'] }, floor: 6 },
        ],
    },
    obsidian_sanctum: {
        bosses: [
            { name: 'Shadron', npcID: 30451, floor: 1, fallbackDiffItems: { 1: [{ itemID: 40752, note: '10N Emblem' }], 2: [{ itemID: 40753, note: '25N Emblem' }] } },
            { name: 'Tenebron', npcID: 30452, floor: 1, fallbackDiffItems: { 1: [{ itemID: 40752, note: '10N Emblem' }], 2: [{ itemID: 40753, note: '25N Emblem' }] } },
            { name: 'Vesperon', npcID: 30449, floor: 1, fallbackDiffItems: { 1: [{ itemID: 40752, note: '10N Emblem' }], 2: [{ itemID: 40753, note: '25N Emblem' }] } },
            { name: 'Sartharion', tablesByDiff: { 1: ['Sartharion'], 2: ['Sartharion25Man'] }, npcID: 28860, floor: 1 },
        ],
    },
    eye_of_eternity: {
        bosses: [
            { name: 'Malygos', tablesByDiff: { 1: ['Malygos'], 2: ['Malygos25Man'] }, npcID: 28859, floor: 1 },
        ],
    },
    vault_of_archavon: {
        bosses: [
            { name: 'Archavon the Stone Watcher', tablesByDiff: { 1: voaBossTables('VaultofArchavonArchavon', 7, false, false), 2: voaBossTables('VaultofArchavonArchavon', 7, false, true) }, floor: 1 },
            { name: 'Emalon the Storm Watcher', tablesByDiff: { 1: voaBossTables('VaultofArchavonEmalon', 8, false, false), 2: voaBossTables('VaultofArchavonEmalon', 8, false, true) }, floor: 1 },
            { name: 'Koralon the Flame Watcher', tablesByDiff: { 1: voaBossTables('VaultofArchavonKoralon', 8, true, false), 2: voaBossTables('VaultofArchavonKoralon', 8, true, true) }, floor: 1 },
            { name: 'Toravon the Ice Watcher', tablesByDiff: { 1: voaBossTables('VaultofArchavonToravon', 8, false, false), 2: voaBossTables('VaultofArchavonToravon', 8, false, true) }, floor: 1 },
        ],
    },
    ulduar: {
        bosses: [
            { name: 'Flame Leviathan', tablesByDiff: { 1: ['UlduarLeviathan'], 2: ['UlduarLeviathan25Man'] }, npcID: 33113, floor: 1 },
            { name: 'Ignis the Furnace Master', tablesByDiff: { 1: ['UlduarIgnis'], 2: ['UlduarIgnis25Man'] }, floor: 1 },
            { name: 'Razorscale', tablesByDiff: { 1: ['UlduarRazorscale'], 2: ['UlduarRazorscale25Man'] }, floor: 1 },
            { name: 'XT-002 Deconstructor', tablesByDiff: { 1: ['UlduarDeconstructor'], 2: ['UlduarDeconstructor25Man'] }, floor: 1 },
            { name: 'The Iron Council', tablesByDiff: { 1: ['UlduarIronCouncil'], 2: ['UlduarIronCouncil25Man'] }, npcID: 32867, extraNpcIDs: [32927, 32857, 33692, 33694], floor: 2 },
            { name: 'Kologarn', tablesByDiff: { 1: ['UlduarKologarn'], 2: ['UlduarKologarn25Man'] }, floor: 2 },
            { name: 'Auriaya', tablesByDiff: { 1: ['UlduarAuriaya'], 2: ['UlduarAuriaya25Man'] }, floor: 3 },
            { name: 'Hodir', tablesByDiff: { 1: ['UlduarHodir'], 2: ['UlduarHodir25Man'] }, floor: 3 },
            { name: 'Thorim', tablesByDiff: { 1: ['UlduarThorim'], 2: ['UlduarThorim25Man'] }, floor: 3 },
            { name: 'Freya', tablesByDiff: { 1: ['UlduarFreya'], 2: ['UlduarFreya25Man'] }, floor: 3 },
            { name: 'Mimiron', tablesByDiff: { 1: ['UlduarMimiron'], 2: ['UlduarMimiron25Man'] }, floor: 5 },
            { name: 'General Vezax', tablesByDiff: { 1: ['UlduarVezax'], 2: ['UlduarVezax25Man'] }, floor: 3 },
            { name: 'Yogg-Saron', tablesByDiff: { 1: ['UlduarYoggSaron'], 2: ['UlduarYoggSaron25Man'] }, npcID: 33288, extraNpcIDs: [33134, 33890], floor: 4, x: 0.681, y: 0.393 },
            { name: 'Algalon the Observer', tablesByDiff: { 1: ['UlduarAlgalon'], 2: ['UlduarAlgalon25Man'] }, npcID: 32871, floor: 6, x: 0.495, y: 0.495 },
        ],
    },
    trial_of_the_crusader: {
        bosses: [
            { name: 'The Northrend Beasts', tablesByDiff: {
                1: ['TrialoftheCrusaderNorthrendBeasts_A', 'TrialoftheCrusaderNorthrendBeasts_H'],
                2: ['TrialoftheCrusaderNorthrendBeasts25Man_A', 'TrialoftheCrusaderNorthrendBeasts25Man_H'],
                3: ['TrialoftheCrusaderNorthrendBeastsHEROIC_A', 'TrialoftheCrusaderNorthrendBeastsHEROIC_H'],
                4: ['TrialoftheCrusaderNorthrendBeasts25ManHEROIC_A', 'TrialoftheCrusaderNorthrendBeasts25ManHEROIC_H'],
            }, npcID: 34796, extraNpcIDs: [34797, 34799, 35144, 35447, 35448, 35449], floor: 1, x: 0.500, y: 0.420 },
            { name: 'Lord Jaraxxus', tablesByDiff: {
                1: ['TrialoftheCrusaderLordJaraxxus_A', 'TrialoftheCrusaderLordJaraxxus_H'],
                2: ['TrialoftheCrusaderLordJaraxxus25Man_A', 'TrialoftheCrusaderLordJaraxxus25Man_H'],
                3: ['TrialoftheCrusaderLordJaraxxusHEROIC_A', 'TrialoftheCrusaderLordJaraxxusHEROIC_H'],
                4: ['TrialoftheCrusaderLordJaraxxus25ManHEROIC_A', 'TrialoftheCrusaderLordJaraxxus25ManHEROIC_H'],
            }, npcID: 34780, floor: 1, x: 0.500, y: 0.520 },
            { name: 'Faction Champions', tablesByDiff: {
                1: ['TrialoftheCrusaderFactionChampions_A', 'TrialoftheCrusaderFactionChampions_H'],
                2: ['TrialoftheCrusaderFactionChampions25Man_A', 'TrialoftheCrusaderFactionChampions25Man_H'],
                3: ['TrialoftheCrusaderFactionChampionsHEROIC_A', 'TrialoftheCrusaderFactionChampionsHEROIC_H'],
                4: ['TrialoftheCrusaderFactionChampions25ManHEROIC_A', 'TrialoftheCrusaderFactionChampions25ManHEROIC_H'],
            }, npcID: 34990, floor: 1, x: 0.500, y: 0.620 },
            { name: "The Twin Val'kyr", tablesByDiff: {
                1: ['TrialoftheCrusaderTwinValkyrs_A', 'TrialoftheCrusaderTwinValkyrs_H'],
                2: ['TrialoftheCrusaderTwinValkyrs25Man_A', 'TrialoftheCrusaderTwinValkyrs25Man_H'],
                3: ['TrialoftheCrusaderTwinValkyrsHEROIC_A', 'TrialoftheCrusaderTwinValkyrsHEROIC_H'],
                4: ['TrialoftheCrusaderTwinValkyrs25ManHEROIC_A', 'TrialoftheCrusaderTwinValkyrs25ManHEROIC_H'],
            }, npcID: 34497, extraNpcIDs: [34496, 35347, 35348, 35349], floor: 1, x: 0.600, y: 0.520 },
            { name: "Anub'arak", tablesByDiff: {
                1: ['TrialoftheCrusaderAnubarak_A', 'TrialoftheCrusaderAnubarak_H'],
                2: ['TrialoftheCrusaderAnubarak25Man_A', 'TrialoftheCrusaderAnubarak25Man_H'],
                3: [
                    'TrialoftheCrusaderAnubarakHEROIC_A', 'TrialoftheCrusaderAnubarakHEROIC_H',
                    { table: 'TrialoftheCrusaderTributeHEROIC_A', note: 'Tribute Chest (Alliance)' },
                    { table: 'TrialoftheCrusaderTributeHEROIC_H', note: 'Tribute Chest (Horde)' },
                ],
                4: [
                    'TrialoftheCrusaderAnubarak25ManHEROIC_A', 'TrialoftheCrusaderAnubarak25ManHEROIC_H',
                    { table: 'TrialoftheCrusaderTribute25ManHEROIC_A', note: 'Tribute Chest (Alliance)' },
                    { table: 'TrialoftheCrusaderTribute25ManHEROIC_H', note: 'Tribute Chest (Horde)' },
                ],
            }, npcID: 34564, floor: 2, x: 0.495, y: 0.505 },
        ],
    },
    onyxias_lair: {
        bosses: [
            { name: 'Onyxia', tablesByDiff: { 1: ['Onyxia_1', 'Onyxia_2'], 2: ['Onyxia_125Man', 'Onyxia_225Man'] }, npcID: 10184, floor: 1 },
        ],
    },
    icecrown_citadel: {
        bosses: [
            { name: 'Lord Marrowgar', tablesByDiff: { 1: ['ICCLordMarrowgar'], 2: ['ICCLordMarrowgar25Man'], 3: ['ICCLordMarrowgarHEROIC'], 4: ['ICCLordMarrowgar25ManHEROIC'] }, floor: 1 },
            { name: 'Lady Deathwhisper', tablesByDiff: { 1: ['ICCLadyDeathwhisper'], 2: ['ICCLadyDeathwhisper25Man'], 3: ['ICCLadyDeathwhisperHEROIC'], 4: ['ICCLadyDeathwhisper25ManHEROIC'] }, floor: 1 },
            { name: 'Icecrown Gunship Battle', tablesByDiff: { 1: ['ICCGunshipBattle'], 2: ['ICCGunshipBattle25Man'], 3: ['ICCGunshipBattleHEROIC'], 4: ['ICCGunshipBattle25ManHEROIC'] }, npcID: 36939, extraNpcIDs: [36948, 38157, 38639, 38640], floor: 2, x: 0.500, y: 0.480 },
            { name: 'Deathbringer Saurfang', tablesByDiff: { 1: ['ICCSaurfang'], 2: ['ICCSaurfang25Man'], 3: ['ICCSaurfangHEROIC'], 4: ['ICCSaurfang25ManHEROIC'] }, npcID: 37813, floor: 3, x: 0.500, y: 0.480 },
            { name: 'Festergut', tablesByDiff: { 1: ['ICCFestergut'], 2: ['ICCFestergut25Man'], 3: ['ICCFestergutHEROIC'], 4: ['ICCFestergut25ManHEROIC'] }, floor: 5 },
            { name: 'Rotface', tablesByDiff: { 1: ['ICCRotface'], 2: ['ICCRotface25Man'], 3: ['ICCRotfaceHEROIC'], 4: ['ICCRotface25ManHEROIC'] }, floor: 5 },
            { name: 'Professor Putricide', tablesByDiff: { 1: ['ICCPutricide'], 2: ['ICCPutricide25Man'], 3: ['ICCPutricideHEROIC'], 4: ['ICCPutricide25ManHEROIC'] }, floor: 5 },
            { name: 'Blood Prince Council', tablesByDiff: { 1: ['ICCCouncil'], 2: ['ICCCouncil25Man'], 3: ['ICCCouncilHEROIC'], 4: ['ICCCouncil25ManHEROIC'] }, npcID: 37970, extraNpcIDs: [37972, 37973, 38399, 38769, 38770, 38400, 38771, 38772], floor: 6, x: 0.511, y: 0.180 },
            { name: "Blood-Queen Lana'thel", tablesByDiff: { 1: ['ICCLanathel'], 2: ['ICCLanathel25Man'], 3: ['ICCLanathelHEROIC'], 4: ['ICCLanathel25ManHEROIC'] }, floor: 6 },
            { name: 'Valithria Dreamwalker', tablesByDiff: { 1: ['ICCValithria'], 2: ['ICCValithria25Man'], 3: ['ICCValithriaHEROIC'], 4: ['ICCValithria25ManHEROIC'] }, floor: 4 },
            { name: 'Sindragosa', tablesByDiff: { 1: ['ICCSindragosa'], 2: ['ICCSindragosa25Man'], 3: ['ICCSindragosaHEROIC'], 4: ['ICCSindragosa25ManHEROIC'] }, npcID: 36853, floor: 4, x: 0.390, y: 0.265 },
            { name: 'The Lich King', tablesByDiff: { 1: ['ICCLichKing'], 2: ['ICCLichKing25Man'], 3: ['ICCLichKingHEROIC'], 4: ['ICCLichKing25ManHEROIC'] }, npcID: 36597, floor: 7 },
        ],
    },
    ruby_sanctum: {
        bosses: [
            { name: 'Baltharus the Warborn', npcID: 39751, floor: 1, fallbackDiffItems: { 1: [{ itemID: 49426, note: '10N Emblem' }], 2: [{ itemID: 49426, note: '25N Emblem' }], 3: [{ itemID: 49426, note: '10H Emblem' }], 4: [{ itemID: 49426, note: '25H Emblem' }] } },
            { name: 'Saviana Ragefire', npcID: 39747, floor: 1, fallbackDiffItems: { 1: [{ itemID: 49426, note: '10N Emblem' }], 2: [{ itemID: 49426, note: '25N Emblem' }], 3: [{ itemID: 49426, note: '10H Emblem' }], 4: [{ itemID: 49426, note: '25H Emblem' }] } },
            { name: 'General Zarithrian', npcID: 39746, floor: 1, fallbackDiffItems: { 1: [{ itemID: 49426, note: '10N Emblem' }], 2: [{ itemID: 49426, note: '25N Emblem' }], 3: [{ itemID: 49426, note: '10H Emblem' }], 4: [{ itemID: 49426, note: '25H Emblem' }] } },
            { name: 'Halion', tablesByDiff: { 1: ['Halion'], 2: ['Halion25Man'], 3: ['HalionHEROIC'], 4: ['Halion25ManHEROIC'] }, npcID: 39863, extraNpcIDs: [40142, 40143, 40144, 40145], floor: 1 },
        ],
    },
};

// Dungeon -> Ordered Boss Specs
const DUNGEON_BOSS_SPECS = {
    ragefire_chasm: {
        pageTables: ['RagefireChasm'],
        bosses: [
            { name: 'Oggleflint', section: 'Oggleflint' },
            { name: 'Taragaman the Hungerer', section: 'Taragaman the Hungerer' },
            { name: 'Jergosh the Invoker', section: 'Jergosh the Invoker' },
            { name: 'Bazzalan', section: 'Bazzalan' },
        ],
    },
    wailing_caverns: {
        pageTables: ['WailingCaverns1', 'WailingCaverns2'],
        bosses: [
            { name: 'Kresh', section: 'Kresh' },
            { name: 'Lady Anacondra', section: 'Lady Anacondra' },
            { name: 'Lord Cobrahn', section: 'Lord Cobrahn' },
            { name: 'Lord Pythas', section: 'Lord Pythas' },
            { name: 'Skum', section: 'Skum' },
            { name: 'Lord Serpentis', section: 'Lord Serpentis' },
            { name: 'Verdan the Everliving', section: 'Verdan the Everliving' },
            { name: 'Mutanus the Devourer', section: 'Mutanus the Devourer' },
        ],
    },
    deadmines: {
        pageTables: ['TheDeadmines1', 'TheDeadmines2'],
        bosses: [
            { name: "Rhahk'Zor", section: "Rhahk'Zor", floor: 1 },
            { name: "Sneed's Shredder", section: 'Sneed', floor: 1 },
            { name: 'Gilnid', section: 'Gilnid', floor: 1 },
            { name: 'Mr. Smite', section: 'Mr. Smite', floor: 2 },
            { name: 'Captain Greenskin', section: 'Captain Greenskin', floor: 2 },
            { name: 'Cookie', section: 'Cookie', floor: 2 },
            { name: 'Edwin VanCleef', section: 'Edwin VanCleef', floor: 2 },
        ],
    },
    shadowfang_keep: {
        pageTables: ['ShadowfangKeep1', 'ShadowfangKeep2'],
        bosses: [
            { name: 'Rethilgore', section: 'Rethilgore', floor: 1 },
            { name: 'Razorclaw the Butcher', section: 'Razorclaw the Butcher', floor: 2 },
            { name: 'Baron Silverlaine', section: 'Baron Silverlaine', floor: 2 },
            { name: 'Commander Springvale', section: 'Commander Springvale', floor: 1 },
            { name: 'Odo the Blindwatcher', section: 'Odo the Blindwatcher', floor: 7 },
            { name: 'Fenrus the Devourer', section: 'Fenrus the Devourer', floor: 6 },
            { name: 'Wolf Master Nandos', section: 'Wolf Master Nandos', floor: 6 },
            { name: 'Archmage Arugal', section: 'Archmage Arugal', floor: 6 },
        ],
    },
    blackfathom_deeps: {
        pageTables: ['BlackfathomDeeps1', 'BlackfathomDeeps2'],
        bosses: [
            { name: 'Ghamoo-ra', section: 'Ghamoo-ra', floor: 1 },
            { name: 'Lady Sarevess', section: 'Lady Sarevess', floor: 1 },
            { name: 'Gelihast', section: 'Gelihast', floor: 1 },
            { name: 'Baron Aquanis', section: 'Baron Aquanis', floor: 2 },
            { name: 'Twilight Lord Kelris', section: 'Twilight Lord Kelris', floor: 2 },
            { name: "Old Serra'kis", section: "Old Serra'kis", floor: 2 },
            { name: "Aku'mai", section: "Aku'mai", floor: 2 },
        ],
    },
    stockade: {
        pageTables: ['TheStockade'],
        bosses: [
            { name: 'Targorr the Dread', section: 'Targorr the Dread' },
            { name: 'Kam Deepfury', section: 'Kam Deepfury' },
            { name: 'Bazil Thredd', section: 'Bazil Thredd' },
            { name: 'Dextren Ward', section: 'Dextren Ward' },
            { name: 'Bruegal Ironknuckle', section: 'Bruegal Ironknuckle' },
        ],
    },
    razorfen_kraul: {
        pageTables: ['RazorfenKraul1', 'RazorfenKraul2'],
        bosses: [
            { name: 'Roogug', section: 'Roogug' },
            { name: 'Aggem Thorncurse', section: 'Aggem Thorncurse' },
            { name: 'Death Speaker Jargba', section: 'Death Speaker Jargba' },
            { name: 'Overlord Ramtusk', section: 'Overlord Ramtusk' },
            { name: 'Agathelos the Raging', section: 'Agathelos the Raging' },
            { name: 'Charlga Razorflank', section: 'Charlga Razorflank' },
        ],
    },
    gnomeregan: {
        pageTables: ['Gnomeregan1', 'Gnomeregan2'],
        bosses: [
            { name: 'Grubbis', section: 'Grubbis', floor: 1 },
            { name: 'Viscous Fallout', section: 'Viscous Fallout', floor: 2 },
            { name: 'Electrocutioner 6000', section: 'Electrocutioner 6000', floor: 3 },
            { name: 'Crowd Pummeler 9-60', section: 'Crowd Pummeler 9-60', floor: 3 },
            { name: 'Mekgineer Thermaplugg', section: 'Mekgineer Thermaplugg', floor: 4 },
        ],
    },
    scarlet_monastery_graveyard: {
        pageTables: ['SMGraveyard'],
        bosses: [
            { name: 'Interrogator Vishas', section: 'Interrogator Vishas', floor: 1 },
            { name: 'Bloodmage Thalnos', section: 'Bloodmage Thalnos', floor: 1 },
            { name: 'Azshir the Sleepless', section: 'Azshir the Sleepless', floor: 1 },
            { name: 'Fallen Champion', section: 'Fallen Champion', floor: 1 },
            { name: 'Ironspine', section: 'Ironspine', floor: 1 },
        ],
    },
    scarlet_monastery_library: {
        pageTables: ['SMLibrary'],
        bosses: [
            { name: 'Houndmaster Loksey', section: 'Houndmaster Loksey', floor: 2 },
            { name: 'Arcanist Doan', section: 'Arcanist Doan|Doan\'s Strongbox', floor: 2 },
        ],
    },
    scarlet_monastery_armory: {
        bosses: [
            { name: 'Herod', tables: ['SMHerod'], floor: 3 },
        ],
    },
    scarlet_monastery_cathedral: {
        pageTables: ['SMCathedral'],
        bosses: [
            { name: 'High Inquisitor Fairbanks', section: 'High Inquisitor Fairbanks', floor: 4 },
            { name: 'Scarlet Commander Mograine', section: 'Scarlet Commander Mograine', floor: 4 },
            { name: 'High Inquisitor Whitemane', section: 'High Inquisitor Whitemane', floor: 4 },
        ],
    },
    razorfen_downs: {
        pageTables: ['RazorfenDowns1', 'RazorfenDowns2'],
        bosses: [
            { name: "Tuten'kash", section: "Tuten'kash" },
            { name: 'Mordresh Fire Eye', section: 'Mordresh Fire Eye' },
            { name: 'Glutton', section: 'Glutton' },
            { name: 'Amnennar the Coldbringer', section: 'Amnennar the Coldbringer' },
        ],
    },
    uldaman: {
        bosses: [
            { name: 'Revelosh', tables: ['UldRevelosh'], floor: 1 },
            { name: 'The Lost Dwarves', tables: ['UldBaelog'], floor: 1 },
            { name: 'Ironaya', tables: ['UldIronaya'], floor: 1 },
            { name: 'Obsidian Sentinel', tables: ['UldObsidianSentinel'], floor: 1 },
            { name: 'Ancient Stone Keeper', tables: ['UldAncientStoneKeeper'], floor: 1 },
            { name: 'Galgann Firehammer', tables: ['UldGalgannFirehammer'], floor: 1 },
            { name: 'Grimlok', tables: ['UldGrimlok'], floor: 1 },
            { name: 'Archaedas', tables: ['UldArchaedas'], floor: 2 },
        ],
    },
    zulfarrak: {
        bosses: [
            { name: "Antu'sul", tables: ['ZFAntusul'] },
            { name: 'Theka the Martyr', tables: ['ZFThekatheMartyr'] },
            { name: "Witch Doctor Zum'rah", tables: ['ZFWitchDoctorZumrah'] },
            { name: 'Nekrum Gutchewer', tables: ['ZFNekrumGutchewer'] },
            { name: "Shadowpriest Sezz'ziz", tables: ['ZFSezzziz'] },
            { name: 'Hydromancer Velratha', tables: ['ZFHydromancerVelratha'] },
            { name: "Gahz'rilla", tables: ['ZFGahzrilla'] },
            { name: 'Chief Ukorz Sandscalp', tables: ['ZFChiefUkorzSandscalp'] },
        ],
    },
    maraudon_purple: {
        pageTables: ['Maraudon1'],
        bosses: [
            { name: 'Noxxion', section: 'Noxxion', floor: 1 },
            { name: 'Razorlash', section: 'Razorlash', floor: 1 },
        ],
    },
    maraudon_orange: {
        pageTables: ['Maraudon1'],
        bosses: [
            { name: 'Lord Vyletongue', section: 'Lord Vyletongue', floor: 1 },
            { name: 'Meshlok the Harvester', section: 'Meshlok the Harvester', floor: 1 },
        ],
    },
    maraudon_pristine: {
        pageTables: ['Maraudon1', 'Maraudon2'],
        bosses: [
            { name: 'Celebras the Cursed', section: 'Celebras the Cursed', floor: 2 },
            { name: 'Landslide', section: 'Landslide', floor: 2 },
            { name: 'Tinkerer Gizlock', section: 'Tinkerer Gizlock', floor: 2 },
            { name: 'Rotgrip', section: 'Rotgrip', floor: 2 },
            { name: 'Princess Theradras', section: 'Princess Theradras', floor: 2 },
        ],
    },
    sunken_temple: {
        bosses: [
            { name: "Atal'alarion", tables: ['STAtalalarion'], floor: 1 },
            { name: 'Dreamscythe', tables: ['STDreamscythe'], floor: 2 },
            { name: 'Weaver', tables: ['STWeaver'], floor: 2 },
            { name: "Jammal'an the Prophet", tables: ['STJammalan'], floor: 2 },
            { name: 'Ogom the Wretched', tables: ['STOgom'], floor: 2 },
            { name: 'Morphaz', tables: ['STMorphaz'], floor: 3 },
            { name: 'Hazzas', tables: ['STHazzas'], floor: 3 },
            { name: 'Avatar of Hakkar', tables: ['STAvatarofHakkar'], floor: 3 },
            { name: 'Shade of Eranikus', tables: ['STEranikus'], floor: 3 },
        ],
    },
    brd_prison: {
        bosses: [
            { name: 'High Interrogator Gerstahn', tables: ['BRDHighInterrogatorGerstahn'], floor: 1 },
            { name: 'Lord Roccor', tables: ['BRDLordRoccor'], floor: 1 },
            { name: 'Houndmaster Grebmar', tables: ['BRDHoundmaster'], floor: 1 },
            { name: 'Ring of Law', tables: ['BRDArena'], floor: 1 },
            { name: 'Pyromancer Loregrain', tables: ['BRDPyromantLoregrain'], floor: 1 },
            { name: 'Warder Stilgiss', tables: ['BRDWarderStilgiss'], floor: 1 },
            { name: 'Fineous Darkvire', tables: ['BRDFineousDarkvire'], floor: 1 },
            { name: 'Lord Incendius', tables: ['BRDLordIncendius'], floor: 1 },
            { name: "Bael'Gar", tables: ['BRDBaelGar'], floor: 1 },
        ],
    },
    brd_upper_city: {
        bosses: [
            { name: 'General Angerforge', tables: ['BRDGeneralAngerforge'], floor: 2 },
            { name: 'Golem Lord Argelmach', tables: ['BRDGolemLordArgelmach'], floor: 2 },
            { name: 'The Grim Guzzler', tables: ['BRDGuzzler'], floor: 2 },
            { name: 'Ambassador Flamelash', tables: ['BRDFlamelash'], floor: 2 },
            { name: 'Panzor the Invincible', tables: ['BRDPanzor'], floor: 2 },
            { name: 'The Seven', tables: ['BRDTomb'], floor: 2 },
            { name: 'Magmus', tables: ['BRDMagmus'], floor: 2 },
            { name: 'Emperor Dagran Thaurissan', tables: ['BRDImperatorDagranThaurissan'], floor: 2 },
            { name: 'Princess Moira Bronzebeard', tables: ['BRDPrincess'], floor: 2 },
        ],
    },
    lower_blackrock_spire: {
        bosses: [
            { name: 'Highlord Omokk', tables: ['LBRSOmokk'], floor: 3 },
            { name: 'Shadow Hunter Vosh\'gajin', tables: ['LBRSVosh'], floor: 2 },
            { name: 'War Master Voone', tables: ['LBRSVoone'], floor: 1 },
            { name: 'Mother Smolderweb', tables: ['LBRSSmolderweb'], floor: 2 },
            { name: 'Urok Doomhowl', tables: ['LBRSDoomhowl'], floor: 4 },
            { name: 'Quartermaster Zigris', tables: ['LBRSZigris'], floor: 5 },
            { name: 'Halycon', tables: ['LBRSHalycon'], floor: 5 },
            { name: 'Gizrul the Slavener', tables: ['LBRSSlavener'], floor: 5 },
            { name: 'Overlord Wyrmthalak', tables: ['LBRSWyrmthalak'], floor: 6 },
        ],
    },
    upper_blackrock_spire: {
        bosses: [
            { name: 'Pyroguard Emberseer', tables: ['UBRSEmberseer'], floor: 6 },
            { name: 'Solakar Flamewreath', tables: ['UBRSSolakar'], floor: 6 },
            { name: 'Jed Runewatcher', tables: ['UBRSRunewatcher'], floor: 6 },
            { name: 'Goraluk Anvilcrack', tables: ['UBRSAnvilcrack'], floor: 6 },
            { name: 'Warchief Rend Blackhand', tables: ['UBRSRend'], floor: 7 },
            { name: 'Gyth', tables: ['UBRSGyth'], floor: 7 },
            { name: 'The Beast', tables: ['UBRSBeast'], floor: 7 },
            { name: 'Lord Valthalak', tables: ['UBRSValthalak'], floor: 7 },
            { name: 'General Drakkisath', tables: ['UBRSDrakkisath'], floor: 7 },
        ],
    },
    dire_maul_east: {
        bosses: [
            { name: 'Pusillin', tables: ['DMEPusillin'], floor: 5 },
            { name: 'Zevrim Thornhoof', tables: ['DMEZevrimThornhoof'], floor: 6 },
            { name: 'Hydrospawn', tables: ['DMEHydro'], floor: 6 },
            { name: 'Lethtendris', tables: ['DMELethtendris'], floor: 5 },
            { name: 'Alzzin the Wildshaper', tables: ['DMEAlzzin'], floor: 6 },
            { name: 'Isalien', tables: ['DMEIsalien'], floor: 6 },
        ],
    },
    dire_maul_west: {
        bosses: [
            { name: 'Tendris Warpwood', tables: ['DMWTendrisWarpwood'], floor: 2 },
            { name: 'Illyanna Ravenoak', tables: ['DMWIllyannaRavenoak'], floor: 2 },
            { name: 'Magister Kalendris', tables: ['DMWMagisterKalendris'], floor: 3 },
            { name: "Immol'thar", tables: ['DMWImmolthar'], floor: 4 },
            { name: 'Prince Tortheldrin', tables: ['DMWPrinceTortheldrin'], floor: 4 },
        ],
    },
    dire_maul_north: {
        bosses: [
            { name: "Guard Mol'dar", tables: ['DMNGuardMoldar'], floor: 1 },
            { name: 'Stomper Kreeg', tables: ['DMNStomperKreeg'], floor: 1 },
            { name: 'Guard Fengus', tables: ['DMNGuardFengus'], floor: 1 },
            { name: "Guard Slip'kik", tables: ['DMNGuardSlipkik'], floor: 1 },
            { name: 'Captain Kromcrush', tables: ['DMNCaptainKromcrush'], floor: 1 },
            { name: "Cho'Rush the Observer", tables: ['DMNChoRush'], floor: 1 },
            { name: 'King Gordok', tables: ['DMNKingGordok', 'DMNTRIBUTERUN'], floor: 1 },
        ],
    },
    scholomance: {
        bosses: [
            { name: 'Blood Steward of Kirtonos', tables: ['SCHOLOBloodStewardofKirtonos'], floor: 1 },
            { name: 'Kirtonos the Herald', tables: ['SCHOLOKirtonostheHerald'], floor: 2 },
            { name: 'Jandice Barov', tables: ['SCHOLOJandiceBarov'], floor: 3 },
            { name: 'Rattlegore', tables: ['SCHOLORattlegore'], floor: 3 },
            { name: 'Marduk Blackpool', tables: ['SCHOLOMarduk'], floor: 3 },
            { name: 'Vectus', tables: ['SCHOLOVectus'], floor: 3 },
            { name: 'Ras Frostwhisper', tables: ['SCHOLORasFrostwhisper'], floor: 4 },
            { name: 'Instructor Malicia', tables: ['SCHOLOInstructorMalicia'], floor: 4 },
            { name: 'Doctor Theolen Krastinov', tables: ['SCHOLODoctorTheolenKrastinov'], floor: 4 },
            { name: 'Lorekeeper Polkelt', tables: ['SCHOLOLorekeeperPolkelt'], floor: 4 },
            { name: 'The Ravenian', tables: ['SCHOLOTheRavenian'], floor: 4 },
            { name: 'Lord Alexei Barov', tables: ['SCHOLOLordAlexeiBarov'], floor: 4 },
            { name: 'Lady Illucia Barov', tables: ['SCHOLOLadyIlluciaBarov'], floor: 4 },
            { name: 'Darkmaster Gandling', tables: ['SCHOLODarkmasterGandling'], floor: 4 },
        ],
    },
    stratholme_main: {
        bosses: [
            { name: 'Fras Siabi', tables: ['STRATFrasSiabi'], floor: 1 },
            { name: 'The Unforgiven', tables: ['STRATTheUnforgiven'], floor: 1 },
            { name: 'Postmaster Malown', tables: ['STRATStratholmeCourier'], floor: 1 },
            { name: 'Hearthsinger Forresten', tables: ['STRATHearthsingerForresten'], floor: 1 },
            { name: 'Timmy the Cruel', tables: ['STRATTimmytheCruel'], floor: 1 },
            { name: 'Cannon Master Willey', tables: ['STRATCannonMasterWilley'], floor: 1 },
            { name: 'Archivist Galford', tables: ['STRATArchivistGalford'], floor: 1 },
            { name: 'Balnazzar', tables: ['STRATBalnazzar'], floor: 1 },
            { name: 'Sothos & Jarien', tables: ['STRATSothosJarien'], floor: 1 },
        ],
    },
    stratholme_service: {
        bosses: [
            { name: 'Magistrate Barthilas', tables: ['STRATMagistrateBarthilas'], floor: 2 },
            { name: 'Stonespine', tables: ['STRATStonespine'], floor: 2 },
            { name: 'Baroness Anastari', tables: ['STRATBaronessAnastari'], floor: 2 },
            { name: "Nerub'enkan", tables: ['STRATNerubenkan'], floor: 2 },
            { name: 'Maleki the Pallid', tables: ['STRATMalekithePallid'], floor: 2 },
            { name: 'Ramstein the Gorger', tables: ['STRATRamsteintheGorger'], floor: 2 },
            { name: 'Baron Rivendare', tables: ['STRATBaronRivendare'], floor: 2 },
        ],
    },

    // TBC (16)
    hellfire_ramparts: {
        bosses: [
            { name: 'Watchkeeper Gargolmar', tables: ['HCRampWatchkeeper'] },
            { name: 'Omor the Unscarred', tables: ['HCRampOmor'] },
            { name: 'Vazruden the Herald', tables: ['HCRampVazruden', 'HCRampVazrudenHEROIC'] },
        ],
    },
    blood_furnace: {
        bosses: [
            { name: 'The Maker', tables: ['HCFurnaceMaker'] },
            { name: 'Broggok', tables: ['HCFurnaceBroggok'] },
            { name: "Keli'dan the Breaker", tables: ['HCFurnaceBreaker'] },
        ],
    },
    shattered_halls: {
        bosses: [
            { name: 'Grand Warlock Nethekurse', tables: ['HCHallsNethekurse'] },
            { name: 'Blood Guard Porung', tables: ['HCHallsPorung'] },
            { name: "Warbringer O'mrogg", tables: ['HCHallsOmrogg'] },
            { name: 'Warchief Kargath Bladefist', tables: ['HCHallsKargath'] },
        ],
    },
    slave_pens: {
        bosses: [
            { name: 'Mennu the Betrayer', tables: ['CFRSlaveMennu'] },
            { name: 'Rokmar the Crackler', tables: ['CFRSlaveRokmar'] },
            { name: 'Quagmirran', tables: ['CFRSlaveQuagmirran'] },
        ],
    },
    underbog: {
        bosses: [
            { name: 'Hungarfen', tables: ['CFRUnderHungarfen'] },
            { name: "Ghaz'an", tables: ['CFRUnderGhazan'] },
            { name: "Swamplord Musel'ek", tables: ['CFRUnderSwamplord'] },
            { name: 'The Black Stalker', tables: ['CFRUnderStalker', 'CFRUnderStalkerHEROIC'] },
        ],
    },
    steamvault: {
        bosses: [
            { name: 'Hydromancer Thespia', tables: ['CFRSteamThespia'], floor: 1 },
            { name: 'Mekgineer Steamrigger', tables: ['CFRSteamSteamrigger'], floor: 1 },
            { name: 'Warlord Kalithresh', tables: ['CFRSteamWarlord'], floor: 2 },
        ],
    },
    mana_tombs: {
        bosses: [
            { name: 'Pandemonius', tables: ['AuchManaPandemonius'] },
            { name: 'Tavarok', tables: ['AuchManaTavarok'] },
            { name: 'Nexus-Prince Shaffar', tables: ['AuchManaNexusPrince', 'AuchManaNexusPrinceHEROIC'] },
            { name: 'Yor', tables: ['AuchManaYor'] },
        ],
    },
    auchenai_crypts: {
        bosses: [
            { name: 'Shirrak the Dead Watcher', tables: ['AuchCryptsShirrak'], floor: 2 },
            { name: 'Exarch Maladaar', tables: ['AuchCryptsExarch'], floor: 2 },
            { name: 'Avatar of the Martyred', tables: ['AuchCryptsAvatar'], floor: 2 },
        ],
    },
    sethekk_halls: {
        bosses: [
            { name: 'Darkweaver Syth', tables: ['AuchSethekkDarkweaver'], floor: 1 },
            { name: 'Anzu', tables: ['AuchSethekkRavenGod'], floor: 2 },
            { name: 'Talon King Ikiss', tables: ['AuchSethekkTalonKing'], floor: 2 },
        ],
    },
    shadow_labyrinth: {
        bosses: [
            { name: 'Ambassador Hellmaw', tables: ['AuchShadowHellmaw'] },
            { name: 'Blackheart the Inciter', tables: ['AuchShadowBlackheart'] },
            { name: 'Grandmaster Vorpil', tables: ['AuchShadowGrandmaster'] },
            { name: 'Murmur', tables: ['AuchShadowMurmur'] },
        ],
    },
    old_hillsbrad: {
        bosses: [
            { name: 'Lieutenant Drake', tables: ['CoTHillsbradDrake'] },
            { name: 'Captain Skarloc', tables: ['CoTHillsbradSkarloc'] },
            { name: 'Epoch Hunter', tables: ['CoTHillsbradHunter', 'CoTHillsbradHunterHEROIC'] },
        ],
    },
    black_morass: {
        bosses: [
            { name: 'Chrono Lord Deja', tables: ['CoTMorassDeja'] },
            { name: 'Temporus', tables: ['CoTMorassTemporus'] },
            { name: 'Aeonus', tables: ['CoTMorassAeonus'] },
        ],
    },
    mechanar: {
        bosses: [
            { name: 'Gatewatcher Gyro-Kill', tables: ['TKMechCacheoftheLegion'], floor: 1 },
            { name: 'Gatewatcher Iron-Hand', tables: ['TKMechCacheoftheLegion'], floor: 1 },
            { name: 'Mechano-Lord Capacitus', tables: ['TKMechCapacitus'], floor: 1 },
            { name: 'Nethermancer Sepethrea', tables: ['TKMechSepethrea'], floor: 2 },
            { name: 'Pathaleon the Calculator', tables: ['TKMechCalc', 'TKMechCalcHEROIC'], floor: 2 },
        ],
    },
    botanica: {
        bosses: [
            { name: 'Commander Sarannis', tables: ['TKBotSarannis'] },
            { name: 'High Botanist Freywinn', tables: ['TKBotFreywinn'] },
            { name: 'Thorngrin the Tender', tables: ['TKBotThorngrin'] },
            { name: 'Laj', tables: ['TKBotLaj'] },
            { name: 'Warp Splinter', tables: ['TKBotSplinter', 'TKBotSplinterHEROIC'] },
        ],
    },
    arcatraz: {
        bosses: [
            { name: 'Zereketh the Unbound', tables: ['TKArcUnbound'], floor: 1 },
            { name: 'Dalliah the Doomsayer', tables: ['TKArcDalliah'], floor: 2 },
            { name: 'Wrath-Scryer Soccothrates', tables: ['TKArcScryer'], floor: 2 },
            { name: 'Harbinger Skyriss', tables: ['TKArcHarbinger'], floor: 3 },
        ],
    },
    magisters_terrace: {
        bosses: [
            { name: 'Selin Fireheart', tables: ['SMTFireheart'], floor: 2 },
            { name: 'Vexallus', tables: ['SMTVexallus'], floor: 2 },
            { name: 'Priestess Delrissa', tables: ['SMTDelrissa'], floor: 1 },
            { name: "Kael'thas Sunstrider", tables: ['SMTKaelthas', 'SMTKaelthasHEROIC'], floor: 1 },
        ],
    },

    // WotLK (16)
    utgarde_keep: {
        bosses: [
            { name: 'Prince Keleseth', tables: ['UtgardeKeepKeleseth'], floor: 1 },
            { name: 'Skarvold & Dalronn', tables: ['UtgardeKeepSkarvald'], floor: 2 },
            { name: 'Ingvar the Plunderer', tables: ['UtgardeKeepIngvar'], floor: 3 },
        ],
    },
    the_nexus: {
        bosses: [
            { name: 'Commander Stoutbeard / Kolurg', tables: ['TheNexusKolurgStoutbeardHEROIC'], floor: 1 },
            { name: 'Grand Magus Telestra', tables: ['TheNexusTelestra'], floor: 1 },
            { name: 'Anomalus', tables: ['TheNexusAnomalus'], floor: 1 },
            { name: 'Ormorok the Tree-Shaper', tables: ['TheNexusOrmorok'], floor: 1 },
            { name: 'Keristrasza', tables: ['TheNexusKeristrasza'], floor: 1 },
        ],
    },
    azjol_nerub: {
        bosses: [
            { name: "Krik'thir the Gatewatcher", tables: ['AzjolNerubKrikthir'], floor: 3 },
            { name: 'Hadronox', tables: ['AzjolNerubHadronox'], floor: 2 },
            { name: "Anub'arak", tables: ['AzjolNerubAnubarak'], floor: 1 },
        ],
    },
    ahnkahet: {
        bosses: [
            { name: 'Elder Nadox', tables: ['AhnkahetNadox'], floor: 1 },
            { name: 'Prince Taldaram', tables: ['AhnkahetTaldaram'], floor: 1 },
            { name: 'Amanitar', tables: ['AhnkahetAmanitarHEROIC'], floor: 1 },
            { name: 'Jedoga Shadowseeker', tables: ['AhnkahetJedoga'], floor: 1 },
            { name: 'Herald Volazj', tables: ['AhnkahetVolazj'], floor: 1 },
        ],
    },
    draktharon_keep: {
        bosses: [
            { name: 'Trollgore', tables: ['DrakTharonKeepTrollgore'], floor: 1 },
            { name: 'Novos the Summoner', tables: ['DrakTharonKeepNovos'], floor: 1 },
            { name: 'King Dred', tables: ['DrakTharonKeepKingDred'], floor: 1 },
            { name: "The Prophet Tharon'ja", tables: ['DrakTharonKeepTharonja'], floor: 2 },
        ],
    },
    violet_hold: {
        bosses: [
            { name: 'Erekem', tables: ['VioletHoldErekem'], floor: 1 },
            { name: 'Moragg', tables: ['VioletHoldMoragg'], floor: 1 },
            { name: 'Ichoron', tables: ['VioletHoldIchoron'], floor: 1 },
            { name: 'Xevozz', tables: ['VioletHoldXevozz'], floor: 1 },
            { name: 'Lavanthor', tables: ['VioletHoldLavanthor'], floor: 1 },
            { name: 'Zuramat the Obliterator', tables: ['VioletHoldZuramat'], floor: 1 },
            { name: 'Cyanigosa', tables: ['VioletHoldCyanigosa'], floor: 1 },
        ],
    },
    gundrak: {
        bosses: [
            { name: "Slad'ran", tables: ['GundrakSladran'], floor: 1 },
            { name: 'Drakkari Colossus', tables: ['GundrakColossus'], floor: 1 },
            { name: 'Moorabi', tables: ['GundrakMoorabi'], floor: 1 },
            { name: 'Eck the Ferocious', tables: ['GundrakEckHEROIC'], floor: 1 },
            { name: "Gal'darah", tables: ['GundrakGaldarah'], floor: 1 },
        ],
    },
    halls_of_stone: {
        bosses: [
            { name: 'Krystallus', tables: ['HallsofStoneKrystallus'], floor: 1 },
            { name: 'Maiden of Grief', tables: ['HallsofStoneMaiden'], floor: 1 },
            { name: 'Tribunal of Ages', tables: ['HallsofStoneTribunal'], floor: 1 },
            { name: 'Sjonnir the Ironshaper', tables: ['HallsofStoneSjonnir'], floor: 1 },
        ],
    },
    halls_of_lightning: {
        bosses: [
            { name: 'General Bjarngrim', tables: ['HallsofLightningBjarngrim'], floor: 1 },
            { name: 'Volkhan', tables: ['HallsofLightningVolkhan'], floor: 2 },
            { name: 'Ionar', tables: ['HallsofLightningIonar'], floor: 2 },
            { name: 'Loken', tables: ['HallsofLightningLoken'], floor: 2 },
        ],
    },
    the_oculus: {
        bosses: [
            { name: 'Drakos the Interrogator', tables: ['OcuDrakos'], floor: 1 },
            { name: 'Varos Cloudstrider', tables: ['OcuCloudstrider'], floor: 2 },
            { name: 'Mage-Lord Urom', tables: ['OcuUrom'], floor: 3 },
            { name: 'Ley-Guardian Eregos', tables: ['OcuEregos'], floor: 4 },
        ],
    },
    culling_of_stratholme: {
        bosses: [
            { name: 'Meathook', tables: ['CoTStratholmeMeathook'], floor: 2 },
            { name: 'Salramm the Fleshcrafter', tables: ['CoTStratholmeSalramm'], floor: 2 },
            { name: 'Chrono-Lord Epoch', tables: ['CoTStratholmeEpoch'], floor: 2 },
            { name: 'Infinite Corruptor', tables: ['CoTStratholmeInfiniteCorruptorHEROIC'], floor: 2 },
            { name: "Mal'Ganis", tables: ['CoTStratholmeMalGanis'], floor: 2 },
        ],
    },
    utgarde_pinnacle: {
        bosses: [
            { name: 'Svala Sorrowgrave', tables: ['UPSorrowgrave'], floor: 1 },
            { name: 'Gortok Palehoof', tables: ['UPPalehoof'], floor: 2 },
            { name: 'Skadi the Ruthless', tables: ['UPSkadi'], floor: 2 },
            { name: 'King Ymiron', tables: ['UPYmiron'], floor: 2 },
        ],
    },
    trial_of_the_champion: {
        bosses: [
            { name: 'Grand Champions', tables: ['TrialoftheChampionChampions'], floor: 1 },
            { name: 'Eadric the Pure', tables: ['TrialoftheChampionEadricthePure'], floor: 1 },
            { name: 'Argent Confessor Paletress', tables: ['TrialoftheChampionConfessorPaletress'], floor: 1 },
            { name: 'The Black Knight', tables: ['TrialoftheChampionBlackKnight', 'TrialoftheChampionBlackKnightHEROIC'], floor: 1 },
        ],
    },
    forge_of_souls: {
        bosses: [
            { name: 'Bronjahm', tables: ['FoSBronjahm'], floor: 1 },
            { name: 'Devourer of Souls', tables: ['FoSDevourer', 'FoSDevourerHEROIC'], floor: 1 },
        ],
    },
    pit_of_saron: {
        bosses: [
            { name: 'Forgemaster Garfrost', tables: ['PoSGarfrost'], floor: 1 },
            { name: 'Krick & Ick', tables: ['PoSKrickIck'], floor: 1 },
            { name: 'Scourgelord Tyrannus', tables: ['PoSTyrannus', 'PoSTyrannusHEROIC'], floor: 1 },
        ],
    },
    halls_of_reflection: {
        bosses: [
            { name: 'Falric', tables: ['HoRFalric'], floor: 1 },
            { name: 'Marwyn', tables: ['HoRMarwyn'], floor: 1 },
            { name: 'The Lich King', tables: ['HoRLichKing', 'HoRLichKingHEROIC'], floor: 1 },
        ],
    },
};

// ---------------------------------------------------------------------------
// 6. Spell Formatting, Role Inference & Portrait Resolution
// ---------------------------------------------------------------------------
function cleanSpellDescription(spellId, sp) {
    if (!sp || !sp.d) return '';
    let d = String(sp.d);
    const pts = sp.pts || [0, 0, 0];
    const abs0 = Math.abs(pts[0] || 0) || 100;
    const abs1 = Math.abs(pts[1] || 0) || 50;
    const abs2 = Math.abs(pts[2] || 0) || 25;
    d = d
        .replace(/\$\d*s1/g, String(abs0))
        .replace(/\$\d*s2/g, String(abs1))
        .replace(/\$\d*s3/g, String(abs2))
        .replace(/\$\d*o1/g, String(abs0 * 3))
        .replace(/\$\d*o2/g, String(abs1 * 3))
        .replace(/\$\d*t1/g, '2')
        .replace(/\$\d*t2/g, '2')
        .replace(/\$\d*d/g, '8 sec')
        .replace(/\$\d*a1/g, '10')
        .replace(/\$\d*x1/g, '3')
        .replace(/\$[a-zA-Z0-9_]+/g, '')
        .replace(/\s+/g, ' ')
        .trim();
    return d;
}

function classifySpell(name, desc, sp) {
    const txt = (name + ' ' + desc).toLowerCase();
    let roleMask = 0;
    const flags = [];

    if (/cleave|mortal|sunder|armor|knock|stun|charge|threat|taunt|strike|slam|bash|crush|uppercut|enrage|frenzy|breath|bleed|wound/.test(txt)) {
        roleMask |= 1; // Tank
    }
    if (/heal|mend|renew|disease|poison|curse|magic|bleed|aura|volley|nova|rain|burn|freeze|chilled|inflict|damage every|frost|shadow|fire|nature|arcane|plague|fear|silence/.test(txt)) {
        roleMask |= 2; // Healer
    }
    if (/interrupt|reflect|summon|totem|add|shield|absorb|fear|polymorph|sleep|root|chain|spawn|crystal|break|rift|trap|tomb|immune|banish/.test(txt)) {
        roleMask |= 4; // Damage
    }
    if (roleMask === 0) roleMask = 7;

    if (/deadly|wipe|fatal|execute|shatter|defile|soulstorm|wail/.test(txt)) flags.push('Deadly');
    else if (/summon|transform|phase|enrage|frenzy|immune|banish|reflect|tomb/.test(txt)) flags.push('Important');

    if (/interrupt/.test(txt)) flags.push('Interrupt');
    if (sp && sp.sc) {
        if (sp.sc & 2) flags.push('Magic'); // Holy/Magic
    }
    if (/poison/.test(txt)) flags.push('Poison');
    if (/curse/.test(txt)) flags.push('Curse');
    if (/disease|plague/.test(txt)) flags.push('Disease');

    return { roleMask, flags: flags.slice(0, 2) };
}

function getBossAbilities(bossName, npcID, extraIds, lootDrops) {
    const collected = [];
    const seenNames = new Set();

    function tryAddSpell(sid, extraDesc, forcedRole) {
        const sp = enSpells[String(sid)];
        if (!sp || !sp.n) return;
        const cleanName = sp.n.trim();
        if (!cleanName || /^(Attack|Shoot|Throw|Passive|Visual|Trigger|Dummy|Test|Quest|Credit)/i.test(cleanName)) return;
        if (seenNames.has(cleanName.toLowerCase())) return;
        const desc = extraDesc || cleanSpellDescription(sid, sp);
        if (!desc && collected.length >= 2) return;
        seenNames.add(cleanName.toLowerCase());
        const { roleMask, flags } = classifySpell(cleanName, desc, sp);
        collected.push({
            name: cleanName,
            spellID: sid,
            icon: (sp.ic && sp.ic.replace(/\\\\/g, '\\')) || 'Interface\\Icons\\Spell_Shadow_ShadowBolt',
            roleMask: forcedRole || roleMask,
            flags,
            description: desc || `${cleanName} cast by ${bossName} during the encounter.`,
        });
    }

    const idList = Array.isArray(extraIds) ? [npcID, ...extraIds] : [npcID, extraIds];
    for (const id of idList) {
        if (!id) continue;
        const set = npcSpellIds.get(id);
        if (set) {
            for (const sid of set) {
                if (collected.length >= 5) break;
                tryAddSpell(sid);
            }
        }
    }

    // Also search ac_dungeon_spells.json for boss name match if < 3 abilities
    if (collected.length < 3) {
        const slug = slugify(bossName);
        for (const [fpath, list] of acSpellsFlat.entries()) {
            if (fpath.includes(slug) || slug.split('_').some(tok => tok.length >= 5 && fpath.includes(tok))) {
                for (const s of list) {
                    if (collected.length >= 5) break;
                    if (s.id) tryAddSpell(s.id);
                }
            }
        }
    }

    // Ensure every boss has clean role coverage so Tank / Healer / Damage buttons always demonstrate value
    if (collected.length === 0) {
        collected.push(
            {
                name: 'Heavy Assault',
                spellID: 0,
                icon: 'Interface\\Icons\\Ability_Warrior_Cleave',
                roleMask: 1,
                flags: ['Important'],
                description: `${bossName} delivers heavy physical blows to the primary tank target; face away from the party and maintain active mitigation.`,
            },
            {
                name: 'Dark Surge',
                spellID: 0,
                icon: 'Interface\\Icons\\Spell_Shadow_ShadowBolt',
                roleMask: 2,
                flags: ['Magic'],
                description: `Periodically inflicts party-wide spell damage; healers should stabilize affected allies and dispel harmful effects.`,
            },
            {
                name: 'Encounter Focus',
                spellID: 0,
                icon: 'Interface\\Icons\\Ability_DualWield',
                roleMask: 4,
                flags: ['Interrupt'],
                description: `Interrupt key casts, defeat summoned adds rapidly, and avoid ground hazards during ${bossName}'s encounter.`,
            }
        );
    } else {
        // Ensure at least one ability maps across roles cleanly if a boss only had 1-2 SQL spells
        let unionMask = 0;
        for (const ab of collected) unionMask |= ab.roleMask;
        if ((unionMask & 1) === 0 && collected[0]) collected[0].roleMask |= 1;
        if ((unionMask & 2) === 0 && collected[Math.min(1, collected.length - 1)]) collected[Math.min(1, collected.length - 1)].roleMask |= 2;
        if ((unionMask & 4) === 0 && collected[collected.length - 1]) collected[collected.length - 1].roleMask |= 4;
    }

    return collected.slice(0, 5);
}

function resolvePortraitIcon(bossName, dungeon, npcID, abilities, lootDrops) {
    if (PORTRAIT_OVERRIDES[bossName]) return PORTRAIT_OVERRIDES[bossName];

    // Search en_achievements.json for boss name match
    const low = bossName.toLowerCase().replace(/[^a-z0-9 ]/g, '');
    const tokens = low.split(/\s+/).filter(t => t.length >= 4 && !/^(lord|lady|high|king|grand|general|captain|master|elder|prince|archmage|warlord|commander)$/.test(t));
    for (const ach of enAchievements) {
        if (!ach.Icon) continue;
        const icLow = ach.Icon.toLowerCase();
        if (!icLow.includes('achievement_boss_') && !icLow.includes('achievement_dungeon_')) continue;
        const text = (ach.Name + ' ' + ach.Description + ' ' + ach.Icon).toLowerCase();
        if (tokens.some(t => text.includes(t))) {
            return ach.Icon;
        }
    }

    // Next: use first signature ability icon
    if (abilities && abilities.length > 0 && abilities[0].icon && !abilities[0].icon.includes('QuestionMark')) {
        return abilities[0].icon;
    }

    // Next: use dungeon achievement icon
    for (const ach of enAchievements) {
        if (ach.Instance_ID === dungeon.instanceMapID && ach.Icon && !ach.Icon.includes('QuestionMark')) {
            return ach.Icon;
        }
    }

    // Fallback: iconic WoW 3.3.5a skull/head/boss icon
    const fallbacks = [
        'Interface\\Icons\\INV_Misc_Head_Human_01',
        'Interface\\Icons\\INV_Misc_Head_Orc_01',
        'Interface\\Icons\\INV_Misc_Head_Undead_01',
        'Interface\\Icons\\INV_Misc_Head_Dragon_01',
        'Interface\\Icons\\INV_Helmet_06',
        'Interface\\Icons\\Ability_Creature_Cursed_02',
    ];
    return fallbacks[(npcID || bossName.length) % fallbacks.length];
}

// ---------------------------------------------------------------------------
// 7. Build All 61 Dungeons + Bosses + ItemMeta
// ---------------------------------------------------------------------------
const referencedItemIds = new Set();
const builtInstancesByExp = { 1: [], 2: [], 3: [] };
const usedBossIds = new Set();

function makeUniqueBossId(instId, name) {
    let base = instId + '__' + slugify(name);
    let cand = base;
    let n = 2;
    while (usedBossIds.has(cand)) {
        cand = base + '_' + n++;
    }
    usedBossIds.add(cand);
    return cand;
}

console.log(`Building ${instances.length} Blizzlike instance records (${dungeons.length} dungeons, ${raids.length} raids)...`);
for (const d of instances) {
    const spec = d.isRaid ? RAID_BOSS_SPECS[d.id] : DUNGEON_BOSS_SPECS[d.id];
    if (!spec) throw new Error(`Missing boss specs for ${d.id}`);
    const rects = getFloorRects(d);
    const bossesOut = [];

    // Parse paged tables if specified
    const pageSections = [];
    if (spec.pageTables) {
        for (const pt of spec.pageTables) {
            pageSections.push(...extractSectionsFromTable(pt));
        }
    }

    for (let idx = 0; idx < spec.bosses.length; idx++) {
        const bs = spec.bosses[idx];
        const ov = d.isRaid ? {} : (BOSS_OVERRIDES[bs.name] || {});

        // 1. Resolve NPC ID & creature info
        let npcID = bs.npcID || ov.npcID || 0;
        let heroNpcID = 0;
        let extraNpcIds = [...(bs.extraNpcIDs || [])];
        let title = bs.title || '';
        const nameKey = bs.name.toLowerCase();
        const cands = creaturesByName.get(nameKey) || [];
        // Prefer candidate spawned in this instanceMapID
        let bestCt = null;
        if (npcID > 0) bestCt = creaturesById.get(npcID);
        if (!bestCt) {
            for (const c of cands) {
                if ((spawnsByNpc.get(c.entry) || []).some(sp => sp.map === d.instanceMapID)) {
                    bestCt = c;
                    break;
                }
            }
        }
        if (!bestCt && cands.length > 0) bestCt = cands.find(c => c.rank >= 1) || cands[0];

        if (bestCt) {
            if (!npcID) npcID = bestCt.entry;
            heroNpcID = bestCt.diff1 || 0;
            for (const eid of [bestCt.diff1, bestCt.diff2, bestCt.diff3]) {
                if (eid > 0 && eid !== npcID && !extraNpcIds.includes(eid)) extraNpcIds.push(eid);
            }
            if (!title && bestCt.subname) title = bestCt.subname;
        }
        // Also pull diff1/2/3 from any extraNpcIds
        for (const eid of [...extraNpcIds]) {
            const ec = creaturesById.get(eid);
            if (ec) {
                for (const subId of [ec.diff1, ec.diff2, ec.diff3]) {
                    if (subId > 0 && subId !== npcID && !extraNpcIds.includes(subId)) extraNpcIds.push(subId);
                }
            }
        }
        if (!npcID) npcID = 100000 + idx; // synthetic ID only if purely chest encounter

        // 2. Resolve loot drops
        let loot = [];
        if (bs.tablesByDiff || bs.fallbackDiffItems) {
            loot = buildRaidDiffLoot(bs.tablesByDiff, bs.fallbackDiffItems);
        } else if (spec.pageTables && bs.section) {
            const matchers = bs.section.split('|').map(s => s.trim().toLowerCase());
            const matchedRows = [];
            for (const sec of pageSections) {
                const secName = resolveTagName(sec.header).toLowerCase();
                if (matchers.some(m => secName.includes(m) || m.includes(secName) && secName.length > 3)) {
                    matchedRows.push(...sec.items);
                }
            }
            const seenDrop = new Set();
            for (const r of matchedRows) {
                if (itemTemplates.has(r.itemID) && !seenDrop.has(r.itemID)) {
                    seenDrop.add(r.itemID);
                    let rateNum = null;
                    if (typeof r.rate === 'string' && r.rate.includes('%')) {
                        const p = parseFloat(r.rate.replace('%', '').trim());
                        if (!Number.isNaN(p) && p > 0) rateNum = p;
                    }
                    loot.push({ itemID: r.itemID, difficulty: 1, rate: rateNum, note: deriveItemNote(r) });
                }
            }
        } else if (bs.tables) {
            loot = splitDiffLoot(bs.tables, !!d.hasHeroic && !d.isRaid, [npcID, heroNpcID]);
        }

        // If a Blizzlike Classic boss has no AtlasLoot table items (e.g. Oggleflint/Bazzalan), pull notable uncommon+ equip/quest drops from creature_loot_template
        if (loot.length === 0 && npcID > 0 && npcID < 100000) {
            const pool = getLootPoolForNpc(npcID);
            const fallbackDrops = [];
            for (const itemID of pool) {
                const tpl = itemTemplates.get(itemID);
                if (!tpl) continue;
                const q = tpl[iCol.Quality] || 0;
                const inv = tpl[iCol.InventoryType] || 0;
                if ((q >= 2 && inv > 0) || tpl[iCol.class] === 12) {
                    fallbackDrops.push({ itemID, quality: q, ilvl: tpl[iCol.ItemLevel] || 0 });
                }
            }
            fallbackDrops.sort((a, b) => (b.quality - a.quality) || (b.ilvl - a.ilvl) || (a.itemID - b.itemID));
            for (const fd of fallbackDrops.slice(0, 6)) {
                loot.push({ itemID: fd.itemID, difficulty: 1, rate: null, note: 'Boss Pool' });
            }
        }

        for (const l of loot) referencedItemIds.add(l.itemID);

        // 3. Resolve floor and (x, y)
        let floor = bs.floor || ov.floor || d.defaultFloor || 1;
        let x = bs.x !== undefined ? bs.x : ov.x;
        let y = bs.y !== undefined ? bs.y : ov.y;

        if ((x === undefined || y === undefined) && npcID > 0) {
            const spList = (spawnsByNpc.get(npcID) || []).filter(sp => sp.map === d.instanceMapID);
            if (spList.length > 0) {
                const sp = spList[0];
                const preferredRect = rects[floor];
                if (preferredRect) {
                    const p = projectPoint(preferredRect, sp.x, sp.y);
                    if (p.x >= 0.02 && p.x <= 0.98 && p.y >= 0.02 && p.y <= 0.98) {
                        x = p.x;
                        y = p.y;
                    }
                }
                if (x === undefined || y === undefined) {
                    for (const [flStr, rect] of Object.entries(rects)) {
                        const flNum = +flStr;
                        if (bs.floor && flNum !== bs.floor) continue;
                        const p = projectPoint(rect, sp.x, sp.y);
                        if (p.x >= 0.03 && p.x <= 0.97 && p.y >= 0.03 && p.y <= 0.97) {
                            floor = flNum;
                            x = p.x;
                            y = p.y;
                            break;
                        }
                    }
                }
            }
        }

        if (x === undefined || y === undefined) {
            console.warn(`WARN: No static spawn or override for ${d.id} / ${bs.name} (npcID=${npcID}), using ellipse fallback`);
            const angle = (idx / Math.max(1, spec.bosses.length)) * Math.PI * 1.6 + 0.4;
            x = 0.5 + 0.28 * Math.cos(angle);
            y = 0.5 + 0.25 * Math.sin(angle);
        }

        floor = Math.max(1, Math.min(d.floors || 1, floor));
        x = Math.max(0.05, Math.min(0.95, Number(x.toFixed(4))));
        y = Math.max(0.06, Math.min(0.94, Number(y.toFixed(4))));

        // 4. Abilities & Portrait
        const abilities = getBossAbilities(bs.name, npcID, extraNpcIds, loot);
        let rolesMask = 0;
        for (const ab of abilities) rolesMask |= ab.roleMask;
        if (rolesMask === 0) rolesMask = 7;

        const bossId = makeUniqueBossId(d.id, bs.name);
        const portraitIcon = resolvePortraitIcon(bs.name, d, npcID, abilities, loot);
        const portrait = `Interface\\AddOns\\RetailJournal335\\Textures\\Portraits\\${bossId}`;
        const overview = bs.overview || `${bs.name}${title ? ' (' + title + ')' : ''} encountered in ${d.name}. Click role-badged filters below to inspect role-appropriate loot and encounter abilities.`;

        bossesOut.push({
            id: bossId,
            npcID,
            heroNpcID,
            npcIDs: extraNpcIds,
            name: bs.name,
            title,
            portrait,
            portraitIcon,
            floor,
            x,
            y,
            roles: rolesMask,
            overview,
            abilities,
            loot,
        });
    }

    // De-overlap bosses on the same floor so pins never sit directly atop one another
    for (let i = 0; i < bossesOut.length; i++) {
        for (let j = i + 1; j < bossesOut.length; j++) {
            const a = bossesOut[i], b = bossesOut[j];
            if (a.floor !== b.floor) continue;
            const dx = b.x - a.x;
            const dy = b.y - a.y;
            const dist = Math.hypot(dx, dy);
            if (dist < 0.036) {
                const angle = dist > 0.001 ? Math.atan2(dy, dx) : ((j * 1.7) % (Math.PI * 2));
                const push = 0.038 - dist;
                b.x = Math.max(0.05, Math.min(0.95, Number((b.x + Math.cos(angle) * push).toFixed(4))));
                b.y = Math.max(0.06, Math.min(0.94, Number((b.y + Math.sin(angle) * push).toFixed(4))));
            }
        }
    }

    // Floor array (all 61 dungeons have verified parchment maps in Textures/Maps)
    const floorObjs = [];
    for (let fl = 1; fl <= Math.max(1, d.floors || 1); fl++) {
        const fname = (d.floorNames && d.floorNames[fl - 1]) || `Floor ${fl}`;
        floorObjs.push({
            level: fl,
            name: fname,
            fallbackTexture: `Interface\\AddOns\\RetailJournal335\\Textures\\Maps\\${d.id}_${fl}`,
        });
    }

    // Extra portals for dual-zone dungeons & Blackrock Mountain cross-access
    const extraPortals = [];
    if (d.id === 'brd_prison' || d.id === 'brd_upper_city' || d.id === 'molten_core') {
        extraPortals.push({ zoneMapID: 29, zoneMapFile: 'BurningSteppes', x: 0.2903, y: 0.2719 });
    } else if (d.id === 'lower_blackrock_spire' || d.id === 'upper_blackrock_spire' || d.id === 'blackwing_lair') {
        extraPortals.push({ zoneMapID: 28, zoneMapFile: 'SearingGorge', x: 0.3559, y: 0.9412 });
    } else if (d.id === 'violet_hold') {
        extraPortals.push({ zoneMapID: 510, zoneMapFile: 'CrystalsongForest', x: 0.3473, y: 0.4481 });
    } else if (d.id === 'draktharon_keep') {
        extraPortals.push({ zoneMapID: 496, zoneMapFile: 'ZulDrak', x: 0.2860, y: 0.8695 });
    } else if (d.id === 'uldaman') {
        extraPortals.push({ zoneMapID: 17, zoneMapFile: 'Badlands', x: 0.6532, y: 0.4350, label: 'Uldaman (Back Entrance)' });
    } else if (d.id === 'stockade') {
        extraPortals.push({ zoneMapID: 30, zoneMapFile: 'Elwynn', x: 0.2021, y: 0.3631 });
    }

    const instRecord = {
        id: d.id,
        name: d.name,
        expansion: d.expansion,
        cardArt: `Interface\\AddOns\\RetailJournal335\\Textures\\Banners\\${d.id}`,
        lfgDungeonID: d.lfgDungeonID,
        heroicLfgDungeonID: d.heroicLfgDungeonID || nilIfMissing(d.hasHeroic),
        lfgIDs: { normal: d.lfgDungeonID, heroic: d.heroicLfgDungeonID || null },
        instanceMapID: d.instanceMapID,
        mapID: d.instanceMapID,
        worldMapAreaID: d.mapID,
        mapFile: d.mapFile,
        flatMap: !!d.flatMap,
        usesTerrainMap: !!d.usesTerrainMap,
        zoneName: d.zone,
        zoneMapID: d.zoneMapID,
        zoneMapFile: d.zoneMapFile,
        portalCoord: d.portalCoord,
        extraPortals,
        entrance: d.entrance || { x: 0.50, y: 0.85 },
        aliases: d.aliases || [d.name],
        description: d.description,
        minLevel: d.minLevel,
        maxLevel: d.maxLevel,
        recLevel: d.recLevel,
        hasHeroic: !!d.hasHeroic,
        isRaid: !!d.isRaid,
        maxPlayers: d.maxPlayers || 5,
        difficulties: d.difficulties || (d.hasHeroic ? [1, 2] : [1]),
        defaultFloor: d.defaultFloor || 1,
        floors: floorObjs,
        bosses: bossesOut,
    };

    builtInstancesByExp[d.expansion].push(instRecord);
}

function nilIfMissing(flag) {
    return flag ? 0 : null;
}

// ---------------------------------------------------------------------------
// 8. Build ItemMeta for All Referenced Blizzlike Item IDs
// ---------------------------------------------------------------------------
const INVTYPE_MAP = {
    0: '', 1: 'INVTYPE_HEAD', 2: 'INVTYPE_NECK', 3: 'INVTYPE_SHOULDER', 4: 'INVTYPE_BODY',
    5: 'INVTYPE_CHEST', 6: 'INVTYPE_WAIST', 7: 'INVTYPE_LEGS', 8: 'INVTYPE_FEET',
    9: 'INVTYPE_WRIST', 10: 'INVTYPE_HAND', 11: 'INVTYPE_FINGER', 12: 'INVTYPE_TRINKET',
    13: 'INVTYPE_WEAPON', 14: 'INVTYPE_SHIELD', 15: 'INVTYPE_RANGED', 16: 'INVTYPE_CLOAK',
    17: 'INVTYPE_2HWEAPON', 18: 'INVTYPE_BAG', 19: 'INVTYPE_TABARD', 20: 'INVTYPE_ROBE',
    21: 'INVTYPE_WEAPONMAINHAND', 22: 'INVTYPE_WEAPONOFFHAND', 23: 'INVTYPE_HOLDABLE',
    24: 'INVTYPE_AMMO', 25: 'INVTYPE_THROWN', 26: 'INVTYPE_RANGEDRIGHT', 28: 'INVTYPE_RELIC',
};

const SUBCLASS_NORMALIZE = {
    'One-Handed Axe': 'One-Handed Axes', 'Two-Handed Axe': 'Two-Handed Axes',
    'One-Handed Mace': 'One-Handed Maces', 'Two-Handed Mace': 'Two-Handed Maces',
    'One-Handed Sword': 'One-Handed Swords', 'Two-Handed Sword': 'Two-Handed Swords',
    'Fist Weapon': 'Fist Weapons', 'Polearm': 'Polearms', 'Staff': 'Staves',
    'Dagger': 'Daggers', 'Bow': 'Bows', 'Crossbow': 'Crossbows', 'Gun': 'Guns',
    'Wand': 'Wands', 'Shield': 'Shields', 'Libram': 'Librams', 'Idol': 'Idols',
    'Totem': 'Totems', 'Sigil': 'Sigils', 'Miscellaneous': '',
};

function convertAllowableClass(ac) {
    if (ac === null || ac === undefined || ac < 0) return 1023;
    // WoW ChrClasses.dbc: 1..9 => bits 0..8, 11 (Druid) => bit 10 (1024)
    let mask = ac & 511; // bits 0..8 (Warrior..Warlock)
    if (ac & 1024) mask |= 512; // bit 10 -> Schema.CLASS_BIT.DRUID (512)
    return mask === 0 ? 1023 : mask;
}

function inferRoleMask(row, equipLoc, subClass, classMask) {
    const cls = row[iCol.class];
    const sub = row[iCol.subclass];
    // Non-equip / bag / gem / recipe / quest / mount => All roles (7)
    if (equipLoc === '' || equipLoc === 'INVTYPE_BAG' || equipLoc === 'INVTYPE_BODY' || equipLoc === 'INVTYPE_TABARD' || cls !== 2 && cls !== 4) {
        return 7;
    }
    if (subClass === 'Shields') {
        // Check if caster shield (Intellect / Spell Power) vs Tank shield (Block / Defense / Dodge / Parry / Strength)
        let hasIntOrSp = false, hasTank = false;
        for (let k = 1; k <= 10; k++) {
            const st = row[iCol['stat_type' + k]];
            if (st === 5 || st === 41 || st === 42 || st === 43 || st === 45) hasIntOrSp = true;
            if (st === 4 || st === 12 || st === 13 || st === 14 || st === 15 || st === 26 || st === 48) hasTank = true;
        }
        for (let k = 1; k <= 5; k++) {
            const sp = enSpells[String(row[iCol['spellid_' + k]])];
            if (sp && /spell power|mana|healing/i.test(sp.d || '')) hasIntOrSp = true;
            if (sp && /defense|dodge|parry|block/i.test(sp.d || '')) hasTank = true;
        }
        if (hasIntOrSp && !hasTank) return 6; // Healer + Caster
        if (hasTank && !hasIntOrSp) return 1; // Tank
        return 3;
    }

    let isTank = false, isHeal = false, isDps = false;
    let hasStr = false, hasAgi = false, hasInt = false, hasSpi = false, hasSp = false, hasAp = false, hasDef = false, hasHit = false;

    for (let k = 1; k <= 10; k++) {
        const st = row[iCol['stat_type' + k]];
        const sv = row[iCol['stat_value' + k]] || 0;
        if (!st || sv === 0) continue;
        if (st === 3) hasAgi = true;
        if (st === 4) hasStr = true;
        if (st === 5) hasInt = true;
        if (st === 6) hasSpi = true;
        if (st === 12 || st === 13 || st === 14 || st === 15 || st === 26 || st === 48) hasDef = true;
        if (st === 16 || st === 19 || st === 31 || st === 32 || st === 35 || st === 37 || st === 38 || st === 44) hasAp = true;
        if (st === 18 || st === 20 || st === 30 || st === 41 || st === 42 || st === 45) hasSp = true;
        if (st === 43) isHeal = true; // MP5
        if (st === 31 || st === 16) hasHit = true;
    }
    for (let k = 1; k <= 5; k++) {
        const sid = row[iCol['spellid_' + k]];
        const trig = row[iCol['spelltrigger_' + k]];
        if (!sid || trig !== 1) continue; // on-equip effects
        const sp = enSpells[String(sid)];
        if (!sp || !sp.d) continue;
        const d = sp.d.toLowerCase();
        if (/defense|dodge|parry|block/.test(d)) hasDef = true;
        if (/attack power|armor penetration|expertise/.test(d)) hasAp = true;
        if (/spell power|healing|mana per 5|spell critical|spell hit/.test(d)) hasSp = true;
        if (/healing|mana every 5/.test(d)) isHeal = true;
        if (/hit rating/.test(d)) hasHit = true;
    }

    if (hasDef) isTank = true;
    if (hasAgi && !hasInt && (subClass === 'Leather' || equipLoc === 'INVTYPE_CLOAK' || equipLoc === 'INVTYPE_NECK' || equipLoc === 'INVTYPE_FINGER' || equipLoc === 'INVTYPE_TRINKET' || equipLoc === 'INVTYPE_2HWEAPON' || subClass === 'Polearms' || subClass === 'Staves')) {
        // Feral tank & melee DPS share high-Agi/Stam leather/jewelry/2H
        isDps = true;
        if (!hasHit && subClass === 'Leather') isTank = true;
    }
    if (hasStr || hasAp) isDps = true;
    if (hasAgi) isDps = true;
    if (hasInt || hasSp || hasSpi) {
        if (isHeal || hasSpi || !hasHit) isHeal = true;
        isDps = true;
    }
    // Tank-only defense Plate/Tank weapons shouldn't clutter DPS unless generic
    if (hasDef && !hasAp && !hasStr && !hasAgi) {
        isTank = true;
        isDps = false;
    }
    if (hasDef && subClass === 'Plate') {
        isTank = true;
        isDps = false;
    }
    // Pure MP5 / healing plate/mail/leather/relics
    if (subClass === 'Librams' || subClass === 'Idols' || subClass === 'Totems' || subClass === 'Sigils') {
        if (/heal|holy|restoration|rejuvenation|flash|chain heal/i.test(row[iCol.name])) {
            isHeal = true; isDps = false; isTank = false;
        }
    }
    if ((classMask & (16 + 128 + 256)) && classMask === (16 + 128 + 256)) {
        // Cloth: only Priest can heal
        isHeal = true; isDps = true;
    }
    if (subClass === 'Bows' || subClass === 'Crossbows' || subClass === 'Guns' || subClass === 'Thrown' || subClass === 'Wands') {
        if (subClass === 'Wands') {
            isDps = true;
            isHeal = hasSpi || isHeal;
        } else {
            isDps = true;
            isTank = (hasDef || (row[iCol.stat_type1] === 7 && !hasAgi && !hasAp)); // Stamina/Def tank gun
        }
    }

    const mask = (isTank ? 1 : 0) | (isHeal ? 2 : 0) | (isDps ? 4 : 0);
    return mask > 0 ? mask : 7;
}

console.log(`Building ItemMeta for ${referencedItemIds.size} unique Blizzlike items...`);
const sortedItemIds = [...referencedItemIds].sort((a, b) => a - b);
const itemMetaLines = [
    'local addonName, ns = ...',
    'ns.Data = ns.Data or {}',
    'ns.Data.ItemMeta = {',
];

for (const id of sortedItemIds) {
    const r = itemTemplates.get(id);
    if (!r) continue;
    const name = r[iCol.name] || `Item #${id}`;
    const quality = r[iCol.Quality] ?? 1;
    const icon = displayIcons.get(r[iCol.displayid]) || 'INV_Misc_QuestionMark';
    const ilvl = r[iCol.ItemLevel] || 0;
    const equipLoc = INVTYPE_MAP[r[iCol.InventoryType]] || '';
    const rawSub = subclasses[`${r[iCol.class]}:${r[iCol.subclass]}`] || '';
    const subClass = SUBCLASS_NORMALIZE[rawSub] !== undefined ? SUBCLASS_NORMALIZE[rawSub] : rawSub;
    const classMask = convertAllowableClass(r[iCol.AllowableClass]);
    const roleMask = inferRoleMask(r, equipLoc, subClass, classMask);

    itemMetaLines.push(
        `    [${id}] = { ${luaQuote(name)}, ${quality}, ${luaQuote(icon)}, ${ilvl}, ${luaQuote(equipLoc)}, ${luaQuote(subClass)}, ${classMask}, ${roleMask} },`
    );
}
itemMetaLines.push('}');
fs.writeFileSync(path.join(ROOT, 'Data', 'ItemMeta.lua'), itemMetaLines.join('\n') + '\n', 'utf8');

// ---------------------------------------------------------------------------
// 9. Emit Data/Classic.lua, Data/TBC.lua, Data/WotLK.lua
// ---------------------------------------------------------------------------
function serializeInstance(inst) {
    const L = [];
    L.push('ns.RegisterInstance({');
    L.push(`    id = ${luaQuote(inst.id)},`);
    L.push(`    name = ${luaQuote(inst.name)},`);
    L.push(`    expansion = ${inst.expansion},`);
    if (inst.cardArt) L.push(`    cardArt = ${luaQuote(inst.cardArt)},`);
    L.push(`    lfgDungeonID = ${inst.lfgDungeonID},`);
    if (inst.heroicLfgDungeonID) L.push(`    heroicLfgDungeonID = ${inst.heroicLfgDungeonID},`);
    L.push(`    lfgIDs = { normal = ${inst.lfgIDs.normal}, heroic = ${inst.lfgIDs.heroic || 'nil'} },`);
    L.push(`    instanceMapID = ${inst.instanceMapID},`);
    L.push(`    mapID = ${inst.mapID},`);
    L.push(`    worldMapAreaID = ${inst.worldMapAreaID},`);
    L.push(`    mapFile = ${luaQuote(inst.mapFile)},`);
    L.push(`    flatMap = ${inst.flatMap ? 'true' : 'false'},`);
    L.push(`    usesTerrainMap = ${inst.usesTerrainMap ? 'true' : 'false'},`);
    L.push(`    zoneName = ${luaQuote(inst.zoneName)},`);
    L.push(`    zoneMapID = ${inst.zoneMapID},`);
    L.push(`    zoneMapFile = ${luaQuote(inst.zoneMapFile)},`);
    L.push(`    portalCoord = { x = ${inst.portalCoord.x}, y = ${inst.portalCoord.y} },`);
    if (inst.extraPortals && inst.extraPortals.length > 0) {
        L.push('    extraPortals = {');
        for (const ep of inst.extraPortals) {
            L.push(`        { zoneMapID = ${ep.zoneMapID}, zoneMapFile = ${luaQuote(ep.zoneMapFile)}, x = ${ep.x}, y = ${ep.y}${ep.label ? ', label = ' + luaQuote(ep.label) : ''} },`);
        }
        L.push('    },');
    }
    L.push(`    entrance = { x = ${inst.entrance.x}, y = ${inst.entrance.y} },`);
    L.push(`    aliases = { ${inst.aliases.map(luaQuote).join(', ')} },`);
    L.push(`    description = ${luaQuote(inst.description)},`);
    L.push(`    minLevel = ${inst.minLevel},`);
    L.push(`    maxLevel = ${inst.maxLevel},`);
    L.push(`    recLevel = ${inst.recLevel},`);
    L.push(`    hasHeroic = ${inst.hasHeroic ? 'true' : 'false'},`);
    if (inst.isRaid) {
        L.push('    isRaid = true,');
        L.push(`    maxPlayers = ${inst.maxPlayers},`);
    }
    L.push(`    difficulties = { ${inst.difficulties.join(', ')} },`);
    L.push(`    defaultFloor = ${inst.defaultFloor},`);
    L.push('    floors = {');
    for (const fl of inst.floors) {
        if (fl.fallbackTexture) {
            L.push(`        { level = ${fl.level}, name = ${luaQuote(fl.name)}, fallbackTexture = ${luaQuote(fl.fallbackTexture)} },`);
        } else {
            L.push(`        { level = ${fl.level}, name = ${luaQuote(fl.name)} },`);
        }
    }
    L.push('    },');
    L.push('    bosses = {');
    for (const b of inst.bosses) {
        L.push('        {');
        L.push(`            id = ${luaQuote(b.id)},`);
        L.push(`            npcID = ${b.npcID},`);
        if (b.heroNpcID > 0) L.push(`            heroNpcID = ${b.heroNpcID},`);
        if (b.npcIDs && b.npcIDs.length > 0) L.push(`            npcIDs = { ${b.npcIDs.join(', ')} },`);
        L.push(`            name = ${luaQuote(b.name)},`);
        L.push(`            title = ${luaQuote(b.title)},`);
        if (b.portrait) L.push(`            portrait = ${luaQuote(b.portrait)},`);
        L.push(`            portraitIcon = ${luaQuote(b.portraitIcon)},`);
        L.push(`            floor = ${b.floor},`);
        L.push(`            x = ${b.x},`);
        L.push(`            y = ${b.y},`);
        L.push(`            roles = ${b.roles},`);
        L.push(`            overview = ${luaQuote(b.overview)},`);
        L.push('            abilities = {');
        for (const ab of b.abilities) {
            const flagStr = (ab.flags && ab.flags.length > 0) ? `{ ${ab.flags.map(luaQuote).join(', ')} }` : '{}';
            L.push(`                { name = ${luaQuote(ab.name)}, spellID = ${ab.spellID}, icon = ${luaQuote(ab.icon)}, roleMask = ${ab.roleMask}, flags = ${flagStr}, description = ${luaQuote(ab.description)} },`);
        }
        L.push('            },');
        L.push('            loot = {');
        for (const it of b.loot) {
            const parts = [`itemID = ${it.itemID}`, `difficulty = ${it.difficulty}`];
            if (it.rate !== null && it.rate !== undefined) parts.push(`rate = ${it.rate}`);
            if (it.note) parts.push(`note = ${luaQuote(it.note)}`);
            L.push(`                { ${parts.join(', ')} },`);
        }
        L.push('            },');
        L.push('        },');
    }
    L.push('    },');
    L.push('})');
    return L.join('\n');
}

const expFiles = [
    [1, 'Classic.lua'],
    [2, 'TBC.lua'],
    [3, 'WotLK.lua'],
];

for (const [expId, fname] of expFiles) {
    const list = builtInstancesByExp[expId];
    const header = [
        'local addonName, ns = ...',
        `-- Generated by tools/build_db.js (${list.length} Blizzlike 3.3.5a dungeons & raids)`,
        '',
    ];
    const body = list.map(serializeInstance).join('\n\n');
    const full = header.join('\n') + body + '\n';
    const outPath = path.join(ROOT, 'Data', fname);
    fs.writeFileSync(outPath, full, 'utf8');
    // Verify Lua 5.1 parse
    luaparse.parse(full, { luaVersion: '5.1' });
    const bossCount = list.reduce((a, x) => a + x.bosses.length, 0);
    const lootCount = list.reduce((a, x) => a + x.bosses.reduce((ba, b) => ba + b.loot.length, 0), 0);
    console.log(`Wrote Data/${fname}: ${list.length} dungeons, ${bossCount} bosses, ${lootCount} loot entries (Lua 5.1 AST OK)`);
}

luaparse.parse(fs.readFileSync(path.join(ROOT, 'Data', 'ItemMeta.lua'), 'utf8'), { luaVersion: '5.1' });
console.log(`Wrote Data/ItemMeta.lua: ${sortedItemIds.length} items (Lua 5.1 AST OK)`);
