#!/usr/bin/env node
/**
 * RetailJournal335 Static Validator & Dataset Integrity Checker
 */
'use strict';

const fs = require('fs');
const path = require('path');
const luaparse = require('./node_modules/luaparse');

const ROOT = path.resolve(__dirname, '..');

let failures = 0;
function fail(msg) {
    console.error('  [FAIL]', msg);
    failures++;
}
function pass(msg) {
    console.log('  [PASS]', msg);
}

console.log('=== 1. TOC & Bindings Validation ===');
const tocPath = path.join(ROOT, 'RetailJournal335.toc');
if (!fs.existsSync(tocPath)) fail('Missing RetailJournal335.toc');
const tocText = fs.readFileSync(tocPath, 'utf8');
if (!/^## Interface:\s*30300/m.test(tocText)) fail('TOC missing ## Interface: 30300');
else pass('TOC Interface is 30300');

const tocFiles = tocText
    .split(/\r?\n/)
    .map(l => l.trim())
    .filter(l => l && !l.startsWith('#'));

for (const rel of tocFiles) {
    const abs = path.join(ROOT, rel.replace(/\\/g, path.sep));
    if (!fs.existsSync(abs)) fail(`TOC file missing: ${rel}`);
}
if (tocFiles.length > 0) pass(`All ${tocFiles.length} TOC script files exist`);

const bindingsPath = path.join(ROOT, 'Bindings.xml');
if (!fs.existsSync(bindingsPath)) fail('Missing Bindings.xml');
else {
    const bxml = fs.readFileSync(bindingsPath, 'utf8');
    if (!bxml.includes('<Bindings>') || !bxml.includes('TOGGLERETAILJOURNAL335')) fail('Bindings.xml missing expected binding definition');
    else pass('Bindings.xml valid');
}

console.log('\n=== 2. Lua 5.1 AST Parse & Post-3.3.5 API Hygiene ===');
const FORBIDDEN_IDENTIFIERS = [
    'GetPrimaryTalentTree',
    'GetSpecialization',
    'SetItemByID',
    'SetPortraitZoom',
    'EJ_GetEncounterInfo',
    'EJ_GetCreatureInfo',
    'EJ_GetLootInfo',
    'C_EncounterJournal',
    'C_Map',
    'GetTexCoordsForRoleSmallCircle',
    'GetLFGDungeonEncounterInfo',
];
const FORBIDDEN_EVENTS = [
    'GET_ITEM_INFO_RECEIVED',
];

function stripCommentsAndStrings(src) {
    // Replace block comments, line comments, and string literals for identifier scan
    return src
        .replace(/--\[(=*)\[[\s\S]*?\]\1\]/g, ' ')
        .replace(/--[^\n]*/g, ' ')
        .replace(/"(?:\\.|[^"\\])*"/g, '""')
        .replace(/'(?:\\.|[^'\\])*'/g, "''");
}

for (const rel of tocFiles) {
    if (!rel.toLowerCase().endsWith('.lua')) continue;
    const abs = path.join(ROOT, rel.replace(/\\/g, path.sep));
    const src = fs.readFileSync(abs, 'utf8');
    try {
        luaparse.parse(src, { luaVersion: '5.1', encodingMode: 'x-user-defined' });
    } catch (e) {
        fail(`Lua 5.1 syntax error in ${rel}: ${e.message}`);
        continue;
    }

    const codeOnly = stripCommentsAndStrings(src);
    for (const ident of FORBIDDEN_IDENTIFIERS) {
        const re = new RegExp('\\b' + ident + '\\b');
        if (re.test(codeOnly)) {
            fail(`Forbidden post-3.3.5 identifier "${ident}" used in ${rel}`);
        }
    }
    const noComments = src.replace(/--\[(=*)\[[\s\S]*?\]\1\]/g, ' ').replace(/--[^\n]*/g, ' ');
    for (const ev of FORBIDDEN_EVENTS) {
        if (noComments.includes('"' + ev + '"') || noComments.includes("'" + ev + "'")) {
            fail(`Forbidden post-3.3.5 event "${ev}" referenced in ${rel}`);
        }
    }
}
pass(`Parsed & API-hygiene checked all ${tocFiles.length} Lua files`);

