#!/usr/bin/env node
// Scores every effect of a run against its brief and writes scores.json next to it.
// Usage: node evals/run_scores.mjs evals/results/<run> [--project DIR]
import { spawnSync } from "node:child_process";
import { readdirSync, writeFileSync, existsSync, mkdirSync } from "node:fs";
import { join, resolve } from "node:path";

const run = resolve(process.argv[2]);
const pi = process.argv.indexOf("--project");
const project = pi > 0 ? process.argv[pi + 1] : resolve(import.meta.dirname, "workspace");
const briefs = readdirSync(join(import.meta.dirname, "briefs")).filter((f) => f.endsWith(".json")).sort();
const results = [];
for (const b of briefs) {
  const id = b.replace(/^\d+-/, "").replace(/\.json$/, "");
  const effect = join(run, "effects", `${id}.vfx`);
  if (!existsSync(effect)) {
    results.push({ id, missing: true, metric_score: 0, metric_pass: false });
    continue;
  }
  const out = join(run, "renders", id);
  mkdirSync(out, { recursive: true });
  const r = spawnSync(process.execPath, [join(import.meta.dirname, "score.mjs"), effect, join(import.meta.dirname, "briefs", b), "--project", project, "--out", out], { encoding: "utf8" });
  try {
    const s = JSON.parse(r.stdout);
    s.effect = `effects/${id}.vfx`;
    s.sheet = s.sheet ? `renders/${id}/dark/sheet.png` : undefined;
    results.push(s);
    console.log(`${s.metric_pass ? "pass" : "FAIL"}  ${s.metric_score.toFixed(2)}  ${id}  ${s.checks.filter((c) => !c.ok).map((c) => c.name).join("; ")}`);
  } catch {
    results.push({ id, error: r.stderr.slice(-500), metric_score: 0, metric_pass: false });
    console.log(`ERROR ${id}: ${r.stderr.slice(-300)}`);
  }
}
writeFileSync(join(run, "scores.json"), JSON.stringify(results, null, 2) + "\n");
const pass = results.filter((r) => r.metric_pass).length;
console.log(`metric pass ${pass}/${results.length}`);
