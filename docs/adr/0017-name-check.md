# ADR 0017: Name check and npm package names

- Status: Accepted (package names); project name open for the maintainer
- Date: 2026-12-04
- Plan reference: §17 M6 "name and trademark check"

## Context

The M6 check on 2026-12-04 searched the web, the npm registry and GitHub for
"Sparkwright":

- **npm `sparkwright` is taken** (version 0.1.0, modified 2026-11-12) by an unrelated
  project in the same field: game VFX as sprite sheets, with a CLI and an MCP server
  for coding agents. `sparkwright-mcp` was free.
- GitHub has several unrelated repositories with the name (an SDLC kit, a build
  system, a personal workbench), none for Godot VFX.
- No trademark, game or VFX studio named Sparkwright turned up in web search. This
  is not a registry search (USPTO, EUIPO); a maintainer should run one before 1.0.

## Decision

- Publish the tools as `sparkwright-godot` (CLI, command `sparkwright`) and
  `sparkwright-godot-mcp` (command `sparkwright-mcp`). Both names were free.
- Keep the project, addon and format names for 0.1. Whether to rename the project,
  given an agent-facing VFX tool with the same name on npm, is the maintainer's
  decision and is recorded as an open question.

## Consequences

- Install instructions and release tarballs use the new package names; commands are
  unchanged.
- If the project is renamed later, the `.vfx` extension and format stay valid; only
  names in docs, the plugin and the packages change.
