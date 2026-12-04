# Sparkwright

An agent-native VFX toolkit for Godot 4.

A Sparkwright effect is a small, strictly validated JSON file (`.vfx`) that a person
and an agent can both edit. It compiles to plain Godot nodes (`GPUParticles3D`,
`MeshInstance3D`, `OmniLight3D`, `AnimationPlayer`), and a render service turns it into
images and numbers so an agent can see and measure what it made.

> **Status:** early development (pre-0.1). The format is version 0 and may change
> with a migration. See [PLAN.md](PLAN.md) for scope and the roadmap.

## Why

Game VFX is usually authored in visual editors that agents cannot drive, and stored in
engine-specific files that agents cannot safely edit. Sparkwright makes an effect:

- **one text file** that is the only source of truth,
- **compiled to native Godot** — works with Godot's lighting, post processing,
  culling and profiler, no custom renderer,
- **intent, not engine properties** — "burst of 24, cone of 35 degrees, fades to red",
- **measurable** — every render returns metrics next to the images.

## Repository layout

| Path | Contents |
|---|---|
| `spec/` | Normative schema, semantics, conformance corpus, changelog |
| `addons/sparkwright/` | Compiler, runtime, import plugin, editor plugin, shaders |
| `library/` | CC0 textures, meshes, archetypes with provenance |
| `render/` | Godot render project and daemon |
| `tools/cli/`, `tools/mcp/` | TypeScript CLI and MCP server |
| `skills/` | Agent skill |
| `evals/` | Agent evaluation briefs and recorded results |
| `examples/` | Demo project with the reference effects |
| `docs/` | Design guide, ADRs, RFCs |
| `tests/` | Unit, conformance and golden-image tests |

## License

Code: [MIT](LICENSE). Library assets: CC0, each with a provenance record.
