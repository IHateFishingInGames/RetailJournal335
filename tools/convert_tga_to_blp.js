#!/usr/bin/env node
/**
 * Converts 32bpp uncompressed .tga textures in Textures/{Banners,Maps,Portraits,UI}
 * to WoW 3.3.5a BLP2 textures (DXT1 for opaque images, DXT5 for alpha images)
 * with full mipmap chains, dramatically reducing addon & zip size.
 */
'use strict';

const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '..');
const TEXTURES_DIR = path.join(ROOT, 'Textures');
const SUBDIRS = ['Banners', 'Maps', 'Portraits', 'UI'];

function decodeTGA(buf) {
    if (buf.length < 18) throw new Error('TGA too small');
    const idLen = buf[0];
    const cmType = buf[1];
    const imgType = buf[2];
    const w = buf.readUInt16LE(12);
    const h = buf.readUInt16LE(14);
    const bpp = buf[16];
    const desc = buf[17];
    if (cmType !== 0 || imgType !== 2 || bpp !== 32) {
        throw new Error(`Unsupported TGA format: cm=${cmType} type=${imgType} bpp=${bpp}`);
    }
    const topDown = !!(desc & 0x20);
    const rgba = Buffer.allocUnsafe(w * h * 4);
    let srcOff = 18 + idLen;
    for (let rawY = 0; rawY < h; rawY++) {
        const y = topDown ? rawY : (h - 1 - rawY);
        const rowBase = y * w * 4;
        for (let x = 0; x < w; x++) {
            const dst = rowBase + x * 4;
            rgba[dst] = buf[srcOff + 2];     // R
            rgba[dst + 1] = buf[srcOff + 1]; // G
            rgba[dst + 2] = buf[srcOff];     // B
            rgba[dst + 3] = buf[srcOff + 3]; // A
            srcOff += 4;
        }
    }
    return { width: w, height: h, rgba };
}

function hasTransparency(rgba) {
    for (let i = 3; i < rgba.length; i += 4) {
        if (rgba[i] < 255) return true;
    }
    return false;
}

function downsampleBox(srcW, srcH, srcRgba, hasAlpha) {
    const dstW = Math.max(1, srcW >> 1);
    const dstH = Math.max(1, srcH >> 1);
    const dst = Buffer.allocUnsafe(dstW * dstH * 4);
    for (let y = 0; y < dstH; y++) {
        const sy0 = Math.min(srcH - 1, y * 2);
        const sy1 = Math.min(srcH - 1, y * 2 + 1);
        for (let x = 0; x < dstW; x++) {
            const sx0 = Math.min(srcW - 1, x * 2);
            const sx1 = Math.min(srcW - 1, x * 2 + 1);
            const p0 = (sy0 * srcW + sx0) * 4;
            const p1 = (sy0 * srcW + sx1) * 4;
            const p2 = (sy1 * srcW + sx0) * 4;
            const p3 = (sy1 * srcW + sx1) * 4;
            const d = (y * dstW + x) * 4;
            if (!hasAlpha) {
                dst[d] = (srcRgba[p0] + srcRgba[p1] + srcRgba[p2] + srcRgba[p3] + 2) >> 2;
                dst[d + 1] = (srcRgba[p0 + 1] + srcRgba[p1 + 1] + srcRgba[p2 + 1] + srcRgba[p3 + 1] + 2) >> 2;
                dst[d + 2] = (srcRgba[p0 + 2] + srcRgba[p1 + 2] + srcRgba[p2 + 2] + srcRgba[p3 + 2] + 2) >> 2;
                dst[d + 3] = 255;
            } else {
                const a0 = srcRgba[p0 + 3], a1 = srcRgba[p1 + 3], a2 = srcRgba[p2 + 3], a3 = srcRgba[p3 + 3];
                const aSum = a0 + a1 + a2 + a3;
                dst[d + 3] = (aSum + 2) >> 2;
                if (aSum > 0) {
                    dst[d] = Math.round((srcRgba[p0] * a0 + srcRgba[p1] * a1 + srcRgba[p2] * a2 + srcRgba[p3] * a3) / aSum);
                    dst[d + 1] = Math.round((srcRgba[p0 + 1] * a0 + srcRgba[p1 + 1] * a1 + srcRgba[p2 + 1] * a2 + srcRgba[p3 + 1] * a3) / aSum);
                    dst[d + 2] = Math.round((srcRgba[p0 + 2] * a0 + srcRgba[p1 + 2] * a1 + srcRgba[p2 + 2] * a2 + srcRgba[p3 + 2] * a3) / aSum);
                } else {
                    dst[d] = 0; dst[d + 1] = 0; dst[d + 2] = 0;
                }
            }
        }
    }
    return { width: dstW, height: dstH, rgba: dst };
}

