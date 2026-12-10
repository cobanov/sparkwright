#!/usr/bin/env node
// Sparkwright MCP server: eight vfx_* tools over stdio (newline-delimited JSON-RPC 2.0).
// Each tool wraps a function of the sparkwright CLI package.
//
// Safety (PLAN section 11): every path is resolved against the configured root and
// rejected if it leaves it; effect files are data, never executed; custom shader
// paths must already exist (checked by the compiler's lint).
//
// Usage: sparkwright-mcp [--root DIR]   (default: SPARKWRIGHT_ROOT or the working directory)
import { existsSync, readFileSync, realpathSync } from "node:fs";
import { isAbsolute, join, relative, resolve } from "node:path";
import { createInterface } from "node:readline";
import { fileURLToPath } from "node:url";
import * as sw from "sparkwright-godot";

const VERSION = "0.4.0";
const PROTOCOL_VERSIONS = ["2025-06-18", "2025-03-26", "2024-11-05"];

function argRoot(): string {
  const i = process.argv.indexOf("--root");
  const r = i >= 0 ? process.argv[i + 1] : process.env.SPARKWRIGHT_ROOT || process.cwd();
  return realpathSync(resolve(r));
}
export const ROOT = argRoot();

class ToolError extends Error {}

/** Resolves a user path inside ROOT, or throws. */
export function inRoot(p: string, root = ROOT): string {
  if (typeof p !== "string" || !p) throw new ToolError("a path is required");
  const abs = resolve(root, p);
  let real = abs;
  try {
    real = realpathSync(abs);
  } catch {
    // Not created yet: check the nearest existing parent instead.
    let dir = abs;
    while (!existsSync(dir)) dir = resolve(dir, "..");
    real = join(realpathSync(dir), relative(dir, abs));
  }
  const rel = relative(root, real);
  if (rel.startsWith("..") || isAbsolute(rel)) throw new ToolError(`${p} is outside the project root ${root}`);
  return real;
}

function effectPath(p: string): string {
  const abs = inRoot(p.endsWith(".vfx") ? p : `${p}.vfx`);
  if (!existsSync(abs)) throw new ToolError(`no effect at ${p}`);
  return abs;
}

const rel = (p?: string) => (p ? relative(ROOT, p).replace(/\\/g, "/") || "." : p);

type Content = { type: "text"; text: string } | { type: "image"; data: string; mimeType: string };
const text = (v: unknown): Content => ({ type: "text", text: typeof v === "string" ? v : JSON.stringify(v, null, 2) });
const image = (path: string): Content => ({ type: "image", data: readFileSync(path).toString("base64"), mimeType: "image/png" });

const CAMERAS = ["three_quarter", "top_down", "side", "gameplay_far"];
const BACKGROUNDS = ["dark", "mid", "bright", "checker_ground"];
const PASSES = ["rgb", "grayscale", "overdraw", "alpha", "diff"];

interface Tool {
  name: string;
  description: string;
  inputSchema: Record<string, unknown>;
  run: (a: any) => Promise<Content[]>;
}

const opSchema = {
  type: "object",
  properties: {
    op: { enum: ["set", "remove", "add_layer", "remove_layer", "move_layer"] },
    path: { type: "string", description: "JSON pointer; layers can be addressed by id, e.g. /layers/sparks/lifetime" },
    value: { description: "set: the new value" },
    layer: { type: "object", description: "add_layer: the layer object (needs id and type)" },
    id: { type: "string", description: "remove_layer, move_layer: layer id" },
    before: { type: "string", description: "add_layer, move_layer: place before this layer id" },
    after: { type: "string", description: "add_layer, move_layer: place after this layer id" },
  },
  required: ["op"],
};

