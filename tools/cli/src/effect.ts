// Effect files: revisions, layer-addressed patches, history.
import { createHash } from "node:crypto";
import { existsSync, mkdirSync, readFileSync, writeFileSync, renameSync } from "node:fs";
import { basename, dirname, join } from "node:path";

export const MAX_OPS = 8;

export interface Loaded {
  path: string;
  text: string;
  doc: any;
  rev: string;
}

export function revOf(text: string): string {
  return createHash("sha256").update(text).digest("hex").slice(0, 12);
}

export function loadEffect(path: string): Loaded {
  const text = readFileSync(path, "utf8");
  return { path, text, doc: JSON.parse(text), rev: revOf(text) };
}

/** Stable, diff-friendly formatting: two-space JSON with short arrays on one line. */
export function formatEffect(doc: unknown): string {
  const json = JSON.stringify(doc, null, 2);
  // Collapse arrays that contain only scalars or short arrays (keys, vec3, stops).
  const collapsed = json.replace(/\[\s*([^\[\]{}]*?)\s*\]/g, (m, inner: string) => {
    const one = inner.split(/\s*\n\s*/).join(" ");
    return one.length <= 70 ? `[${one}]` : m;
  });
  const keys = collapsed.replace(/\[\s*((?:\[[^\[\]{}]*\],?\s*)+)\]/g, (m, inner: string) => {
    const one = inner.split(/\s*\n\s*/).join(" ");
    return one.length <= 90 ? `[${one.trim()}]` : m;
  });
  return keys + "\n";
}

/** Writes atomically (temp file + rename). */
export function writeEffect(path: string, text: string): void {
  const tmp = join(dirname(path), `.${basename(path)}.tmp-${process.pid}`);
  writeFileSync(tmp, text);
  renameSync(tmp, path);
}

// ---------------------------------------------------------------- history

export function historyDir(effectPath: string, id: string): string {
  return join(dirname(effectPath), ".sparkwright", "history", id);
}

export function saveHistory(effectPath: string, id: string, text: string): string {
  const rev = revOf(text);
  // <rev>/<id>.vfx keeps the file name equal to the id, as lint expects.
  const dir = join(historyDir(effectPath, id), rev);
  mkdirSync(dir, { recursive: true });
  const p = join(dir, `${id}.vfx`);
  if (!existsSync(p)) writeFileSync(p, text);
  return rev;
}

export function historyFile(effectPath: string, id: string, rev: string): string | undefined {
  const p = join(historyDir(effectPath, id), rev, `${id}.vfx`);
  return existsSync(p) ? p : undefined;
}

// ---------------------------------------------------------------- patches

export type PatchOp =
  | { op: "set"; path: string; value: unknown }
  | { op: "remove"; path: string }
  | { op: "add_layer"; layer: Record<string, unknown>; after?: string; before?: string }
  | { op: "remove_layer"; id: string }
  | { op: "move_layer"; id: string; after?: string; before?: string };

export class PatchError extends Error {
  pointer: string;
  constructor(message: string, pointer = "") {
    super(message);
    this.pointer = pointer;
  }
}

function layerIndex(doc: any, id: string): number {
  const layers: any[] = Array.isArray(doc.layers) ? doc.layers : [];
  const i = layers.findIndex((l) => l && l.id === id);
  if (i < 0) {
    const ids = layers.map((l) => l?.id).filter(Boolean);
    throw new PatchError(`no layer '${id}'; layers are: ${ids.join(", ") || "(none)"}`, "/layers");
  }
  return i;
}

/**
 * Splits a patch path into JSON keys. Under /layers a segment that is not a number is a
 * layer id: "/layers/sparks/lifetime" -> ["layers", 3, "lifetime"].
 */
