import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import * as api from "../src/index.ts";

const PROJECT = fileURLToPath(new URL("../../../examples", import.meta.url));

test("catalog lists v0.4 shaders (lit_alpha, flow_map, sdf)", () => {
  const shaders = api.catalog("shader", undefined, PROJECT).map((e) => e.id);
  for (const id of ["lit_alpha", "flow_map", "sdf"]) {
    assert.ok(shaders.includes(id), `missing shader ${id}`);
  }
});

test("packChannels packs four inputs into exact RGBA channels", () => {
  const dir = mkdtempSync(join(tmpdir(), "sw-pack-"));
  try {
    const makeSolid = (name, r, g, b, a = 255) => {
      const data = new Uint8Array(8 * 8 * 4);
      for (let i = 0; i < 64; i++) {
        data[i * 4] = r;
        data[i * 4 + 1] = g;
        data[i * 4 + 2] = b;
        data[i * 4 + 3] = a;
      }
      const p = join(dir, name);
      writeFileSync(p, api.encodePng({ width: 8, height: 8, data }));
      return p;
    };
    const pR = makeSolid("r.png", 200, 200, 200);
    const pG = makeSolid("g.png", 100, 100, 100);
    const pB = makeSolid("b.png", 40, 40, 40);
    const pA = makeSolid("a.png", 180, 180, 180);
    const out = join(dir, "packed.png");
    const res = api.packChannels({ r: pR, g: pG, b: pB, a: pA, out });
    assert.equal(res.ok, true);
    const img = api.decodePng(readFileSync(out));
    assert.equal(img.width, 8);
    assert.equal(img.data[0], 200);
    assert.equal(img.data[1], 100);
    assert.equal(img.data[2], 40);
    assert.equal(img.data[3], 180);
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});

test("svgToSdf generates exact signed distance field from SVG geometry", () => {
  const dir = mkdtempSync(join(tmpdir(), "sw-sdf-"));
  try {
    const svgPath = join(dir, "circle.svg");
    writeFileSync(svgPath, `<svg viewBox="0 0 100 100"><circle cx="50" cy="50" r="30" fill="white"/></svg>`);
    const out = join(dir, "circle_sdf.png");
    const res = api.svgToSdf({ svgPath, out, size: 64, spread: 10 });
    assert.equal(res.ok, true);
    assert.equal(res.shapes, 1);
    const img = api.decodePng(readFileSync(out));
    const center = img.data[(32 * 64 + 32) * 4];
    const corner = img.data[0];
    assert.ok(center > 220, `center should be deep inside (>220), got ${center}`);
    assert.ok(corner < 30, `corner should be deep outside (<30), got ${corner}`);
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});

test("decomposeToVfx scaffolds a schema-valid multi-layer .vfx from RGBA layers", () => {
  const dir = mkdtempSync(join(tmpdir(), "sw-dec-"));
  try {
    const out = join(dir, "meteor_fx.vfx");
    const res = api.decomposeToVfx(
      "meteor_fx",
      ["lib:ground_crater_hd", "lib:flare_starburst_hd", "lib:shockwave_burst_hd", "lib:smoke_cloud_hd"],
      out,
      dir,
    );
    assert.equal(res.ok, true);
    assert.equal(res.layers.length, 4);
    const errs = api.validateDocument(res.doc).filter((d) => d.severity === "error");
    assert.deepEqual(errs, [], `expected valid scaffolded doc, got ${JSON.stringify(errs)}`);
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});

test("render rejects invalid pass option before spawning Godot", async () => {
  const sample = fileURLToPath(new URL("../../../addons/sparkwright/library/archetypes/void_singularity.vfx", import.meta.url));
  const r = await api.render(sample, { pass: "not_a_pass", project: PROJECT });
  assert.equal(r.ok, false);
  assert.match(r.error, /unknown pass/i);
});
