'use strict';
/**
 * Compiles Locales/ruRU.lua and Locales/esES.lua from:
 *   - tools/locale_manual.json
 *   - tools/locale_spells_es_names.json + tools/locale_spells_es_descs.json
 *   - Official Blizzard WotLK 3.3.5a DBCs (Spell.dbc, ItemSubClass.dbc)
 *   - Official Babble/WDM locale tables (LibBabble-Zone-3.0, LibBabble-Boss-3.0, LibBabble-SubZone-3.0 ruRU, WDM global floors)
 */
const fs = require('fs');
const path = require('path');

const ADDON_DIR = path.resolve(__dirname, '..');
const SRC = 'C:/Users/Pisos/.gemini/antigravity/brain/f9efc6b3-265e-453c-a355-9faade51054f/scratch/sources';
const SCRATCH = 'C:/Users/Pisos/.gemini/antigravity/brain/12db1d4a-2324-4625-a7ef-5ecb33d9076e/scratch';
const ATLAS = path.join(SCRATCH, 'repos/Atlas/Atlas-main');
const WDM = path.join(SCRATCH, 'repos/WDM-addons/WDM-addons-main/WDM');

const fengari = require(path.join(ADDON_DIR, 'tools/node_modules/fengari'));
const lua = fengari.lua, lauxlib = fengari.lauxlib, lualib = fengari.lualib;

const manual = JSON.parse(fs.readFileSync(path.join(__dirname, 'locale_manual.json'), 'utf8'));
const esSpellNames = JSON.parse(fs.readFileSync(path.join(__dirname, 'locale_spells_es_names.json'), 'utf8'));
const esSpellDescs = JSON.parse(fs.readFileSync(path.join(__dirname, 'locale_spells_es_descs.json'), 'utf8'));
const enSpells = JSON.parse(fs.readFileSync(path.join(SRC, 'en_spells.json'), 'utf8'));
const enSubClasses = JSON.parse(fs.readFileSync(path.join(SRC, 'en_subclasses.json'), 'utf8'));

function readDbc(filePath) {
    const buf = fs.readFileSync(filePath);
    if (buf.toString('ascii', 0, 4) !== 'WDBC') throw new Error('Not WDBC: ' + filePath);
    const recCount = buf.readUInt32LE(4), fieldCount = buf.readUInt32LE(8), recSize = buf.readUInt32LE(12), strSize = buf.readUInt32LE(16);
    const recStart = 20, strBuf = buf.subarray(recStart + recCount * recSize, recStart + recCount * recSize + strSize);
    return {
        recCount, fieldCount,
        getStr: (off) => { if (!off || off >= strSize) return ''; const e = strBuf.indexOf(0, off); return strBuf.toString('utf8', off, e === -1 ? strSize : e); },
        getU32: (r, c) => buf.readUInt32LE(recStart + r * recSize + c * 4),
    };
}

function loadBabbleTable(filePath, locale) {
    const L = lauxlib.luaL_newstate(); lualib.luaL_openlibs(L);
    lauxlib.luaL_dostring(L, fengari.to_luastring(`
        _CAPTURED = {}
        local fakeBabble = {}
        function fakeBabble:SetBaseTranslations() end
        function fakeBabble:SetCurrentTranslations(tbl) _CAPTURED = tbl end
        function fakeBabble:LoadTranslations(fn) _CAPTURED = fn() end
        function fakeBabble:RegisterTranslations(loc, fn) if loc == "${locale}" then _CAPTURED = fn() end end
        function fakeBabble:AddLocale(_, loc, tbl) if loc == "${locale}" then _CAPTURED = tbl end end
        local fakeStub = setmetatable({}, {
            __call = function(_, name)
                if name == "LibBabble-3.0" then return { New = function() return fakeBabble end } end
                return fakeBabble
            end
        })
        function fakeStub:NewLibrary(name) if name == "LibBabble-3.0" then return { New = function() return fakeBabble end } end return fakeBabble end
        function fakeStub:GetLibrary(name) if name == "LibBabble-3.0" then return { New = function() return fakeBabble end } end return fakeBabble end
        LibStub = fakeStub; GetLocale = function() return "${locale}" end; GAME_LOCALE = "${locale}"
    `));
    lauxlib.luaL_dostring(L, fengari.to_luastring(fs.readFileSync(filePath, 'utf8')));
    lauxlib.luaL_dostring(L, fengari.to_luastring('local a={} for k,v in pairs(_CAPTURED or {}) do if type(k)=="string" and type(v)=="string" then table.insert(a,k.."\\t"..v) end end _O=table.concat(a,"\\n")'));
    lua.lua_getglobal(L, fengari.to_luastring('_O'));
    const m = {};
    for (const l of (lua.lua_tojsstring(L, -1) || '').split('\n')) {
        const i = l.indexOf('\t');
        if (i > 0) m[l.slice(0, i)] = l.slice(i + 1);
    }
    return m;
}

