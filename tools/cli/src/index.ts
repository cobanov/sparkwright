// Library API of the Sparkwright CLI. The MCP server calls these functions; the
// command line in cli.ts is a thin layer over them. Everything returns plain data.
import { copyFileSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { basename, dirname, isAbsolute, join, relative, resolve } from "node:path";
import { tmpdir } from "node:os";
import { createHash } from "node:crypto";
import { catalog, nearest, type Kind } from "./catalog.ts";
import {
  applyOps, formatEffect, historyFile, loadEffect, PatchError, revOf, saveHistory, writeEffect, type PatchOp,
} from "./effect.ts";
import { bridge, daemonRequest, renderOnce, startDaemon, stopDaemon, DAEMON_PORT } from "./godot.ts";
import { findProject, readJson } from "./paths.ts";
import { getSchema, parseEffect, validateDocument, type Diagnostic } from "./schema.ts";
import { packChannels, svgToSdf, decomposeToVfx, decodePng, encodePng, type PackOptions, type SdfOptions } from "./textures.ts";

export { catalog, nearest, type Kind } from "./catalog.ts";
export { applyOps, formatEffect, loadEffect, revOf, type PatchOp } from "./effect.ts";
export { validateDocument, parseEffect, getSchema, type Diagnostic } from "./schema.ts";
export { startDaemon, stopDaemon, daemonRequest, DAEMON_PORT } from "./godot.ts";
export { findProject } from "./paths.ts";
export { packChannels, svgToSdf, decomposeToVfx, decodePng, encodePng, type PackOptions, type SdfOptions } from "./textures.ts";

export interface Options {
  project?: string;
}

/** Schema-only validation (no Godot needed). */
export function validate(file: string): { ok: boolean; diagnostics: Diagnostic[] } {
  const p = parseEffect(readFileSync(file, "utf8"), file);
  const diagnostics = p.diagnostics.length ? p.diagnostics : validateDocument(p.doc);
  return { ok: !diagnostics.some((d) => d.severity === "error"), diagnostics };
}

/** Schema plus semantic lint, using the addon's compiler through Godot. */
export async function lint(file: string, o: Options = {}): Promise<{ ok: boolean; diagnostics: Diagnostic[] }> {
  const v = validate(file);
  if (!v.ok) return v;
  const r = await bridge(findProject(o.project, file), "compile", file);
  return { ok: !r.diagnostics.some((d: Diagnostic) => d.severity === "error"), diagnostics: r.diagnostics };
}

export async function stats(file: string, o: Options & { series?: boolean } = {}): Promise<any> {
  const v = validate(file);
  if (!v.ok) return { ok: false, diagnostics: v.diagnostics };
  const r = await bridge(findProject(o.project, file), "stats", file);
  if (!r.stats) return { ok: false, diagnostics: r.diagnostics };
  if (!o.series) delete r.stats.series;
  return { ok: true, stats: r.stats };
}

/** Rewrites a file in the current format version (writes only with write: true). */
export async function migrate(file: string, o: Options & { write?: boolean } = {}): Promise<any> {
  const r = await bridge(findProject(o.project, file), "migrate", file);
  if (!r.document) return { ok: false, diagnostics: r.diagnostics, from: r.from, to: r.to };
  const text = formatEffect(r.document);
  if (o.write && text !== readFileSync(file, "utf8")) writeEffect(file, text);
  return { ok: true, from: r.from, to: r.to, changed: r.from !== r.to, document: r.document };
}

/** Reads an effect, optionally only some layers. */
export function get(file: string, layers?: string[]): any {
  const e = loadEffect(file);
  const doc = structuredClone(e.doc);
  if (layers?.length) {
    const missing = layers.filter((id) => !doc.layers.some((l: any) => l.id === id));
    if (missing.length) {
      const ids = doc.layers.map((l: any) => l.id);
      return { ok: false, error: `unknown layers ${missing.join(", ")}; layers are ${ids.join(", ")}` };
    }
    doc.layers = doc.layers.filter((l: any) => layers.includes(l.id));
  }
  return { ok: true, rev: e.rev, effect: doc };
}

/**
 * Applies up to eight ops atomically. Rejected (nothing written) when base_rev is stale,
 * an op is invalid, or the result has schema or lint errors.
 */
export async function patch(
  file: string,
  baseRev: string,
  ops: PatchOp[],
  o: Options & { lint?: boolean } = {},
): Promise<any> {
  const cur = loadEffect(file);
  if (baseRev !== cur.rev) {
    return { ok: false, error: `stale base_rev ${baseRev}: the file is now at ${cur.rev}; get it again and redo the change`, rev: cur.rev };
  }
  let next: any;
  try {
    next = applyOps(cur.doc, ops);
  } catch (e: any) {
    if (e instanceof PatchError) return { ok: false, error: e.message, pointer: e.pointer, rev: cur.rev };
    throw e;
  }
  const text = formatEffect(next);
  let diagnostics = validateDocument(next);
  if (!diagnostics.some((d) => d.severity === "error") && o.lint !== false) {
    // Lint the candidate from a temporary file so a rejected patch writes nothing.
    // Same file name in a private temp dir, so the id/file-name lint still applies.
    const tmpDir = mkdtempSync(join(tmpdir(), "sparkwright-patch-"));
    const tmp = join(tmpDir, basename(file));
    writeFileSync(tmp, text);
    try {
      const r = await bridge(findProject(o.project, file), "compile", tmp);
      diagnostics = r.diagnostics.map((d: Diagnostic) => ({ ...d, message: d.message.replaceAll(tmp, file) }));
    } finally {
      rmSync(tmpDir, { recursive: true, force: true });
    }
  }
  if (diagnostics.some((d) => d.severity === "error")) {
    return { ok: false, error: "patch rejected: the result is invalid; nothing was written", diagnostics, rev: cur.rev };
  }
  saveHistory(file, cur.doc.id, cur.text);
  writeEffect(file, text);
  saveHistory(file, next.id, text);
  return { ok: true, base_rev: cur.rev, rev: revOf(text), diagnostics };
}

export interface RenderOptions extends Options {
  out?: string;
  camera?: string;
  background?: string;
  pass?: string;
  size?: string;
  duration?: number;
  frames?: boolean;
  params?: Record<string, unknown>;
  solo?: string;
  mute?: string[];
  position?: string;
  move_to?: string;
  yaw?: number;
  compare_rev?: string;
  daemon?: boolean;
}

/** Renders a contact sheet, frames and metrics. Uses the daemon when one is running. */
export async function render(file: string, o: RenderOptions = {}): Promise<any> {
  if (o.compare_rev && !/^[0-9a-f]{12}$/.test(o.compare_rev)) {
    return { ok: false, error: `invalid compare_rev '${o.compare_rev}': expected a 12-character hex revision` };
  }
  if (o.pass && !["rgb", "grayscale", "overdraw", "alpha", "diff"].includes(o.pass)) {
    return { ok: false, error: `unknown pass '${o.pass}'; use one of rgb, grayscale, overdraw, alpha, diff` };
  }
  const v = validate(file);
  if (!v.ok) return { ok: false, diagnostics: v.diagnostics };
  const project = findProject(o.project, file);
  const doc = loadEffect(file).doc;
  const id = doc.id;
  const opts: Record<string, unknown> = {
    camera: o.camera, background: o.background, pass: o.pass, size: o.size,
    duration: o.duration, frames: o.frames || undefined, params: o.params, solo: o.solo,
    mute: o.mute?.join(","), position: o.position, move_to: o.move_to, yaw: o.yaw,
  };
  for (const k of Object.keys(opts)) if (opts[k] === undefined) delete opts[k];
  // One folder per revision and option set, so renders with other options never
  // overwrite each other: <rev> for defaults, <rev>-<hash of options> otherwise.
  const rev = revOf(readFileSync(file, "utf8"));
  const tag = Object.keys(opts).length ? `${rev}-${createHash("sha1").update(JSON.stringify(opts)).digest("hex").slice(0, 8)}` : rev;
  const out = resolve(o.out ?? join(tmpdir(), "sparkwright", id, tag));
  mkdirSync(out, { recursive: true });
  const job: Record<string, unknown> = { effect: resolve(file), out, frames: false, ...opts };
  const t0 = Date.now();
  let result: any;
  let via = "daemon";
  if (o.daemon !== false) result = await daemonRequest({ id: 1, job }).catch(() => undefined);
  if (result === undefined) {
    via = "process";
    result = await renderOnce(project, job);
  }
  if (result.error) return { ok: false, error: result.error };
  const res: any = { ok: true, via, ms: Date.now() - t0, sheet: result.sheet, out, frames: result.frames,
    stats: result.stats, warnings: result.warnings, summary: summarize(result) };
  // Honest areas: the drawn width should match the declared gameplay area. The
  // extent is measured across the screen at the effect's depth, so this is a check
  // for gross mismatches, not a precise measurement.
  if (doc.area && res.summary.max_extent_m) {
    const a = doc.area;
    const width = a.shape === "rect" ? a.size?.[0] : 2 * (a.radius ?? 0);
    if (width > 0) {
      const fill = Number((res.summary.max_extent_m[0] / width).toFixed(2));
      res.summary.area_fill = fill;
      if (fill < 0.8) res.warnings = [...(res.warnings ?? []), `the effect spans ${fill}x the width of its gameplay area; it under-reports the area`];
      else if (fill > 1.35) res.warnings = [...(res.warnings ?? []), `the effect spans ${fill}x the width of its gameplay area; it looks bigger than it is`];
    }
  }
  if (o.compare_rev) {
    const old = historyFile(file, id, o.compare_rev);
    if (!old) return { ok: false, error: `revision ${o.compare_rev} is not in the history of ${id}` };
    const before = await render(old, { ...o, compare_rev: undefined, out: join(out, "before") });
    if (!before.ok) return before;
    res.before_sheet = before.sheet;
    res.before_summary = before.summary;
    const stacked = await bridge(project, "stack", join(out, "compare.png"), [before.sheet, res.sheet]).catch(() => undefined);
    if (stacked?.path) res.compare_sheet = stacked.path;
  }
  return res;
}

/** Metrics summary an agent can read without the images. */
export function summarize(r: any): any {
  const m: any[] = r.metrics ?? [];
  if (!m.length) return {};
  let peak = m[0];
  for (const x of m) if (x.mean_luminance > peak.mean_luminance) peak = x;
  let widest = m[0];
  for (const x of m) if (x.coverage > widest.coverage) widest = x;
  const visible = m.filter((x) => x.coverage > 0.0005);
  const last = visible.length ? visible[visible.length - 1].t : 0;
  const maxExtent = m.reduce((a, x) => [Math.max(a[0], x.extent_m?.[0] ?? 0), Math.max(a[1], x.extent_m?.[1] ?? 0)], [0, 0]);
  // Timing shape from the energy curve (mean luminance change against the empty
  // stage): a strong hit peaks early and halves fast, then dissipates quietly.
  const energy = (x: any) => x.energy ?? 0;
  let top = m[0];
  for (const x of m) if (energy(x) > energy(top)) top = x;
  const first = visible.length ? visible[0].t : 0;
  const after = m.filter((x) => x.t > top.t);
  const half = after.find((x) => energy(x) < energy(top) * 0.5);
  return {
    peak_brightness_time: Number(peak.t.toFixed(3)),
    peak_mean_luminance: peak.mean_luminance,
    peak_coverage: widest.coverage,
    peak_coverage_time: Number(widest.t.toFixed(3)),
    peak_clipped: Math.max(0, ...m.map((x) => x.clipped ?? 0)),
    last_visible_time: Number(last.toFixed(3)),
    peak_energy_time: Number(top.t.toFixed(3)),
    attack_s: Number(Math.max(0, top.t - first).toFixed(3)),
    half_life_s: half ? Number((half.t - top.t).toFixed(3)) : null,
    linger_s: Number(Math.max(0, last - top.t).toFixed(3)),
    max_extent_m: maxExtent,
    frames: m.length,
  };
}

/** Creates a new effect from an archetype. */
export function create(id: string, archetype: string, dest: string, params: Record<string, unknown> = {}, o: Options = {}): any {
  if (!/^[a-z][a-z0-9_]{0,63}$/.test(id)) return { ok: false, error: `invalid id '${id}': lowercase letters, digits and underscores, starting with a letter` };
  let project: string | undefined;
  try {
    project = findProject(o.project, dest);
  } catch {}
  const archs = catalog("archetype", undefined, project);
  const a = archs.find((x) => x.id === archetype);
  if (!a) return { ok: false, error: `unknown archetype '${archetype}'; nearest: ${nearest(archetype, archs.map((x) => x.id)).join(", ")}` };
  const path = dest.endsWith(".vfx") ? dest : join(dest, `${id}.vfx`);
  if (existsSync(path)) return { ok: false, error: `${path} already exists` };
  const doc = readJson(a.ref);
  doc.id = id;
  // The archetype's description no longer fits once the effect is edited.
  doc.description = `Made from the ${archetype} archetype. Describe what this effect is for (patch /description).`;
  for (const [k, v] of Object.entries(params)) {
    if (!doc.params?.[k]) return { ok: false, error: `archetype '${archetype}' has no parameter '${k}'; it has ${Object.keys(doc.params ?? {}).join(", ") || "none"}` };
    doc.params[k].default = v;
  }
  const errs = validateDocument(doc).filter((d) => d.severity === "error");
  if (errs.length) return { ok: false, error: "parameters produce an invalid effect", diagnostics: errs };
  mkdirSync(dirname(path), { recursive: true });
  const text = formatEffect(doc);
  writeEffect(path, text);
  saveHistory(path, id, text);
  return { ok: true, path, rev: revOf(text), effect: doc };
}

/** Copies an effect into a Godot project (dry_run lists what would happen). */
export function exportEffect(file: string, projectPath: string, o: { dry_run?: boolean; dir?: string } = {}): any {
  const v = validate(file);
  if (!v.ok) return { ok: false, diagnostics: v.diagnostics };
  const proj = resolve(projectPath);
  if (!existsSync(join(proj, "project.godot"))) return { ok: false, error: `${proj} has no project.godot` };
  const actions: string[] = [];
  const warnings: string[] = [];
  if (!existsSync(join(proj, "addons/sparkwright/plugin.cfg"))) {
    warnings.push("the project has no addons/sparkwright; install the addon and enable it in Project Settings > Plugins");
  }
  const destDir = join(proj, o.dir ?? "fx");
  const dest = join(destDir, basename(file));
  const relDest = relative(proj, dest);
  if (relDest === "" || relDest.startsWith("..") || isAbsolute(relDest)) {
    return { ok: false, error: "destination escapes the project" };
  }
  actions.push(existsSync(dest) ? `overwrite ${relative(proj, dest)}` : `create ${relative(proj, dest)}`);
  const doc = loadEffect(file).doc;
  for (const ref of JSON.stringify(doc).match(/"res:\/\/[^"]+"/g) ?? []) {
    const p = join(proj, ref.slice(7, -1));
    if (!existsSync(p)) warnings.push(`referenced asset ${ref.slice(1, -1)} does not exist in the project`);
  }
  if (!o.dry_run) {
    mkdirSync(destDir, { recursive: true });
    copyFileSync(file, dest);
  }
  return { ok: true, dry_run: !!o.dry_run, path: dest, actions, warnings };
}

/** The schema of one layer type (or the effect's top level), with $refs it needs. */
export function schemaFor(layerType: string): any {
  const s = getSchema();
  const key = layerType === "effect" ? null : `layer_${layerType}`;
  const root = key ? s.$defs[key] : { ...s, $defs: undefined };
  if (!root) {
    const types = Object.keys(s.$defs).filter((k) => k.startsWith("layer_") && k !== "layer_vendor").map((k) => k.slice(6));
    return { ok: false, error: `unknown layer type '${layerType}'; use one of ${types.join(", ")} or 'effect'` };
  }
  const defs: Record<string, unknown> = {};
  const walk = (node: any) => {
    if (!node || typeof node !== "object") return;
    for (const [k, v] of Object.entries(node)) {
      if (k === "$ref" && typeof v === "string") {
        const name = v.replace("#/$defs/", "");
        if (!defs[name] && name !== key) {
          defs[name] = s.$defs[name];
          walk(s.$defs[name]);
        }
      } else walk(v);
    }
  };
  walk(root);
  return { ok: true, schema: root, $defs: defs };
}
