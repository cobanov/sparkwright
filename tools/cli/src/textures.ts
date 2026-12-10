// Pure-TypeScript PNG codec and VFX texture utilities (zero native dependencies):
// - packChannels(): Nuke Shuffle-style RGBA channel packer (ARM PBR or R=shape/G=erosion/B=detail/A=alpha)
// - svgToSdf(): exact 2-pass Felzenszwalb Euclidean Signed Distance Field generator from SVG vector shapes
// - decomposeToVfx(): scaffolds a multi-layer .vfx document from Nano Banana 3 decomposed RGBA layers
import { deflateSync, inflateSync } from "node:zlib";
import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { basename, dirname, extname, join, relative, resolve } from "node:path";

export interface RgbaImage {
  width: number;
  height: number;
  data: Uint8Array; // RGBA, 4 bytes per pixel
}

const PNG_SIG = Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]);

// --- Minimal standards-compliant PNG decoder/encoder (8-bit grayscale/RGB/RGBA) ---

const CRC_TABLE = (() => {
  const t = new Uint32Array(256);
  for (let n = 0; n < 256; n++) {
    let c = n;
    for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    t[n] = c >>> 0;
  }
  return t;
})();

function crc32(buf: Uint8Array): number {
  let c = 0xffffffff;
  for (let i = 0; i < buf.length; i++) c = CRC_TABLE[(c ^ buf[i]) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}

function pngChunk(type: string, data: Buffer): Buffer {
  const out = Buffer.alloc(12 + data.length);
  out.writeUInt32BE(data.length, 0);
  out.write(type, 4, 4, "ascii");
  data.copy(out, 8);
  out.writeUInt32BE(crc32(out.subarray(4, 8 + data.length)), 8 + data.length);
  return out;
}

export function encodePng(img: RgbaImage): Buffer {
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(img.width, 0);
  ihdr.writeUInt32BE(img.height, 4);
  ihdr[8] = 8; // bit depth
  ihdr[9] = 6; // RGBA
  ihdr[10] = 0;
  ihdr[11] = 0;
  ihdr[12] = 0;

  const stride = img.width * 4;
  const raw = Buffer.alloc(img.height * (stride + 1));
  for (let y = 0; y < img.height; y++) {
    raw[y * (stride + 1)] = 0; // filter None
    Buffer.from(img.data.buffer, img.data.byteOffset + y * stride, stride).copy(raw, y * (stride + 1) + 1);
  }
  const idat = deflateSync(raw, { level: 6 });
  return Buffer.concat([PNG_SIG, pngChunk("IHDR", ihdr), pngChunk("IDAT", idat), pngChunk("IEND", Buffer.alloc(0))]);
}

function paeth(a: number, b: number, c: number): number {
  const p = a + b - c;
  const pa = Math.abs(p - a);
  const pb = Math.abs(p - b);
  const pc = Math.abs(p - c);
  if (pa <= pb && pa <= pc) return a;
  if (pb <= pc) return b;
  return c;
}

export function decodePng(buf: Buffer): RgbaImage {
  if (buf.length < 24 || !buf.subarray(0, 8).equals(PNG_SIG)) {
    throw new Error("not a valid PNG file");
  }
  let width = 0;
  let height = 0;
  let bitDepth = 0;
  let colorType = 0;
  let palette: Buffer | undefined;
  let trns: Buffer | undefined;
  const idats: Buffer[] = [];
  let off = 8;
  while (off + 8 <= buf.length) {
    const len = buf.readUInt32BE(off);
    const type = buf.toString("ascii", off + 4, off + 8);
    const body = buf.subarray(off + 8, off + 8 + len);
    off += 12 + len;
    if (type === "IHDR") {
      width = body.readUInt32BE(0);
      height = body.readUInt32BE(4);
      bitDepth = body[8];
      colorType = body[9];
      if (bitDepth !== 8) throw new Error(`unsupported PNG bit depth ${bitDepth} (expected 8)`);
      if (body[12] !== 0) throw new Error("interlaced PNGs are not supported");
    } else if (type === "PLTE") {
      palette = body;
    } else if (type === "tRNS") {
      trns = body;
    } else if (type === "IDAT") {
      idats.push(body);
    } else if (type === "IEND") {
      break;
    }
  }
  const channels = colorType === 6 ? 4 : colorType === 2 ? 3 : colorType === 4 ? 2 : colorType === 0 || colorType === 3 ? 1 : 0;
  if (!width || !height || !channels) throw new Error(`unsupported PNG colorType ${colorType}`);
  const raw = inflateSync(Buffer.concat(idats));
  const stride = width * channels;
  const recon = new Uint8Array(height * stride);
  for (let y = 0; y < height; y++) {
    const f = raw[y * (stride + 1)];
    const rowIn = y * (stride + 1) + 1;
    const rowOut = y * stride;
    for (let x = 0; x < stride; x++) {
      const v = raw[rowIn + x];
      const a = x >= channels ? recon[rowOut + x - channels] : 0;
      const b = y > 0 ? recon[rowOut - stride + x] : 0;
      const c = x >= channels && y > 0 ? recon[rowOut - stride + x - channels] : 0;
      let val = v;
      if (f === 1) val = (v + a) & 0xff;
      else if (f === 2) val = (v + b) & 0xff;
      else if (f === 3) val = (v + ((a + b) >> 1)) & 0xff;
      else if (f === 4) val = (v + paeth(a, b, c)) & 0xff;
      recon[rowOut + x] = val;
    }
  }
  const rgba = new Uint8Array(width * height * 4);
  for (let i = 0; i < width * height; i++) {
    const o = i * 4;
    if (colorType === 6) {
      rgba[o] = recon[o];
      rgba[o + 1] = recon[o + 1];
      rgba[o + 2] = recon[o + 2];
      rgba[o + 3] = recon[o + 3];
    } else if (colorType === 2) {
      const s = i * 3;
      rgba[o] = recon[s];
      rgba[o + 1] = recon[s + 1];
      rgba[o + 2] = recon[s + 2];
      rgba[o + 3] = 255;
    } else if (colorType === 4) {
      const s = i * 2;
      rgba[o] = rgba[o + 1] = rgba[o + 2] = recon[s];
      rgba[o + 3] = recon[s + 1];
    } else if (colorType === 0) {
      rgba[o] = rgba[o + 1] = rgba[o + 2] = recon[i];
      rgba[o + 3] = 255;
    } else if (colorType === 3 && palette) {
      const idx = recon[i];
      rgba[o] = palette[idx * 3] ?? 0;
      rgba[o + 1] = palette[idx * 3 + 1] ?? 0;
      rgba[o + 2] = palette[idx * 3 + 2] ?? 0;
      rgba[o + 3] = trns && idx < trns.length ? trns[idx] : 255;
    }
  }
  return { width, height, data: rgba };
}

function hasRealAlpha(img: RgbaImage): boolean {
  for (let i = 3; i < img.data.length; i += 4) if (img.data[i] < 255) return true;
  return false;
}

function sampleChannelBilinear(img: RgbaImage, u: number, v: number, mode: "luma_premul" | "alpha_or_luma"): number {
  const x = Math.max(0, Math.min(img.width - 1, u * (img.width - 1)));
  const y = Math.max(0, Math.min(img.height - 1, v * (img.height - 1)));
  const x0 = Math.floor(x);
  const y0 = Math.floor(y);
  const x1 = Math.min(img.width - 1, x0 + 1);
  const y1 = Math.min(img.height - 1, y0 + 1);
  const fx = x - x0;
  const fy = y - y0;
  const at = (px: number, py: number) => {
    const o = (py * img.width + px) * 4;
    const luma = 0.2126 * img.data[o] + 0.7152 * img.data[o + 1] + 0.0722 * img.data[o + 2];
    if (mode === "alpha_or_luma") return img.data[o + 3];
    return luma * (img.data[o + 3] / 255);
  };
  const top = at(x0, y0) * (1 - fx) + at(x1, y0) * fx;
  const bot = at(x0, y1) * (1 - fx) + at(x1, y1) * fx;
  return Math.round(top * (1 - fy) + bot * fy);
}

// --- 1. Nuke Shuffle-style RGBA Channel Packer ---

export interface PackOptions {
  r?: string;
  g?: string;
  b?: string;
  a?: string;
  defaults?: [number, number, number, number];
  size?: number;
  out: string;
}

export function packChannels(o: PackOptions): { ok: boolean; out: string; width: number; height: number; channels: Record<string, string> } {
  const inputs: Record<"r" | "g" | "b" | "a", RgbaImage | undefined> = {
    r: o.r ? decodePng(readFileSync(o.r)) : undefined,
    g: o.g ? decodePng(readFileSync(o.g)) : undefined,
    b: o.b ? decodePng(readFileSync(o.b)) : undefined,
    a: o.a ? decodePng(readFileSync(o.a)) : undefined,
  };
  const first = inputs.r ?? inputs.g ?? inputs.b ?? inputs.a;
  if (!first) throw new Error("pack requires at least one channel input (--r, --g, --b, or --a)");
  const width = o.size ?? first.width;
  const height = o.size ?? first.height;
  const defs = o.defaults ?? [0, 0, 0, 255];
  const out = new Uint8Array(width * height * 4);
  const chanList: Array<["r" | "g" | "b" | "a", number]> = [["r", 0], ["g", 1], ["b", 2], ["a", 3]];
  const alphaFlags: Record<"r" | "g" | "b" | "a", boolean> = {
    r: inputs.r ? hasRealAlpha(inputs.r) : false,
    g: inputs.g ? hasRealAlpha(inputs.g) : false,
    b: inputs.b ? hasRealAlpha(inputs.b) : false,
    a: inputs.a ? hasRealAlpha(inputs.a) : false,
  };
  for (let y = 0; y < height; y++) {
    const v = height > 1 ? y / (height - 1) : 0;
    for (let x = 0; x < width; x++) {
      const u = width > 1 ? x / (width - 1) : 0;
      const idx = (y * width + x) * 4;
      for (const [key, ci] of chanList) {
        const src = inputs[key];
        if (!src) {
          out[idx + ci] = defs[ci];
        } else {
          const mode = key === "a" && alphaFlags[key] ? "alpha_or_luma" : "luma_premul";
          out[idx + ci] = sampleChannelBilinear(src, u, v, mode);
        }
      }
    }
  }
  mkdirSync(dirname(resolve(o.out)), { recursive: true });
  writeFileSync(o.out, encodePng({ width, height, data: out }));
  return {
    ok: true,
    out: resolve(o.out),
    width,
    height,
    channels: {
      r: o.r ?? `const(${defs[0]})`,
      g: o.g ?? `const(${defs[1]})`,
      b: o.b ?? `const(${defs[2]})`,
      a: o.a ?? `const(${defs[3]})`,
    },
  };
}

// --- 2. SVG -> Exact Signed Distance Field (Felzenszwalb-Huttenlocher 2-Pass EDT) ---

function edt1d(f: Float64Array, n: number): Float64Array {
  const d = new Float64Array(n);
  const v = new Int32Array(n);
  const z = new Float64Array(n + 1);
  let k = 0;
  v[0] = 0;
  z[0] = -Infinity;
  z[1] = Infinity;
  for (let q = 1; q < n; q++) {
    let s = (f[q] + q * q - (f[v[k]] + v[k] * v[k])) / (2 * q - 2 * v[k]);
    while (s <= z[k]) {
      k--;
      s = (f[q] + q * q - (f[v[k]] + v[k] * v[k])) / (2 * q - 2 * v[k]);
    }
    k++;
    v[k] = q;
    z[k] = s;
    z[k + 1] = Infinity;
  }
  k = 0;
  for (let q = 0; q < n; q++) {
    while (z[k + 1] < q) k++;
    const dq = q - v[k];
    d[q] = dq * dq + f[v[k]];
  }
  return d;
}

function edt2d(mask: Uint8Array, w: number, h: number, target: number): Float64Array {
  const INF = 1e12;
  const grid = new Float64Array(w * h);
  for (let i = 0; i < w * h; i++) grid[i] = mask[i] === target ? 0 : INF;
  const col = new Float64Array(h);
  for (let x = 0; x < w; x++) {
    for (let y = 0; y < h; y++) col[y] = grid[y * w + x];
    const d = edt1d(col, h);
    for (let y = 0; y < h; y++) grid[y * w + x] = d[y];
  }
  const row = new Float64Array(w);
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) row[x] = grid[y * w + x];
    const d = edt1d(row, w);
    for (let x = 0; x < w; x++) grid[y * w + x] = Math.sqrt(d[x]);
  }
  return grid;
}

