# Sparkwright documentation

Sparkwright is an agent-native VFX toolkit for Godot 4: effects are small JSON files
(`.vfx`) that compile to native Godot nodes and render to images and metrics.

![Archetype previews](images/archetypes.png)

## Start

- [Quickstart](../README.md#quickstart-godot-editor-about-five-minutes): install the
  addon and get an effect on screen.
- [Editor](editor.md): the import plugin and the preview dock.
- [Runtime API](runtime-api.md): `Sparkwright.spawn`, pooling, budget, quality, stopping.
- [Working with an agent](agents.md): CLI, MCP server, skill, the edit loop.

## Making effects

- [Design guide](design-guide/README.md): principles, timing, building blocks,
  performance budgets, the edit loop and the checklist. The agent skill is generated
  from it.
- [Format semantics](../spec/semantics.md) and the
  [schema](../spec/schema/effect-0.schema.json): what every field means.
- [Format changelog](../spec/CHANGELOG.md) and [migrations](../spec/README.md).
- [Library](../library/README.md): CC0 textures, meshes, shader templates and
  archetypes, each with provenance.

## Project

- [Plan and roadmap](../PLAN.md)
- [Architecture decisions](adr/README.md) and [RFCs](rfcs/README.md) for format changes
- [Spike results and format gaps](spikes/m0-format-gaps.md)
- [Eval suite and results](../evals/README.md)
- [Golden-image tests](../tests/golden/README.md)
- [Changelog](../CHANGELOG.md), [contributing](../CONTRIBUTING.md),
  [security](../SECURITY.md)
