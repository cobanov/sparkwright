// Locating the schema, the library manifest, Godot and the Godot project.
import { existsSync, readFileSync, statSync } from "node:fs";
import { delimiter, dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
/** Package root (tools/cli in the repo, or the installed npm package). */
export const PKG_ROOT = resolve(here, "..");
/** Repository root when running from a checkout, else undefined. */
export const REPO_ROOT: string | undefined = existsSync(join(PKG_ROOT, "..", "..", "spec", "schema"))
  ? resolve(PKG_ROOT, "..", "..")
  : undefined;

function firstExisting(candidates: (string | undefined)[]): string {
  for (const c of candidates) if (c && existsSync(c)) return c;
  throw new Error(`none of these files exist: ${candidates.filter(Boolean).join(", ")}`);
}

export function schemaPath(): string {
  return firstExisting([
    REPO_ROOT && join(REPO_ROOT, "spec/schema/effect-0.schema.json"),
    join(PKG_ROOT, "assets/effect-0.schema.json"),
  ]);
}

/** Library manifest: the project's addon copy first, then the repo, then the package. */
export function manifestPath(project?: string): string {
  return firstExisting([
    project && join(project, "addons/sparkwright/library/manifest.json"),
    REPO_ROOT && join(REPO_ROOT, "addons/sparkwright/library/manifest.json"),
    join(PKG_ROOT, "assets/manifest.json"),
  ]);
}

export function readJson(path: string): any {
  return JSON.parse(readFileSync(path, "utf8"));
}

/** The Godot executable: $SPARKWRIGHT_GODOT, $GODOT, `godot` on PATH, or the macOS app. */
export function godotBinary(): string {
  const env = process.env.SPARKWRIGHT_GODOT || process.env.GODOT;
  if (env) return env;
  const mac = "/Applications/Godot.app/Contents/MacOS/Godot";
  const names = process.platform === "win32" ? ["godot.exe", "godot4.exe", "godot", "godot4"] : ["godot", "godot4"];
  for (const dir of (process.env.PATH || "").split(delimiter)) {
    if (!dir) continue;
    for (const name of names) {
      const p = join(dir, name);
      if (existsSync(p)) return p;
    }
  }
  if (existsSync(mac)) return mac;
  return "godot";
}

function hasAddon(dir: string): boolean {
  return existsSync(join(dir, "project.godot")) && existsSync(join(dir, "addons/sparkwright/plugin.cfg"));
}

/**
 * The Godot project that runs compiler and render jobs: --project, $SPARKWRIGHT_PROJECT,
 * the nearest ancestor of `near` with project.godot and the addon, then the same from
 * the current directory, then the repo's render/ project.
 */
export function findProject(explicit?: string, near?: string): string {
  const pick = explicit || process.env.SPARKWRIGHT_PROJECT;
  if (pick) {
    const p = resolve(pick);
    if (!hasAddon(p)) throw new Error(`${p} is not a Godot project with addons/sparkwright installed`);
    return p;
  }
  for (const start of [near, process.cwd()]) {
    if (!start) continue;
    let dir = resolve(start);
    if (existsSync(dir) && !statSync(dir).isDirectory()) dir = dirname(dir);
    for (;;) {
      if (hasAddon(dir)) return dir;
      const up = dirname(dir);
      if (up === dir) break;
      dir = up;
    }
  }
  if (REPO_ROOT && hasAddon(join(REPO_ROOT, "render"))) return join(REPO_ROOT, "render");
  throw new Error(
    "no Godot project with addons/sparkwright found; pass --project <dir> or set SPARKWRIGHT_PROJECT",
  );
}
