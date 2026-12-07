#!/usr/bin/env node
/**
 * RetailJournal335 Procedural Texture & Dungeon Map Generator
 * Pure Node.js (zero native/external dependencies).
 * Outputs uncompressed 32-bit RGBA (BGRA byte order) power-of-two .tga files
 * compatible with World of Warcraft 3.3.5a (Interface 30300).
 */

"use strict";

const fs = require("fs");
const path = require("path");

const ROOT_DIR = path.resolve(__dirname, "..");
const UI_OUT_DIR = path.join(ROOT_DIR, "Textures", "UI");
const MAPS_OUT_DIR = path.join(ROOT_DIR, "Textures", "Maps");

// ============================================================================
// 1. Math, Color, Noise & SDF Primitives
// ============================================================================

function clamp(v, lo, hi) {
  return v < lo ? lo : v > hi ? hi : v;
}

function clamp01(v) {
  return v < 0 ? 0 : v > 1 ? 1 : v;
}

function mix(a, b, t) {
  return a + (b - a) * t;
}

function smoothstep(e0, e1, x) {
  const t = clamp01((x - e0) / (e1 - e0));
  return t * t * (3 - 2 * t);
}

function mixRGB(c1, c2, t) {
  return [
    mix(c1[0], c2[0], t),
    mix(c1[1], c2[1], t),
    mix(c1[2], c2[2], t),
  ];
}

function hashString(str) {
  let h = 2166136261 >>> 0;
  for (let i = 0; i < str.length; i++) {
    h ^= str.charCodeAt(i);
    h = Math.imul(h, 16777619);
  }
  return h >>> 0;
}

function hash2D(ix, iy, seed) {
  let h = (Math.imul(ix, 374761393) + Math.imul(iy, 668265263) + Math.imul(seed, 1442695041)) | 0;
  h = Math.imul(h ^ (h >>> 13), 1274126177);
  h = h ^ (h >>> 16);
  return (h >>> 0) / 4294967295;
}

function valueNoise2D(x, y, seed) {
  const ix = Math.floor(x);
  const iy = Math.floor(y);
  const fx = x - ix;
  const fy = y - iy;
  const ux = fx * fx * fx * (fx * (fx * 6 - 15) + 10);
  const uy = fy * fy * fy * (fy * (fy * 6 - 15) + 10);

  const a = hash2D(ix, iy, seed);
  const b = hash2D(ix + 1, iy, seed);
  const c = hash2D(ix, iy + 1, seed);
  const d = hash2D(ix + 1, iy + 1, seed);

  return mix(mix(a, b, ux), mix(c, d, ux), uy);
}

function fbm2D(x, y, octaves, seed) {
  let sum = 0;
  let amp = 0.5;
  let freq = 1.0;
  let norm = 0;
  for (let i = 0; i < octaves; i++) {
    sum += amp * valueNoise2D(x * freq, y * freq, seed + i * 1013);
    norm += amp;
    amp *= 0.5;
    freq *= 2.03;
  }
  return sum / norm;
}

function sdCircle(px, py, cx, cy, r) {
  return Math.hypot(px - cx, py - cy) - r;
}

function sdRoundedBox(px, py, cx, cy, hw, hh, r) {
  const dx = Math.abs(px - cx) - hw + r;
  const dy = Math.abs(py - cy) - hh + r;
  return Math.hypot(Math.max(dx, 0), Math.max(dy, 0)) + Math.min(Math.max(dx, dy), 0) - r;
}

function sdOctagon(px, py, cx, cy, r) {
  let x = Math.abs(px - cx);
  let y = Math.abs(py - cy);
  const k1 = -0.9238795325; // cos(3pi/8)
  const k2 = 0.3826834323;  // sin(3pi/8)
  const k3 = 0.4142135623;  // tan(pi/8)
  const dot1 = k1 * x + k2 * y;
  if (dot1 < 0) {
    x -= 2 * dot1 * k1;
    y -= 2 * dot1 * k2;
  }
  const dot2 = -k1 * x + k2 * y;
  if (dot2 < 0) {
    x -= 2 * dot2 * -k1;
    y -= 2 * dot2 * k2;
  }
  x -= clamp(x, -k3 * r, k3 * r);
  y -= r;
  return Math.hypot(x, y) * Math.sign(y);
}

function sdSegment(px, py, ax, ay, bx, by) {
  const vx = bx - ax;
  const vy = by - ay;
  const wx = px - ax;
  const wy = py - ay;
  const lenSq = vx * vx + vy * vy;
  if (lenSq < 1e-10) return Math.hypot(wx, wy);
  const t = clamp01((wx * vx + wy * vy) / lenSq);
  return Math.hypot(wx - vx * t, wy - vy * t);
}

// Straight-alpha Porter-Duff source-over composite (all channels in 0..1)
function blendOver(dst, src) {
  const sa = clamp01(src[3]);
  if (sa <= 0.0001) return dst;
  if (sa >= 0.9999) return [src[0], src[1], src[2], 1];
  const da = clamp01(dst[3]);
  const outA = sa + da * (1 - sa);
  if (outA <= 0.0001) return [0, 0, 0, 0];
  const invOutA = 1 / outA;
  return [
    (src[0] * sa + dst[0] * da * (1 - sa)) * invOutA,
    (src[1] * sa + dst[1] * da * (1 - sa)) * invOutA,
    (src[2] * sa + dst[2] * da * (1 - sa)) * invOutA,
    outA,
  ];
}

// ============================================================================
// 2. Canvas, Supersampling, TGA Encoder & Verifier
// ============================================================================

function isPowerOfTwo(n) {
  return Number.isInteger(n) && n > 0 && (n & (n - 1)) === 0;
}

class CanvasRGBA {
  constructor(width, height) {
    if (!isPowerOfTwo(width) || !isPowerOfTwo(height)) {
      throw new Error(`Dimensions must be power-of-two, got ${width}x${height}`);
    }
    this.width = width;
    this.height = height;
    this.data = new Uint8ClampedArray(width * height * 4);
  }

  setPixelFloat(x, y, r, g, b, a) {
    const idx = (y * this.width + x) * 4;
    this.data[idx] = Math.round(clamp01(r) * 255);
    this.data[idx + 1] = Math.round(clamp01(g) * 255);
    this.data[idx + 2] = Math.round(clamp01(b) * 255);
    this.data[idx + 3] = Math.round(clamp01(a) * 255);
  }

  getPixelFloat(x, y) {
    const idx = (y * this.width + x) * 4;
    return [
      this.data[idx] / 255,
      this.data[idx + 1] / 255,
      this.data[idx + 2] / 255,
      this.data[idx + 3] / 255,
    ];
  }
}

/**
 * Renders a procedural shader with NxN straight-alpha supersampling.
 * Uses premultiplied accumulation -> unpremultiplied output so semi-transparent
 * edges retain pure foreground color without dark fringes in WoW BLEND mode.
 */
function renderSupersampled(width, height, ssaa, sampleFn) {
  const canvas = new CanvasRGBA(width, height);
  const invN = 1 / ssaa;
  const sampleCount = ssaa * ssaa;

  for (let py = 0; py < height; py++) {
    for (let px = 0; px < width; px++) {
      let sumR = 0;
      let sumG = 0;
      let sumB = 0;
      let sumA = 0;

      for (let sy = 0; sy < ssaa; sy++) {
        const y = py + (sy + 0.5) * invN;
        for (let sx = 0; sx < ssaa; sx++) {
          const x = px + (sx + 0.5) * invN;
          const col = sampleFn(x, y, width, height);
          const a = clamp01(col[3]);
          if (a > 0) {
            sumR += clamp01(col[0]) * a;
            sumG += clamp01(col[1]) * a;
            sumB += clamp01(col[2]) * a;
            sumA += a;
          }
        }
      }

      if (sumA <= 1e-6) {
        canvas.setPixelFloat(px, py, 0, 0, 0, 0);
      } else {
        const outA = sumA / sampleCount;
        canvas.setPixelFloat(px, py, sumR / sumA, sumG / sumA, sumB / sumA, outA);
      }
    }
  }
  return canvas;
}

/**
 * Encodes CanvasRGBA into an uncompressed 32-bit BGRA TGA buffer.
 * @param {CanvasRGBA} canvas
 * @param {{ origin?: "bottom-left" | "top-left" }} options
 * @returns {Buffer}
 */
function encodeTGA(canvas, options = {}) {
  const { width, height, data } = canvas;
  if (!isPowerOfTwo(width) || !isPowerOfTwo(height)) {
    throw new Error(`Invalid TGA power-of-two dimensions: ${width}x${height}`);
  }
  const origin = options.origin || "bottom-left";
  if (origin !== "bottom-left" && origin !== "top-left") {
    throw new Error(`Unsupported TGA origin: ${origin}`);
  }
  const topLeft = origin === "top-left";

  const headerSize = 18;
  const pixelBytes = width * height * 4;
  const buf = Buffer.allocUnsafe(headerSize + pixelBytes);

  // 18-byte TGA Header (Uncompressed True-Color 32bpp)
  buf[0] = 0; // ID length
  buf[1] = 0; // Color map type (0 = none)
  buf[2] = 2; // Image type (2 = uncompressed true-color)
  buf[3] = 0; // Color map first entry index (lo)
  buf[4] = 0; // Color map first entry index (hi)
  buf[5] = 0; // Color map length (lo)
  buf[6] = 0; // Color map length (hi)
  buf[7] = 0; // Color map entry size
  buf.writeUInt16LE(0, 8);      // X-origin
  buf.writeUInt16LE(0, 10);     // Y-origin
  buf.writeUInt16LE(width, 12); // Width
  buf.writeUInt16LE(height, 14);// Height
  buf[16] = 32;                 // Bits per pixel (32 = BGRA)
  buf[17] = topLeft ? 0x28 : 0x08; // Bit 5 = origin (1=top-left, 0=bottom-left), bits 0..3 = 8 alpha bits

  let dstOffset = headerSize;
  for (let row = 0; row < height; row++) {
    const srcY = topLeft ? row : height - 1 - row;
    const rowStart = srcY * width * 4;
    for (let x = 0; x < width; x++) {
      const s = rowStart + x * 4;
      buf[dstOffset++] = data[s + 2]; // Blue
      buf[dstOffset++] = data[s + 1]; // Green
      buf[dstOffset++] = data[s];     // Red
      buf[dstOffset++] = data[s + 3]; // Alpha
    }
  }

  return buf;
}

function writeTGA(outPath, canvas, options = {}) {
  fs.mkdirSync(path.dirname(outPath), { recursive: true });
  const tgaBuffer = encodeTGA(canvas, options);
  fs.writeFileSync(outPath, tgaBuffer);
}

/**
 * Reads back a .tga file from disk and verifies header structure, dimensions,
 * uncompressed 32bpp RGBA layout, and pixel integrity.
 */