export function resolvePath(doc: any, path: string): (string | number)[] {
  if (path === "" || path === "/") return [];
  if (!path.startsWith("/")) throw new PatchError(`path must start with '/': ${path}`);
  const parts = path
    .slice(1)
    .split("/")
    .map((p) => p.replace(/~1/g, "/").replace(/~0/g, "~"));
  const out: (string | number)[] = [];
  let cur: any = doc;
  for (let i = 0; i < parts.length; i++) {
    const p = parts[i];
    if (p === "__proto__" || p === "constructor" || p === "prototype") {
      throw new PatchError(`disallowed path segment '${p}'`, toPointer(out));
    }
    let key: string | number = p;
    if (Array.isArray(cur)) {
      if (out.length === 1 && out[0] === "layers" && !/^\d+$/.test(p) && p !== "-") key = layerIndex(doc, p);
      else if (p === "-") key = cur.length;
      else if (/^\d+$/.test(p)) key = Number(p);
      else throw new PatchError(`'${p}' is not an array index`, toPointer(out));
    }
    out.push(key);
    cur = cur?.[key as any];
  }
  return out;
}

export function toPointer(keys: (string | number)[]): string {
  return keys.map((k) => "/" + String(k).replace(/~/g, "~0").replace(/\//g, "~1")).join("");
}

function setAt(doc: any, keys: (string | number)[], value: unknown): void {
  if (keys.length === 0) throw new PatchError("cannot replace the whole document; set individual fields");
  let cur = doc;
  for (let i = 0; i < keys.length - 1; i++) {
    const k = keys[i];
    if (cur[k] === undefined || cur[k] === null) cur[k] = typeof keys[i + 1] === "number" ? [] : {};
    cur = cur[k];
    if (typeof cur !== "object") throw new PatchError(`${toPointer(keys.slice(0, i + 1))} is not an object or array`, toPointer(keys.slice(0, i + 1)));
  }
  const last = keys[keys.length - 1];
  if (Array.isArray(cur) && typeof last === "number" && last === cur.length) cur.push(value);
  else cur[last] = value;
}

function removeAt(doc: any, keys: (string | number)[]): void {
  let cur = doc;
  for (let i = 0; i < keys.length - 1; i++) {
    cur = cur?.[keys[i]];
    if (cur === undefined) throw new PatchError(`${toPointer(keys)} does not exist`, toPointer(keys));
  }
  const last = keys[keys.length - 1];
  if (cur === undefined || !(last in cur)) throw new PatchError(`${toPointer(keys)} does not exist`, toPointer(keys));
  if (Array.isArray(cur)) cur.splice(last as number, 1);
  else delete cur[last];
}

function insertLayer(doc: any, layer: any, after?: string, before?: string): void {
  if (!Array.isArray(doc.layers)) doc.layers = [];
  let at = doc.layers.length;
  if (after) at = layerIndex(doc, after) + 1;
  if (before) at = layerIndex(doc, before);
  doc.layers.splice(at, 0, layer);
}

/** Applies ops to a deep copy; throws PatchError on the first invalid op. */
export function applyOps(doc: any, ops: PatchOp[]): any {
  if (!Array.isArray(ops) || ops.length === 0) throw new PatchError("ops must be a non-empty array");
  if (ops.length > MAX_OPS) throw new PatchError(`at most ${MAX_OPS} ops per patch (got ${ops.length}); split the change`);
  const out = structuredClone(doc);
  ops.forEach((op: any, i) => {
    try {
      switch (op.op) {
        case "set":
          setAt(out, resolvePath(out, op.path), op.value);
          break;
        case "remove":
          removeAt(out, resolvePath(out, op.path));
          break;
        case "add_layer":
          if (!op.layer || typeof op.layer.id !== "string") throw new PatchError("add_layer needs a layer object with an id");
          if ((out.layers ?? []).some((l: any) => l.id === op.layer.id)) throw new PatchError(`layer '${op.layer.id}' already exists`);
          insertLayer(out, op.layer, op.after, op.before);
          break;
        case "remove_layer":
          out.layers.splice(layerIndex(out, op.id), 1);
          break;
        case "move_layer": {
          const layer = out.layers.splice(layerIndex(out, op.id), 1)[0];
          insertLayer(out, layer, op.after, op.before);
          break;
        }
        default:
          throw new PatchError(`unknown op '${op.op}'; use set, remove, add_layer, remove_layer or move_layer`);
      }
    } catch (e: any) {
      if (e instanceof PatchError) {
        e.message = `op ${i} (${op.op}): ${e.message}`;
        throw e;
      }
      throw e;
    }
  });
  return out;
}
