#!/usr/bin/env node
// Scores one effect against one brief's target: metric conformance only.
// The visual half of the score comes from the rubric review (rubric.md).
// Usage: node evals/score.mjs <effect.vfx> <brief.json> [--project DIR] [--out DIR]
// Prints JSON: { id, checks: [{name, ok, detail}], metric_score, metric_pass }.
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { parseArgs } from "node:util";
import { lint, render, stats } from "../tools/cli/src/index.ts";

const { values: o, positionals } = parseArgs({ allowPositionals: true, options: { project: { type: "string" }, out: { type: "string" } } });
const [file, briefFile] = positionals;
if (!file || !briefFile) {
  console.error("usage: node evals/score.mjs <effect.vfx> <brief.json> [--project DIR] [--out DIR]");
  process.exit(2);
}
const brief = JSON.parse(readFileSync(briefFile, "utf8"));
const t = brief.target;
const doc = JSON.parse(readFileSync(file, "utf8"));
const checks = [];
const check = (name, ok, detail) => checks.push({ name, ok: !!ok, detail });
const within = (v, [lo, hi]) => v >= lo && v <= hi;

const l = await lint(file, { project: o.project });
const errors = l.diagnostics.filter((d) => d.severity === "error");
const warnings = l.diagnostics.filter((d) => d.severity === "warning");
check("lint has no errors", errors.length === 0, errors.map((d) => d.message));
if (errors.length) {
  console.log(JSON.stringify({ id: brief.id, checks, metric_score: 0, metric_pass: false }, null, 2));
  process.exit(0);
}
check("lint has no warnings", warnings.length === 0, warnings.map((d) => d.message));
check("looping matches the brief", !!doc.loop === !!t.looping, `loop=${!!doc.loop}`);

const s = (await stats(file, { project: o.project })).stats;
check(`draw calls <= ${t.max_draw_calls}`, s.draw_calls <= t.max_draw_calls, s.draw_calls);
check(`peak particles <= ${t.max_peak_particles}`, s.peak_particles <= t.max_peak_particles, s.peak_particles);
check(`emitters <= ${t.max_emitters}`, s.emitters <= t.max_emitters, s.emitters);

let main;
for (const bg of t.visible_on) {
  const r = await render(file, { project: o.project, background: bg, out: o.out ? join(o.out, bg) : undefined });
  if (!r.ok) {
    check(`renders on ${bg}`, false, r.error ?? r.diagnostics);
    continue;
  }
  main ??= r;
  check(`visible on ${bg}`, r.summary.peak_coverage >= 0.002, `peak_coverage=${r.summary.peak_coverage}`);
}
if (main) {
  const sm = main.summary;
  if (t.peak_time) check(`peak brightness at ${t.peak_time[0]}-${t.peak_time[1]} s`, within(sm.peak_brightness_time, t.peak_time), sm.peak_brightness_time);
  if (t.end_time) check(`ends at ${t.end_time[0]}-${t.end_time[1]} s`, within(sm.last_visible_time, t.end_time), sm.last_visible_time);
  const ext = Math.max(...sm.max_extent_m);
  check(`size ${t.extent_m[0]}-${t.extent_m[1]} m`, within(ext, t.extent_m), ext);
}
const passed = checks.filter((c) => c.ok).length;
const metric_score = Number((passed / checks.length).toFixed(3));
console.log(JSON.stringify({ id: brief.id, effect: file, checks, metric_score, metric_pass: metric_score >= 0.8, sheet: main?.sheet }, null, 2));