function verifyTGA(filePath, checks = {}) {
  const buf = fs.readFileSync(filePath);
  if (buf.length < 18) {
    throw new Error(`${filePath}: file shorter than 18-byte TGA header`);
  }

  const idLength = buf[0];
  const colorMapType = buf[1];
  const imageType = buf[2];
  const xOrigin = buf.readUInt16LE(8);
  const yOrigin = buf.readUInt16LE(10);
  const width = buf.readUInt16LE(12);
  const height = buf.readUInt16LE(14);
  const bpp = buf[16];
  const descriptor = buf[17];
  const alphaBits = descriptor & 0x0f;
  const rightToLeft = (descriptor & 0x10) !== 0;
  const topLeft = (descriptor & 0x20) !== 0;

  if (idLength !== 0 || colorMapType !== 0) {
    throw new Error(`${filePath}: unexpected idLength=${idLength} or colorMapType=${colorMapType}`);
  }
  if (imageType !== 2) {
    throw new Error(`${filePath}: expected uncompressed true-color (imageType=2), got ${imageType}`);
  }
  if (!isPowerOfTwo(width) || !isPowerOfTwo(height)) {
    throw new Error(`${filePath}: dimensions ${width}x${height} are not power-of-two`);
  }
  if (bpp !== 32 || alphaBits !== 8) {
    throw new Error(`${filePath}: expected 32bpp with 8 alpha bits, got bpp=${bpp}, alphaBits=${alphaBits}`);
  }
  if (rightToLeft) {
    throw new Error(`${filePath}: unexpected right-to-left TGA flag`);
  }
  if (checks.width && width !== checks.width) {
    throw new Error(`${filePath}: expected width ${checks.width}, got ${width}`);
  }
  if (checks.height && height !== checks.height) {
    throw new Error(`${filePath}: expected height ${checks.height}, got ${height}`);
  }
  const expectedLength = 18 + width * height * 4;
  if (buf.length !== expectedLength) {
    throw new Error(`${filePath}: byte size mismatch (expected ${expectedLength}, got ${buf.length})`);
  }

  // Helper to read visual (top-left origin) RGBA at (x, y)
  function readVisualRGBA(x, y) {
    const fileRow = topLeft ? y : height - 1 - y;
    const off = 18 + (fileRow * width + x) * 4;
    return [buf[off + 2], buf[off + 1], buf[off], buf[off + 3]];
  }

  let transparentCount = 0;
  let semiCount = 0;
  let opaqueCount = 0;
  let nonBlackColorCount = 0;
  let minAlpha = 255;
  let maxAlpha = 0;

  for (let i = 18; i < buf.length; i += 4) {
    const b = buf[i];
    const g = buf[i + 1];
    const r = buf[i + 2];
    const a = buf[i + 3];
    if (a < minAlpha) minAlpha = a;
    if (a > maxAlpha) maxAlpha = a;
    if (a === 0) transparentCount++;
    else if (a === 255) opaqueCount++;
    else semiCount++;
    if (a > 0 && (r > 0 || g > 0 || b > 0)) nonBlackColorCount++;
  }

  if (nonBlackColorCount === 0) {
    throw new Error(`${filePath}: image contains no visible colored pixels`);
  }

  if (checks.requireTransparentCorners) {
    const corners = [
      readVisualRGBA(0, 0),
      readVisualRGBA(width - 1, 0),
      readVisualRGBA(0, height - 1),
      readVisualRGBA(width - 1, height - 1),
    ];
    for (const c of corners) {
      if (c[3] !== 0) {
        throw new Error(`${filePath}: expected transparent corners, found alpha=${c[3]}`);
      }
    }
  }

  if (checks.requireCenterTransparent) {
    const center = readVisualRGBA(Math.floor(width / 2), Math.floor(height / 2));
    if (center[3] > 10) {
      throw new Error(`${filePath}: expected transparent center for overlay ring, got alpha=${center[3]}`);
    }
  }

  if (checks.requireOpaqueImage) {
    if (minAlpha < 255) {
      throw new Error(`${filePath}: expected opaque image, got minAlpha=${minAlpha}`);
    }
  }

  if (checks.samplePoints) {
    for (const sp of checks.samplePoints) {
      const px = clamp(Math.floor(sp.x * width), 0, width - 1);
      const py = clamp(Math.floor(sp.y * height), 0, height - 1);
      const rgba = readVisualRGBA(px, py);
      if (sp.minAlpha !== undefined && rgba[3] < sp.minAlpha) {
        throw new Error(`${filePath}: sample (${sp.x},${sp.y}) expected alpha >= ${sp.minAlpha}, got ${rgba[3]}`);
      }
    }
  }

  return {
    file: path.relative(ROOT_DIR, filePath).replace(/\\/g, "/"),
    width,
    height,
    bpp,
    origin: topLeft ? "top-left" : "bottom-left",
    xOrigin,
    yOrigin,
    bytes: buf.length,
    transparentCount,
    semiCount,
    opaqueCount,
    minAlpha,
    maxAlpha,
  };
}

// ============================================================================
// 3. UI Texture Generators (Textures/UI/*.tga)
// ============================================================================

/**
 * BossPinRing.tga (64x64)
 * Circular metallic gold/bronze Retail-style portrait frame with recessed dark
 * inner shadow rim, cardinal clasp notches, and soft outer drop shadow.
 * Center interior is transparent so SetPortraitToTexture on ARTWORK sits cleanly
 * beneath the ring on OVERLAY.
 */
function generateBossPinRing() {
  const size = 64;
  return renderSupersampled(size, size, 4, (x, y) => {
    const cx = 32;
    const cy = 32;
    const dx = x - cx;
    const dy = y - cy;
    const r = Math.hypot(dx, dy);
    const angle = Math.atan2(dy, dx);

    let out = [0, 0, 0, 0];

    // Outer soft drop shadow (slightly shifted down-right for grounded depth)
    const rShadow = Math.hypot(dx - 0.6, dy - 1.0);
    if (rShadow > 25.0 && rShadow < 31.3) {
      const sh = (1 - smoothstep(26.6, 31.3, rShadow)) * 0.62;
      out = blendOver(out, [0.02, 0.015, 0.01, sh]);
    }

    // Inner recessed dark backdrop shadow rim (gives 3D portrait well without hiding portrait center)
    if (r >= 15.8 && r <= 21.4) {
      const innerFade = smoothstep(15.8, 20.8, r);
      out = blendOver(out, [0.03, 0.025, 0.035, innerFade * 0.84]);
    }

    // Main metallic gold/bronze ring (r = 20.6 .. 26.8)
    if (r >= 20.2 && r <= 27.2) {
      const ringAlpha =
        smoothstep(20.2, 20.75, r) * (1 - smoothstep(26.65, 27.2, r));

      if (ringAlpha > 0.001) {
        const u = clamp01((r - 20.6) / 6.1); // 0 inner -> 1 outer
        const crown = Math.sin(u * Math.PI); // rounded metallic cross-section

        // Top-left directional lighting
        const nx = dx / Math.max(r, 1e-4);
        const ny = dy / Math.max(r, 1e-4);
        const light = nx * -0.62 + ny * -0.78;
        const spec = Math.pow(clamp01(light * 0.5 + 0.5), 2.4);

        // Subtle brushed radial groove along ring center
        const groove = 1 - 0.22 * Math.exp(-Math.pow((u - 0.5) / 0.09, 2));

        // Four crisp ornate cardinal clasp studs at N, E, S, W
        const studDist = Math.min(
          Math.hypot(dx, dy + 23.7),
          Math.hypot(dx, dy - 23.7),
          Math.hypot(dx + 23.7, dy),
          Math.hypot(dx - 23.7, dy)
        );
        const claspMask = 1 - smoothstep(1.1, 2.2, studDist);

        // Gold/bronze metal gradient
        const deepBronze = [0.22, 0.13, 0.05];
        const richGold = [0.78, 0.55, 0.19];
        const brightGold = [1.0, 0.91, 0.58];

        let col = mixRGB(deepBronze, richGold, clamp01(0.32 + 0.68 * crown * groove));
        col = mixRGB(col, brightGold, clamp01(spec * 0.72 * crown + claspMask * 0.75));
        // Subtle dark bezel ring around each cardinal stud for crisp separation
        const studRing = smoothstep(1.5, 2.0, studDist) * (1 - smoothstep(2.1, 2.6, studDist));
        col = mixRGB(col, [0.14, 0.08, 0.03], studRing * 0.75);

        // Crisp dark bronze outer & inner hairline outlines for map contrast
        const outerOutline = smoothstep(0.84, 0.96, u);
        const innerOutline = 1 - smoothstep(0.03, 0.14, u);
        const borderDark = clamp01(outerOutline * 0.85 + innerOutline * 0.88);
        col = mixRGB(col, [0.10, 0.06, 0.025], borderDark);

        out = blendOver(out, [col[0], col[1], col[2], ringAlpha]);
      }
    }

    return out;
  });
}

/**
 * BossPinHighlight.tga (64x64)
 * Circular golden radial hover/selection glow ring.
 * Pure luminous gold RGB with smooth radial alpha so both BLEND & ADD look sharp.
 */
function generateBossPinHighlight() {
  const size = 64;
  return renderSupersampled(size, size, 4, (x, y) => {
    const dx = x - 32;
    const dy = y - 32;
    const r = Math.hypot(dx, dy);
    const angle = Math.atan2(dy, dx);

    if (r >= 31.8 || r <= 14.5) return [0, 0, 0, 0];

    const shimmer = 0.88 + 0.12 * Math.cos(angle * 8 + 0.4);
    const ringPeak = Math.exp(-Math.pow((r - 24.0) / 2.2, 2));
    const outerHalo = Math.exp(-Math.pow(Math.max(0, r - 24.0) / 3.9, 2)) * (1 - smoothstep(29.0, 31.8, r));
    const innerGlow = Math.exp(-Math.pow(Math.max(0, 24.0 - r) / 3.2, 2)) * smoothstep(14.5, 18.0, r);

    const alpha = clamp01((ringPeak * 0.75 + outerHalo * 0.55 + innerGlow * 0.35) * shimmer);
    const col = mixRGB([1.0, 0.68, 0.14], [1.0, 0.94, 0.62], clamp01(ringPeak * 0.85 + 0.15));
    return [col[0], col[1], col[2], alpha];
  });
}

/**
 * BossDefeatedBadge.tga (32x32)
 * Green circular badge with crisp checkmark for defeated encounter state.
 */
function generateBossDefeatedBadge() {
  const size = 32;
  return renderSupersampled(size, size, 4, (x, y) => {
    const cx = 16;
    const cy = 16;
    const dx = x - cx;
    const dy = y - cy;
    const r = Math.hypot(dx, dy);

    let out = [0, 0, 0, 0];

    // Drop shadow
    const rSh = Math.hypot(dx - 0.35, dy - 0.7);
    if (rSh < 15.3) {
      const sh = (1 - smoothstep(11.8, 15.3, rSh)) * 0.62;
      out = blendOver(out, [0.02, 0.04, 0.02, sh]);
    }

    // Outer metallic dark emerald/gold border ring
    if (r < 13.4) {
      const rimAlpha = 1 - smoothstep(12.8, 13.4, r);
      const topHighlight = clamp01((-dx - dy) / 22 * 0.5 + 0.5);
      const rimCol = mixRGB([0.07, 0.22, 0.10], [0.42, 0.72, 0.38], topHighlight * 0.65);
      out = blendOver(out, [rimCol[0], rimCol[1], rimCol[2], rimAlpha]);
    }

    // Glossy green badge interior
    if (r < 11.8) {
      const bodyAlpha = 1 - smoothstep(11.2, 11.8, r);
      const grad = clamp01(0.55 + (-dx * 0.6 - dy * 0.8) / 20);
      const specular = Math.exp(-Math.pow(Math.hypot(dx + 3.2, dy + 3.5) / 5.5, 2)) * 0.35;
      const edgeAO = smoothstep(8.2, 11.6, r) * 0.38;

      let col = mixRGB([0.07, 0.36, 0.15], [0.24, 0.86, 0.39], grad);
      col = mixRGB(col, [0.68, 1.0, 0.74], specular);
      col = mixRGB(col, [0.03, 0.15, 0.06], edgeAO);
      out = blendOver(out, [col[0], col[1], col[2], bodyAlpha]);
    }

    // Checkmark SDF (2 capsule segments)
    const d1 = sdSegment(dx, dy, -4.7, 0.3, -1.2, 4.1);
    const d2 = sdSegment(dx, dy, -1.2, 4.1, 5.2, -3.9);
    const dCheck = Math.min(d1, d2);

    // Subtle dark shadow under checkmark
    const d1s = sdSegment(dx - 0.3, dy - 0.7, -4.7, 0.3, -1.2, 4.1);
    const d2s = sdSegment(dx - 0.3, dy - 0.7, -1.2, 4.1, 5.2, -3.9);
    const dCheckSh = Math.min(d1s, d2s);
    if (dCheckSh < 2.2) {
      const shA = (1 - smoothstep(1.3, 2.2, dCheckSh)) * 0.55;
      out = blendOver(out, [0.02, 0.12, 0.04, shA]);
    }

    // Crisp ivory-white checkmark
    if (dCheck < 2.05) {
      const chkA = 1 - smoothstep(1.45, 2.05, dCheck);
      const chkCol = mixRGB([0.84, 0.97, 0.86], [1.0, 1.0, 1.0], clamp01(1 - dCheck / 1.5));
      out = blendOver(out, [chkCol[0], chkCol[1], chkCol[2], chkA]);
    }

    return out;
  });
}

