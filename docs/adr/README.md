# Architecture Decision Records

One page per maintainer decision: context, decision, consequences. An ADR is never
edited to reverse it; a new ADR supersedes it and both link to each other.

| ADR | Title | Status |
|---|---|---|
| [0001](0001-compile-to-native-nodes.md) | Compile to native Godot nodes | Accepted |
| [0002](0002-vfx-extension-and-import-plugin.md) | `.vfx` extension with JSON content, imported as a PackedScene | Accepted |
| [0003](0003-gdscript-compiler-single-implementation.md) | The GDScript compiler in the addon is the only implementation | Accepted |
| [0004](0004-no-gdextension.md) | No GDExtension in v1 | Accepted |
| [0005](0005-json-schema-normative.md) | JSON Schema (restricted 2020-12 subset) is normative | Accepted |
| [0006](0006-format-version-and-migrations.md) | Integer format version, forward-only lossless migrations | Accepted |
| [0007](0007-unknown-fields-and-ext-namespace.md) | Unknown core fields are errors; `ext.<vendor>` is preserved | Accepted |
| [0008](0008-registries-for-layers-and-shaders.md) | Layer types and shader templates are registries | Accepted |
| [0009](0009-closed-shader-templates.md) | Materials come from a closed set of shader templates | Accepted |
| [0010](0010-timeline-animationplayer.md) | Timeline compiles to one AnimationPlayer | Accepted |
| [0011](0011-typescript-cli-and-mcp.md) | CLI and MCP server in TypeScript; images and metrics made in Godot | Accepted |
| [0012](0012-render-daemon.md) | Rendering through a long-running Godot daemon | Accepted |
| [0013](0013-licensing-mit-and-cc0.md) | MIT code, CC0 assets with provenance | Accepted |
| [0014](0014-godot-version-and-renderer-support.md) | Godot version and renderer support policy | Accepted |
| [0015](0015-3d-only-v1.md) | 3D only in v1 | Accepted |
| [0016](0016-english-only.md) | All repository content in English | Accepted |
| [0017](0017-name-check.md) | Name check; npm packages are sparkwright-godot and sparkwright-godot-mcp | Accepted |
| [0018](0018-readability-reference.md) | Riot's VFX guide is the readability reference | Accepted |
| [0019](0019-erosion-gradient-maps-turbulence.md) | Erosion, gradient maps, distortion and turbulence stay in format 0 | Accepted |
| [0020](0020-screen-space-refraction.md) | Screen-space refraction as a closed template | Accepted |

Template for new ADRs: copy the structure of any file here; number sequentially.
