import { test } from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import { catalog } from "../src/catalog.ts";

const CLI = fileURLToPath(new URL("../src/cli.ts", import.meta.url));
const PROJECT = fileURLToPath(new URL("../../../examples", import.meta.url));
const run = (...args) => execFileSync(process.execPath, [CLI, ...args], { encoding: "utf8" });

test("catalog query matches any word and ranks by matches", () => {
  const r = catalog(undefined, "blood droplets", PROJECT);
  assert.ok(r.some((e) => e.id === "droplet"), "plural word still finds droplet");
  const two = catalog(undefined, "smoke plume", PROJECT);
  assert.equal(two[0].id.includes("smoke") && two[0].id.includes("plume"), true, `best match first, got ${two[0].id}`);
});

test("string options accept values that start with a dash", () => {
  const out = JSON.parse(run("catalog", "--query", "-droplet", "--project", PROJECT, "--json"));
  assert.ok(Array.isArray(out), "parsed instead of rejected");
});