/**
 * PortalDungeon.tga (64x64)
 * Retail-style glowing blue swirling dungeon entrance portal badge with carved border ring.
 */
function generatePortalDungeon() {
  const size = 64;
  return renderSupersampled(size, size, 4, (x, y) => {
    const dx = x - 32;
    const dy = y - 32;
    const r = Math.hypot(dx, dy);
    const angle = Math.atan2(dy, dx);

    let out = [0, 0, 0, 0];

    // Outer drop shadow + faint blue arcane rim bleed
    const rSh = Math.hypot(dx - 0.4, dy - 0.9);
    if (rSh < 31.4) {
      const shA = (1 - smoothstep(26.5, 31.4, rSh)) * 0.65;
      out = blendOver(out, [0.02, 0.04, 0.08, shA]);
    }

    // Swirling arcane blue portal vortex interior (r < 22.8)
    if (r < 22.8) {
      const rn = r / 22.2;
      const twist = angle * 3.0 - 7.8 * Math.pow(Math.max(rn, 0.02), 0.62);
      const arm1 = Math.pow(0.5 + 0.5 * Math.cos(twist), 2.2);
      const arm2 = Math.pow(0.5 + 0.5 * Math.cos(twist * 2.0 + 1.3), 3.0) * 0.45;
      const coreGlow = Math.exp(-Math.pow(rn / 0.28, 2));
      const outerVignette = smoothstep(0.68, 1.0, rn);

      const swirl = clamp01(arm1 * 0.72 + arm2 * 0.45 + coreGlow * 0.9);
      let col = mixRGB([0.03, 0.09, 0.25], [0.12, 0.58, 0.98], swirl);
      col = mixRGB(col, [0.80, 0.96, 1.0], clamp01(coreGlow * 0.85 + Math.pow(arm1, 3) * (1 - rn * 0.5) * 0.45));
      col = mixRGB(col, [0.02, 0.05, 0.16], outerVignette * 0.6);

      // Subtle sparkling arcane motes along the vortex arms
      const moteNoise = valueNoise2D(x * 0.65, y * 0.65, 991);
      const mote = smoothstep(0.84, 0.96, moteNoise) * (1 - rn * 0.6) * arm1;
      col = mixRGB(col, [0.92, 0.99, 1.0], mote * 0.8);

      const innerA = 1 - smoothstep(22.0, 22.8, r);
      out = blendOver(out, [col[0], col[1], col[2], innerA]);
    }

    // Carved stone/silver circular portal archway border (r = 21.8 .. 27.6)
    if (r >= 21.4 && r <= 27.9) {
      const ringA = smoothstep(21.4, 22.0, r) * (1 - smoothstep(27.3, 27.9, r));
      if (ringA > 0.001) {
        const u = clamp01((r - 21.8) / 5.7);
        const crown = Math.sin(u * Math.PI);
        const nx = dx / Math.max(r, 1e-4);
        const ny = dy / Math.max(r, 1e-4);
        const light = clamp01((nx * -0.6 - ny * 0.8) * 0.5 + 0.5);

        // Masonry joints every 45 deg
        const segWave = Math.abs(Math.sin(angle * 4));
        const jointDark = 1 - smoothstep(0.0, 0.06, segWave);

        let stoneCol = mixRGB([0.16, 0.22, 0.30], [0.58, 0.69, 0.81], crown * (0.35 + 0.65 * light));
        // Inner cyan bounce light from the vortex onto the stone inner bevel
        const innerBounce = (1 - smoothstep(0.0, 0.42, u)) * 0.48;
        stoneCol = mixRGB(stoneCol, [0.22, 0.78, 1.0], innerBounce);
        stoneCol = mixRGB(stoneCol, [0.06, 0.09, 0.14], clamp01(jointDark * 0.65 + (1 - crown) * 0.72));

        // 4 glowing cyan keystone gems at N, E, S, W
        const gemDist = Math.min(
          Math.hypot(dx, dy + 24.6),
          Math.hypot(dx, dy - 24.6),
          Math.hypot(dx + 24.6, dy),
          Math.hypot(dx - 24.6, dy)
        );
        if (gemDist < 2.2) {
          const gemSocket = 1 - smoothstep(1.6, 2.2, gemDist);
          stoneCol = mixRGB(stoneCol, [0.06, 0.12, 0.22], gemSocket * 0.85);
          if (gemDist < 1.55) {
            const gemMask = 1 - smoothstep(0.65, 1.55, gemDist);
            stoneCol = mixRGB(stoneCol, [0.62, 0.96, 1.0], gemMask * 0.96);
          }
        }

        out = blendOver(out, [stoneCol[0], stoneCol[1], stoneCol[2], ringA]);
      }
    }

    return out;
  });
}

/**
 * JournalBg.tga (512x512)
 * Dark slate/parchment subtle textured Retail Adventure Guide background
 * with subtle beveled frame edge and corner accents.
 */
function generateJournalBg() {
  const w = 512;
  const h = 512;
  const canvas = new CanvasRGBA(w, h);

  for (let py = 0; py < h; py++) {
    const ny = (py + 0.5) / h;
    for (let px = 0; px < w; px++) {
      const nx = (px + 0.5) / w;

      // Subtle warm slate-parchment fBm texture
      const nCoarse = fbm2D(nx * 5.5, ny * 5.5, 4, 4102);
      const nFine = fbm2D(nx * 28.0, ny * 28.0, 3, 8821);
      const weave = 0.5 + 0.5 * Math.sin((px + py) * 0.45) * Math.cos((px - py) * 0.45);

      // Overhead warm spotlight + soft radial edge vignette
      const spot = Math.exp(-((nx - 0.5) * (nx - 0.5) / 0.28 + (ny - 0.34) * (ny - 0.34) / 0.24));
      const edgeDist = Math.min(px, w - 1 - px, py, h - 1 - py);
      const vignette = smoothstep(0, 96, edgeDist);

      let col = mixRGB([0.075, 0.080, 0.098], [0.135, 0.132, 0.145], vignette * (0.45 + 0.55 * spot));
      // Warm antique parchment undertone modulated softly by noise
      col = mixRGB(col, [0.175, 0.148, 0.120], (nCoarse - 0.35) * 0.28 * spot);
      // Micro grain & vellum weave (gentle so UI text stays high-contrast)
      const grainDelta = (nFine - 0.5) * 0.028 + (weave - 0.5) * 0.008;
      col = [col[0] + grainDelta, col[1] + grainDelta * 0.95, col[2] + grainDelta * 0.85];

      // Beveled border perimeter (0..10px)
      if (edgeDist < 10) {
        const isTopOrLeft = px < w - 1 - px || py < h - 1 - py;
        const topLeftBias = (px <= py ? (px < w - 1 - py) : (py < h - 1 - px)) ? 1 : 0;
        const lightFactor = isTopOrLeft ? (topLeftBias ? 0.85 : 0.45) : 0.2;

        if (edgeDist < 2) {
          col = [0.035, 0.035, 0.045];
        } else if (edgeDist < 5) {
          // Brushed metallic bronze/gold trim bevel
          const bevelT = smoothstep(2, 3.2, edgeDist) * (1 - smoothstep(3.8, 5, edgeDist));
          const trimBase = mixRGB([0.21, 0.16, 0.09], [0.46, 0.36, 0.19], lightFactor * bevelT);
          col = mixRGB(col, trimBase, 0.92);
        } else {
          // Inner shadow groove
          const groove = 1 - smoothstep(5, 10, edgeDist);
          col = mixRGB(col, [0.03, 0.03, 0.04], groove * 0.72);
        }
      }

      // Subtle corner metallic L-brackets (within 24px of each corner)
      const cx = Math.min(px, w - 1 - px);
      const cy = Math.min(py, h - 1 - py);
      if (cx < 26 && cy < 26 && (cx < 8 || cy < 8) && cx >= 2 && cy >= 2) {
        const cornerRim = 1 - smoothstep(6.5, 8.2, Math.min(cx, cy));
        const endFade = 1 - smoothstep(20, 26, Math.max(cx, cy));
        const bracketMask = cornerRim * endFade;
        col = mixRGB(col, [0.54, 0.42, 0.22], bracketMask * 0.55);
      }

      canvas.setPixelFloat(px, py, col[0], col[1], col[2], 1.0);
    }
  }

  return canvas;
}

/**
 * CardFrame.tga & InstanceCardBorder.tga (256x128)
 * Dungeon browse card frame with metallic gold corner accents and dark gradient vignette.
 */
function generateCardFrame() {
  const w = 256;
  const h = 128;
  return renderSupersampled(w, h, 2, (x, y) => {
    const nx = x / w;
    const ny = y / h;
    const dx = Math.min(x, w - x);
    const dy = Math.min(y, h - y);
    const edgeDist = Math.min(dx, dy);

    // Translucent dark slate interior + rich bottom/edge gradient vignette
    // Allows background art to shine in the upper card while keeping bottom text legible,
    // and also looks cohesive when used standalone without background art.
    const bottomVignette = smoothstep(0.32, 0.96, ny);
    const sideVignette = 1 - smoothstep(0, 36, Math.min(dx, dy));
    const centerNoise = fbm2D(nx * 9.0, ny * 4.5, 3, 5507);

    let bgAlpha = clamp01(0.30 + bottomVignette * 0.56 + sideVignette * 0.26);
    let col = mixRGB([0.065, 0.070, 0.088], [0.035, 0.038, 0.048], bottomVignette);
    col = mixRGB(col, [0.11, 0.10, 0.09], (centerNoise - 0.5) * 0.16);

    let out = [col[0], col[1], col[2], bgAlpha];

    // Beveled metallic bronze/gold perimeter frame (0..5.5px)
    if (edgeDist < 6.0) {
      const topLeftLight = clamp01(((w - x) / w + (h - y) / h) * 0.5);
      if (edgeDist < 1.3) {
        out = [0.03, 0.03, 0.04, 1.0];
      } else if (edgeDist < 4.2) {
        const crown = Math.sin(((edgeDist - 1.3) / 2.9) * Math.PI);
        const metal = mixRGB([0.26, 0.19, 0.09], [0.76, 0.58, 0.25], crown * (0.4 + 0.6 * topLeftLight));
        out = [metal[0], metal[1], metal[2], 1.0];
      } else {
        const innerShadow = 1 - smoothstep(4.2, 6.0, edgeDist);
        out = blendOver(out, [0.02, 0.02, 0.03, innerShadow * 0.85]);
      }
    }

    // Ornate gold L-shaped corner accents + corner rivet dots
    const inCornerArm = (dx < 26 && dy < 7.5) || (dy < 22 && dx < 7.5);
    if (inCornerArm && edgeDist >= 1.2) {
      const armT = Math.min(
        dx < 26 && dy < 7.5 ? 1 - smoothstep(21, 26, dx) : 0,
        1
      ) + Math.min(
        dy < 22 && dx < 7.5 ? 1 - smoothstep(17, 22, dy) : 0,
        1
      );
      const mask = clamp01(armT) * (1 - smoothstep(5.8, 7.5, Math.min(dx, dy)));
      if (mask > 0.01) {
        const bevel = Math.sin(clamp01((edgeDist - 1.2) / 4.8) * Math.PI);
        const cornerGold = mixRGB([0.52, 0.36, 0.14], [1.0, 0.86, 0.44], 0.35 + 0.65 * bevel);
        out = blendOver(out, [cornerGold[0], cornerGold[1], cornerGold[2], mask]);
      }
    }

    // Small gold corner stud at (6.5, 6.5) from each corner
    const studDist = Math.hypot(dx - 6.5, dy - 6.5);
    if (studDist < 3.2) {
      const studA = 1 - smoothstep(2.2, 3.2, studDist);
      const studLight = clamp01(1 - studDist / 2.6);
      const studCol = mixRGB([0.38, 0.26, 0.10], [1.0, 0.90, 0.54], studLight);
      out = blendOver(out, [studCol[0], studCol[1], studCol[2], studA]);
    }

    return out;
  });
}

