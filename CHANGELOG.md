# Changelog

Releases of the addon, CLI, MCP server and skill. The `.vfx` format has its own
changelog in [spec/CHANGELOG.md](spec/CHANGELOG.md).

## Unreleased

- **Shading and motion (ADR 0019)**: material `erosion` (shapes burn away by
  density instead of fading as a whole), `gradient_map` (color from a ramp indexed
  by density, with `$param` stops), `distort` (one or two panning noise layers) on
  every template; flipbooks crossfade between frames (`flipbook.blend`, default
  on); `motion.turbulence` and `motion.orbit`; `animate.erosion` on meshes and
  beams. All experimental in format 0, no migration.
- Lint warns when a fire, smoke or magic layer fades out by alpha alone, and checks
  the new fields.
- `campfire` and `magic_burst` rewritten: irregular flare-ups, few big and many
  small elements, anticipation and a lingering tail. Fire and smoke layers of
  `explosion_small`, `ground_slam`, `impact_dust`, `impact_spark`, `muzzle_flash`,
  `smoke_plume` and the examples erode.
- Design guide and skill: erosion versus fade, gradient-map color design, flow,
  turbulence and orbit; new recipes for campfire and spell release.
- The compiler version is now 5 (flipbook sampling moved to the fragment shader);
  imported effects reimport. Golden images regenerated.
- **Refraction (ADR 0020)**: shader template `refract` bends the scene behind a layer
  by a set number of meters, as heat haze (panning noise) or a shockwave (radial),
  with an optional color fringe (`chroma`). Experimental in format 0.
- New archetype `emp_pulse`: a charging core with crackling arcs, a chromatic air
  wave, a ground ring, arcs across the area, sparks and ozone smoke.
- Dressing on existing archetypes: air and ground shockwaves and heat haze on
  `explosion_small` (plus burning chunks with smoke trails), heat haze on `campfire`,
  bending air before and a shockwave at the release of `magic_burst`, crackling arcs,
  a chromatic ring and ozone smoke on `lightning_strike`.

## 0.2.0 — 2026-12-04

- **Readability (ADR 0018)**: Riot's public League of Legends VFX guide is the
  design reference. New experimental hints `importance`, `area` and layer `role`;
  lint checks for primary versus secondary, complementary hues, extremes, popping,
  lingering, linear bursts, loudness per importance and honest areas; `render`
  reports `attack_s`, `half_life_s`, `linger_s` and `area_fill`. Every archetype
  carries the hints and passes the checks. Design guide, checklist, skill and eval
  rubric rewritten around the rules.
- **Showcase**: `examples/showcase/` tours all 18 archetypes with keys for replay,
  quality level and shared-instancing spam; it is the examples project's main scene.
  The release ships builds for macOS (signed, notarized), Windows and Linux, and a
  video.
- Effects carry `importance` and `layer_count` from the file.
- Fix: decal emission ignored the texture's alpha, so a decal with `emission` glowed
  as a full square. The compiler version is now 4; imported effects reimport.
- Fix: a `cue` or `shake` at time 0 fired twice on the first play.
- CLI and archetype renders no longer wait forever when Godot hangs on exit.

## 0.1.0 — 2026-12-04

First public release. Godot 4.7, Forward+ and Mobile.

- **Format 0**: schema, semantics, conformance corpus; `particles`, `mesh` and
  `light` layers; parameters; timeline tracks; migrations framework.
- **Compiler and import plugin**: `.vfx` imports as a `PackedScene` of native nodes.
- **Runtime**: `Sparkwright` autoload with spawn, attached spawn, pooling, soft and
  hard stop, prewarm, budget and quality levels.
- **Editor**: preview dock with stage presets, transport, scrub, layer mute and solo,
  parameter editing with save, lint and stats.
- **Render service**: deterministic offscreen render, stage presets, contact sheets,
  metrics, daemon (warm renders in about 1-2 s).
- **CLI** (`sparkwright`): validate, lint, stats, render, patch, get, migrate,
  catalog, new, export, schema, daemon.
- **MCP server** (`sparkwright-mcp`): eight `vfx_*` tools.
- **Experimental (M7)**: `beam`, `trail`, `decal`, `shake` and `cue` layers,
  `SwCameraShake`, `effect_cue` signal, per-layer `min_quality`, particle
  sub-emitters, and shared instancing for effects spawned hundreds of times per
  second.
- **Library**: 55 textures, 12 meshes, 7 shader templates, 18 archetypes, all CC0
  with provenance.
- **Agent skill** and design guide; **eval suite** of 20 briefs with a recorded
  baseline (13/20 passed).
- **CI**: unit and conformance tests, render smoke test, golden images (Forward+ and
  Mobile on lavapipe), every archetype on every stage preset.

Not done in this release: the npm registry packages and the Godot Asset Library
listing (both need maintainer accounts); install from the GitHub release instead.
