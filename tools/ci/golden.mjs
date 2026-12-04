#!/usr/bin/env node
// Golden-image test: render the reference effects and compare their contact sheets
// with tests/golden/<renderer dir>/. Usage:
//   node tools/ci/golden.mjs --renderer forward_plus|mobile --out DIR [--update] [--godot-args "..."]
// With --update the rendered sheets are copied into DIR/goldens for review and commit.
import { spawnSync } from "node:child_process";
import { cpSync, existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { parseArgs } from "node:util";

const { values: o } = parseArgs({
  options: {
    renderer: { type: "string", default: "forward_plus" },
    out: { type: "string", default: "out/golden" },
    update: { type: "boolean" },
    "golden-dir": { type: "string" },
    "expect-driver": { type: "string" },
  },
});
const repo = resolve(import.meta.dirname, "../..");
const cfg = JSON.parse(readFileSync(join(repo, "tests/golden/golden.json"), "utf8"));
const goldenDir = resolve(o["golden-dir"] ?? join(repo, "tests/golden/lavapipe", o.renderer));
const out = resolve(o.out, o.renderer);
mkdirSync(out, { recursive: true });
const godot = process.env.SPARKWRIGHT_GODOT || "godot";
const project = join(repo, "render");

const jobs = cfg.effects.map((id) => ({
  effect: join(repo, "examples/fx", `${id}.vfx`),
  out: join(out, id),
  size: cfg.size,
  frames: false,
  label: id,
  ...(cfg.camera_overrides[id] ?? {}),
}));
const jobFile = join(out, "jobs.json");
writeFileSync(jobFile, JSON.stringify(jobs, null, 2));
const args = ["--path", project, "--fixed-fps", "60", "--resolution", "320x180", "--rendering-method", o.renderer,
  "res://addons/sparkwright/render/render_main.tscn", "--", "--job", jobFile];
if (o["expect-driver"]) args.push("--expect-driver", o["expect-driver"]);
const r = spawnSync(godot, args, { stdio: "inherit" });
if (r.status !== 0) {
  console.error(`render failed with exit ${r.status}`);
  process.exit(1);
}

let failed = 0;
const report = [];
for (const id of cfg.effects) {
  const sheet = join(out, id, "sheet.png");
  const golden = join(goldenDir, `${id}.png`);
  if (o.update) {
    mkdirSync(join(o.out, "goldens", o.renderer), { recursive: true });
    cpSync(sheet, join(o.out, "goldens", o.renderer, `${id}.png`));
  }
  if (!existsSync(golden)) {
    report.push({ id, status: "missing golden" });
    if (!o.update) failed++;
    continue;
  }
  const c = spawnSync(godot, ["--headless", "--path", project, "-s", "res://addons/sparkwright/tools/bridge.gd", "--",
    "compare", sheet, golden, join(out, id, "diff.png")], { encoding: "utf8" });
  const line = (c.stdout || "").split("\n").find((l) => l.startsWith("SPARKWRIGHT_JSON "));
  const m = line ? JSON.parse(line.slice(17)) : { error: c.stderr };
  const lim = cfg.thresholds[o.renderer] ?? cfg.thresholds.forward_plus;
  const ok = !m.error && m.size_match && m.rmse <= lim.max_rmse && m.changed <= lim.max_changed && (lim.max_tile === undefined || m.max_tile <= lim.max_tile);
  report.push({ id, status: ok ? "ok" : "FAIL", ...m });
  if (!ok) failed++;
}
for (const x of report) console.log(`${x.status.padEnd(15)} ${x.id.padEnd(18)} rmse=${x.rmse ?? "-"} changed=${x.changed ?? "-"} max_tile=${x.max_tile ?? "-"}${x.error ? " " + x.error : ""}`);
writeFileSync(join(out, "report.json"), JSON.stringify(report, null, 2));
if (failed && !o.update) {
  console.error(`${failed} golden comparison(s) failed; diffs are in ${out}/<effect>/diff.png`);
  process.exit(1);
}
