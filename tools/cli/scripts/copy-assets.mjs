// Copies the normative schema, library manifest and archetypes into the package so
// the published CLI works outside the repository.
import { cpSync, mkdirSync, chmodSync, readdirSync, rmSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
const here = dirname(fileURLToPath(import.meta.url));
const pkg = join(here, "..");
const repo = join(pkg, "..", "..");
mkdirSync(join(pkg, "assets"), { recursive: true });
cpSync(join(repo, "spec/schema/effect-0.schema.json"), join(pkg, "assets/effect-0.schema.json"));
cpSync(join(repo, "addons/sparkwright/library/manifest.json"), join(pkg, "assets/manifest.json"));
const archDst = join(pkg, "assets/archetypes");
rmSync(archDst, { recursive: true, force: true });
mkdirSync(archDst, { recursive: true });
const archSrc = join(repo, "addons/sparkwright/library/archetypes");
for (const f of readdirSync(archSrc)) {
  if (f.endsWith(".vfx")) cpSync(join(archSrc, f), join(archDst, f));
}
chmodSync(join(pkg, "dist/cli.js"), 0o755);