function toRGB565(r, g, b) {
    const r5 = Math.max(0, Math.min(31, Math.round(r * 31 / 255)));
    const g6 = Math.max(0, Math.min(63, Math.round(g * 63 / 255)));
    const b5 = Math.max(0, Math.min(31, Math.round(b * 31 / 255)));
    return (r5 << 11) | (g6 << 5) | b5;
}

function fromRGB565(c) {
    return [
        Math.round(((c >> 11) & 31) * 255 / 31),
        Math.round(((c >> 5) & 63) * 255 / 63),
        Math.round((c & 31) * 255 / 31),
    ];
}

function encodeColorBlock(blockRgb, out, outOff) {
    // 1. Find min/max bounding box and pick best diagonal axis via max-variance channel
    let minR = 255, minG = 255, minB = 255;
    let maxR = 0, maxG = 0, maxB = 0;
    for (let i = 0; i < 16; i++) {
        const o = i * 3;
        const r = blockRgb[o], g = blockRgb[o + 1], b = blockRgb[o + 2];
        if (r < minR) minR = r; if (r > maxR) maxR = r;
        if (g < minG) minG = g; if (g > maxG) maxG = g;
        if (b < minB) minB = b; if (b > maxB) maxB = b;
    }

    // Also compute principal diagonal using pixel furthest apart along dominant channel covariance
    let bestP0 = [minR, minG, minB], bestP1 = [maxR, maxG, maxB];
    const spanR = maxR - minR, spanG = maxG - minG, spanB = maxB - minB;
    if (spanR > 0 || spanG > 0 || spanB > 0) {
        // Covariance projection onto centroid axis for accurate diagonal orientation
        let meanR = 0, meanG = 0, meanB = 0;
        for (let i = 0; i < 16; i++) {
            meanR += blockRgb[i * 3];
            meanG += blockRgb[i * 3 + 1];
            meanB += blockRgb[i * 3 + 2];
        }
        meanR /= 16; meanG /= 16; meanB /= 16;

        // Seed axis with max-span pixel pair
        let axR = spanR, axG = spanG, axB = spanB;
        let maxD = -1, seedA = 0;
        for (let i = 0; i < 16; i++) {
            const dr = blockRgb[i * 3] - meanR;
            const dg = blockRgb[i * 3 + 1] - meanG;
            const db = blockRgb[i * 3 + 2] - meanB;
            const d = dr * dr + dg * dg + db * db;
            if (d > maxD) { maxD = d; seedA = i; }
        }
        axR = blockRgb[seedA * 3] - meanR;
        axG = blockRgb[seedA * 3 + 1] - meanG;
        axB = blockRgb[seedA * 3 + 2] - meanB;

        // Two power-iteration steps for dominant principal direction
        for (let it = 0; it < 2; it++) {
            let nr = 0, ng = 0, nb = 0;
            for (let i = 0; i < 16; i++) {
                const dr = blockRgb[i * 3] - meanR;
                const dg = blockRgb[i * 3 + 1] - meanG;
                const db = blockRgb[i * 3 + 2] - meanB;
                const dot = dr * axR + dg * axG + db * axB;
                nr += dr * dot; ng += dg * dot; nb += db * dot;
            }
            const len = Math.hypot(nr, ng, nb);
            if (len > 1e-6) { axR = nr / len; axG = ng / len; axB = nb / len; }
        }

        let minProj = Infinity, maxProj = -Infinity, minIdx = 0, maxIdx = 0;
        for (let i = 0; i < 16; i++) {
            const proj = (blockRgb[i * 3] - meanR) * axR + (blockRgb[i * 3 + 1] - meanG) * axG + (blockRgb[i * 3 + 2] - meanB) * axB;
            if (proj < minProj) { minProj = proj; minIdx = i; }
            if (proj > maxProj) { maxProj = proj; maxIdx = i; }
        }
        bestP0 = [blockRgb[maxIdx * 3], blockRgb[maxIdx * 3 + 1], blockRgb[maxIdx * 3 + 2]];
        bestP1 = [blockRgb[minIdx * 3], blockRgb[minIdx * 3 + 1], blockRgb[minIdx * 3 + 2]];
    }

    let c0 = toRGB565(bestP0[0], bestP0[1], bestP0[2]);
    let c1 = toRGB565(bestP1[0], bestP1[1], bestP1[2]);
    // Ensure c0 > c1 for 4-color opaque mode (and standard DXT1/DXT5 behavior)
    if (c0 < c1) {
        const tmp = c0; c0 = c1; c1 = tmp;
    }

    const q0 = fromRGB565(c0);
    const q1 = fromRGB565(c1);
    const pal = [
        q0,
        q1,
        [Math.round((2 * q0[0] + q1[0]) / 3), Math.round((2 * q0[1] + q1[1]) / 3), Math.round((2 * q0[2] + q1[2]) / 3)],
        [Math.round((q0[0] + 2 * q1[0]) / 3), Math.round((q0[1] + 2 * q1[1]) / 3), Math.round((q0[2] + 2 * q1[2]) / 3)],
    ];

    let idxBits = 0;
    if (c0 === c1) {
        idxBits = 0; // All pixels map to color 0 (exact c0)
    } else {
        for (let i = 0; i < 16; i++) {
            const r = blockRgb[i * 3], g = blockRgb[i * 3 + 1], b = blockRgb[i * 3 + 2];
            let bestCi = 0, bestErr = Infinity;
            for (let k = 0; k < 4; k++) {
                const dr = r - pal[k][0], dg = g - pal[k][1], db = b - pal[k][2];
                const err = dr * dr * 0.30 + dg * dg * 0.59 + db * db * 0.11;
                if (err < bestErr) { bestErr = err; bestCi = k; }
            }
            idxBits |= (bestCi << (i * 2));
        }
    }

    out.writeUInt16LE(c0, outOff);
    out.writeUInt16LE(c1, outOff + 2);
    out.writeUInt32LE(idxBits >>> 0, outOff + 4);
}

