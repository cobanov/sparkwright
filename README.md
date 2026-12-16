# Sparkwright

An agent-native VFX toolkit for Godot 4.

A Sparkwright effect is a small, strictly validated JSON file (`.vfx`) that a person
and an agent can both edit. It compiles to plain Godot nodes (`GPUParticles3D`,
`MeshInstance3D`, `OmniLight3D`, `Decal`, `AnimationPlayer`), and a render service turns it into
images and numbers so an agent can see and measure what it made.

> **Status:** 0.4.0. The format is version 0 and may change, always with a migration. Tested on Godot 4.7 (Forward+ and Mobile).
> See the [documentation](docs/index.md) and [PLAN.md](PLAN.md) for scope and roadmap.

[![Eight Arcana effects in Godot, including Glacier Choir, Prism Aegis, Moon Lotus and Twin Comets](docs/images/showcase.gif)](docs/arcana.md)

**[Arcana](docs/arcana.md)** · Explore 30 procedural effects in Godot 4.7 Forward+.
Run the gallery from a checkout of this branch. Use ←/→ to switch effects,
S for slow motion and B to toggle balanced rendering.

```sh
godot --headless --path examples --import
godot --path examples res://arcana/gallery.tscn
```

The gallery uses standalone 3D scenes. For phase timing in a `.vfx` file,
see [Eclipse Bloom and Prism Ward](docs/procedural-forms.md).
The [Thunderfall](docs/procedural-forms.md#thunderfall) and
[Four Forms](docs/element-forms.md) demos pair animated characters with effects.

**Try it without Godot:** the [latest release](https://github.com/cobanov/sparkwright/releases/latest)
has a showcase build for macOS (signed and notarized), Windows and Linux that tours
all 28 archetypes, plus a full tour video (`sparkwright-showcase-0.4.0.mp4`). Keys:
←/→ change effect, Drag/Wheel orbit camera, Space replay, T cycle tint, 1/2/3 playback speed,
A auto-advance, Q quality level, S spawn hundreds of shared-instancing sparks per second, H hide HUD.

![Archetype previews](docs/images/archetypes.png)

## Quickstart (Godot editor, about five minutes)

1. Download `sparkwright-addon-0.4.0.zip` from the
   [latest release](https://github.com/cobanov/sparkwright/releases/latest) and unzip
   it into your project's root folder. You now have `res://addons/sparkwright/`.
2. Open the project in Godot 4.7, then **Project → Project Settings → Plugins** and
   enable **Sparkwright**. This adds the `Sparkwright` autoload and the Sparkwright
   preview dock (top right).
3. In the FileSystem dock, open `addons/sparkwright/library/archetypes/`, right-click
   `impact_spark.vfx`, choose **Copy**, then paste it into a new folder `res://fx/`.
   Select the copy: the Sparkwright dock plays it. Try the camera and background
   menus, scrub the timeline and change `tint` on the **Params** tab; **Save as
   defaults** writes your values into the file.
4. Drag `res://fx/impact_spark.vfx` into a 3D scene that has a `Camera3D` looking at
   the origin, and press **F6**. The effect plays when the scene starts. Effects are
   made for a dark scene with glow: add a `WorldEnvironment` with a dark background
   and **Glow** enabled to see them as in the previews.
5. From code, spawn it anywhere (it is pooled and recycled for you):

   ```gdscript
   func _unhandled_input(event: InputEvent) -> void:
       if event is InputEventMouseButton and event.pressed:
           Sparkwright.spawn(&"impact_spark", Transform3D(Basis(), Vector3(0, 0.5, 0)), {tint = Color.CYAN})
   ```

   Effects are found by file name: `res://**/impact_spark.vfx` has id `impact_spark`.

Twenty-five archetypes ship in the library: buff_loop, campfire, comet, dissolve_out,
explosion_large, explosion_small, ground_slam, heal_aura, hit_dirt, impact_dust,
impact_spark, laser_beam, lightning_strike, magic_burst, muzzle_flash, pickup_sparkle,
portal_swirl, projectile_orb, shield_bubble, smoke_column, smoke_plume, sword_slash,
telegraph_circle, telegraph_cone and water_splash. Besides particles, meshes,
lights and screen-space distortion, effects can use dynamic beams (`set_beam`),
trails, decals, camera shake, particle orbit/turbulence/collisions and gameplay cues.
The [demo project](examples/) holds the studio showcase (`showcase/`, the main scene)
and an interactive tactical combat range (`demo/`), both built only on the public API.

## With an agent

Sparkwright is built so an agent can make and tune effects from a text brief:

- **CLI** (`tools/cli/`): `new`, `get`, `patch`, `validate`, `lint`, `stats`,
  `render` (labeled contact sheet plus metrics), `catalog`, `export`, `migrate`.
  Needs Node 22.18+ and Godot on `PATH` (or `GODOT=/path/to/godot`).

  ```bash
  node tools/cli/src/cli.ts new my_spark --archetype impact_spark --dir fx --project .
  node tools/cli/src/cli.ts render fx/my_spark.vfx --project .
  ```

- **MCP server** (`tools/mcp/`): the same operations as MCP tools; `vfx_render`
  returns the sheet image to the agent.
- **Skill** (`skills/sparkwright-vfx/`, or `sparkwright-skill-0.4.0.zip`): the edit
  loop, timing tables, budgets and checklist, generated from the
  [design guide](docs/design-guide/).

The [eval suite](evals/) records how well an agent does with only these: the
baseline run passed 13 of 20 briefs.

## Why

Game VFX is usually authored in visual editors that agents cannot drive, and stored in
engine-specific files that agents cannot safely edit. Sparkwright makes an effect:

- **one text file** that is the only source of truth,
- **compiled to native Godot**: works with Godot's lighting, post processing,
  culling and profiler, no custom renderer,
- **intent, not engine properties**: "burst of 24, cone of 35 degrees, fades to red",
- **measurable**: every render returns metrics next to the images.

## Repository layout

| Path | Contents |
|---|---|
| `spec/` | Normative schema, semantics, conformance corpus, format changelog |
| `addons/sparkwright/` | Compiler, runtime, import plugin, editor dock, shaders, library |
| `library/` | Generators and tools for the CC0 library assets |
| `render/` | Godot render project and daemon |
| `tools/cli/`, `tools/mcp/` | TypeScript CLI and MCP server |
| `skills/` | Agent skill (generated from `docs/design-guide/`) |
| `evals/` | Agent evaluation briefs and recorded results |
| `examples/` | Demo project with the reference effects |
| `docs/` | Documentation, design guide, ADRs, RFCs, spike results |
| `tests/` | Unit, conformance and golden-image tests |

## License

Code: [MIT](LICENSE). Library assets: CC0, each with a provenance record in
`addons/sparkwright/library/manifest.json`.
