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

_Pending._