/**
 * RoleRing.tga (32x32)
 * Crisp neutral silver-ivory circular border ring for role-badged buttons.
 * Bright neutral metallic shading takes SetVertexColor(r,g,b) tinting cleanly.
 */
function generateRoleRing() {
  const size = 32;
  return renderSupersampled(size, size, 4, (x, y) => {
    const dx = x - 16;
    const dy = y - 16;
    const r = Math.hypot(dx, dy);

    let out = [0, 0, 0, 0];

    // Subtle outer drop shadow
    const rSh = Math.hypot(dx - 0.25, dy - 0.55);
    if (rSh > 11.8 && rSh < 15.6) {
      const shA = (1 - smoothstep(13.2, 15.6, rSh)) * 0.55;
      out = blendOver(out, [0.02, 0.02, 0.03, shA]);
    }

    // Metallic silver-ivory ring (r = 10.2 .. 13.8)
    if (r >= 9.9 && r <= 14.1) {
      const ringA = smoothstep(9.9, 10.35, r) * (1 - smoothstep(13.65, 14.1, r));
      if (ringA > 0.001) {
        const u = clamp01((r - 10.2) / 3.6);
        const crown = Math.sin(u * Math.PI);
        const nx = dx / Math.max(r, 1e-4);
        const ny = dy / Math.max(r, 1e-4);
        const light = clamp01((nx * -0.6 - ny * 0.8) * 0.5 + 0.5);

        let col = mixRGB([0.46, 0.49, 0.54], [0.95, 0.96, 0.99], crown * (0.45 + 0.55 * light));
        const edgeDark = clamp01(smoothstep(0.82, 0.96, u) * 0.72 + (1 - smoothstep(0.04, 0.18, u)) * 0.72);
        col = mixRGB(col, [0.15, 0.16, 0.20], edgeDark);

        out = blendOver(out, [col[0], col[1], col[2], ringA]);
      }
    }

    return out;
  });
}

/**
 * SearchIcon.tga (32x32)
 * Crisp diagonal magnifying glass icon with subtle glass sheen and handle collar.
 */
function generateSearchIcon() {
  const size = 32;
  return renderSupersampled(size, size, 4, (x, y) => {
    const cx = 12.6;
    const cy = 12.6;
    const outerR = 7.4;
    const innerR = 5.0;

    let out = [0, 0, 0, 0];

    // Lens & handle SDFs (with shadow offset)
    const dLensShadow = Math.abs(Math.hypot(x - (cx + 0.4), y - (cy + 0.7)) - 6.2) - 1.2;
    const dHandleShadow = sdSegment(x - 0.4, y - 0.7, 17.6, 17.6, 25.4, 25.4) - 1.75;
    const dShadow = Math.min(dLensShadow, dHandleShadow);
    if (dShadow < 1.2) {
      const shA = (1 - smoothstep(-0.2, 1.2, dShadow)) * 0.45;
      out = blendOver(out, [0.02, 0.02, 0.03, shA]);
    }

    // Translucent tinted glass inside lens + upper-left specular crescent
    const rLens = Math.hypot(x - cx, y - cy);
    if (rLens < innerR + 0.4) {
      const glassA = 1 - smoothstep(innerR - 0.3, innerR + 0.4, rLens);
      const glint = Math.exp(-Math.pow(Math.hypot(x - (cx - 2.1), y - (cy - 2.1)) / 2.2, 2));
      const gCol = mixRGB([0.65, 0.82, 0.95], [0.96, 0.99, 1.0], glint);
      out = blendOver(out, [gCol[0], gCol[1], gCol[2], glassA * (0.14 + 0.46 * glint)]);
    }

    // Diagonal handle (from collar at 17.4,17.4 to tip at 25.4,25.4)
    const dHandle = sdSegment(x, y, 17.4, 17.4, 25.4, 25.4);
    if (dHandle < 2.2) {
      const hA = 1 - smoothstep(1.55, 2.2, dHandle);
      // Across-handle normal shading (perp vector (-0.707, 0.707))
      const perp = ((x - 17.4) - (y - 17.4)) * -0.7071;
      const highlight = clamp01(0.55 + perp * 0.35);
      const collar = 1 - smoothstep(1.4, 3.0, Math.hypot(x - 17.6, y - 17.6));
      let hCol = mixRGB([0.48, 0.37, 0.22], [0.92, 0.80, 0.56], highlight);
      hCol = mixRGB(hCol, [0.96, 0.95, 0.92], collar * 0.65);
      const edgeOutline = smoothstep(1.15, 1.75, dHandle);
      hCol = mixRGB(hCol, [0.16, 0.13, 0.09], edgeOutline * 0.7);
      out = blendOver(out, [hCol[0], hCol[1], hCol[2], hA]);
    }

    // Lens metallic bezel ring
    const dRim = Math.abs(rLens - (innerR + outerR) * 0.5) - (outerR - innerR) * 0.5;
    if (dRim < 0.65) {
      const rimA = 1 - smoothstep(0.0, 0.65, dRim);
      const crown = clamp01(1 - Math.abs(rLens - 6.2) / 1.2);
      const light = clamp01(0.55 + ((cx - x) + (cy - y)) / 14);
      let rCol = mixRGB([0.52, 0.48, 0.40], [0.97, 0.94, 0.86], crown * (0.45 + 0.55 * light));
      const rimOutline = smoothstep(0.7, 1.2, Math.abs(rLens - 6.2));
      rCol = mixRGB(rCol, [0.14, 0.12, 0.10], rimOutline * 0.72);
      out = blendOver(out, [rCol[0], rCol[1], rCol[2], rimA]);
    }

    return out;
  });
}

// ============================================================================
// 4. Procedural Dungeon Floor Map Generator (renderDungeonMap)
// ============================================================================

const MAP_THEMES = {
  parchment: {
    bgDark: [0.19, 0.15, 0.11],
    bgLight: [0.30, 0.24, 0.18],
    floorBase: [0.64, 0.55, 0.42],
    floorAccent: [0.73, 0.63, 0.49],
    wallInk: [0.09, 0.06, 0.04],
    hatchInk: [0.12, 0.09, 0.06],
    gridColor: [0.46, 0.39, 0.28],
    frameGold: [0.58, 0.44, 0.22],
  },
  mine: {
    bgDark: [0.16, 0.13, 0.10],
    bgLight: [0.27, 0.22, 0.16],
    floorBase: [0.60, 0.51, 0.39],
    floorAccent: [0.69, 0.58, 0.44],
    wallInk: [0.08, 0.06, 0.04],
    hatchInk: [0.11, 0.08, 0.05],
    gridColor: [0.44, 0.36, 0.26],
    frameGold: [0.56, 0.41, 0.20],
  },
  lava: {
    bgDark: [0.15, 0.10, 0.09],
    bgLight: [0.25, 0.16, 0.13],
    floorBase: [0.54, 0.44, 0.37],
    floorAccent: [0.65, 0.52, 0.43],
    wallInk: [0.08, 0.04, 0.03],
    hatchInk: [0.12, 0.06, 0.04],
    gridColor: [0.44, 0.28, 0.22],
    frameGold: [0.65, 0.38, 0.18],
  },
  water: {
    bgDark: [0.13, 0.17, 0.18],
    bgLight: [0.21, 0.27, 0.27],
    floorBase: [0.54, 0.57, 0.50],
    floorAccent: [0.64, 0.67, 0.58],
    wallInk: [0.06, 0.08, 0.08],
    hatchInk: [0.09, 0.12, 0.12],
    gridColor: [0.34, 0.44, 0.42],
    frameGold: [0.52, 0.50, 0.30],
  },
  crypt: {
    bgDark: [0.14, 0.15, 0.19],
    bgLight: [0.23, 0.24, 0.29],
    floorBase: [0.52, 0.53, 0.58],
    floorAccent: [0.62, 0.63, 0.68],
    wallInk: [0.06, 0.06, 0.09],
    hatchInk: [0.09, 0.09, 0.13],
    gridColor: [0.35, 0.38, 0.46],
    frameGold: [0.52, 0.46, 0.32],
  },
  arcane: {
    bgDark: [0.16, 0.13, 0.21],
    bgLight: [0.25, 0.20, 0.32],
    floorBase: [0.57, 0.53, 0.64],
    floorAccent: [0.68, 0.62, 0.75],
    wallInk: [0.08, 0.05, 0.12],
    hatchInk: [0.11, 0.08, 0.16],
    gridColor: [0.42, 0.36, 0.52],
    frameGold: [0.72, 0.56, 0.26],
  },
  fel: {
    bgDark: [0.16, 0.11, 0.10],
    bgLight: [0.26, 0.18, 0.15],
    floorBase: [0.56, 0.47, 0.40],
    floorAccent: [0.64, 0.55, 0.46],
    wallInk: [0.08, 0.05, 0.04],
    hatchInk: [0.11, 0.07, 0.06],
    gridColor: [0.42, 0.32, 0.24],
    frameGold: [0.58, 0.45, 0.22],
  },
  sand: {
    bgDark: [0.21, 0.17, 0.11],
    bgLight: [0.33, 0.27, 0.18],
    floorBase: [0.69, 0.59, 0.42],
    floorAccent: [0.78, 0.68, 0.50],
    wallInk: [0.10, 0.07, 0.04],
    hatchInk: [0.14, 0.10, 0.06],
    gridColor: [0.50, 0.41, 0.26],
    frameGold: [0.66, 0.50, 0.22],
  },
};

function normalizeCoord(v) {
  return v > 1.0 ? v / 100.0 : v;
}

/**
 * Generates clean architectural corridors automatically when layoutSpec.corridors
 * is omitted, connecting entrance -> bosses -> nodes via Prim's MST + L-bend elbows.
 */
