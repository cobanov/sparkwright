// Schema validation with Ajv (draft 2020-12), mapped to the error convention of
// spec/schema/SUBSET.md so the CLI and the GDScript validator report the same
// {pointer, keyword} pairs on the conformance corpus.
import Ajv2020Module from "ajv/dist/2020.js";
import type { ErrorObject, ValidateFunction } from "ajv";
import { readJson, schemaPath } from "./paths.ts";

export interface Diagnostic {
  severity: "error" | "warning" | "info";
  pointer: string;
  keyword: string;
  message: string;
  layer?: string;
  fix?: string;
}

const Ajv2020 = (Ajv2020Module as any).default ?? Ajv2020Module;
let ajv: any;
let validateRoot: ValidateFunction;
let schema: any;
const SCHEMA_KEY = "effect";

function init(): void {
  if (ajv) return;
  schema = readJson(schemaPath());
  // verbose: errors carry parentSchema, which locates anyOf/oneOf branches below.
  ajv = new Ajv2020({ allErrors: true, strict: true, strictTuples: false, allowUnionTypes: false, verbose: true });
  ajv.addKeyword({ keyword: "x-stability", schemaType: "string" });
  ajv.addSchema(schema, SCHEMA_KEY);
  validateRoot = ajv.getSchema(SCHEMA_KEY);
  // Ajv's schemaPath is relative to the innermost $ref target, so combinators are
  // located by object identity instead: schema node -> JSON pointer in the root schema.
  const walk = (node: any, ptr: string) => {
    if (!node || typeof node !== "object") return;
    locations.set(node, ptr);
    for (const [k, v] of Object.entries(node)) walk(v, `${ptr}/${k}`);
  };
  walk(schema, "#");
}

const locations = new Map<object, string>();

export function getSchema(): any {
  init();
  return schema;
}

const SHAPE_KEYWORDS = new Set(["type", "pattern", "const", "enum"]);

function depth(ptr: string): number {
  return ptr === "" ? 0 : ptr.split("/").length - 1;
}

function pointerOf(e: ErrorObject): string {
  if (e.keyword === "additionalProperties") {
    const p = (e.params as any).additionalProperty as string;
    return `${e.instancePath}/${p.replace(/~/g, "~0").replace(/\//g, "~1")}`;
  }
  return e.instancePath;
}

function messageOf(e: ErrorObject): string {
  const p: any = e.params;
  switch (e.keyword) {
    case "required":
      return `missing required field '${p.missingProperty}'`;
    case "additionalProperties":
      return `unknown field '${p.additionalProperty}'`;
    case "enum":
      return `must be one of ${p.allowedValues.map((v: unknown) => JSON.stringify(v)).join(", ")}`;
    case "const":
      return `must be ${JSON.stringify(p.allowedValue)}`;
    default:
      return e.message ?? e.keyword;
  }
}

function valueAt(doc: unknown, ptr: string): unknown {
  if (ptr === "") return doc;
  let cur: any = doc;
  for (const raw of ptr.slice(1).split("/")) {
    const k = raw.replace(/~1/g, "/").replace(/~0/g, "~");
    cur = cur?.[Array.isArray(cur) ? Number(k) : k];
  }
  return cur;
}

/** Errors for `data` against the schema at `ref` (a fragment of the root schema). */
function rawErrors(ref: string, data: unknown): ErrorObject[] {
  const v: ValidateFunction | undefined = ref === "#" ? validateRoot : ajv.getSchema(`${SCHEMA_KEY}${ref}`);
  if (!v) throw new Error(`schema fragment not found: ${ref}`);
  return v(data) ? [] : [...(v.errors ?? [])];
}

/**
 * Validates `data` against the schema fragment `ref` and maps Ajv's errors:
 * anyOf/oneOf failures keep only the most specific branch (same heuristic as
 * schema_validator.gd), or a single error when every branch failed on the value's shape.
 */
