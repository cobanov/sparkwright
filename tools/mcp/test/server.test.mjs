// Drives the MCP server over stdio like a client would.
import { test } from "node:test";
import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import { mkdtempSync, mkdirSync, symlinkSync, writeFileSync, readFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";

const repo = resolve(import.meta.dirname, "../../..");

function client(root) {
  const p = spawn(process.execPath, ["--conditions=development", join(import.meta.dirname, "../src/server.ts"), "--root", root], { stdio: ["pipe", "pipe", "inherit"] });
  let buf = "";
  const waiting = new Map();
  p.stdout.on("data", (d) => {
    buf += d;
    let i;
    while ((i = buf.indexOf("\n")) >= 0) {
      const msg = JSON.parse(buf.slice(0, i));
      buf = buf.slice(i + 1);
      waiting.get(msg.id)?.(msg);
    }
  });
  let n = 0;
  return {
    call(method, params) {
      const id = ++n;
      p.stdin.write(JSON.stringify({ jsonrpc: "2.0", id, method, params }) + "\n");
      return new Promise((r) => waiting.set(id, r));
    },
    notify(method) {
      p.stdin.write(JSON.stringify({ jsonrpc: "2.0", method }) + "\n");
    },
    close: () => p.kill(),
  };
}

// A throwaway Godot project with the addon symlinked in.
function project() {
  const dir = mkdtempSync(join(tmpdir(), "sw-mcp-"));
  writeFileSync(join(dir, "project.godot"), 'config_version=5\n[application]\nconfig/name="mcp test"\n');
  mkdirSync(join(dir, "addons"));
  symlinkSync(join(repo, "addons/sparkwright"), join(dir, "addons/sparkwright"), "junction");
  return dir;
}

test("initialize, list tools, create, get, patch (no Godot needed)", async () => {
  const root = project();
  const c = client(root);
  try {
    const init = await c.call("initialize", { protocolVersion: "2025-06-18", capabilities: {}, clientInfo: { name: "t", version: "0" } });
    assert.equal(init.result.serverInfo.name, "sparkwright");
    c.notify("notifications/initialized");
    const list = await c.call("tools/list", {});
    assert.deepEqual(list.result.tools.map((t) => t.name).sort(),
      ["vfx_catalog", "vfx_create", "vfx_export", "vfx_get", "vfx_patch", "vfx_render", "vfx_schema", "vfx_validate"]);

    const cat = await c.call("tools/call", { name: "vfx_catalog", arguments: { kind: "archetype", query: "heal" } });
    assert.match(cat.result.content[0].text, /heal_aura/);

    const bad = await c.call("tools/call", { name: "vfx_create", arguments: { id: "x", archetype: "heal_aurra" } });
    assert.equal(bad.result.isError, true);
    assert.match(bad.result.content[0].text, /nearest: heal_aura/);

    const made = await c.call("tools/call", { name: "vfx_create", arguments: { id: "my_heal", archetype: "heal_aura", params: { tint: "#ff60c0" } } });
    const created = JSON.parse(made.result.content[0].text);
    assert.equal(created.path, "fx/my_heal.vfx");

    const got = JSON.parse((await c.call("tools/call", { name: "vfx_get", arguments: { effect: "fx/my_heal.vfx", layers: ["motes"], resolved: true } })).result.content[0].text);
    assert.equal(got.rev, created.rev);
    assert.equal(got.effect.layers[0].color.over_life[0][1], "#ff60c0");

    const stale = await c.call("tools/call", { name: "vfx_patch", arguments: { effect: "fx/my_heal.vfx", base_rev: "000000000000", ops: [{ op: "set", path: "/duration", value: 3 }] } });
    assert.equal(stale.result.isError, true);
    assert.match(stale.result.content[0].text, /stale base_rev/);

    const escape = await c.call("tools/call", { name: "vfx_get", arguments: { effect: "../../etc/passwd" } });
    assert.equal(escape.result.isError, true);
    assert.match(escape.result.content[0].text, /outside the project root/);

    const exp = JSON.parse((await c.call("tools/call", { name: "vfx_export", arguments: { effect: "fx/my_heal.vfx", project_path: ".", dry_run: true } })).result.content[0].text);
    assert.equal(exp.dry_run, true);
    assert.match(readFileSync(join(root, "fx/my_heal.vfx"), "utf8"), /my_heal/);

    // M7 schema types and render choreography args are exposed; compare_rev traversal is rejected.
    const beamSchema = JSON.parse((await c.call("tools/call", { name: "vfx_schema", arguments: { layer_type: "beam" } })).result.content[0].text);
    assert.equal(beamSchema.ok, true);
    const renderTool = list.result.tools.find((t) => t.name === "vfx_render");
    assert.ok(renderTool.inputSchema.properties.move_to, "vfx_render exposes move_to for trails");
    const badRev = await c.call("tools/call", { name: "vfx_render", arguments: { effect: "fx/my_heal.vfx", compare_rev: "../../etc/passwd" } });
    assert.equal(badRev.result.isError, true);
    assert.match(badRev.result.content[0].text, /invalid compare_rev/);
  } finally {
    c.close();
  }
});
