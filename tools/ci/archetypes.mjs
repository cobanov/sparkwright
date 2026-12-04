#!/usr/bin/env node
// Renders every archetype on every stage preset (4 cameras x 4 backgrounds) in one
// Godot process and checks that each render is clean:
//   - the job produced no warnings or errors,
//   - the effect is visible (coverage above a floor at its peak),
//   - it is not blown out (the share of the frame it pushes to white stays small),
//   - it stays in frame (the extent of changed pixels stays inside the framing).
// With --previews the three_quarter/dark frame at peak brightness is written to
// addons/sparkwright/library/archetypes/previews/<id>.png.
// Usage: node tools/ci/archetypes.mjs [--out DIR] [--only a,b] [--previews] [--presets all|default]
import { spawnSync } from "node:child_process";
import { copyFileSync, existsSync, mkdirSync, readdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { parseArgs } from "node:util";

const { values: o } = parseArgs({
  options: {
    out: { type: "string", default: "out/archetypes" },
    only: { type: "string" },
    previews: { type: "boolean" },
    presets: { type: "string", default: "all" },
    renderer: { type: "string" },
    "expect-driver": { type: "string" },
  },
});
const repo = resolve(import.meta.dirname, "../..");
const archDir = join(repo, "addons/sparkwright/library/archetypes");
const out = resolve(o.out);
mkdirSync(out, { recursive: true });
const CAMERAS = ["three_quarter", "top_down", "side", "gameplay_far"];
const BACKGROUNDS = ["dark", "mid", "bright", "checker_ground"];
// Metrics are measured on a 128 px wide copy of each frame: 0.0005 coverage is about
// 8 changed pixels, the least that still reads as "something is there".
const LIMITS = { min_coverage: 0.0005, max_clipped: 0.04 };

let ids = readdirSync(archDir).filter((f) => f.endsWith(".vfx")).map((f) => f.slice(0, -4)).sort();
if (o.only) ids = ids.filter((id) => o.only.split(",").includes(id));
const presets = o.presets === "default"
  ? [["three_quarter", "dark"]]
  : CAMERAS.flatMap((c) => BACKGROUNDS.map((b) => [c, b]));

// Effects that only read while moving (trails) are rendered flying across the stage.
const MOTION = {
  comet: { position: [-1.6, 0.6, 0.4], move_to: [1.6, 0.9, -0.4] },
};

const jobs = [];
for (const id of ids) {
  for (const [camera, background] of presets) {
    const preview = o.previews && camera === "three_quarter" && background === "dark";
    jobs.push({
      effect: join(archDir, `${id}.vfx`),
      out: join(out, id, `${camera}-${background}`),
      camera, background,
      size: preview ? "256x256" : "160x160",
      frames: preview,
      label: `${id}  ${camera} ${background}`,
      ...(MOTION[id] ?? {}),
      _id: id,
    });
  }
}
// Old results must not count as this run's.
for (const j of jobs) rmSync(join(j.out, "result.json"), { force: true });
const jobFile = join(out, "jobs.json");
writeFileSync(jobFile, JSON.stringify(jobs.map(({ _id, ...j }) => j), null, 2));
const godot = process.env.SPARKWRIGHT_GODOT || "godot";
const args = ["--path", join(repo, "render"), "--fixed-fps", "60", "--resolution", "320x180"];
if (o.renderer) args.push("--rendering-method", o.renderer);
args.push("res://addons/sparkwright/render/render_main.tscn", "--", "--job", jobFile);
if (o["expect-driver"]) args.push("--expect-driver", o["expect-driver"]);
const t0 = Date.now();
// Godot occasionally hangs while exiting after its work is done (seen with Metal on
// macOS), so the run has a deadline; a run stopped by it is fine if every job wrote
// its result.
const r = spawnSync(godot, args, { encoding: "utf8", maxBuffer: 64 << 20, timeout: (60 + 5 * jobs.length) * 1000 });
const allResults = jobs.every((j) => existsSync(join(j.out, "result.json")));
if (r.status !== 0 && !(r.signal && allResults)) {
  console.error(r.stdout.slice(-4000), r.stderr.slice(-4000));
  console.error(`render failed with exit ${r.status}`);
  process.exit(1);
}

const failures = [];
const rows = [];
for (const job of jobs) {
  const resPath = join(job.out, "result.json");
  const tag = `${job._id} ${job.camera}/${job.background}`;
  if (!existsSync(resPath)) { failures.push(`${tag}: no result`); continue; }
  const res = JSON.parse(readFileSync(resPath, "utf8"));
  const m = res.metrics ?? [];
  const peak = m.reduce((a, b) => (b.mean_luminance > (a?.mean_luminance ?? -1) ? b : a), undefined);
  const coverage = Math.max(0, ...m.map((x) => x.coverage));
  const frame = 2 * res.radius * 1.6; // generous: the stage frames ~2 radii
  const extent = Math.max(0, ...m.map((x) => Math.max(...(x.extent_m ?? [0, 0]))));
  const problems = [];
  if ((res.warnings ?? []).length) problems.push(`warnings: ${res.warnings.map((w) => w.message ?? w).join("; ")}`);
  if (coverage < LIMITS.min_coverage) problems.push(`not visible (peak coverage ${coverage})`);
  const clipped = Math.max(0, ...m.map((x) => x.clipped ?? 0));
  if (clipped > LIMITS.max_clipped) problems.push(`blown out (${(clipped * 100).toFixed(1)}% of the frame pushed to white)`);
  if (extent > frame) problems.push(`out of frame (extent ${extent} m > ${frame.toFixed(2)} m)`);
  rows.push({ id: job._id, camera: job.camera, background: job.background, coverage, clipped, peak_mean_luminance: peak?.mean_luminance, extent, ok: problems.length === 0 });
  for (const p of problems) failures.push(`${tag}: ${p}`);
  if (job.frames && res.frames?.length) {
    // Peak-coverage frame: the moment the effect fills the most screen.
    const best = m.reduce((a, b, i) => (b.coverage > m[a].coverage ? i : a), 0);
    const k = Math.min(best, res.frames.length - 1);
    const dst = join(archDir, "previews", `${job._id}.png`);
    mkdirSync(join(archDir, "previews"), { recursive: true });
    copyFileSync(res.frames[k], dst);
  }
}
writeFileSync(join(out, "report.json"), JSON.stringify({ limits: LIMITS, rows, failures }, null, 2));
console.log(`${jobs.length} renders of ${ids.length} archetypes in ${((Date.now() - t0) / 1000).toFixed(1)} s`);
if (failures.length) {
  console.error(failures.join("\n"));
  process.exit(1);
}
console.log("all archetypes render cleanly on every preset");
