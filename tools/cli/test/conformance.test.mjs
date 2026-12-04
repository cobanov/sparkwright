// The shared conformance corpus (spec/tests) against the Ajv-based validator.
// `lint` cases need the Godot compiler and are covered by tests/unit/test_conformance.gd.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readdirSync, readFileSync, existsSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import { validate } from "../src/index.ts";

const corpus = join(dirname(fileURLToPath(import.meta.url)), "../../../spec/tests");

test("valid cases pass schema validation", () => {
  for (const f of readdirSync(join(corpus, "valid")).filter((f) => f.endsWith(".vfx"))) {
    const r = validate(join(corpus, "valid", f));
    assert.deepEqual(r.diagnostics, [], f);
  }
});

test("past versions pass schema validation", () => {
  for (const f of readdirSync(join(corpus, "versions")).filter((f) => f.endsWith(".vfx"))) {
    assert.ok(validate(join(corpus, "versions", f)).ok, f);
  }
});

test("invalid cases report the expected pointer and keyword", () => {
  let checked = 0;
  for (const f of readdirSync(join(corpus, "invalid")).filter((f) => f.endsWith(".vfx"))) {
    const exp = JSON.parse(readFileSync(join(corpus, "invalid", f.replace(/\.vfx$/, ".expect.json")), "utf8"));
    if (exp.errors.some((e) => e.keyword === "lint")) continue;
    const r = validate(join(corpus, "invalid", f));
    assert.equal(r.ok, false, `${f} accepted`);
    for (const e of exp.errors) {
      const hit = r.diagnostics.some((d) => d.pointer === e.pointer && d.keyword === e.keyword);
      assert.ok(hit, `${f}: missing ${e.pointer} ${e.keyword}; got ${r.diagnostics.map((d) => d.pointer + " " + d.keyword).join(", ")}`);
    }
    checked++;
  }
  assert.ok(checked >= 10, `checked ${checked}`);
});