export const TOOLS: Tool[] = [
  {
    name: "vfx_catalog",
    description:
      "List library assets an effect can reference: textures and meshes (use as lib:<id>), shader templates, and archetypes (starting points for vfx_create). Set previews to get small images of the first matches.",
    inputSchema: {
      type: "object",
      properties: {
        kind: { enum: ["texture", "mesh", "shader", "archetype"] },
        query: { type: "string", description: "words matched against id, description and tags" },
        previews: { type: "boolean", description: "attach preview images of up to 6 matches" },
      },
      required: ["kind"],
    },
    async run(a) {
      const entries = sw.catalog(a.kind, a.query, project());
      const list = entries.map((e: any) => ({
        id: e.kind === "texture" || e.kind === "mesh" ? `lib:${e.id}` : e.id,
        description: e.description,
        tags: e.tags,
        ...(e.params ? { params: e.params } : {}),
      }));
      const out: Content[] = [text(list.length ? list : `no ${a.kind} matches '${a.query}'`)];
      if (a.previews) for (const e of entries.filter((e: any) => e.preview).slice(0, 6)) {
        out.push(text(`preview of ${e.id}:`), image(e.preview!));
      }
      return out;
    },
  },
  {
    name: "vfx_schema",
    description: "The JSON schema of one layer type (particles, mesh, light, beam, trail, decal, shake, cue) or of the effect's top level ('effect'), with the definitions it uses. Ask for pieces, not the whole schema.",
    inputSchema: {
      type: "object",
      properties: {
        layer_type: {
          enum: ["particles", "mesh", "light", "beam", "trail", "decal", "shake", "cue", "effect"],
          description: "particles | mesh | light | beam | trail | decal | shake | cue | effect",
        },
      },
      required: ["layer_type"],
    },
    async run(a) {
      return [text(sw.schemaFor(a.layer_type))];
    },
  },
  {
    name: "vfx_create",
    description: "Create a new effect file from an archetype (never from scratch). Returns the effect and its rev for later patches.",
    inputSchema: {
      type: "object",
      properties: {
        id: { type: "string", description: "effect id: lowercase letters, digits, underscores; also the file name" },
        archetype: { type: "string", description: "archetype id from vfx_catalog kind=archetype" },
        params: { type: "object", description: "parameter defaults to set, e.g. {\"tint\": \"#40a0ff\"}" },
        dir: { type: "string", description: "folder under the project root (default fx)" },
      },
      required: ["id", "archetype"],
    },
    async run(a) {
      const dir = inRoot(a.dir ?? "fx");
      const r = sw.create(a.id, a.archetype, dir, a.params ?? {}, { project: project() });
      if (r.ok) r.path = rel(r.path);
      return [text(r)];
    },
  },
  {
    name: "vfx_get",
    description: "Read an effect with its rev. Optionally only some layers, or resolved (parameter references replaced by their defaults).",
    inputSchema: {
      type: "object",
      properties: {
        effect: { type: "string", description: "path of the .vfx file under the project root" },
        layers: { type: "array", items: { type: "string" } },
        resolved: { type: "boolean" },
      },
      required: ["effect"],
    },
    async run(a) {
      const r = sw.get(effectPath(a.effect), a.layers);
      if (r.ok && a.resolved) r.effect = resolveParams(r.effect);
      return [text(r)];
    },
  },
  {
    name: "vfx_patch",
    description:
      "Change an effect with up to 8 operations, atomically: nothing is written if base_rev is stale or the result is invalid. Address layers by id (/layers/sparks/size/base). Set render to get the new contact sheet.",
    inputSchema: {
      type: "object",
      properties: {
        effect: { type: "string" },
        base_rev: { type: "string", description: "the rev from your last vfx_get/vfx_create/vfx_patch" },
        ops: { type: "array", items: opSchema, minItems: 1, maxItems: 8 },
        render: { type: "boolean" },
      },
      required: ["effect", "base_rev", "ops"],
    },
    async run(a) {
      const file = effectPath(a.effect);
      const r = await sw.patch(file, a.base_rev, a.ops, { project: project() });
      const out = [text(r)];
      if (r.ok && a.render) out.push(...(await renderContent(file, {})));
      return out;
    },
  },
  {
    name: "vfx_validate",
    description: "Schema check, semantic lint (with fixes) and cost stats of an effect.",
    inputSchema: { type: "object", properties: { effect: { type: "string" } }, required: ["effect"] },
    async run(a) {
      const file = effectPath(a.effect);
      const l = await sw.lint(file, { project: project() });
      const s = l.ok ? await sw.stats(file, { project: project() }).catch((e: Error) => ({ error: e.message })) : undefined;
      return [text({ ...l, stats: s })];
    },
  },
  {
    name: "vfx_render",
    description:
      "Render an effect on a stage preset and return a labeled contact sheet (or the peak frame) plus metrics: peak_brightness_time, peak_coverage_time, last_visible_time, attack_s, half_life_s, linger_s, max_extent_m, peak_coverage, and area_fill when the effect declares an area. compare_rev adds a before/after sheet. Use position and move_to to preview trails and projectiles in motion.",
    inputSchema: {
      type: "object",
      properties: {
        effect: { type: "string" },
        mode: { enum: ["sheet", "peak_frame"], description: "default sheet" },
        camera: { enum: CAMERAS },
        background: { enum: BACKGROUNDS },
        pass: { enum: PASSES, description: "AOV diagnostic pass: rgb (default), grayscale (Riot value check), overdraw (heatmap), alpha (matte), or diff" },
        solo: { type: "string", description: "layer id to show alone" },
        mute: { type: "array", items: { type: "string" }, description: "layer ids to hide" },
        position: { type: "string", description: "start position 'x,y,z' in meters" },
        move_to: { type: "string", description: "end position 'x,y,z' to carry the effect during capture (for trails/projectiles)" },
        yaw: { type: "number", description: "effect yaw rotation in degrees" },
        duration: { type: "number", description: "override capture duration in seconds" },
        size: { type: "string", description: "frame size 'WxH', e.g. '512x512'" },
        compare_rev: { type: "string", description: "an earlier rev of this effect to compare against" },
        params: { type: "object", description: "parameter values for this render" },
      },
      required: ["effect"],
    },
    async run(a) {
      return renderContent(effectPath(a.effect), a);
    },
  },
  {
    name: "vfx_export",
    description: "Copy an effect into a Godot project under the root (fx/ by default). dry_run lists what would happen and warns about missing assets or a missing addon.",
    inputSchema: {
      type: "object",
      properties: {
        effect: { type: "string" },
        project_path: { type: "string", description: "Godot project folder under the root" },
        dry_run: { type: "boolean" },
      },
      required: ["effect", "project_path"],
    },
    async run(a) {
      const r = sw.exportEffect(effectPath(a.effect), inRoot(a.project_path), { dry_run: !!a.dry_run });
      if (r.path) r.path = rel(r.path);
      return [text(r)];
    },
  },
];

