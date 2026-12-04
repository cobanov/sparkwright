// Copies the normative schema and the library manifest into the package so the
// published CLI works outside the repository.
import { cpSync, mkdirSync, chmodSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
const here = dirname(fileURLToPath(import.meta.url));
const pkg = join(here, "..");
const repo = join(pkg, "..", "..");
mkdirSync(join(pkg, "assets"), { recursive: true });
cpSync(join(repo, "spec/schema/effect-0.schema.json"), join(pkg, "assets/effect-0.schema.json"));
cpSync(join(repo, "addons/sparkwright/library/manifest.json"), join(pkg, "assets/manifest.json"));
chmodSync(join(pkg, "dist/cli.js"), 0o755);