function buildAutoCorridors(entrance, bosses, nodes) {
  const pts = [];
  if (entrance) pts.push({ x: entrance.x, y: entrance.y, kind: "entrance" });
  for (const b of bosses) pts.push({ x: b.x, y: b.y, kind: "boss" });
  for (const n of nodes) pts.push({ x: n.x, y: n.y, kind: "node" });
  if (pts.length < 2) return [];

  const connected = new Set([0]);
  const edges = [];

  while (connected.size < pts.length) {
    let bestDist = Infinity;
    let bestA = 0;
    let bestB = 0;
    for (const a of connected) {
      for (let b = 0; b < pts.length; b++) {
        if (connected.has(b)) continue;
        const d = Math.hypot(pts[a].x - pts[b].x, pts[a].y - pts[b].y);
        if (d < bestDist) {
          bestDist = d;
          bestA = a;
          bestB = b;
        }
      }
    }
    connected.add(bestB);
    edges.push([pts[bestA], pts[bestB]]);
  }

  const corridors = [];
  for (let i = 0; i < edges.length; i++) {
    const [a, b] = edges[i];
    const dx = Math.abs(b.x - a.x);
    const dy = Math.abs(b.y - a.y);

    // Architectural L-bend elbow when diagonal separation is notable
    if (dx > 0.08 && dy > 0.08) {
      const elbow = (i % 2 === 0)
        ? { x: b.x, y: a.y }
        : { x: a.x, y: b.y };
      corridors.push({
        points: [{ x: a.x, y: a.y }, elbow, { x: b.x, y: b.y }],
        width: 0.026,
      });
    } else {
      corridors.push({
        points: [{ x: a.x, y: a.y }, { x: b.x, y: b.y }],
        width: 0.026,
      });
    }
  }
  return corridors;
}

function chooseCompassCorner(rooms, corridors) {
  const candidates = [
    { x: 0.90, y: 0.11 }, // top-right
    { x: 0.10, y: 0.11 }, // top-left
    { x: 0.90, y: 0.89 }, // bottom-right
    { x: 0.10, y: 0.89 }, // bottom-left
  ];
  let best = candidates[0];
  let bestMinDist = -1;

  for (const c of candidates) {
    let minDist = Infinity;
    for (const r of rooms) {
      const d = Math.hypot(c.x - r.x, c.y - r.y) - r.radius;
      if (d < minDist) minDist = d;
    }
    for (const corr of corridors) {
      for (let i = 0; i < corr.points.length - 1; i++) {
        const p0 = corr.points[i];
        const p1 = corr.points[i + 1];
        const d = sdSegment(c.x, c.y, p0.x, p0.y, p1.x, p1.y) - (corr.width || 0.026);
        if (d < minDist) minDist = d;
      }
    }
    if (minDist > bestMinDist) {
      bestMinDist = minDist;
      best = c;
    }
  }
  return best;
}

function drawCompassRose(canvas, cxNorm, cyNorm, radiusPx, theme) {
  const w = canvas.width;
  const h = canvas.height;
  const cx = cxNorm * w;
  const cy = cyNorm * h;
  const minX = Math.max(0, Math.floor(cx - radiusPx - 14));
  const maxX = Math.min(w - 1, Math.ceil(cx + radiusPx + 14));
  const minY = Math.max(0, Math.floor(cy - radiusPx - 14));
  const maxY = Math.min(h - 1, Math.ceil(cy + radiusPx + 14));

  for (let py = minY; py <= maxY; py++) {
    for (let px = minX; px <= maxX; px++) {
      const dx = px + 0.5 - cx;
      const dy = py + 0.5 - cy;
      const r = Math.hypot(dx, dy);
      if (r > radiusPx + 10) continue;

      let dst = canvas.getPixelFloat(px, py);

      // Soft translucent backing disc
      if (r < radiusPx + 4) {
        const discA = (1 - smoothstep(radiusPx - 2, radiusPx + 4, r)) * 0.42;
        dst = blendOver(dst, [theme.bgDark[0], theme.bgDark[1], theme.bgDark[2], discA]);
      }

      // Outer compass rings
      const dOuterRing = Math.abs(r - radiusPx * 0.86);
      if (dOuterRing < 1.3) {
        const ringA = (1 - smoothstep(0.4, 1.3, dOuterRing)) * 0.85;
        dst = blendOver(dst, [theme.frameGold[0], theme.frameGold[1], theme.frameGold[2], ringA]);
      }
      const dInnerRing = Math.abs(r - radiusPx * 0.58);
      if (dInnerRing < 0.9) {
        const ringA = (1 - smoothstep(0.2, 0.9, dInnerRing)) * 0.55;
        dst = blendOver(dst, [theme.frameGold[0], theme.frameGold[1], theme.frameGold[2], ringA]);
      }

      // 4-point primary star + 4-point diagonal minor star
      const angle = Math.atan2(dy, dx);
      const starMajor = Math.pow(Math.max(Math.abs(Math.cos(angle)), Math.abs(Math.sin(angle))), 6);
      const starMinor = Math.pow(Math.max(Math.abs(Math.cos(angle + Math.PI / 4)), Math.abs(Math.sin(angle + Math.PI / 4))), 7);
      const starMaxR = Math.max(starMajor * radiusPx * 0.95, starMinor * radiusPx * 0.62);

      if (r < starMaxR) {
        const starA = (1 - smoothstep(starMaxR - 1.2, starMaxR, r)) * 0.92;
        const isNorthTip = dy < -radiusPx * 0.15 && Math.abs(dx) < Math.abs(dy) * 0.5;
        const starCol = isNorthTip ? [0.95, 0.78, 0.34] : [0.82, 0.74, 0.58];
        // Faceted half-shade on star points
        const facet = ((dx * dy) >= 0) ? 1.0 : 0.68;
        dst = blendOver(dst, [starCol[0] * facet, starCol[1] * facet, starCol[2] * facet, starA]);
      }

      // Center rivet
      if (r < 3.2) {
        const rivetA = 1 - smoothstep(2.1, 3.2, r);
        dst = blendOver(outOr(dst), [0.94, 0.82, 0.45, rivetA]);
      }

      // Tiny crisp "N" above North tip
      const nx = dx;
      const ny = dy + radiusPx + 4.5;
      const dN = Math.min(
        sdSegment(nx, ny, -2.2, 2.5, -2.2, -2.5),
        sdSegment(nx, ny, -2.2, -2.5, 2.2, 2.5),
        sdSegment(nx, ny, 2.2, 2.5, 2.2, -2.5)
      );
      if (dN < 1.15) {
        const nA = (1 - smoothstep(0.55, 1.15, dN)) * 0.92;
        dst = blendOver(dst, [0.95, 0.80, 0.38, nA]);
      }

      canvas.setPixelFloat(px, py, dst[0], dst[1], dst[2], dst[3]);
    }
  }
}

function outOr(c) {
  return c;
}

/**
 * Renders a styled 512x512 (default) procedural dungeon schematic .tga map
 * from a layoutSpec containing normalized boss/entrance/corridor/feature coords.
 *
 * @param {string} outPath Output .tga file path
 * @param {object} layoutSpec
 */