console.log('\n=== 3. Texture Header & Referenced Asset Verification ===');
function verifyTGA(filePath) {
    const buf = fs.readFileSync(filePath);
    if (buf.length < 18) return 'File too small for TGA header';
    const idLen = buf[0];
    const colorMapType = buf[1];
    const imageType = buf[2];
    const width = buf.readUInt16LE(12);
    const height = buf.readUInt16LE(14);
    const bpp = buf[16];
    if (colorMapType !== 0 || imageType !== 2) return `Unexpected TGA type ${imageType}`;
    if (bpp !== 32) return `Expected 32bpp RGBA, got ${bpp}`;
    if ((width & (width - 1)) !== 0 || (height & (height - 1)) !== 0) return `Non-power-of-two ${width}x${height}`;
    const expectedSize = 18 + idLen + width * height * 4;
    if (buf.length < expectedSize) return `Truncated pixel data (${buf.length} < ${expectedSize})`;
    return null;
}

function verifyBLP2(filePath) {
    const buf = fs.readFileSync(filePath);
    if (buf.length < 148) return 'File too small for BLP2 header';
    if (buf.subarray(0, 4).toString('ascii') !== 'BLP2') return 'Missing BLP2 signature';
    const compression = buf[8];
    const alphaEnc = buf[10];
    const width = buf.readUInt32LE(12);
    const height = buf.readUInt32LE(16);
    if (compression !== 2 && compression !== 1 && compression !== 3) return `Invalid compression ${compression}`;
    if ((width & (width - 1)) !== 0 || (height & (height - 1)) !== 0) return `Non-power-of-two ${width}x${height}`;
    const mip0Off = buf.readUInt32LE(20);
    const mip0Sz = buf.readUInt32LE(84);
    if (mip0Off < 148 || mip0Off + mip0Sz > buf.length) return `Invalid mip0 range (${mip0Off}+${mip0Sz} > ${buf.length})`;
    if (compression === 2 && alphaEnc !== 0 && alphaEnc !== 1 && alphaEnc !== 7) return `Invalid DXT alphaEnc ${alphaEnc}`;
    return null;
}

const uiTexDir = path.join(ROOT, 'Textures', 'UI');
const mapTexDir = path.join(ROOT, 'Textures', 'Maps');
const portraitTexDir = path.join(ROOT, 'Textures', 'Portraits');
const bannerTexDir = path.join(ROOT, 'Textures', 'Banners');
let tgaChecked = 0, blpChecked = 0;
for (const dir of [uiTexDir, mapTexDir, portraitTexDir, bannerTexDir]) {
    if (!fs.existsSync(dir)) { fail(`Missing texture dir: ${dir}`); continue; }
    for (const f of fs.readdirSync(dir)) {
        if (f.endsWith('.blp')) {
            const err = verifyBLP2(path.join(dir, f));
            if (err) fail(`Invalid BLP2 ${f}: ${err}`);
            blpChecked++;
        } else if (f.endsWith('.tga')) {
            const err = verifyTGA(path.join(dir, f));
            if (err) fail(`Invalid TGA ${f}: ${err}`);
            tgaChecked++;
        }
    }
}
pass(`Verified ${blpChecked} BLP2 textures and ${tgaChecked} TGA textures (power-of-two)`);

// Check addon texture paths referenced in Lua files
const addonTexRefs = new Set();
for (const rel of tocFiles) {
    const abs = path.join(ROOT, rel.replace(/\\/g, path.sep));
    const src = fs.readFileSync(abs, 'utf8');
    for (const m of src.matchAll(/Interface\\\\AddOns\\\\RetailJournal335\\\\(Textures\\\\[^"']+)/g)) {
        const clean = m[1].replace(/\\\\/g, path.sep);
        if (!clean.includes('..') && !clean.endsWith(path.sep)) {
            addonTexRefs.add(clean);
        }
    }
}
for (const texRel of addonTexRefs) {
    const hasExact = (texRel.endsWith('.blp') || texRel.endsWith('.tga')) && fs.existsSync(path.join(ROOT, texRel));
    const hasBlp = fs.existsSync(path.join(ROOT, texRel + '.blp'));
    const hasTga = fs.existsSync(path.join(ROOT, texRel + '.tga'));
    if (!hasExact && !hasBlp && !hasTga) {
        fail(`Missing referenced addon texture: ${texRel}.blp/.tga`);
    }
}
pass(`All ${addonTexRefs.size} literal addon texture references resolve to .blp/.tga files`);

if (failures > 0) {
    console.error(`\nStatic validation FAILED with ${failures} issue(s).`);
    process.exit(1);
}
console.log('\nStatic validation PASSED with 0 errors!');