function mapped(ref: string, data: unknown, base: string): Diagnostic[] {
  const errs = rawErrors(ref, data);
  if (errs.length === 0) return [];
  // Combinator failures, outermost first.
  const combos = errs
    .filter((e) => e.keyword === "anyOf" || e.keyword === "oneOf")
    .sort((a, b) => depth(a.instancePath) - depth(b.instancePath));
  const out: Diagnostic[] = [];
  const handled: string[] = [];
  for (const c of combos) {
    if (handled.some((h) => c.instancePath === h || c.instancePath.startsWith(h + "/"))) continue;
    handled.push(c.instancePath);
    const sub = valueAt(data, c.instancePath);
    const loc = locations.get(c.parentSchema as object);
    if (loc === undefined) throw new Error(`cannot locate ${c.keyword} at ${c.schemaPath}`);
    const at = `${loc}/${c.keyword}`;
    const branches = (c.parentSchema as any)[c.keyword] as unknown[];
    let best: Diagnostic[] | null = null;
    let bestScore = -Infinity;
    for (let i = 0; i < branches.length; i++) {
      const be = mapped(`${at}/${i}`, sub, base + c.instancePath);
      if (be.length === 0) continue;
      const score = specificity(be, base + c.instancePath);
      if (score > bestScore) {
        bestScore = score;
        best = be;
      }
    }
    if (best === null) {
      if (c.keyword === "oneOf") out.push(diag(base + c.instancePath, "oneOf", "matches more than one alternative"));
      continue;
    }
    if (bestScore <= 0) out.push(diag(base + c.instancePath, c.keyword, `must be ${branches.map(branchName).join(" or ")}`));
    else out.push(...best);
  }
  for (const e of errs) {
    if (e.keyword === "anyOf" || e.keyword === "oneOf") continue;
    if (handled.some((h) => e.instancePath === h || e.instancePath.startsWith(h + "/"))) continue;
    out.push(diag(base + pointerOf(e), e.keyword, messageOf(e)));
  }
  return dedupe(out);
}

const NAMES: Record<string, string> = {
  hex_color: "a hex color like \"#ffb040\"",
  param_ref: "a parameter reference like \"$tint\"",
  range: "{\"min\": a, \"max\": b}",
  vec3: "[x, y, z]",
  ref: "an asset reference (lib:..., proc:... or res://...)",
};

function branchName(b: any): string {
  if (b?.$ref) {
    const name = String(b.$ref).replace("#/$defs/", "");
    return NAMES[name] ?? name.replace(/_/g, " ");
  }
  if (b?.type) return `a ${b.type}`;
  return "a valid value";
}

function specificity(errs: Diagnostic[], ptr: string): number {
  let d = 0;
  let discriminatorFailed = false;
  for (const e of errs) {
    const rel = e.pointer.slice(ptr.length);
    const dd = depth(rel);
    if (rel === "/type" && ["const", "pattern", "enum"].includes(e.keyword)) discriminatorFailed = true;
    d = Math.max(d, dd);
  }
  if (discriminatorFailed) return 0.5 - errs.length * 0.001;
  if (d === 0 && errs.every((e) => SHAPE_KEYWORDS.has(e.keyword) && e.pointer === ptr)) return 0;
  return 1 + d - errs.length * 0.001;
}

function diag(pointer: string, keyword: string, message: string): Diagnostic {
  return { severity: "error", pointer, keyword, message };
}

function dedupe(ds: Diagnostic[]): Diagnostic[] {
  const seen = new Set<string>();
  return ds.filter((d) => {
    const k = `${d.pointer}|${d.keyword}|${d.message}`;
    if (seen.has(k)) return false;
    seen.add(k);
    return true;
  });
}

/** Schema validation of a parsed document. Format handling mirrors migrations.gd. */
export function validateDocument(doc: unknown): Diagnostic[] {
  init();
  if (typeof doc !== "object" || doc === null || Array.isArray(doc)) {
    return [diag("", "type", "top level must be an object")];
  }
  const fmt = (doc as any).format;
  if (fmt === undefined) return [diag("/format", "format", "missing 'format' (the current format is 0)")];
  if (!Number.isInteger(fmt)) return [diag("/format", "format", "'format' must be an integer")];
  if (fmt > 0) return [diag("/format", "format", `format ${fmt} is newer than this tool understands (0); update Sparkwright`)];
  return mapped("#", doc, "");
}

/** Parses JSON text, reporting syntax errors with a 1-based line. */
export function parseEffect(text: string, source = ""): { doc?: unknown; diagnostics: Diagnostic[] } {
  try {
    return { doc: JSON.parse(text), diagnostics: [] };
  } catch (e: any) {
    const m = /position (\d+)/.exec(e.message);
    const line = m ? text.slice(0, Number(m[1])).split("\n").length : 1;
    return { diagnostics: [diag("", "syntax", `${source}:${line}: ${e.message}`)] };
  }
}