function renderDungeonMap(outPath, layoutSpec) {
  const width = layoutSpec.width || 512;
  const height = layoutSpec.height || 512;
  const theme = MAP_THEMES[layoutSpec.theme] || MAP_THEMES.parchment;
  const seed = layoutSpec.seed !== undefined
    ? layoutSpec.seed
    : hashString(`${layoutSpec.id || "dungeon"}_${layoutSpec.floor || 1}`);

  const entrance = layoutSpec.entrance
    ? {
        x: clamp(normalizeCoord(layoutSpec.entrance.x), 0.07, 0.93),
        y: clamp(normalizeCoord(layoutSpec.entrance.y), 0.07, 0.93),
        radius: layoutSpec.entrance.radius || 0.038,
      }
    : null;

  const bosses = (layoutSpec.bosses || []).map((b, idx) => ({
    id: b.id || `boss_${idx + 1}`,
    name: b.name || "",
    x: clamp(normalizeCoord(b.x), 0.08, 0.92),
    y: clamp(normalizeCoord(b.y), 0.08, 0.92),
    radius: b.radius || 0.056,
    shape: b.shape || (idx === (layoutSpec.bosses || []).length - 1 ? "octagon" : "circle"),
  }));

  const nodes = (layoutSpec.nodes || []).map((n, idx) => ({
    id: n.id || `node_${idx + 1}`,
    x: clamp(normalizeCoord(n.x), 0.08, 0.92),
    y: clamp(normalizeCoord(n.y), 0.08, 0.92),
    radius: n.radius || 0.036,
    shape: n.shape || "circle",
  }));

  const nodeById = new Map();
  if (entrance) nodeById.set("entrance", entrance);
  for (const b of bosses) nodeById.set(b.id, b);
  for (const n of nodes) nodeById.set(n.id, n);

  let corridors = [];
  if (Array.isArray(layoutSpec.corridors) && layoutSpec.corridors.length > 0) {
    corridors = layoutSpec.corridors.map((c) => {
      const rawPts = c.points || (c.from && c.to ? [c.from, c.to] : []);
      const resolved = rawPts.map((pt) => {
        if (typeof pt === "string") {
          const found = nodeById.get(pt);
          return found ? { x: found.x, y: found.y } : { x: 0.5, y: 0.5 };
        }
        return {
          x: clamp(normalizeCoord(pt.x), 0.06, 0.94),
          y: clamp(normalizeCoord(pt.y), 0.06, 0.94),
        };
      });
      return { points: resolved, width: c.width || 0.026 };
    }).filter((c) => c.points.length >= 2);
  } else {
    corridors = buildAutoCorridors(entrance, bosses, nodes);
  }

  const rooms = [];
  if (entrance) {
    rooms.push({ x: entrance.x, y: entrance.y, radius: entrance.radius, shape: "rect", kind: "entrance" });
  }
  for (const b of bosses) {
    rooms.push({ x: b.x, y: b.y, radius: b.radius, shape: b.shape, kind: "boss" });
  }
  for (const n of nodes) {
    rooms.push({ x: n.x, y: n.y, radius: n.radius, shape: n.shape, kind: "node" });
  }

  const features = (layoutSpec.features || []).map((f) => ({
    type: f.type || "water",
    x: f.x !== undefined ? normalizeCoord(f.x) : 0.5,
    y: f.y !== undefined ? normalizeCoord(f.y) : 0.5,
    rx: f.rx || f.radius || 0.14,
    ry: f.ry || f.radius || 0.10,
    points: Array.isArray(f.points)
      ? f.points.map((p) => ({ x: normalizeCoord(p.x), y: normalizeCoord(p.y) }))
      : null,
    width: f.width || 0.055,
  }));

  const canvas = new CanvasRGBA(width, height);

  // Rasterize map floor, parchment, cross-hatch walls, hazards, and architectural pedestals
  for (let py = 0; py < height; py++) {
    const ny = (py + 0.5) / height;
    for (let px = 0; px < width; px++) {
      const nx = (px + 0.5) / width;

      // 1. Evaluate walkable floor SDF (rooms + corridors)
      let dFloor = 1e6;
      let dRoomOnly = 1e6;
      for (let i = 0; i < rooms.length; i++) {
        const rm = rooms[i];
        let dr;
        if (rm.shape === "octagon") {
          dr = sdOctagon(nx, ny, rm.x, rm.y, rm.radius);
        } else if (rm.shape === "rect") {
          dr = sdRoundedBox(nx, ny, rm.x, rm.y, rm.radius * 1.05, rm.radius * 0.88, rm.radius * 0.22);
        } else {
          dr = sdCircle(nx, ny, rm.x, rm.y, rm.radius);
        }
        if (dr < dRoomOnly) dRoomOnly = dr;
        if (dr < dFloor) dFloor = dr;
      }

      let dCorridorOnly = 1e6;
      for (let i = 0; i < corridors.length; i++) {
        const corr = corridors[i];
        const hw = corr.width * 0.5;
        for (let j = 0; j < corr.points.length - 1; j++) {
          const p0 = corr.points[j];
          const p1 = corr.points[j + 1];
          const dc = sdSegment(nx, ny, p0.x, p0.y, p1.x, p1.y) - hw;
          if (dc < dCorridorOnly) dCorridorOnly = dc;
          if (dc < dFloor) dFloor = dc;
        }
      }

      // Organic hand-carved stone wall jitter along perimeter
      const wallNoise = (fbm2D(nx * 24.0, ny * 24.0, 2, seed + 77) - 0.5) * 0.0045;
      const dCarved = dFloor + wallNoise;

      // 2. Background parchment / cavern rock
      const nMacro = fbm2D(nx * 5.0, ny * 5.0, 4, seed + 13);
      const nMicro = fbm2D(nx * 26.0, ny * 26.0, 3, seed + 211);
      const radialVig = smoothstep(0.05, 0.72, 1 - Math.hypot(nx - 0.5, ny - 0.5) * 1.15);

      let col = mixRGB(theme.bgDark, theme.bgLight, clamp01(0.25 + 0.55 * nMacro + 0.2 * radialVig));
      col = [
        col[0] + (nMicro - 0.5) * 0.035,
        col[1] + (nMicro - 0.5) * 0.032,
        col[2] + (nMicro - 0.5) * 0.028,
      ];

      // Subtle 8x8 cartographic grid lines on parchment
      const gridDist = Math.min(Math.abs(nx * 8 - Math.round(nx * 8)), Math.abs(ny * 8 - Math.round(ny * 8)));
      if (gridDist < 0.018 && dCarved > 0.002) {
        const gA = (1 - smoothstep(0.0, 0.018, gridDist)) * 0.14;
        col = mixRGB(col, theme.gridColor, gA);
      }

      // 3. Environmental Features (water / lava / chasm / fel) rendered on surrounding terrain & under bridges
      let hazardType = null;
      let dHazard = 1e6;
      for (let i = 0; i < features.length; i++) {
        const f = features[i];
        let df = 1e6;
        if (f.points && f.points.length >= 2) {
          for (let j = 0; j < f.points.length - 1; j++) {
            const p0 = f.points[j];
            const p1 = f.points[j + 1];
            const segD = sdSegment(nx, ny, p0.x, p0.y, p1.x, p1.y) - f.width * 0.5;
            if (segD < df) df = segD;
          }
        } else {
          const ex = (nx - f.x) / f.rx;
          const ey = (ny - f.y) / f.ry;
          df = (Math.hypot(ex, ey) - 1.0) * Math.min(f.rx, f.ry);
        }
        df += (nMacro - 0.5) * 0.014;
        if (df < dHazard) {
          dHazard = df;
          hazardType = f.type;
        }
      }

      const isBridge = dCorridorOnly <= 0.002 && dRoomOnly > 0.003 && dHazard <= 0.006;

      if (dHazard < 0.006 && dRoomOnly > 0.001 && !isBridge) {
        const hazAlpha = 1 - smoothstep(-0.003, 0.006, dHazard);
        const shoreBand = smoothstep(-0.014, 0.0, dHazard);
        let hCol;
        if (hazardType === "lava") {
          const vein = Math.pow(clamp01(1 - Math.abs(nMicro - 0.5) * 5.0), 1.6);
          hCol = mixRGB([0.38, 0.07, 0.02], [0.96, 0.42, 0.06], clamp01(0.35 + vein * 0.65));
          hCol = mixRGB(hCol, [1.0, 0.85, 0.25], Math.pow(vein, 3) * 0.7);
          hCol = mixRGB(hCol, [0.16, 0.07, 0.04], shoreBand * 0.7);
        } else if (hazardType === "fel") {
          const swirl = clamp01(0.4 + (nMicro - 0.3) * 0.8);
          hCol = mixRGB([0.07, 0.22, 0.08], [0.22, 0.78, 0.25], swirl);
          hCol = mixRGB(hCol, [0.05, 0.12, 0.05], shoreBand * 0.65);
        } else if (hazardType === "chasm") {
          hCol = mixRGB([0.03, 0.03, 0.05], [0.09, 0.10, 0.14], shoreBand * 0.7);
        } else {
          // water
          const ripple = smoothstep(-0.010, -0.004, dHazard) * (0.5 + 0.5 * Math.sin(dHazard * 900));
          hCol = mixRGB([0.09, 0.25, 0.38], [0.17, 0.44, 0.60], clamp01(0.35 + nMicro * 0.55));
          hCol = mixRGB(hCol, [0.56, 0.80, 0.90], ripple * 0.42);
          hCol = mixRGB(hCol, [0.07, 0.15, 0.20], shoreBand * 0.45);
        }
        col = mixRGB(col, hCol, hazAlpha * 0.92);
      }

      // 4. Cartographic diagonal cross-hatch border outside walls
      if (dCarved > 0 && dCarved < 0.026) {
        const hatchFalloff = 1 - smoothstep(0.003, 0.026, dCarved);
        const hatchWave1 = Math.sin((px + py) * 0.95);
        const hatchWave2 = Math.sin((px - py) * 0.95);
        const hatchStroke = smoothstep(0.45, 0.82, Math.max(hatchWave1, hatchWave2 * 0.75));
        const hatchNoise = smoothstep(0.22, 0.62, nMicro);
        col = mixRGB(col, theme.hatchInk, hatchFalloff * hatchStroke * hatchNoise * 0.52);
      }

      // 5. Walkable dungeon stone floor & corridors (dCarved <= 0)
      if (dCarved <= 0.003) {
        const floorMask = 1 - smoothstep(-0.002, 0.003, dCarved);
        // Flagstone masonry grid on walkable floor
        const tileRow = Math.floor(py / 16);
        const tileX = (px + (tileRow % 2) * 8) / 16;
        const tileY = py / 16;
        const grout = Math.min(
          Math.abs(tileX - Math.round(tileX)),
          Math.abs(tileY - Math.round(tileY))
        );
        const groutLine = (1 - smoothstep(0.0, 0.08, grout)) * 0.14;
        const tileTint = (hash2D(Math.floor(tileX), Math.floor(tileY), seed + 505) - 0.5) * 0.06;

        let floorCol = mixRGB(theme.floorBase, theme.floorAccent, clamp01(0.4 + 0.45 * nMacro + tileTint));
        floorCol = mixRGB(floorCol, theme.wallInk, groutLine);

        // Bridge planks if corridor crosses a hazard
        if (isBridge) {
          const plank = 0.5 + 0.5 * Math.sin((px + py) * 0.9);
          floorCol = mixRGB([0.45, 0.31, 0.18], [0.58, 0.42, 0.24], plank * 0.65);
          // Bridge side railings
          if (dCorridorOnly > -0.004) {
            floorCol = mixRGB(floorCol, [0.16, 0.10, 0.05], 0.75);
          }
        }

        // Inner wall ambient occlusion shadow
        const innerAO = smoothstep(-0.012, 0.0, dCarved) * 0.32;
        floorCol = mixRGB(floorCol, theme.wallInk, innerAO);

        col = mixRGB(col, floorCol, floorMask);
      }

      // 6. Crisp dark inked wall outline
      const wallOutline = Math.abs(dCarved);
      if (wallOutline < 0.0042) {
        const inkA = 1 - smoothstep(0.0012, 0.0042, wallOutline);
        col = mixRGB(col, theme.wallInk, inkA * 0.92);
      }

      // 7. Architectural Boss Dais rings & Entrance archway threshold
      for (let i = 0; i < bosses.length; i++) {
        const b = bosses[i];
        const db = Math.hypot(nx - b.x, ny - b.y);
        const daisR = b.radius * 0.52;
        if (db < daisR + 0.004) {
          // Subtle inner stone dais step ring
          const stepRing = Math.abs(db - daisR);
          if (stepRing < 0.003) {
            const a = (1 - smoothstep(0.001, 0.003, stepRing)) * 0.48;
            col = mixRGB(col, theme.wallInk, a);
          }
          // Subtle raised dais tint
          if (db < daisR) {
            col = mixRGB(col, theme.floorAccent, 0.35);
          }
          // Faint crosshair/circle emblem right under BossPinRing center
          const centerRing = Math.abs(db - daisR * 0.55);
          if (centerRing < 0.002) {
            const a = (1 - smoothstep(0.0005, 0.002, centerRing)) * 0.32;
            col = mixRGB(col, theme.frameGold, a);
          }
        }
        // Decorative stone pillars inside large boss rooms
        if (b.radius >= 0.05) {
          const pOff = b.radius * 0.62;
          const pRadius = 0.007;
          const dp1 = Math.hypot(Math.abs(nx - b.x) - pOff * 0.72, Math.abs(ny - b.y) - pOff * 0.72);
          if (dp1 < pRadius) {
            const pA = 1 - smoothstep(pRadius * 0.55, pRadius, dp1);
            col = mixRGB(col, theme.wallInk, pA * 0.72);
          }
        }
      }

      if (entrance) {
        const deX = Math.abs(nx - entrance.x);
        const deY = Math.abs(ny - entrance.y);
        if (deX < entrance.radius * 0.75 && deY < entrance.radius * 0.75) {
          // Subtle carved stairs threshold ticks for PortalDungeon pin placement
          const stepWave = Math.sin((ny - entrance.y) * 520);
          if (deX < entrance.radius * 0.45 && deY < entrance.radius * 0.45 && stepWave > 0.55) {
            col = mixRGB(col, theme.wallInk, 0.25);
          }
        }
      }

      // 8. Outer cartography beveled border frame + subtle tick marks (0..8px)
      const edgePx = Math.min(px, width - 1 - px, py, height - 1 - py);
      if (edgePx < 8) {
        if (edgePx < 2) {
          col = [0.04, 0.03, 0.025];
        } else if (edgePx < 5) {
          col = mixRGB(theme.wallInk, theme.frameGold, 0.72);
        } else {
          col = mixRGB(col, theme.wallInk, 0.45);
        }
      } else if (edgePx < 13) {
        // Map border ruler ticks every 64px
        const isTickX = (px % 64) < 2;
        const isTickY = (py % 64) < 2;
        if ((py < 13 || py > height - 14) && isTickX || (px < 13 || px > width - 14) && isTickY) {
          col = mixRGB(col, theme.frameGold, 0.55);
        }
      }

      // Keep clean grid without dead vars
      canvas.setPixelFloat(px, py, col[0], col[1], col[2], 1.0);
    }
  }

  // 9. Draw Cartographic Compass Rose in clearest corner
  const compassPos = layoutSpec.compass
    ? { x: normalizeCoord(layoutSpec.compass.x), y: normalizeCoord(layoutSpec.compass.y) }
    : chooseCompassCorner(rooms, corridors);
  drawCompassRose(canvas, compassPos.x, compassPos.y, (layoutSpec.compass && layoutSpec.compass.size) || 28, theme);

  writeTGA(outPath, canvas, { origin: layoutSpec.origin || "bottom-left" });
  return outPath;
}

// ============================================================================
// 5. Classic & TBC Dungeon Metadata & Lua Parser Integration
// ============================================================================