interface Pt { x: number; y: number }

function attrsOf(tag: string): Record<string, string> {
  const out: Record<string, string> = {};
  for (const m of tag.matchAll(/([a-zA-Z0-9_:-]+)\s*=\s*"([^"]*)"/g)) out[m[1]] = m[2];
  for (const m of tag.matchAll(/([a-zA-Z0-9_:-]+)\s*=\s*'([^']*)'/g)) out[m[1]] = m[2];
  return out;
}

function parsePoints(str: string): Pt[] {
  const nums = (str.match(/-?\d*\.?\d+(?:e[-+]?\d+)?/gi) ?? []).map(Number);
  const pts: Pt[] = [];
  for (let i = 0; i + 1 < nums.length; i += 2) pts.push({ x: nums[i], y: nums[i + 1] });
  return pts;
}

function parsePathSubpaths(d: string): { pts: Pt[]; closed: boolean }[] {
  const tokens = d.match(/[a-zA-Z]|-?\d*\.?\d+(?:e[-+]?\d+)?/g) ?? [];
  const subpaths: { pts: Pt[]; closed: boolean }[] = [];
  let cur: Pt[] = [];
  let x = 0;
  let y = 0;
  let sx = 0;
  let sy = 0;
  let cmd = "";
  let i = 0;
  const num = () => Number(tokens[i++]);
  const flush = (closed: boolean) => {
    if (cur.length >= 2) subpaths.push({ pts: cur, closed });
    cur = [];
  };
  while (i < tokens.length) {
    if (/^[a-zA-Z]$/.test(tokens[i])) cmd = tokens[i++];
    switch (cmd) {
      case "M":
      case "m": {
        flush(false);
        const nx = num();
        const ny = num();
        x = cmd === "m" ? x + nx : nx;
        y = cmd === "m" ? y + ny : ny;
        sx = x;
        sy = y;
        cur.push({ x, y });
        cmd = cmd === "m" ? "l" : "L";
        break;
      }
      case "L":
      case "l": {
        const nx = num();
        const ny = num();
        x = cmd === "l" ? x + nx : nx;
        y = cmd === "l" ? y + ny : ny;
        cur.push({ x, y });
        break;
      }
      case "H":
      case "h": {
        const nx = num();
        x = cmd === "h" ? x + nx : nx;
        cur.push({ x, y });
        break;
      }
      case "V":
      case "v": {
        const ny = num();
        y = cmd === "v" ? y + ny : ny;
        cur.push({ x, y });
        break;
      }
      case "Q":
      case "q": {
        const cx = (cmd === "q" ? x : 0) + num();
        const cy = (cmd === "q" ? y : 0) + num();
        const ex = (cmd === "q" ? x : 0) + num();
        const ey = (cmd === "q" ? y : 0) + num();
        for (let s = 1; s <= 12; s++) {
          const t = s / 12;
          const mt = 1 - t;
          cur.push({ x: mt * mt * x + 2 * mt * t * cx + t * t * ex, y: mt * mt * y + 2 * mt * t * cy + t * t * ey });
        }
        x = ex;
        y = ey;
        break;
      }
      case "C":
      case "c": {
        const c1x = (cmd === "c" ? x : 0) + num();
        const c1y = (cmd === "c" ? y : 0) + num();
        const c2x = (cmd === "c" ? x : 0) + num();
        const c2y = (cmd === "c" ? y : 0) + num();
        const ex = (cmd === "c" ? x : 0) + num();
        const ey = (cmd === "c" ? y : 0) + num();
        for (let s = 1; s <= 16; s++) {
          const t = s / 16;
          const mt = 1 - t;
          cur.push({
            x: mt * mt * mt * x + 3 * mt * mt * t * c1x + 3 * mt * t * t * c2x + t * t * t * ex,
            y: mt * mt * mt * y + 3 * mt * mt * t * c1y + 3 * mt * t * t * c2y + t * t * t * ey,
          });
        }
        x = ex;
        y = ey;
        break;
      }
      case "Z":
      case "z":
        x = sx;
        y = sy;
        flush(true);
        cmd = "";
        break;
      default:
        i++;
    }
  }
  flush(false);
  return subpaths;
}