function project(): string | undefined {
  try {
    return sw.findProject(undefined, ROOT);
  } catch {
    return undefined;
  }
}

function resolveParams(doc: any): any {
  const defaults = Object.fromEntries(Object.entries(doc.params ?? {}).map(([k, v]: [string, any]) => [k, v.default]));
  const walk = (v: any): any => {
    if (typeof v === "string" && v.startsWith("$") && v.slice(1) in defaults) return defaults[v.slice(1)];
    if (Array.isArray(v)) return v.map(walk);
    if (v && typeof v === "object") return Object.fromEntries(Object.entries(v).map(([k, x]) => [k, k === "params" ? x : walk(x)]));
    return v;
  };
  return walk(doc);
}

async function renderContent(file: string, a: any): Promise<Content[]> {
  const r = await sw.render(file, {
    project: project(),
    camera: a.camera,
    background: a.background,
    pass: a.pass,
    solo: a.solo,
    mute: a.mute,
    position: a.position,
    move_to: a.move_to,
    yaw: a.yaw,
    duration: a.duration,
    size: a.size,
    params: a.params,
    compare_rev: a.compare_rev,
    frames: a.mode === "peak_frame",
  });
  if (!r.ok) return [text(r)];
  const out: Content[] = [text({ ok: true, via: r.via, ms: r.ms, summary: r.summary, stats: r.stats, warnings: r.warnings, before_summary: r.before_summary })];
  if (a.mode === "peak_frame" && r.frames?.length) {
    const k = Math.min(r.frames.length - 1, Math.max(0, Math.round(r.summary.peak_brightness_time * 60) - 1));
    out.push(image(r.frames[k]));
  } else {
    out.push(image(r.compare_sheet ?? r.sheet));
  }
  return out;
}

// ------------------------------------------------------------------ JSON-RPC over stdio

type Msg = { jsonrpc: "2.0"; id?: number | string | null; method?: string; params?: any };

export async function handle(msg: Msg): Promise<any | undefined> {
  const reply = (result: unknown) => ({ jsonrpc: "2.0", id: msg.id, result });
  const fail = (code: number, message: string) => ({ jsonrpc: "2.0", id: msg.id ?? null, error: { code, message } });
  if (msg.method === undefined) return undefined; // a response to us; we send no requests
  const isNotification = msg.id === undefined;
  switch (msg.method) {
    case "initialize": {
      const asked = msg.params?.protocolVersion;
      return reply({
        protocolVersion: PROTOCOL_VERSIONS.includes(asked) ? asked : PROTOCOL_VERSIONS[0],
        capabilities: { tools: { listChanged: false } },
        serverInfo: { name: "sparkwright", version: VERSION },
        instructions:
          "Sparkwright makes Godot VFX. Start from an archetype (vfx_catalog kind=archetype, then vfx_create), render with vfx_render, change one thing at a time with vfx_patch using the latest rev, and stop after five rounds. Paths are relative to " +
          ROOT,
      });
    }
    case "ping":
      return reply({});
    case "tools/list":
      return reply({ tools: TOOLS.map(({ name, description, inputSchema }) => ({ name, description, inputSchema })) });
    case "tools/call": {
      const tool = TOOLS.find((t) => t.name === msg.params?.name);
      if (!tool) return fail(-32602, `unknown tool ${msg.params?.name}; tools are ${TOOLS.map((t) => t.name).join(", ")}`);
      try {
        const content = await tool.run(msg.params?.arguments ?? {});
        const first = content[0]?.type === "text" ? content[0].text : "";
        const isError = /^\{\s*"ok": false/.test(first);
        return reply({ content, isError });
      } catch (e: any) {
        return reply({ content: [text(e instanceof ToolError ? e.message : `${e?.message ?? e}`)], isError: true });
      }
    }
    default:
      if (isNotification) return undefined;
      return fail(-32601, `method not found: ${msg.method}`);
  }
}

function main() {
  const rl = createInterface({ input: process.stdin });
  rl.on("line", async (line) => {
    if (!line.trim()) return;
    let msg: Msg;
    try {
      msg = JSON.parse(line);
    } catch {
      process.stdout.write(JSON.stringify({ jsonrpc: "2.0", id: null, error: { code: -32700, message: "parse error" } }) + "\n");
      return;
    }
    const res = await handle(msg);
    if (res) process.stdout.write(JSON.stringify(res) + "\n");
  });
}

function isMain(): boolean {
  try {
    const a = realpathSync(process.argv[1]);
    const b = realpathSync(fileURLToPath(import.meta.url));
    return process.platform === "win32" ? a.toLowerCase() === b.toLowerCase() : a === b;
  } catch {
    return false;
  }
}
if (isMain()) main();