const THEME_BY_KEYWORD = [
  { match: /ragefire|blackrock_depths|lower_blackrock|upper_blackrock|blood_furnace/, theme: "lava" },
  { match: /wailing|blackfathom|sunken|atalhakkar|slave_pens|underbog|steamvault/, theme: "water" },
  { match: /deadmines|uldaman|gnomeregan/, theme: "mine" },
  { match: /scarlet|scholomance|stratholme|razorfen|shadowfang|auchenai|crypts|shadow_lab/, theme: "crypt" },
  { match: /magister|mechanar|botanica|arcatraz|mana_tombs/, theme: "arcane" },
  { match: /hellfire|ramparts|shattered_halls/, theme: "fel" },
  { match: /zulfarrak|sethekk|hillsbrad|morass/, theme: "sand" },
];

function inferThemeForInstance(instId, name) {
  const hay = `${instId || ""} ${name || ""}`.toLowerCase();
  for (const entry of THEME_BY_KEYWORD) {
    if (entry.match.test(hay)) return entry.theme;
  }
  return "parchment";
}

function inferFeaturesForTheme(theme, instId) {
  const hay = `${instId || ""}`.toLowerCase();
  if (hay.includes("deadmines")) {
    return [{ type: "water", x: 0.78, y: 0.72, rx: 0.17, ry: 0.22 }];
  }
  if (theme === "lava") {
    return [{ type: "lava", points: [{ x: 0.14, y: 0.56 }, { x: 0.45, y: 0.62 }, { x: 0.84, y: 0.42 }], width: 0.08 }];
  }
  if (theme === "water") {
    return [{ type: "water", x: 0.52, y: 0.54, rx: 0.20, ry: 0.14 }];
  }
  if (theme === "fel") {
    return [{ type: "fel", x: 0.76, y: 0.22, rx: 0.12, ry: 0.10 }];
  }
  if (theme === "crypt") {
    return [{ type: "chasm", x: 0.20, y: 0.24, rx: 0.10, ry: 0.10 }];
  }
  return [];
}

/**
 * Minimal pure-JS Lua parser tailored for `ns.RegisterInstance({ ... })` table literals
 * in Data/Classic.lua and Data/TBC.lua.
 */
function tokenizeLua(src) {
  const tokens = [];
  let i = 0;
  const n = src.length;
  while (i < n) {
    const ch = src[i];
    if (/\s/.test(ch)) {
      i++;
      continue;
    }
    // Comments
    if (ch === "-" && src[i + 1] === "-") {
      if (src[i + 2] === "[" && src[i + 3] === "[") {
        const end = src.indexOf("]]", i + 4);
        i = end === -1 ? n : end + 2;
      } else {
        while (i < n && src[i] !== "\n") i++;
      }
      continue;
    }
    // Strings
    if (ch === '"' || ch === "'") {
      const quote = ch;
      i++;
      let str = "";
      while (i < n && src[i] !== quote) {
        if (src[i] === "\\" && i + 1 < n) {
          i++;
          const esc = src[i];
          str += esc === "n" ? "\n" : esc === "t" ? "\t" : esc;
        } else {
          str += src[i];
        }
        i++;
      }
      i++;
      tokens.push({ type: "string", value: str });
      continue;
    }
    // Long brackets [[...]]
    if (ch === "[" && src[i + 1] === "[") {
      const end = src.indexOf("]]", i + 2);
      const val = end === -1 ? src.slice(i + 2) : src.slice(i + 2, end);
      i = end === -1 ? n : end + 2;
      tokens.push({ type: "string", value: val });
      continue;
    }
    // Numbers
    if (/[0-9]/.test(ch) || (ch === "-" && /[0-9]/.test(src[i + 1] || "") && (tokens.length === 0 || tokens[tokens.length - 1].type === "punct"))) {
      let start = i;
      if (ch === "-") i++;
      while (i < n && /[0-9.xXa-fA-F]/.test(src[i])) i++;
      tokens.push({ type: "number", value: Number(src.slice(start, i)) });
      continue;
    }
    // Identifiers / booleans
    if (/[A-Za-z_]/.test(ch)) {
      let start = i;
      while (i < n && /[A-Za-z0-9_.]/.test(src[i])) i++;
      const word = src.slice(start, i);
      if (word === "true") tokens.push({ type: "bool", value: true });
      else if (word === "false") tokens.push({ type: "bool", value: false });
      else if (word === "nil") tokens.push({ type: "nil", value: null });
      else tokens.push({ type: "ident", value: word });
      continue;
    }
    // Punctuation
    tokens.push({ type: "punct", value: ch });
    i++;
  }
  return tokens;
}

function parseLuaExpr(tokens, state) {
  let val = parseLuaAtom(tokens, state);
  while (
    tokens[state.pos] &&
    tokens[state.pos].type === "punct" &&
    (tokens[state.pos].value === "+" ||
      tokens[state.pos].value === "-" ||
      tokens[state.pos].value === "*" ||
      tokens[state.pos].value === "/" ||
      tokens[state.pos].value === "..")
  ) {
    const op = tokens[state.pos].value;
    state.pos++;
    const rhs = parseLuaAtom(tokens, state);
    if (typeof val === "number" && typeof rhs === "number") {
      if (op === "+") val = val + rhs;
      else if (op === "-") val = val - rhs;
      else if (op === "*") val = val * rhs;
      else if (op === "/" && rhs !== 0) val = val / rhs;
    }
  }
  return val;
}

function parseLuaAtom(tokens, state) {
  const tok = tokens[state.pos];
  if (!tok) return undefined;
  if (tok.type === "string" || tok.type === "number" || tok.type === "bool" || tok.type === "nil") {
    state.pos++;
    return tok.value;
  }
  if (tok.type === "ident") {
    state.pos++;
    // Skip function call arguments like bit.bor(...)
    if (tokens[state.pos] && tokens[state.pos].type === "punct" && tokens[state.pos].value === "(") {
      let depth = 0;
      while (state.pos < tokens.length) {
        const pt = tokens[state.pos];
        state.pos++;
        if (pt.type === "punct" && pt.value === "(") depth++;
        else if (pt.type === "punct" && pt.value === ")") {
          depth--;
          if (depth <= 0) break;
        }
      }
    }
    return tok.value;
  }
  if (tok.type === "punct" && tok.value === "{") {
    state.pos++;
    const obj = {};
    const arr = [];
    let hasNamed = false;
    let hasArray = false;

    while (state.pos < tokens.length) {
      const cur = tokens[state.pos];
      if (cur.type === "punct" && cur.value === "}") {
        state.pos++;
        break;
      }
      if (cur.type === "punct" && (cur.value === "," || cur.value === ";")) {
        state.pos++;
        continue;
      }

      // [key] = value
      if (cur.type === "punct" && cur.value === "[") {
        state.pos++;
        const k = parseLuaExpr(tokens, state);
        if (tokens[state.pos] && tokens[state.pos].value === "]") state.pos++;
        if (tokens[state.pos] && tokens[state.pos].value === "=") state.pos++;
        const v = parseLuaExpr(tokens, state);
        obj[k] = v;
        hasNamed = true;
        continue;
      }

      // ident = value
      const next = tokens[state.pos + 1];
      if (cur.type === "ident" && next && next.type === "punct" && next.value === "=") {
        const key = cur.value;
        state.pos += 2;
        const val = parseLuaExpr(tokens, state);
        obj[key] = val;
        hasNamed = true;
        continue;
      }

      // positional array value
      const val = parseLuaExpr(tokens, state);
      arr.push(val);
      hasArray = true;
    }

    if (hasArray && !hasNamed) return arr;
    if (hasArray && hasNamed) {
      obj._array = arr;
    }
    return obj;
  }
  state.pos++;
  return undefined;
}

function collectInstanceTables(val, out, seenIds) {
  if (!val || typeof val !== "object") return;
  if (Array.isArray(val)) {
    for (const item of val) collectInstanceTables(item, out, seenIds);
    return;
  }
  if (typeof val.id === "string" && Array.isArray(val.bosses) && !seenIds.has(val.id)) {
    seenIds.add(val.id);
    out.push(val);
    return;
  }
  for (const k of Object.keys(val)) {
    collectInstanceTables(val[k], out, seenIds);
  }
}

function extractInstancesFromLua(filePath) {
  if (!fs.existsSync(filePath)) return [];
  const src = fs.readFileSync(filePath, "utf8");
  const tokens = tokenizeLua(src);
  const instances = [];
  const seenIds = new Set();

  for (let i = 0; i < tokens.length - 2; i++) {
    const t = tokens[i];
    if (
      t.type === "ident" &&
      (t.value === "ns.RegisterInstance" || t.value === "RegisterInstance") &&
      tokens[i + 1].value === "(" &&
      tokens[i + 2].value === "{"
    ) {
      const state = { pos: i + 2 };
      const tbl = parseLuaExpr(tokens, state);
      collectInstanceTables(tbl, instances, seenIds);
      i = state.pos - 1;
    }
  }

  // Fallback: scan table literals in case instances are stored in a local list before registration
  if (instances.length === 0) {
    for (let i = 0; i < tokens.length; i++) {
      if (tokens[i].type === "punct" && tokens[i].value === "{") {
        const state = { pos: i };
        const tbl = parseLuaExpr(tokens, state);
        collectInstanceTables(tbl, instances, seenIds);
        i = state.pos - 1;
      }
    }
  }

  return instances;
}

function buildLayoutSpecsFromLua() {
  const classicPath = path.join(ROOT_DIR, "Data", "Classic.lua");
  const tbcPath = path.join(ROOT_DIR, "Data", "TBC.lua");
  const instances = [
    ...extractInstancesFromLua(classicPath),
    ...extractInstancesFromLua(tbcPath),
  ];
  if (instances.length === 0) return null;

  const specs = [];
  for (const inst of instances) {
    const floors = new Map();
    const bosses = Array.isArray(inst.bosses) ? inst.bosses : [];
    const maxFloor = Array.isArray(inst.floors)
      ? Math.max(1, inst.floors.length)
      : Math.max(1, Number(inst.floors) || 1);

    for (let f = 1; f <= maxFloor; f++) {
      floors.set(f, []);
    }
    for (const b of bosses) {
      if (!b || typeof b !== "object") continue;
      const f = Number(b.floor) || 1;
      if (!floors.has(f)) floors.set(f, []);
      if (typeof b.x === "number" && typeof b.y === "number") {
        floors.get(f).push({
          id: b.id,
          name: b.name,
          x: b.x,
          y: b.y,
        });
      }
    }

    for (const [floorNum, floorBosses] of floors.entries()) {
      const theme = inferThemeForInstance(inst.id, inst.name);
      const floorMeta = Array.isArray(inst.floors) ? inst.floors[floorNum - 1] : null;
      const floorEntrance = floorMeta && floorMeta.entrance && typeof floorMeta.entrance.x === "number"
        ? floorMeta.entrance
        : inst.entrance;
      const entrance = (floorEntrance && typeof floorEntrance.x === "number")
        ? { x: floorEntrance.x, y: floorEntrance.y }
        : (floorNum === 1 ? { x: 0.14, y: 0.84 } : null);

      specs.push({
        id: inst.id,
        floor: floorNum,
        name: inst.name,
        theme,
        entrance,
        bosses: floorBosses,
        features: floorNum === 1 ? inferFeaturesForTheme(theme, inst.id) : [],
      });
    }
  }
  return specs;
}

/**
 * Initial curated fallback schematic set used until Data/Classic.lua and Data/TBC.lua
 * finalize exact boss coordinates, showcasing all Classic & TBC dungeon visual themes.
 */
