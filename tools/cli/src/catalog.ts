// The asset catalog: library textures and meshes, shader templates, archetypes.
import { existsSync, readdirSync } from "node:fs";
import { dirname, join } from "node:path";
import { manifestPath, readJson } from "./paths.ts";

export type Kind = "texture" | "mesh" | "shader" | "archetype";

export interface Entry {
  id: string;
  kind: Kind;
  description: string;
  tags: string[];
  ref: string;
  preview?: string;
  params?: Record<string, unknown>;
}

export const SHADERS: Entry[] = [
  ["unlit_additive", "Additive unlit sprite or mesh: glows, sparks, flashes, energy.", ["add", "glow"]],
  ["unlit_alpha", "Alpha-blended unlit sprite or mesh: smoke, dust, debris, dark shapes.", ["alpha", "smoke"]],
  ["flipbook", "Plays a sprite sheet (columns x rows) per particle: fire, smoke puffs, animated sprites.", ["animated", "sheet"]],
  ["dissolve", "Noise-driven dissolve with a bright edge; animate.progress 0->1 burns it away.", ["dissolve", "burn", "edge"]],
  ["scroll_distort", "Scrolling texture with noise distortion: beams, auras, flowing energy, water.", ["scroll", "flow", "beam"]],
  ["fresnel", "Bright at grazing angles, clear in the middle: shields, bubbles, rim glows.", ["shield", "rim"]],
  ["sweep", "A bright head travels along UV.x leaving a fading tail; for slash arcs and swipes.", ["slash", "swipe", "arc"]],
  ["distortion", "Screen-space refraction / heat-haze distortion driven by noise and mask alpha.", ["refract", "heat", "shockwave", "warp"]],
  ["lit_alpha", "Scene-lit volumetric smoke, clouds and debris using a tangent-space normal map and backlight wrap.", ["lit", "pbr", "normal", "smoke", "volumetric"]],
  ["flow_map", "Dual-phase optical-flow / STMap UV advection with seamless looping distortion.", ["flow", "stmap", "warp", "fluid", "fire"]],
  ["sdf", "Signed-distance-field crisp runes, sigils and telegraphs with sharp edges and glow outline at any zoom.", ["sdf", "vector", "svg", "rune", "sigil", "telegraph"]],
].map(([id, description, tags]) => ({ id: id as string, kind: "shader" as Kind, description: description as string, tags: tags as string[], ref: id as string }));

export function catalog(kind?: Kind, query?: string, project?: string): Entry[] {
  const mpath = manifestPath(project);
  const manifest = readJson(mpath);
  const libDir = dirname(mpath);
  // Manifest paths are relative to the project root (libDir is addons/sparkwright/library).
  const root = join(libDir, "..", "..", "..");
  const entries: Entry[] = [];
  for (const a of manifest.assets ?? []) {
    if (a.kind !== "texture" && a.kind !== "mesh") continue;
    const rel = a.preview ?? (a.kind === "texture" ? a.path : undefined);
    const preview = rel && existsSync(join(root, rel)) ? join(root, rel) : undefined;
    entries.push({ id: a.id, kind: a.kind, description: a.description ?? "", tags: a.tags ?? [], ref: `lib:${a.id}`, preview });
  }
  entries.push(...SHADERS);
  const archDir = join(libDir, "archetypes");
  if (existsSync(archDir)) {
    for (const f of readdirSync(archDir).filter((f) => f.endsWith(".vfx")).sort()) {
      const doc = readJson(join(archDir, f));
      const prev = join(archDir, "previews", f.replace(/\.vfx$/, ".png"));
      entries.push({
        id: doc.id,
        kind: "archetype",
        description: doc.description ?? "",
        tags: doc.tags ?? [],
        ref: join(archDir, f),
        preview: existsSync(prev) ? prev : undefined,
        params: doc.params ?? {},
      });
    }
  }
  // Any word may match (id, description or tags); entries matching more words come
  // first. A trailing "s" is ignored so "droplets" finds "droplet".
  const q = (query?.toLowerCase().split(/[\s,]+/).filter(Boolean) ?? []).map((w) => (w.length > 3 ? w.replace(/s$/, "") : w));
  const hits = (e: Entry) =>
    q.reduce((sum, w) => {
      if (e.id.includes(w)) return sum + 3;
      if (e.tags.some((t) => t.includes(w))) return sum + 2;
      if (e.description.toLowerCase().includes(w)) return sum + 1;
      return sum;
    }, 0);
  const scored = entries.filter((e) => !kind || e.kind === kind).map((e) => ({ e, n: hits(e) }));
  if (q.length === 0) return scored.map((s) => s.e);
  return scored.filter((s) => s.n > 0).sort((a, b) => b.n - a.n).map((s) => s.e);
}

/** Nearest ids by edit distance, for "did you mean" answers. */
export function nearest(id: string, candidates: string[], n = 3): string[] {
  const d = (a: string, b: string) => {
    const m = Array.from({ length: a.length + 1 }, (_, i) => [i, ...Array(b.length).fill(0)]);
    for (let j = 1; j <= b.length; j++) m[0][j] = j;
    for (let i = 1; i <= a.length; i++)
      for (let j = 1; j <= b.length; j++)
        m[i][j] = Math.min(m[i - 1][j] + 1, m[i][j - 1] + 1, m[i - 1][j - 1] + (a[i - 1] === b[j - 1] ? 0 : 1));
    return m[a.length][b.length];
  };
  return [...candidates].sort((a, b) => d(id, a) - d(id, b)).slice(0, n);
}