function pointInPoly(px: number, py: number, pts: Pt[]): boolean {
  let inside = false;
  for (let i = 0, j = pts.length - 1; i < pts.length; j = i++) {
    const xi = pts[i].x;
    const yi = pts[i].y;
    const xj = pts[j].x;
    const yj = pts[j].y;
    if ((yi > py) !== (yj > py) && px < ((xj - xi) * (py - yi)) / (yj - yi + 1e-12) + xi) {
      inside = !inside;
    }
  }
  return inside;
}

function distToSegment(px: number, py: number, a: Pt, b: Pt): number {
  const dx = b.x - a.x;
  const dy = b.y - a.y;
  const l2 = dx * dx + dy * dy;
  if (l2 < 1e-12) return Math.hypot(px - a.x, py - a.y);
  const t = Math.max(0, Math.min(1, ((px - a.x) * dx + (py - a.y) * dy) / l2));
  return Math.hypot(px - (a.x + t * dx), py - (a.y + t * dy));
}

function distToPolyline(px: number, py: number, pts: Pt[], closed: boolean): number {
  let best = Infinity;
  const n = closed ? pts.length : pts.length - 1;
  for (let i = 0; i < n; i++) {
    const d = distToSegment(px, py, pts[i], pts[(i + 1) % pts.length]);
    if (d < best) best = d;
  }
  return best;
}