function encodeDXT5AlphaBlock(blockAlpha, out, outOff) {
    let minA = 255, maxA = 0;
    let minMid = 255, maxMid = 0;
    let hasZero = false, hasFull = false;
    for (let i = 0; i < 16; i++) {
        const a = blockAlpha[i];
        if (a < minA) minA = a;
        if (a > maxA) maxA = a;
        if (a === 0) hasZero = true;
        else if (a === 255) hasFull = true;
        else {
            if (a < minMid) minMid = a;
            if (a > maxMid) maxMid = a;
        }
    }

    if (minA === maxA) {
        out[outOff] = minA;
        out[outOff + 1] = minA;
        out.fill(0, outOff + 2, outOff + 8);
        return;
    }

    function evalMode(a0, a1) {
        const lut = [a0, a1, 0, 0, 0, 0, 0, 0];
        if (a0 > a1) {
            for (let k = 1; k <= 6; k++) lut[k + 1] = Math.round(((7 - k) * a0 + k * a1) / 7);
        } else {
            for (let k = 1; k <= 4; k++) lut[k + 1] = Math.round(((5 - k) * a0 + k * a1) / 5);
            lut[6] = 0; lut[7] = 255;
        }
        let err = 0;
        const idx = new Uint8Array(16);
        for (let i = 0; i < 16; i++) {
            const a = blockAlpha[i];
            let bestK = 0, bestD = 999999;
            for (let k = 0; k < 8; k++) {
                const d = Math.abs(a - lut[k]);
                if (d < bestD) { bestD = d; bestK = k; }
            }
            err += bestD * bestD;
            idx[i] = bestK;
        }
        return { a0, a1, err, idx };
    }

    // Mode 1: 8-level interpolation across [minA..maxA]
    let best = evalMode(maxA, minA);
    // Mode 2: 6-level interpolation + exact 0 & 255 endpoints when needed
    if (hasZero || hasFull) {
        const lo = minMid <= maxMid ? minMid : minA;
        const hi = minMid <= maxMid ? maxMid : maxA;
        const alt = evalMode(lo, hi);
        if (alt.err < best.err) best = alt;
    }

    out[outOff] = best.a0;
    out[outOff + 1] = best.a1;
    let bits = BigInt(0);
    for (let i = 0; i < 16; i++) {
        bits |= BigInt(best.idx[i]) << BigInt(i * 3);
    }
    for (let k = 0; k < 6; k++) {
        out[outOff + 2 + k] = Number((bits >> BigInt(k * 8)) & 0xffn);
    }
}