function loadSubZoneRu(fp) {
    const L = lauxlib.luaL_newstate(); lualib.luaL_openlibs(L);
    lauxlib.luaL_dostring(L, fengari.to_luastring('GetLocale = function() return "ruRU" end; _T = {}'));
    const txt = fs.readFileSync(fp, 'utf8');
    lauxlib.luaL_loadbuffer(L, fengari.to_luastring(txt), null, fengari.to_luastring('sz'));
    lua.lua_pushstring(L, fengari.to_luastring('LibBabble-SubZone-3.0'));
    lauxlib.luaL_dostring(L, fengari.to_luastring('return { ["LibBabble-SubZone-3.0-LoadingLib"] = { SetCurrentTranslations = function(_, t) _T = t end } }'));
    lua.lua_call(L, 2, 0);
    lauxlib.luaL_dostring(L, fengari.to_luastring('local a={} for k,v in pairs(_T) do table.insert(a,k.."\\t"..v) end _O=table.concat(a,"\\n")'));
    lua.lua_getglobal(L, fengari.to_luastring('_O'));
    const m = {};
    for (const l of (lua.lua_tojsstring(L, -1) || '').split('\n')) {
        const i = l.indexOf('\t');
        if (i > 0) m[l.slice(0, i)] = l.slice(i + 1);
    }
    return m;
}

function parseGlobalStrings(fp) {
    const out = {};
    for (const m of fs.readFileSync(fp, 'utf8').matchAll(/^([A-Z0-9_]+)\s*=\s*"([^"]*)";/gm)) {
        out[m[1]] = m[2];
    }
    return out;
}

// 1. Load Babble + WDM global strings
const bossRu = loadBabbleTable(path.join(ATLAS, 'Libs/LibBabble-Boss-3.0/LibBabble-Boss-3.0.lua'), 'ruRU');
const bossEs = loadBabbleTable(path.join(ATLAS, 'Libs/LibBabble-Boss-3.0/LibBabble-Boss-3.0.lua'), 'esES');
const bossEsMx = loadBabbleTable(path.join(ATLAS, 'Libs/LibBabble-Boss-3.0/LibBabble-Boss-3.0.lua'), 'esMX');
const zoneRu = loadBabbleTable(path.join(WDM, 'libs/LibBabble-Zone-3.0/LibBabble-Zone-3.0.lua'), 'ruRU');
const zoneEs = loadBabbleTable(path.join(WDM, 'libs/LibBabble-Zone-3.0/LibBabble-Zone-3.0.lua'), 'esES');
const subZoneRu = loadSubZoneRu(path.join(ATLAS, 'Libs/LibBabble-SubZone-3.0/Locale/ruRU.lua'));

const wdmEn = parseGlobalStrings(path.join(SRC, 'WDM_enus.lua'));
const wdmRu = parseGlobalStrings(path.join(WDM, 'locales/global/ruru.lua'));
const wdmEs = parseGlobalStrings(path.join(WDM, 'locales/global/eses.lua'));
const floorRuMap = {}, floorEsMap = {};
for (const [k, enVal] of Object.entries(wdmEn)) {
    if (wdmRu[k]) floorRuMap[enVal] = wdmRu[k];
    if (wdmEs[k]) floorEsMap[enVal] = wdmEs[k];
}

// 2. Load DBCs for ruRU spells + subclasses
const spellDbc = readDbc(path.join(SRC, 'Spell.dbc'));
const spellIdx = new Map();
for (let r = 0; r < spellDbc.recCount; r++) spellIdx.set(spellDbc.getU32(r, 0), r);