export interface SdfOptions {
  svgPath: string;
  out: string;
  size?: number;
  spread?: number;
}

export function svgToSdf(o: SdfOptions): { ok: boolean; out: string; size: number; spread: number; shapes: number } {
  const svg = readFileSync(o.svgPath, "utf8");
  const size = o.size ?? 128;
  const spread = o.spread ?? Math.max(6, Math.round(size * 0.125));
  const superScale = 2;
  const sw = size * superScale;
  const sh = size * superScale;

  // Parse viewBox or width/height.
  const rootMatch = svg.match(/<svg\b[^>]*>/i);
  const rootAttrs = rootMatch ? attrsOf(rootMatch[0]) : {};
  let vx = 0;
  let vy = 0;
  let vw = Number(rootAttrs.width?.replace(/[^\d.]/g, "")) || 100;
  let vh = Number(rootAttrs.height?.replace(/[^\d.]/g, "")) || 100;
  if (rootAttrs.viewBox) {
    const vb = rootAttrs.viewBox.trim().split(/[\s,]+/).map(Number);
    if (vb.length === 4 && vb[2] > 0 && vb[3] > 0) [vx, vy, vw, vh] = vb;
  }

  type ShapeFn = (x: number, y: number) => boolean;
  const shapes: ShapeFn[] = [];
  for (const m of svg.matchAll(/<(circle|ellipse|rect|line|polygon|polyline|path)\b[^>]*>/gi)) {
    const tag = m[1].toLowerCase();
    const a = attrsOf(m[0]);
    const hasFill = (a.fill ?? "white").toLowerCase() !== "none";
    const strokeW = Number(a["stroke-width"] ?? 0);
    const hasStroke = (a.stroke ?? "none").toLowerCase() !== "none" && strokeW > 0;
    const halfS = strokeW * 0.5;
    if (tag === "circle") {
      const cx = Number(a.cx ?? 0);
      const cy = Number(a.cy ?? 0);
      const r = Number(a.r ?? 0);
      shapes.push((x, y) => {
        const d = Math.hypot(x - cx, y - cy);
        return (hasFill && d <= r) || (hasStroke && Math.abs(d - r) <= halfS);
      });
    } else if (tag === "ellipse") {
      const cx = Number(a.cx ?? 0);
      const cy = Number(a.cy ?? 0);
      const rx = Math.max(1e-6, Number(a.rx ?? 0));
      const ry = Math.max(1e-6, Number(a.ry ?? 0));
      shapes.push((x, y) => {
        const e = Math.hypot((x - cx) / rx, (y - cy) / ry);
        const approxD = Math.abs(e - 1) * Math.min(rx, ry);
        return (hasFill && e <= 1) || (hasStroke && approxD <= halfS);
      });
    } else if (tag === "rect") {
      const rx0 = Number(a.x ?? 0);
      const ry0 = Number(a.y ?? 0);
      const rw = Number(a.width ?? 0);
      const rh = Number(a.height ?? 0);
      shapes.push((x, y) => {
        const inside = x >= rx0 && x <= rx0 + rw && y >= ry0 && y <= ry0 + rh;
        if (hasFill && inside) return true;
        if (hasStroke) {
          const dx = Math.max(rx0 - x, 0, x - (rx0 + rw));
          const dy = Math.max(ry0 - y, 0, y - (ry0 + rh));
          const outsideD = Math.hypot(dx, dy);
          const insideD = Math.min(x - rx0, rx0 + rw - x, y - ry0, ry0 + rh - y);
          return (inside ? insideD : outsideD) <= halfS;
        }
        return false;
      });
    } else if (tag === "line") {
      const p0 = { x: Number(a.x1 ?? 0), y: Number(a.y1 ?? 0) };
      const p1 = { x: Number(a.x2 ?? 0), y: Number(a.y2 ?? 0) };
      const swLine = Math.max(1, strokeW || 2) * 0.5;
      shapes.push((x, y) => distToSegment(x, y, p0, p1) <= swLine);
    } else if (tag === "polygon" || tag === "polyline") {
      const pts = parsePoints(a.points ?? "");
      if (pts.length >= 2) {
        const closed = tag === "polygon";
        shapes.push((x, y) => {
          if (closed && hasFill && pointInPoly(x, y, pts)) return true;
          if (hasStroke || !closed) return distToPolyline(x, y, pts, closed) <= Math.max(0.5, halfS || 1);
          return false;
        });
      }
    } else if (tag === "path" && a.d) {
      const subs = parsePathSubpaths(a.d);
      for (const sp of subs) {
        shapes.push((x, y) => {
          if (sp.closed && hasFill && pointInPoly(x, y, sp.pts)) return true;
          if (hasStroke || !sp.closed) return distToPolyline(x, y, sp.pts, sp.closed) <= Math.max(0.5, halfS || 1);
          return false;
        });
      }
    }
  }
  if (!shapes.length) throw new Error(`no supported vector shapes found in ${o.svgPath}`);

  // Supersampled binary rasterization.
  const mask = new Uint8Array(sw * sh);
  for (let y = 0; y < sh; y++) {
    const sy = vy + ((y + 0.5) / sh) * vh;
    for (let x = 0; x < sw; x++) {
      const sx = vx + ((x + 0.5) / sw) * vw;
      for (const fn of shapes) {
        if (fn(sx, sy)) {
          mask[y * sw + x] = 1;
          break;
        }
      }
    }
  }

  // Exact Euclidean distance transform for both inside and outside.
  const distOut = edt2d(mask, sw, sh, 1);
  const distIn = edt2d(mask, sw, sh, 0);
  const spSuper = spread * superScale;
  const rgba = new Uint8Array(size * size * 4);
  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      let sum = 0;
      for (let dy = 0; dy < superScale; dy++) {
        for (let dx = 0; dx < superScale; dx++) {
          const i = (y * superScale + dy) * sw + (x * superScale + dx);
          // Positive inside, negative outside -> centered at 0.5.
          const sd = mask[i] ? distIn[i] - 0.5 : -(distOut[i] - 0.5);
          sum += Math.max(0, Math.min(1, 0.5 + sd / (2 * spSuper)));
        }
      }
      const v = Math.round((sum / (superScale * superScale)) * 255);
      const idx = (y * size + x) * 4;
      rgba[idx] = v;
      rgba[idx + 1] = v;
      rgba[idx + 2] = v;
      rgba[idx + 3] = 255;
    }
  }
  mkdirSync(dirname(resolve(o.out)), { recursive: true });
  writeFileSync(o.out, encodePng({ width: size, height: size, data: rgba }));
  return { ok: true, out: resolve(o.out), size, spread, shapes: shapes.length };
}

