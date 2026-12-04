# ADR 0002: `.vfx` extension with JSON content, imported as a PackedScene

- Status: Accepted
- Date: 2026-12-04
- Plan reference: D2

## Context

We want `load("res://fx/hit.vfx")` to return something instantiable, and saving the
file to refresh the editor preview. Godot only looks at the last extension
(`"a.vfx.json".get_extension()` returns `json`), so `.vfx.json` would be claimed by the
JSON importer and cannot be routed to our importer.

## Decision

Effect files use the single extension `.vfx` with JSON content. An
`EditorImportPlugin` in the addon recognizes `.vfx`, runs the compiler and saves the
result as a `PackedScene` (`.scn`) in the import cache.

## Consequences

- Editors do not highlight `.vfx` as JSON by default; `.gitattributes` sets
  `linguist-language=JSON`, and editor settings can map it.
- Imports happen only in the editor (or `godot --import`). Exported games ship the
  compiled scene, not the compiler work.
- Runtime code that wants to compile a file it downloaded calls the compiler directly.

## Spike (a): import plugin result

Run on 2026-12-04 with Godot 4.7.2 stable (macOS, Apple M4 Pro). Code:
`addons/sparkwright/import/vfx_import_plugin.gd`, `addons/sparkwright/plugin.gd`.

**Held.** Findings:

1. An `EditorImportPlugin` with `_get_recognized_extensions() == ["vfx"]`,
   `_get_resource_type() == "PackedScene"` and save extension `scn` is picked up by
   `godot --headless --path <project> --import` on a fresh clone (no `.godot/`
   folder): the plugin is enabled in `project.godot`, so it is registered before the
   first-scan imports run. The `.vfx.import` file records `importer="sparkwright.vfx"`
   and a stable `uid`.
2. `load("res://fx/x.vfx")` returns a `PackedScene` at runtime and instantiates.
3. Editing the source file and running `--import` again reimports it.
4. A JSON syntax error fails the import with our message (`file:line: message`) and
   Godot's `Error importing` line; the editor keeps running.
5. **Gap found:** raising `_get_format_version()` does **not** trigger a reimport of
   already imported files, neither with `--import` nor in a full editor session. The
   `.import` file keeps the old `importer_version`. Workaround implemented in
   `plugin.gd`: after the first filesystem scan, the plugin compares each `.vfx`
   file's recorded `importer_version` with the importer's and calls
   `EditorFileSystem.reimport_files()` for stale ones; a Tools menu item reimports all
   effects. Verified: bumping the version reimports the file on the next `--import`.
6. Headless `--import` of one small file takes about 1.6 s wall time, dominated by
   editor startup.

Consequences for later milestones: the compiler version must be folded into
`IMPORTER_VERSION`, and `.vfx.import` files are committed like any other Godot import
file.