const iscDbc = readDbc(path.join(SRC, 'ItemSubClass.dbc'));
const subClassRuMap = {};
for (let r = 0; r < iscDbc.recCount; r++) {
    const cls = iscDbc.getU32(r, 0), sub = iscDbc.getU32(r, 1);
    const enShort = enSubClasses[cls + ':' + sub];
    const ruShort = iscDbc.getStr(iscDbc.getU32(r, 18));
    const ruVerb = iscDbc.getStr(iscDbc.getU32(r, 35));
    if (enShort && ruShort && !subClassRuMap[enShort]) {
        subClassRuMap[enShort] = ruShort;
    }
    // Map verbose weapon/armor names used in SpecFilter
    const VERB_KEYS = {
        '2:0': 'One-Handed Axes', '2:1': 'Two-Handed Axes', '2:2': 'Bows', '2:3': 'Guns',
        '2:4': 'One-Handed Maces', '2:5': 'Two-Handed Maces', '2:6': 'Polearms',
        '2:7': 'One-Handed Swords', '2:8': 'Two-Handed Swords', '2:10': 'Staves',
        '2:13': 'Fist Weapons', '2:15': 'Daggers', '2:16': 'Thrown', '2:18': 'Crossbows', '2:19': 'Wands',
        '4:1': 'Cloth', '4:2': 'Leather', '4:3': 'Mail', '4:4': 'Plate',
        '4:6': 'Shields', '4:7': 'Librams', '4:8': 'Idols', '4:9': 'Totems', '4:10': 'Sigils',
    };
    const vk = VERB_KEYS[cls + ':' + sub];
    if (vk) {
        subClassRuMap[vk] = (cls === 4 && sub >= 1 && sub <= 4) ? ruShort : (ruVerb || ruShort);
    }
}
subClassRuMap['Money(OBSOLETE)'] = 'Деньги';

// 3. Load addon instances, bosses, floors, abilities, and ItemMeta subclasses
const L = lauxlib.luaL_newstate(); lualib.luaL_openlibs(L);
lauxlib.luaL_dostring(L, fengari.to_luastring('ns = { Instances = {}, Data = { ItemMeta = {} } } function ns.RegisterInstance(x) table.insert(ns.Instances, x) end'));
for (const f of ['Data/Classic.lua', 'Data/TBC.lua', 'Data/WotLK.lua', 'Data/ItemMeta.lua']) {
    const code = fs.readFileSync(path.join(ADDON_DIR, f), 'utf8');
    lauxlib.luaL_loadbuffer(L, fengari.to_luastring(code), null, fengari.to_luastring(f));
    lua.lua_pushstring(L, fengari.to_luastring('RetailJournal335'));
    lua.lua_getglobal(L, fengari.to_luastring('ns'));
    lua.lua_call(L, 2, 0);
}

lauxlib.luaL_dostring(L, fengari.to_luastring(`
    local insts, zones, floors, bosses, titles, spells, subc = {}, {}, {}, {}, {}, {}, {}
    for _, inst in ipairs(ns.Instances) do
        table.insert(insts, inst.id .. "|" .. inst.name .. "|" .. (inst.zoneName or "") .. "|" .. (inst.description or ""))
        if inst.zoneName and inst.zoneName ~= "" then zones[inst.zoneName] = true end
        for _, fl in ipairs(inst.floors or {}) do floors[fl.name] = true end
        for _, b in ipairs(inst.bosses or {}) do
            bosses[b.name] = true
            if b.title and b.title ~= "" then titles[b.title] = true end
            for _, ab in ipairs(b.abilities or {}) do
                if ab.spellID and ab.spellID > 0 and not spells[ab.spellID] then
                    spells[ab.spellID] = (ab.name or "") .. "\\t" .. ((ab.description or ""):gsub("\\n", " "))
                end
            end
        end
    end
    for _, v in pairs(ns.Data.ItemMeta) do
        local sc = v.subClass or v[6]
        if sc and sc ~= "" then subc[sc] = true end
    end
    local function k(t) local a={} for x in pairs(t) do table.insert(a,x) end table.sort(a) return table.concat(a,"\\n") end
    local function kv(t) local a={} for x,y in pairs(t) do table.insert(a,tostring(x).."\\t"..y) end return table.concat(a,"\\n") end
    _I = table.concat(insts, "\\n")
    _Z = k(zones); _F = k(floors); _B = k(bosses); _T = k(titles); _SC = k(subc); _SP = kv(spells)
`));
const readGlobalLines = (g) => { lua.lua_getglobal(L, fengari.to_luastring(g)); return (lua.lua_tojsstring(L, -1) || '').split('\n').filter(Boolean); };
const addonInsts = readGlobalLines('_I').map(l => { const [id, name, zone, desc] = l.split('|'); return { id, name, zone, desc }; });
const addonZones = readGlobalLines('_Z');
const addonFloors = readGlobalLines('_F');
const addonBosses = readGlobalLines('_B');
const addonTitles = readGlobalLines('_T');
const addonSubClasses = readGlobalLines('_SC');
const addonSpells = readGlobalLines('_SP').map(l => { const [sid, name, desc] = l.split('\t'); return { id: Number(sid), name, desc }; }).sort((a, b) => a.id - b.id);

