# sparkwright-mcp

MCP server for [Sparkwright](../../README.md). It exposes eight tools, each a thin
wrapper over the `sparkwright` CLI package:

| Tool | Does |
|---|---|
| `vfx_catalog` | Lists textures, meshes, shader templates and archetypes, with optional previews |
| `vfx_schema` | Schema of one layer type |
| `vfx_create` | New effect from an archetype |
| `vfx_get` | Effect with its `rev` (optionally some layers, or parameters resolved) |
| `vfx_patch` | Up to 8 ops, atomic, rejected on a stale `base_rev` |
| `vfx_validate` | Schema, lint and cost stats |
| `vfx_render` | Contact sheet or peak frame plus metrics; before/after with `compare_rev` |
| `vfx_export` | Copies an effect into a Godot project |

## Setup

Requirements: Node 22.18+, Godot 4.7 on `PATH` (or `SPARKWRIGHT_GODOT`), and a Godot
project with `addons/sparkwright` installed.

```json
{
  "mcpServers": {
    "sparkwright": {
      "command": "npx",
      "args": ["sparkwright-mcp", "--root", "/path/to/your/godot/project"]
    }
  }
}
```

From a clone of this repository, use `node tools/mcp/dist/server.js` after
`npm install && npm run build`, or run the TypeScript source directly with
`node --conditions=development tools/mcp/src/server.ts`.

For Claude Code: `claude mcp add sparkwright -- npx sparkwright-mcp --root .`

Renders are much faster with the daemon running: `npx sparkwright daemon start`.

## Safety

- Every path is resolved inside `--root`; anything outside is refused.
- Effect files are data. Nothing in them is executed, and `shader: "custom"` paths must
  already exist in the project.
- Patches are atomic: on a stale revision, a schema error or a lint error nothing is
  written.