// --- 3. Nano Banana 3 Multi-Layer Decomposition -> .vfx Scaffolder ---

export interface DecomposeLayerInput {
  id: string;
  role: "ground" | "core" | "ring" | "smoke" | "sparks" | "overlay";
  textureRef: string;
}

export function inferDecomposeRole(fileName: string): DecomposeLayerInput["role"] {
  const low = fileName.toLowerCase();
  if (/ground|crater|scorch|decal|floor|rune|sigil/.test(low)) return "ground";
  if (/ring|shockwave|wave|aura|halo/.test(low)) return "ring";
  if (/smoke|dust|cloud|mist|steam|ash/.test(low)) return "smoke";
  if (/spark|ember|fleck|debris|shard/.test(low)) return "sparks";
  if (/core|flash|blast|fire|flame|beam|bolt|slash/.test(low)) return "core";
  return "overlay";
}

export function decomposeToVfx(
  id: string,
  layerFiles: string[],
  outFile: string,
  projectRoot?: string,
): { ok: boolean; path: string; layers: string[]; doc: any } {
  if (!/^[a-z][a-z0-9_]{0,63}$/.test(id)) {
    throw new Error(`invalid id '${id}': lowercase letters, digits and underscores, starting with a letter`);
  }
  if (!layerFiles.length) throw new Error("decompose requires at least one RGBA PNG layer");
  const root = projectRoot ? resolve(projectRoot) : dirname(resolve(outFile));
  const usedIds = new Set<string>();
  const layers: any[] = [];
  let hasPrimary = false;

  for (let i = 0; i < layerFiles.length; i++) {
    const f = layerFiles[i];
    const base = basename(f, extname(f)).toLowerCase().replace(/[^a-z0-9_]+/g, "_").replace(/^[^a-z]+/, "layer_");
    let lid = base || `layer_${i + 1}`;
    while (usedIds.has(lid)) lid = `${lid}_${i + 1}`;
    usedIds.add(lid);

    const role = inferDecomposeRole(base);
    const texRef = f.startsWith("lib:") || f.startsWith("res://")
      ? f
      : `res://${relative(root, resolve(f)).replace(/\\/g, "/")}`;

    if (role === "ground") {
      layers.push({
        id: lid,
        type: "decal",
        role: "secondary",
        texture: texRef,
        size: [3.2, 1.0, 3.2],
        color: "#ffffff",
        emission: 0.4,
        animate: { alpha: { keys: [[0.0, 0.9], [1.4, 0.0]], ease: "out_quad" } },
      });
    } else if (role === "ring") {
      layers.push({
        id: lid,
        type: "mesh",
        role: hasPrimary ? "secondary" : "primary",
        mesh: "lib:plane",
        transform: { position: [0, 0.06, 0] },
        size: 1.0,
        material: { shader: "unlit_additive", texture: texRef, color: "$tint", intensity: 2.0 },
        animate: {
          scale: { keys: [[0.0, 0.4], [0.45, 3.4]], ease: "out_cubic" },
          alpha: { keys: [[0.0, 0.95], [0.45, 0.0]], ease: "out_quad" },
        },
      });
      hasPrimary = true;
    } else if (role === "smoke") {
      layers.push({
        id: lid,
        type: "particles",
        role: "secondary",
        emit: { burst: 12, shape: { type: "sphere", radius: 0.4 } },
        lifetime: { min: 0.7, max: 1.3 },
        size: { base: { min: 0.8, max: 1.4 }, over_life: [[0.0, 0.6], [0.4, 1.3], [1.0, 1.8]] },
        motion: { speed: { min: 0.8, max: 2.0 }, drag: 2.2, gravity: [0, 0.8, 0] },
        color: { base: "#d0ccc8", over_life: [[0.0, "#ffffff", 0.0], [0.2, "#d8d4d0", 0.65], [1.0, "#6a6664", 0.0]] },
        material: { shader: "unlit_alpha", texture: texRef, soft: 0.35, erode: 0.2 },
      });
    } else if (role === "sparks") {
      layers.push({
        id: lid,
        type: "particles",
        role: "secondary",
        emit: { burst: 20, shape: { type: "sphere", radius: 0.2 } },
        lifetime: { min: 0.3, max: 0.7 },
        size: { base: { min: 0.08, max: 0.16 }, over_life: [[0.0, 1.0], [1.0, 0.0]] },
        motion: { speed: { min: 3.0, max: 6.5 }, drag: 2.5, gravity: [0, -7.0, 0] },
        color: { base: "$tint", intensity: 2.4, over_life: [[0.0, "#ffffff", 1.0], [0.6, "$tint", 0.8], [1.0, "#802008", 0.0]] },
        material: { shader: "unlit_additive", texture: texRef },
      });
    } else {
      layers.push({
        id: lid,
        type: "mesh",
        role: hasPrimary ? "secondary" : "primary",
        mesh: "lib:quad",
        billboard: "camera",
        transform: { position: [0, 0.7, 0] },
        size: 1.6,
        material: { shader: "unlit_additive", texture: texRef, color: "$tint", intensity: 2.2, soft: 0.25 },
        animate: {
          scale: { keys: [[0.0, 0.35], [0.12, 1.4], [0.55, 1.8]], ease: "out_cubic" },
          alpha: { keys: [[0.0, 1.0], [0.18, 0.9], [0.6, 0.0]], ease: "out_quad" },
        },
      });
      hasPrimary = true;
    }
  }

  const doc = {
    format: 0,
    id,
    description: `Scaffolded from ${layerFiles.length} decomposed RGBA layers.`,
    duration: 1.6,
    bounds_radius: 2.5,
    importance: "damage",
    params: {
      tint: { type: "color", default: "#ff9a3c", description: "Primary accent tint." },
    },
    layers,
  };
  mkdirSync(dirname(resolve(outFile)), { recursive: true });
  writeFileSync(outFile, `${JSON.stringify(doc, null, 2)}\n`);
  return { ok: true, path: resolve(outFile), layers: layers.map((l) => l.id), doc };
}