function cleanRuSpellDesc(sid, rawD) {
    if (!rawD) return '';
    const sp = enSpells[String(sid)] || {};
    const pts = sp.pts || [0, 0, 0];
    const abs0 = Math.abs(pts[0] || 0) || 100;
    const abs1 = Math.abs(pts[1] || 0) || 50;
    const abs2 = Math.abs(pts[2] || 0) || 25;
    return String(rawD)
        .replace(/\$\*[^;]+;\d*[smo]\d/g, String(abs0))
        .replace(/\$\{[^}]+\}/g, String(abs0))
        .replace(/\$<[a-zA-Z0-9_]+>/g, String(abs0))
        .replace(/\$\d*s1/g, String(abs0)).replace(/\$\d*s2/g, String(abs1)).replace(/\$\d*s3/g, String(abs2))
        .replace(/\$\d*m1/g, String(abs0)).replace(/\$\d*m2/g, String(abs1)).replace(/\$\d*m3/g, String(abs2))
        .replace(/\$\d*o1/g, String(abs0 * 3)).replace(/\$\d*o2/g, String(abs1 * 3))
        .replace(/\$\d*t1/g, '2').replace(/\$\d*t2/g, '2')
        .replace(/\$\d*d/g, '8 сек')
        .replace(/\$\d*a1/g, '10').replace(/\$\d*x1/g, '3')
        .replace(/\$[lL]([^:;]+):([^:;]+);/g, '$1')
        .replace(/\$[gG]([^:;]+):([^:;]+);/g, '$1')
        .replace(/с вероятностью %/g, 'с вероятностью поразить')
        .replace(/\$[a-zA-Z0-9_]+/g, '')
        .replace(/\.\.(?!\.)/g, '.')
        .replace(/\s+/g, ' ')
        .trim();
}

function buildLocalePayload(loc) {
    const isRu = loc === 'ruRU';
    const zoneBabble = isRu ? zoneRu : zoneEs;
    const bossBabble = isRu ? bossRu : bossEs;

    const ZONES = {};
    for (const z of addonZones) ZONES[z] = zoneBabble[z] || z;

    const INSTANCES = {};
    const INST_DESCS = {};
    for (const inst of addonInsts) {
        const over = manual.instancesExtra[loc] && manual.instancesExtra[loc][inst.name];
        INSTANCES[inst.name] = over || zoneBabble[inst.name] || inst.name;
        const d = manual.instDescs[loc] && manual.instDescs[loc][inst.id];
        if (!d) throw new Error(`Missing instDesc [${loc}] for ${inst.id}`);
        INST_DESCS[inst.id] = d;
    }

    const FLOORS = {};
    for (const fl of addonFloors) {
        if (isRu) {
            FLOORS[fl] = (manual.floorsExtra.ruRU[fl]) || floorRuMap[fl] || subZoneRu[fl] || fl;
        } else {
            // Note: DO NOT use LibBabble-SubZone esES due to Italian entries; manual.floorsExtra has verified Spanish for all 53!
            FLOORS[fl] = (manual.floorsExtra.esES[fl]) || floorEsMap[fl] || fl;
        }
        if (FLOORS[fl] === fl && fl !== 'Gundrak' && fl !== "Ahn'kahet") {
            console.warn(`WARN untranslated floor [${loc}]: ${fl}`);
        }
    }

    const BOSSES = {};
    for (const b of addonBosses) {
        const over = manual.bossesExtra[loc] && manual.bossesExtra[loc][b];
        let val = over || bossBabble[b];
        if (!isRu && (!val || val === b) && bossEsMx[b] && bossEsMx[b] !== b) {
            val = bossEsMx[b];
        }
        if (!val) throw new Error(`Missing boss [${loc}]: ${b}`);
        // Normalize curly apostrophe for bitmap WoW fonts
        val = val.replace(/’/g, "'").trim();
        BOSSES[b] = val;
    }

    const TITLES = {};
    for (const t of addonTitles) {
        const tr = manual.titles[loc] && manual.titles[loc][t];
        if (!tr) throw new Error(`Missing title [${loc}]: ${t}`);
        TITLES[t] = tr;
    }

    const SUBCLASSES = {};
    const srcSC = isRu ? subClassRuMap : manual.subClasses.esES;
    for (const sc of addonSubClasses) {
        if (!srcSC[sc]) throw new Error(`Missing ItemMeta subClass [${loc}]: ${sc}`);
        SUBCLASSES[sc] = srcSC[sc];
    }
    for (const [k, v] of Object.entries(srcSC)) {
        if (!SUBCLASSES[k]) SUBCLASSES[k] = v;
    }

    const SPELLS = {};
    for (const sp of addonSpells) {
        if (isRu) {
            const row = spellIdx.get(sp.id);
            if (row === undefined) throw new Error(`Missing ruRU Spell.dbc row for ${sp.id}`);
            const rName = spellDbc.getStr(spellDbc.getU32(row, 144));
            const rawD = spellDbc.getStr(spellDbc.getU32(row, 178));
            const rDesc = cleanRuSpellDesc(sp.id, rawD);
            SPELLS[sp.id] = rDesc ? [rName, rDesc] : [rName];
        } else {
            const eName = esSpellNames[sp.name];
            if (!eName) throw new Error(`Missing esES spell name for ${sp.id}: ${sp.name}`);
            let eDesc = '';
            const isFallbackTemplate = sp.desc.includes(' cast by ') && sp.desc.includes(' during the encounter.');
            if (sp.desc && !isFallbackTemplate) {
                eDesc = esSpellDescs[sp.desc];
                if (!eDesc) throw new Error(`Missing esES spell desc for ${sp.id}: ${sp.desc}`);
            }
            SPELLS[sp.id] = eDesc ? [eName, eDesc] : [eName];
        }
    }

    return {
        UI: manual.ui[loc],
        EXPANSIONS: manual.expansions[loc],
        CLASSES: manual.classes[loc],
        SPECS: manual.specs[loc],
        SLOTS: manual.slots[loc],
        EQUIPLOCS: manual.equipLocs[loc],
        SUBCLASSES,
        FLAGS: manual.flags[loc],
        NOTES: manual.notes[loc],
        ZONES,
        INSTANCES,
        INST_DESCS,
        FLOORS,
        BOSSES,
        TITLES,
        SPELLS,
    };
}