function encodeLevelDXT(w, h, rgba, useDXT5) {
    const bw = Math.max(1, Math.ceil(w / 4));
    const bh = Math.max(1, Math.ceil(h / 4));
    const blockSize = useDXT5 ? 16 : 8;
    const out = Buffer.allocUnsafe(bw * bh * blockSize);
    const blockRgb = new Uint8Array(48);
    const blockAlpha = new Uint8Array(16);

    for (let by = 0; by < bh; by++) {
        for (let bx = 0; bx < bw; bx++) {
            for (let py = 0; py < 4; py++) {
                const sy = Math.min(h - 1, by * 4 + py);
                for (let px = 0; px < 4; px++) {
                    const sx = Math.min(w - 1, bx * 4 + px);
                    const si = (sy * w + sx) * 4;
                    const i = py * 4 + px;
                    blockRgb[i * 3] = rgba[si];
                    blockRgb[i * 3 + 1] = rgba[si + 1];
                    blockRgb[i * 3 + 2] = rgba[si + 2];
                    blockAlpha[i] = rgba[si + 3];
                }
            }
            const outOff = (by * bw + bx) * blockSize;
            if (useDXT5) {
                encodeDXT5AlphaBlock(blockAlpha, out, outOff);
                encodeColorBlock(blockRgb, out, outOff + 8);
            } else {
                encodeColorBlock(blockRgb, out, outOff);
            }
        }
    }
    return out;
}

function encodeBLP2(width, height, rgba, useDXT5) {
    const mips = [];
    let cw = width, ch = height, cur = rgba;
    while (true) {
        mips.push(encodeLevelDXT(cw, ch, cur, useDXT5));
        if (cw === 1 && ch === 1) break;
        const next = downsampleBox(cw, ch, cur, useDXT5);
        cw = next.width; ch = next.height; cur = next.rgba;
        if (mips.length >= 16) break;
    }

    const header = Buffer.alloc(148);
    header.write('BLP2', 0, 4, 'ascii');
    header.writeUInt32LE(1, 4);                // type = 1
    header[8] = 2;                             // compression = 2 (DXT)
    header[9] = useDXT5 ? 8 : 0;               // alphaDepth
    header[10] = useDXT5 ? 7 : 0;              // alphaEncoding (0=DXT1, 7=DXT5)
    header[11] = mips.length > 1 ? 1 : 0;      // hasMips
    header.writeUInt32LE(width, 12);
    header.writeUInt32LE(height, 16);

    let offset = 148;
    for (let i = 0; i < mips.length; i++) {
        header.writeUInt32LE(offset, 20 + i * 4);
        header.writeUInt32LE(mips[i].length, 84 + i * 4);
        offset += mips[i].length;
    }

    return Buffer.concat([header, ...mips]);
}

function main() {
    const deleteTga = process.argv.includes('--delete-tga');
    const backupDir = process.argv.find(a => a.startsWith('--backup='))?.slice('--backup='.length) || null;
    if (backupDir) fs.mkdirSync(backupDir, { recursive: true });

    let total = 0, dxt1Count = 0, dxt5Count = 0;
    let tgaBytes = 0, blpBytes = 0;

    for (const sub of SUBDIRS) {
        const dir = path.join(TEXTURES_DIR, sub);
        if (!fs.existsSync(dir)) continue;
        for (const f of fs.readdirSync(dir)) {
            if (!f.endsWith('.tga')) continue;
            const tgaPath = path.join(dir, f);
            const blpPath = path.join(dir, f.replace(/\.tga$/i, '.blp'));
            const tgaBuf = fs.readFileSync(tgaPath);
            tgaBytes += tgaBuf.length;

            const { width, height, rgba } = decodeTGA(tgaBuf);
            const useDXT5 = hasTransparency(rgba);
            const blpBuf = encodeBLP2(width, height, rgba, useDXT5);
            fs.writeFileSync(blpPath, blpBuf);
            blpBytes += blpBuf.length;

            if (useDXT5) dxt5Count++; else dxt1Count++;
            total++;

            if (backupDir) {
                const subBackup = path.join(backupDir, sub);
                fs.mkdirSync(subBackup, { recursive: true });
                fs.copyFileSync(tgaPath, path.join(subBackup, f));
            }
            if (deleteTga) {
                fs.unlinkSync(tgaPath);
            }
        }
    }

    console.log(`Converted ${total} TGA textures -> BLP2 (${dxt1Count} DXT1, ${dxt5Count} DXT5)`);
    console.log(`Total raw size: ${(tgaBytes / 1048576).toFixed(2)} MB -> ${(blpBytes / 1048576).toFixed(2)} MB (${deleteTga ? 'deleted .tga originals' : 'kept .tga originals'})`);
}

if (require.main === module) {
    main();
} else {
    module.exports = { encodeBLP2, decodeTGA, hasTransparency };
}
