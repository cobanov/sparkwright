import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdtempSync, copyFileSync, readFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import { applyOps, loadEffect, patch, formatEffect } from "../src/index.ts";

const fx = join(dirname(fileURLToPath(import.meta.url)), "../../../examples/fx/hit_spark.vfx");

test("set addresses layers by id", () => {
  const doc = loadEffect(fx).doc;
  const out = applyOps(doc, [{ op: "set", path: "/layers/sparks/lifetime", value: { min: 0.2, max: 0.4 } }]);
  assert.deepEqual(out.layers.find((l) => l.id === "sparks").lifetime, { min: 0.2, max: 0.4 });
  assert.notDeepEqual(doc.layers.find((l) => l.id === "sparks").lifetime, { min: 0.2, max: 0.4 }, "input untouched");
});

test("unknown layer id names the existing ones", () => {
  const doc = loadEffect(fx).doc;
  assert.throws(() => applyOps(doc, [{ op: "set", path: "/layers/spark/lifetime", value: 1 }]), /no layer 'spark'; layers are: flash, sparks, light/);
});

test("layer ops add, move and remove", () => {
  const doc = loadEffect(fx).doc;
  const out = applyOps(doc, [
    { op: "add_layer", layer: { id: "glow", type: "light", energy: 1 }, after: "flash" },
    { op: "move_layer", id: "light", before: "flash" },
    { op: "remove_layer", id: "sparks" },
  ]);
  assert.deepEqual(out.layers.map((l) => l.id), ["light", "flash", "glow"]);
});

test("more than eight ops is rejected", () => {
  const ops = Array.from({ length: 9 }, () => ({ op: "set", path: "/duration", value: 1 }));
  assert.throws(() => applyOps(loadEffect(fx).doc, ops), /at most 8 ops/);
});

test("patch is atomic and checks base_rev", async () => {
  const dir = mkdtempSync(join(tmpdir(), "sw-"));
  const file = join(dir, "hit_spark.vfx");
  copyFileSync(fx, file);
  const before = readFileSync(file, "utf8");
  const rev = loadEffect(file).rev;

  const stale = await patch(file, "000000000000", [{ op: "set", path: "/duration", value: 1 }], { lint: false });
  assert.equal(stale.ok, false);
  assert.match(stale.error, /stale base_rev/);

  const bad = await patch(file, rev, [{ op: "set", path: "/layers/sparks/material/shader", value: "glowy" }], { lint: false });
  assert.equal(bad.ok, false);
  assert.equal(readFileSync(file, "utf8"), before, "nothing written on error");
  assert.ok(bad.diagnostics.some((d) => d.pointer === "/layers/1/material/shader" && d.keyword === "enum"));

  const good = await patch(file, rev, [{ op: "set", path: "/layers/sparks/emit/burst", value: 30 }], { lint: false });
  assert.equal(good.ok, true);
  assert.equal(loadEffect(file).doc.layers[1].emit.burst, 30);
  assert.equal(good.rev, loadEffect(file).rev);
});

test("formatting keeps keys on one line and round-trips", () => {
  const doc = loadEffect(fx).doc;
  const text = formatEffect(doc);
  assert.deepEqual(JSON.parse(text), doc);
  assert.match(text, /"keys": \[\[0, 0\.2\], \[0\.03, 1\.2\], \[0\.08, 0\.6\]\]/);
});

test("prototype pollution path segments are rejected", () => {
  const doc = loadEffect(fx).doc;
  assert.throws(() => applyOps(doc, [{ op: "set", path: "/__proto__/polluted", value: 1 }]), /disallowed path segment/);
  assert.throws(() => applyOps(doc, [{ op: "set", path: "/constructor/prototype/polluted", value: 1 }]), /disallowed path segment/);
  assert.equal(({}).polluted, undefined);
});