function luaStr(s) {
    return '"' + String(s).replace(/\\/g, '\\\\').replace(/"/g, '\\"').replace(/\r?\n/g, '\\n') + '"';
}

function writeLuaTable(lines, tbl, indent, sortKeys = true) {
    const keys = Object.keys(tbl);
    if (sortKeys) keys.sort((a, b) => a.localeCompare(b));
    for (const k of keys) {
        const v = tbl[k];
        if (Array.isArray(v)) {
            const items = v.map(luaStr).join(', ');
            lines.push(`${indent}[${k}] = { ${items} },`);
        } else {
            lines.push(`${indent}[${luaStr(k)}] = ${luaStr(v)},`);
        }
    }
}

function emitLocaleFile(loc, payload) {
    const lines = [
        'local addonName, ns = ...',
        'ns = ns or {}',
        'ns.Locales = ns.Locales or {}',
        '',
        `ns.Locales["${loc}"] = {`,
    ];

    for (const section of ['UI', 'EXPANSIONS', 'CLASSES', 'SPECS', 'SLOTS', 'EQUIPLOCS', 'SUBCLASSES', 'FLAGS', 'NOTES', 'ZONES', 'INSTANCES', 'INST_DESCS', 'FLOORS', 'BOSSES', 'TITLES']) {
        lines.push(`    ${section} = {`);
        if (section === 'EXPANSIONS') {
            for (const id of Object.keys(payload[section]).sort()) {
                lines.push(`        [${id}] = ${luaStr(payload[section][id])},`);
            }
        } else {
            writeLuaTable(lines, payload[section], '        ', true);
        }
        lines.push('    },');
    }

    lines.push('    SPELLS = {');
    const spIds = Object.keys(payload.SPELLS).map(Number).sort((a, b) => a - b);
    for (const sid of spIds) {
        const arr = payload.SPELLS[sid].map(luaStr).join(', ');
        lines.push(`        [${sid}] = { ${arr} },`);
    }
    lines.push('    },');
    lines.push('}');
    lines.push('');

    const outPath = path.join(ADDON_DIR, 'Locales', `${loc}.lua`);
    fs.mkdirSync(path.dirname(outPath), { recursive: true });
    fs.writeFileSync(outPath, lines.join('\n'), 'utf8');
    const stat = fs.statSync(outPath);
    console.log(`Wrote ${outPath} (${stat.size} bytes) -> UI=${Object.keys(payload.UI).length}, ZONES=${Object.keys(payload.ZONES).length}, INST=${Object.keys(payload.INSTANCES).length}, DESCS=${Object.keys(payload.INST_DESCS).length}, FLOORS=${Object.keys(payload.FLOORS).length}, BOSSES=${Object.keys(payload.BOSSES).length}, TITLES=${Object.keys(payload.TITLES).length}, SPELLS=${spIds.length}`);
}

const ruPayload = buildLocalePayload('ruRU');
const esPayload = buildLocalePayload('esES');
emitLocaleFile('ruRU', ruPayload);
emitLocaleFile('esES', esPayload);
