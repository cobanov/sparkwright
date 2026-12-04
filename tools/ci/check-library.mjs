#!/usr/bin/env node
// Fails if any file under addons/sparkwright/library/ lacks a CC0 provenance record
// in addons/sparkwright/library/manifest.json, or if a manifest entry points at a missing file (ADR 0013).
import { readFileSync, readdirSync, statSync, existsSync } from "node:fs";
import { join, relative } from "node:path";

const root = new URL("../..", import.meta.url).pathname;
const manifest = JSON.parse(readFileSync(join(root, "addons/sparkwright/library/manifest.json"), "utf8"));
const libDir = join(root, "addons/sparkwright/library");
const ignored = (p) => p.endsWith("manifest.json") || p.endsWith(".import") || p.endsWith(".uid") || p.endsWith(".gdignore") || p.endsWith(".md");

function walk(dir) {
  return readdirSync(dir).flatMap((name) => {
    const p = join(dir, name);
    return statSync(p).isDirectory() ? walk(p) : [p];
  });
}

const errors = [];
const byPath = new Map();
const ids = new Set();
for (const a of manifest.assets) {
  for (const key of ["id", "kind", "provenance", a.kind === "mesh" ? "mesh" : "path"]) {
    if (!a[key]) errors.push(`manifest entry ${a.id ?? "?"}: missing ${key}`);
  }
  if (ids.has(a.id)) errors.push(`${a.id}: duplicate id (ids are shared across kinds)`);
  ids.add(a.id);
  const prov = a.provenance ?? {};
  for (const key of ["author", "source", "license", "date"]) {
    if (!prov[key]) errors.push(`${a.id}: provenance missing ${key}`);
  }
  if (prov.license && prov.license !== "CC0-1.0") errors.push(`${a.id}: license ${prov.license} is not CC0-1.0`);
  for (const key of ["path", "preview"]) {
    const rel = a[key];
    if (!rel) continue;
    if (!existsSync(join(root, rel))) errors.push(`${a.id}: ${key} ${rel} does not exist`);
    if (byPath.has(rel)) errors.push(`${a.id}: duplicate ${key} ${rel}`);
    byPath.set(rel, a);
  }
}
if (existsSync(libDir)) {
  for (const f of walk(libDir)) {
    const rel = relative(root, f);
    if (!ignored(rel) && !byPath.has(rel)) errors.push(`${rel}: no provenance record in addons/sparkwright/library/manifest.json`);
  }
}
if (errors.length) {
  console.error(errors.join("\n"));
  process.exit(1);
}
console.log(`library ok: ${manifest.assets.length} assets with CC0 provenance`);
