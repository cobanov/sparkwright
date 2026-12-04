# sparkwright-godot-mcp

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

The packages are not on the npm registry yet. Install both from the
[latest release](https://github.com/cobanov/sparkwright/releases/latest):

```bash
npm install -g https://github.com/cobanov/sparkwright/releases/download/v0.2.0/sparkwright-godot-0.2.0.tgz https://github.com/cobanov/sparkwright/releases/download/v0.2.0/sparkwright-godot-mcp-0.2.0.tgz
```

Then point your MCP client at it:

```json
{
  "mcpServers": {
    "sparkwright": {
      "command": "sparkwright-mcp",
      "args": ["--root", "/path/to/your/godot/project"]
    }
  }
}
```

For Claude Code: `claude mcp add sparkwright -- sparkwright-mcp --root .`

From a clone of this repository, run the TypeScript source directly:
`node --conditions=development tools/mcp/src/server.ts --root <project>`.

Renders are much faster with the daemon running: `sparkwright daemon start`.

## Safety

- Every path is resolved inside `--root`; anything outside is refused.
- Effect files are data. Nothing in them is executed, and `shader: "custom"` paths must
  already exist in the project.
- Patches are atomic: on a stale revision, a schema error or a lint error nothing is
  written.