const INITIAL_FALLBACK_MAP_SPECS = [
  {
    id: "ragefire_chasm",
    floor: 1,
    name: "Ragefire Chasm",
    theme: "lava",
    entrance: { x: 0.14, y: 0.16 },
    bosses: [
      { id: "oggleshint", x: 0.30, y: 0.32, radius: 0.052 },
      { id: "taragaman", x: 0.54, y: 0.44, radius: 0.058 },
      { id: "jergosh", x: 0.72, y: 0.64, radius: 0.056 },
      { id: "bazzalan", x: 0.52, y: 0.84, radius: 0.062, shape: "octagon" },
    ],
    features: [
      { type: "lava", points: [{ x: 0.18, y: 0.64 }, { x: 0.46, y: 0.56 }, { x: 0.85, y: 0.42 }], width: 0.085 },
      { type: "lava", x: 0.78, y: 0.84, rx: 0.11, ry: 0.08 },
    ],
  },
  {
    id: "deadmines",
    floor: 1,
    name: "The Deadmines",
    theme: "mine",
    entrance: { x: 0.12, y: 0.22 },
    bosses: [
      { id: "rhahkzor", x: 0.28, y: 0.34, radius: 0.052 },
      { id: "sneed", x: 0.44, y: 0.54, radius: 0.054 },
      { id: "gilnid", x: 0.32, y: 0.76, radius: 0.054 },
      { id: "mr_smite", x: 0.68, y: 0.66, radius: 0.056 },
      { id: "vancleef", x: 0.82, y: 0.76, radius: 0.065, shape: "octagon" },
    ],
    features: [
      { type: "water", x: 0.77, y: 0.72, rx: 0.17, ry: 0.21 },
    ],
  },
  {
    id: "wailing_caverns",
    floor: 1,
    name: "Wailing Caverns",
    theme: "water",
    entrance: { x: 0.15, y: 0.82 },
    bosses: [
      { id: "anacondra", x: 0.32, y: 0.70, radius: 0.052 },
      { id: "cobrahn", x: 0.26, y: 0.38, radius: 0.054 },
      { id: "pythas", x: 0.54, y: 0.28, radius: 0.052 },
      { id: "serpentis", x: 0.76, y: 0.42, radius: 0.055 },
      { id: "verdan", x: 0.72, y: 0.72, radius: 0.060, shape: "octagon" },
    ],
    features: [
      { type: "water", x: 0.52, y: 0.54, rx: 0.18, ry: 0.14 },
    ],
  },
  {
    id: "scarlet_monastery_cathedral",
    floor: 1,
    name: "Scarlet Monastery - Cathedral",
    theme: "crypt",
    entrance: { x: 0.50, y: 0.88 },
    nodes: [
      { id: "courtyard", x: 0.50, y: 0.64, radius: 0.075, shape: "rect" },
    ],
    bosses: [
      { id: "fairbanks", x: 0.26, y: 0.38, radius: 0.052 },
      { id: "mograine", x: 0.50, y: 0.24, radius: 0.068, shape: "octagon" },
    ],
    corridors: [
      { points: ["entrance", "courtyard", "mograine"], width: 0.036 },
      { points: ["courtyard", { x: 0.26, y: 0.64 }, "fairbanks"], width: 0.026 },
    ],
    features: [
      { type: "water", x: 0.72, y: 0.64, rx: 0.075, ry: 0.09 },
    ],
  },
  {
    id: "hellfire_ramparts",
    floor: 1,
    name: "Hellfire Ramparts",
    theme: "fel",
    entrance: { x: 0.14, y: 0.76 },
    bosses: [
      { id: "gargolmar", x: 0.36, y: 0.54, radius: 0.056, shape: "rect" },
      { id: "omor", x: 0.62, y: 0.34, radius: 0.056 },
      { id: "vazruden", x: 0.82, y: 0.58, radius: 0.064, shape: "octagon" },
    ],
    features: [
      { type: "fel", x: 0.78, y: 0.22, rx: 0.12, ry: 0.09 },
    ],
  },
  {
    id: "slave_pens",
    floor: 1,
    name: "The Slave Pens",
    theme: "water",
    entrance: { x: 0.14, y: 0.52 },
    bosses: [
      { id: "mennu", x: 0.38, y: 0.34, radius: 0.054 },
      { id: "rokmar", x: 0.62, y: 0.68, radius: 0.056 },
      { id: "quagmirran", x: 0.84, y: 0.44, radius: 0.064, shape: "octagon" },
    ],
    features: [
      { type: "water", points: [{ x: 0.26, y: 0.74 }, { x: 0.54, y: 0.54 }, { x: 0.80, y: 0.76 }], width: 0.10 },
    ],
  },
  {
    id: "shadow_labyrinth",
    floor: 1,
    name: "Shadow Labyrinth",
    theme: "crypt",
    entrance: { x: 0.14, y: 0.82 },
    bosses: [
      { id: "hellmaw", x: 0.28, y: 0.54, radius: 0.058 },
      { id: "inciter", x: 0.48, y: 0.26, radius: 0.058, shape: "rect" },
      { id: "vorpil", x: 0.74, y: 0.36, radius: 0.056 },
      { id: "murmur", x: 0.78, y: 0.74, radius: 0.068, shape: "octagon" },
    ],
    features: [
      { type: "chasm", x: 0.52, y: 0.56, rx: 0.13, ry: 0.11 },
    ],
  },
  {
    id: "magisters_terrace",
    floor: 1,
    name: "Magisters' Terrace",
    theme: "arcane",
    entrance: { x: 0.14, y: 0.76 },
    bosses: [
      { id: "selin", x: 0.32, y: 0.54, radius: 0.054 },
      { id: "vexallus", x: 0.54, y: 0.30, radius: 0.058, shape: "octagon" },
      { id: "delrissa", x: 0.72, y: 0.50, radius: 0.056, shape: "rect" },
      { id: "kaelthas", x: 0.84, y: 0.76, radius: 0.066, shape: "octagon" },
    ],
    features: [
      { type: "chasm", x: 0.82, y: 0.20, rx: 0.12, ry: 0.10 },
    ],
  },
];

// ============================================================================
// 6. CLI & Verification Orchestrator
// ============================================================================

function parseCLIArgs(argv) {
  const opts = {
    origin: "bottom-left",
    verifyOnly: false,
    layoutJsonPath: null,
    cleanMaps: false,
  };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === "--top-left") opts.origin = "top-left";
    else if (a === "--bottom-left") opts.origin = "bottom-left";
    else if (a === "--verify-only") opts.verifyOnly = true;
    else if (a === "--clean-maps") opts.cleanMaps = true;
    else if (a === "--layout" && argv[i + 1]) opts.layoutJsonPath = path.resolve(argv[++i]);
  }
  return opts;
}

function main() {
  const opts = parseCLIArgs(process.argv.slice(2));
  const tgaOpts = { origin: opts.origin };

  const uiSpecs = [
    { name: "BossPinRing.tga", width: 64, height: 64, fn: generateBossPinRing, checks: { requireTransparentCorners: true, requireCenterTransparent: true } },
    { name: "BossPinHighlight.tga", width: 64, height: 64, fn: generateBossPinHighlight, checks: { requireTransparentCorners: true, requireCenterTransparent: true } },
    { name: "BossDefeatedBadge.tga", width: 32, height: 32, fn: generateBossDefeatedBadge, checks: { requireTransparentCorners: true, samplePoints: [{ x: 0.5, y: 0.5, minAlpha: 220 }] } },
    { name: "PortalDungeon.tga", width: 64, height: 64, fn: generatePortalDungeon, checks: { requireTransparentCorners: true, samplePoints: [{ x: 0.5, y: 0.5, minAlpha: 240 }] } },
    { name: "JournalBg.tga", width: 512, height: 512, fn: generateJournalBg, checks: { requireOpaqueImage: true } },
    { name: "CardFrame.tga", width: 256, height: 128, fn: generateCardFrame, checks: { samplePoints: [{ x: 0.01, y: 0.01, minAlpha: 255 }, { x: 0.5, y: 0.85, minAlpha: 180 }] } },
    { name: "InstanceCardBorder.tga", width: 256, height: 128, fn: generateCardFrame, checks: { samplePoints: [{ x: 0.01, y: 0.01, minAlpha: 255 }] } },
    { name: "RoleRing.tga", width: 32, height: 32, fn: generateRoleRing, checks: { requireTransparentCorners: true, requireCenterTransparent: true } },
    { name: "SearchIcon.tga", width: 32, height: 32, fn: generateSearchIcon, checks: { requireTransparentCorners: true } },
  ];

  // Determine map layout source: explicit JSON -> Lua Data files -> initial fallback test set
  let mapSpecs;
  let mapSourceLabel;
  if (opts.layoutJsonPath) {
    const raw = JSON.parse(fs.readFileSync(opts.layoutJsonPath, "utf8"));
    mapSpecs = Array.isArray(raw) ? raw : [raw];
    mapSourceLabel = `JSON (${opts.layoutJsonPath})`;
  } else {
    const luaSpecs = buildLayoutSpecsFromLua();
    if (luaSpecs && luaSpecs.length > 0) {
      mapSpecs = luaSpecs;
      mapSourceLabel = "Data/Classic.lua + Data/TBC.lua";
    } else {
      mapSpecs = INITIAL_FALLBACK_MAP_SPECS;
      mapSourceLabel = "Initial fallback Classic & TBC showcase set (Data/Classic.lua & Data/TBC.lua pending)";
    }
  }

  if (!opts.verifyOnly) {
    console.log(`Generating UI assets into Textures/UI/ (origin: ${opts.origin})...`);
    for (const spec of uiSpecs) {
      const outPath = path.join(UI_OUT_DIR, spec.name);
      const canvas = spec.fn();
      writeTGA(outPath, canvas, tgaOpts);
    }

    if (opts.cleanMaps && fs.existsSync(MAPS_OUT_DIR)) {
      for (const f of fs.readdirSync(MAPS_OUT_DIR)) {
        if (f.endsWith(".tga")) fs.unlinkSync(path.join(MAPS_OUT_DIR, f));
      }
    }

    console.log(`Generating Dungeon Maps into Textures/Maps/ from ${mapSourceLabel}...`);
    for (const spec of mapSpecs) {
      const floorNum = spec.floor || 1;
      const outName = spec.outFile || `${spec.id}_${floorNum}.tga`;
      const outPath = path.join(MAPS_OUT_DIR, outName);
      renderDungeonMap(outPath, { ...spec, origin: opts.origin });
    }
  }

  // Verify EVERY generated .tga file header & pixel integrity
  const results = [];
  for (const spec of uiSpecs) {
    const outPath = path.join(UI_OUT_DIR, spec.name);
    results.push(verifyTGA(outPath, { width: spec.width, height: spec.height, ...spec.checks }));
  }

  if (fs.existsSync(MAPS_OUT_DIR)) {
    const mapFiles = fs.readdirSync(MAPS_OUT_DIR).filter((f) => f.endsWith(".tga")).sort();
    for (const file of mapFiles) {
      const outPath = path.join(MAPS_OUT_DIR, file);
      results.push(verifyTGA(outPath, { width: 512, height: 512, requireOpaqueImage: true }));
    }
  }

  console.log(`\nVerified ${results.length} .tga assets:`);
  for (const r of results) {
    console.log(
      `  [OK] ${r.file.padEnd(48)} ${String(r.width + "x" + r.height).padEnd(8)} ${r.bpp}bpp ${r.origin.padEnd(11)} ${String(r.bytes).padStart(7)}B alpha=[${r.minAlpha}..${r.maxAlpha}]`
    );
  }
}

if (require.main === module) {
  main();
}

module.exports = {
  CanvasRGBA,
  encodeTGA,
  writeTGA,
  verifyTGA,
  renderSupersampled,
  renderDungeonMap,
  extractInstancesFromLua,
  buildLayoutSpecsFromLua,
  INITIAL_FALLBACK_MAP_SPECS,
};
