# Sparkwright — Project Plan

> Working name. An agent-native VFX toolkit for Godot 4: a declarative effect format,
> a compiler to native Godot nodes, a render service so agents can see what they made,
> and a thin agent surface (CLI, MCP, skill) on top.
>
> Status: pre-M0 (nothing built yet). Written 2026-12-04.
> This file is the source of truth for scope and order. Change it by pull request, and
> record every reversed decision as an ADR in `docs/adr/`.

## 1. Vision

Game VFX is authored today in visual editors that agents cannot use and in binary or
engine-specific files that agents cannot safely edit. Sparkwright makes a VFX effect a
small, strictly validated text file that a human and an agent can both edit, that
compiles to plain Godot nodes, and that an agent can render and measure without a
person in the loop.

It is meant to be used for years, across Godot versions, by people who never talk to
an agent as well as by people who only do. That drives most of the decisions below:
a versioned format with migrations, one compiler implementation, no native binaries,
a conformance test corpus, and visual regression tests.

**First users and proving ground:** 3D action and top-down shooter games (the
maintainer's own). Effects that must work well first: hit sparks, muzzle flashes,
explosions, melee slashes, projectile trails, pickups, area telegraphs.

## 2. Design tenets

1. **The effect file is the only source of truth.** Everything in Godot (scenes,
   materials, animations) is generated from it and never edited by hand.
2. **Compile to native Godot.** No custom renderer, no runtime interpreter in the hot
   path. A compiled effect is ordinary nodes that work with Godot's lighting, post
   processing, culling and profiler.
3. **Describe intent, not engine properties.** The format says "burst of 24, cone of
   35 degrees, fades to red"; the compiler decides which Godot properties that means.
   The format must survive Godot changing its particle API.
4. **One implementation of each thing.** One compiler (GDScript, in the addon), one
   normative schema, one design guide that feeds both the docs and the agent skill.
5. **Make wrong edits hard, not just detectable.** Closed enums, fixed units, stable
   layer IDs, atomic patches, lint that names the layer and the fix.
6. **Agents get numbers, not just pictures.** Every render returns metrics (brightness
   over time, coverage, extent, estimated particle count) next to the images.
7. **VFX is more than particles.** Mesh layers with shaders, lights, camera shake and
   trails are first-class from the first format version.
8. **Boring technology, no build step for users.** Pure GDScript and shaders in the
   addon. Installing is copying a folder.

## 3. Non-goals

- A node-graph VFX editor (Niagara, VFX Graph). The format is layer-based and flat.
- A custom particle simulation or renderer. If Godot cannot do it natively and it
  cannot be done with a shader or a small procedural mesh, it is out of scope.
- 2D effects in v1. The format reserves a `space` field so 2D can be a later backend.
- Authoring textures or meshes. The project ships a library and procedural generators;
  it does not paint.
- Sound. A layer may emit a named audio cue for the game to handle; nothing more.
- Importing Effekseer, Unity or Unreal effects.

## 4. Architecture

```
                 ┌────────────────────────────────────────────┐
  human ───────► │  .vfx effect file (JSON, schema-validated) │ ◄─────── agent
  (editor dock)  └───────────────┬────────────────────────────┘   (file edit, CLI, MCP)
                                 │
                 ┌───────────────▼───────────────┐
                 │  Compiler (GDScript, addon)   │  validate → migrate → resolve params
                 │  + shader templates + library │  → build nodes → bake
                 └───────┬───────────────┬───────┘
                         │               │
          ┌──────────────▼───┐   ┌───────▼─────────────────────┐
          │ Import plugin    │   │ Render daemon (Godot process)│
          │ .vfx → PackedScene│  │ frames, contact sheet, GIF,  │
          └──────────┬───────┘   │ metrics                      │
                     │           └───────▲─────────────────────┘
          ┌──────────▼───────┐           │
          │ Runtime library  │   ┌───────┴─────────────────────┐
          │ spawn, pool,     │   │ CLI (TypeScript)            │
          │ params, budgets  │   │ validate, lint, patch,      │
          └──────────────────┘   │ render, stats, migrate      │
                                 └───────▲─────────────────────┘
                                         │
                                 ┌───────┴────────┐  ┌────────────────────┐
                                 │ MCP server     │  │ Skill + eval suite │
                                 │ (thin wrapper) │  │                    │
                                 └────────────────┘  └────────────────────┘
```

Three layers with different stability promises:

| Layer | Contents | Promise |
|---|---|---|
| **Spec** | Format schema, semantics document, conformance corpus | Strongest. Old files load forever. |
| **Engine side** | Compiler, runtime API, import plugin, shader library | Semver. Runtime API stable from 1.0. |
| **Agent side** | CLI, MCP tools, skill, evals | Can move fast; tool names stable from 1.0. |

## 5. Decisions

Each row becomes an ADR in `docs/adr/` when the repository is created. "Spike" means
the decision must be confirmed by a small experiment in M0 before code depends on it.

| # | Decision | Why |
|---|---|---|
| D1 | Compile to native nodes (`GPUParticles3D`, `MeshInstance3D`, `OmniLight3D`, `AnimationPlayer`) | Integrates with the engine; no renderer to maintain |
| D2 | Effect files use the extension `.vfx` with JSON content, imported by an `EditorImportPlugin` into a `PackedScene` | `load("res://fx/hit.vfx")` just works; reimport on save gives live preview for free. Godot reads only the last extension (`"a.vfx.json".get_extension()` is `json`), so a compound extension is not usable. **Spike.** |
| D3 | The compiler is GDScript inside the addon and is the only implementation | Same code in editor, game and render daemon; no drift |
| D4 | No GDExtension in v1 | No per-platform binaries, works on web export, survives engine upgrades |
| D5 | JSON Schema (draft 2020-12, restricted subset) is normative. The CLI validates with a standard library; the addon carries a small GDScript interpreter for the same subset. Both must pass one shared conformance corpus | Humans in the editor and agents in the CLI get the same answer |
| D6 | Integer format version in every file. Migrations are forward-only, chained and lossless. Tools read every past version and write only the current one | The core longevity promise |
| D7 | Unknown fields are errors in the core namespace. Anything under `ext.<vendor>` is preserved verbatim by every tool | Strict for agents, extensible for third parties |
| D8 | Layer types and shader templates are registries. Core ships a closed set; third parties register `vendor:type` | Extension without forking |
| D9 | Materials come from a closed set of shader templates. `shader: "custom"` with a `.gdshader` path is allowed and lint flags it | Agents stay on rails; humans keep an escape hatch |
| D10 | Timeline compiles to one `AnimationPlayer` with a `play` animation; a small runtime script on the root applies parameters through a generated binding table | Inspectable in the editor, scrub-able, no custom timeline engine |
| D11 | CLI and MCP server are TypeScript. The MCP server only wraps CLI functions. Contact sheets and metrics are produced inside the Godot render process | One tool language; minimal dependencies |
| D12 | Rendering goes through a long-running Godot daemon, not a process per render | Startup and shader compile cost |
| D13 | Code is MIT. Library assets are CC0 only, each with a provenance record | Matches Godot; no licensing questions for games that ship it |
| D14 | Developed against Godot 4.7. After 1.0: support the latest two stable minor versions, tested in CI. Forward+ and Mobile are first-class; Compatibility is best-effort with a published capability table | Sustainable for a small team |
| D15 | 3D only in v1 | Scope |
| D16 | All repository content is in English | Open-source reach |

## 6. Effect format

Rules:

- Units are fixed: seconds, meters, degrees.
- `keys` are in seconds on the layer's own clock. `over_life` is normalized 0–1 over a
  particle's life. Two names so the unit can never be confused.
- A scalar is either a number or `{ "min": a, "max": b }`.
- Colors are hex strings. HDR brightness is a separate `intensity` number.
- Every layer has a stable `id`. Patches and lint messages address layers by it.
- Textures and meshes are references: `lib:<id>` (shipped library), `proc:<generator>`
  (procedural) or `res://` (the game's own assets).
- `$name` binds a value to a declared parameter.

Example:

```json
{
  "format": 1,
  "id": "hit_spark_small",
  "duration": 0.6,
  "loop": false,
  "bounds_radius": 1.5,
  "params": {
    "tint":  { "type": "color", "default": "#ffb040" },
    "power": { "type": "float", "default": 1.0, "min": 0.5, "max": 3.0 }
  },
  "layers": [
    {
      "id": "flash", "type": "mesh", "start": 0.0, "duration": 0.08,
      "mesh": "lib:quad_billboard",
      "material": { "shader": "unlit_additive", "texture": "lib:glow_soft",
                    "color": "$tint", "intensity": 6.0 },
      "animate": {
        "scale": { "keys": [[0, 0.2], [0.03, 1.2], [0.08, 0.6]], "ease": "out_cubic" },
        "alpha": { "keys": [[0, 1], [0.08, 0]] }
      }
    },
    {
      "id": "sparks", "type": "particles", "start": 0.0,
      "emit": { "burst": 24, "shape": { "type": "cone", "angle": 35, "radius": 0.05 } },
      "lifetime": { "min": 0.25, "max": 0.5 },
      "motion": { "speed": { "min": 4, "max": 9 }, "gravity": [0, -12, 0],
                  "drag": 2.0, "align": "velocity" },
      "size": { "base": { "min": 0.03, "max": 0.06 }, "over_life": [[0, 1], [1, 0]] },
      "color": { "over_life": [[0, "#ffffff", 1], [0.3, "$tint", 1], [1, "#ff3000", 0]],
                 "intensity": 4.0 },
      "material": { "shader": "unlit_additive", "texture": "lib:spark_streak" },
      "max_particles": 32
    },
    {
      "id": "light", "type": "light", "start": 0.0, "duration": 0.12,
      "color": "$tint", "range": 3.0, "energy": { "keys": [[0, 3], [0.12, 0]] }
    }
  ]
}
```

Layer types:

| Type | Compiles to | Milestone |
|---|---|---|
| `particles` | `GPUParticles3D` + `ParticleProcessMaterial` (or a generated particle shader) | M1 |
| `mesh` | `MeshInstance3D` + template shader, animated uniforms | M1 |
| `light` | `OmniLight3D` with animated energy | M1 |
| `shake` | A signal the game's camera listens to | M7 |
| `trail` | Procedural ribbon mesh following a node | M7 |
| `beam` | Stretched mesh between two points | M7 |
| `decal` | `Decal` with animated fade | M7 |
| `cue` | A named signal (audio, gameplay hook) | M7 |

Shader templates for M1–M3: `unlit_additive`, `unlit_alpha`, `flipbook`, `dissolve`,
`scroll_distort`, `fresnel`. Blend mode is a compile-time `render_mode`, so the compiler
generates shader variants from templates and caches them by content hash.

Format evolution:

- Every field in the schema carries a stability tag: `stable` or `experimental`.
  Experimental fields may change between format versions; stable ones only through a
  migration.
- A change to the format needs: a schema change, a migration with tests, new
  conformance cases, and an entry in `spec/CHANGELOG.md`.
- Before 1.0 the format is version 0 and may break with a migration. At 1.0 it becomes
  version 1 and the forever-readable promise starts.

## 7. Compiler

Pipeline: parse → migrate to current format → schema validate → semantic lint →
resolve references and parameters → build node tree → attach timeline → return scene.

- **Capability gating.** A table maps features to engine version and renderer. A
  feature the target cannot do is a lint warning with the fallback that was applied,
  never a silent difference.
- **Particle backend choice.** `ParticleProcessMaterial` by default. A generated
  `shader_type particles` is used only for a named list of features it cannot express.
- **Emission.** A single burst is `one_shot` with `explosiveness = 1`. A rate is
  `amount = ceil(rate × max lifetime)`. Multiple bursts and rate changes are driven by
  the timeline (`emitting`, `amount_ratio`) or split into emitters.
- **Instancing mode.** `"instancing": "shared"` (M7) compiles a layer to one pooled
  emitter fed by `emit_particle()`, for effects spawned hundreds of times per second.
- **Determinism.** A compile is a pure function of the file, the library version and
  the engine version. Generated resources are named by content hash.

## 8. Runtime API

Small on purpose. Stable from 1.0.

```gdscript
var fx := Sparkwright.spawn(&"hit_spark_small", global_transform, { tint = Color.CYAN })
fx.stop(Sparkwright.STOP_SOFT)      # stop emitting, let living particles finish
fx.finished.connect(_on_fx_done)

Sparkwright.spawn_attached(&"muzzle_flash", $Muzzle)
Sparkwright.prewarm([&"hit_spark_small", &"explosion_medium"])   # at level load
Sparkwright.set_budget(max_live_effects = 200, quality = Sparkwright.QUALITY_HIGH)
```

Responsibilities: pooling and reuse, one-shot auto-release, soft and hard stop of
looping effects, parameter application, shader pre-warming to avoid first-spawn
hitches, a global budget with per-effect priority, and quality levels that scale
`max_particles`.

## 9. Godot editor integration

A ladder; each rung is useful alone.

1. **Import plugin** (M1). `.vfx` files appear as scenes; saving the file reimports.
2. **Preview dock** (M5). Plays the selected effect in a small viewport with the same
   stage presets the render service uses; scrub, loop, solo and mute layers.
3. **Parameter and lint panel** (M5). Edit declared `params` defaults; show lint.
4. **Structured layer editor** (after 1.0, if demand exists). Forms for layers, curve
   and gradient widgets. Writes the same file through the same patch operations the
   agent uses.

The editor never writes anything the CLI could not have written.

## 10. Render service

- A Godot project (`render/`) with stage presets: camera (`three_quarter`, `top_down`,
  `side`, `gameplay_far`), background (`dark`, `mid`, `bright`, `checker_ground`), a
  1 m capsule and a grid for scale, and a `WorldEnvironment` with glow on.
- Runs as a daemon that accepts jobs over a local socket. Falls back to one process per
  job where a daemon is not available.
- `--headless` uses the dummy renderer and produces no image. Linux needs a virtual
  display plus a GPU or lavapipe; macOS needs a real (small) window.
- Determinism: `--fixed-fps`, `use_fixed_seed` on every emitter, `interpolate` off,
  `preprocess` for looping effects, a few warm-up frames before capture.
- Outputs: PNG frames, a contact sheet with time labels (dense in the first 100 ms),
  GIF or WebM, before/after sheets for two revisions, and metrics per frame: mean
  luminance, coverage, screen-space extent in meters, plus analytic estimates of live
  particles and overdraw.

## 11. Agent surface

**CLI** (`sparkwright`): `validate`, `lint`, `patch`, `render`, `stats`, `migrate`,
`catalog`, `new`, `export`. Everything an agent can do, a person can do in a terminal.

**MCP tools** (eight; each wraps a CLI function):

| Tool | Parameters | Notes |
|---|---|---|
| `vfx_catalog` | `kind: texture\|mesh\|shader\|archetype`, `query?` | Returns IDs with small previews |
| `vfx_schema` | `layer_type` | Schema in pieces, never the whole thing |
| `vfx_create` | `id`, `archetype`, `params?` | Always starts from a template |
| `vfx_get` | `effect`, `layers?`, `resolved?` | Returns `rev` |
| `vfx_patch` | `effect`, `base_rev`, `ops[]` (max 8), `render?` | Atomic; writes nothing on error |
| `vfx_validate` | `effect` | Schema plus lint |
| `vfx_render` | `effect`, `mode`, `camera`, `background`, `solo?`, `compare_rev?` | Images plus metrics |
| `vfx_export` | `effect`, `project_path`, `dry_run` | Writes into a Godot project |

Error-proofing rules: enums instead of free strings; unknown IDs answered with the
nearest valid ones; edits only as patches addressed by layer `id` and path; stale
edits rejected by `base_rev`; lint messages that name the layer and the fix
("layer `smoke` produced 0 visible pixels", "lifetime exceeds effect duration").

Safety: the server reads and writes only inside the configured project root, never
executes scripts from an effect file, and `shader: "custom"` paths must already exist
in the project.

**Skill.** VFX design knowledge (anticipation, impact, dissipation; silhouette and
value; timing tables per effect class; readability at gameplay distance; performance
budgets), the edit–render–critique loop, and the rule to change one thing per
iteration. Generated from the same source as `docs/design-guide/`.

**Feedback loop.** Brief → structured target (beats, peak-brightness time, end time,
size) → create from archetype → render → critique against the checklist and the
metrics → one patch → before/after comparison → stop after five rounds and ask a
person. The critique runs in a separate context that sees the images and the brief but
not the effect file.

**Evals** (`evals/`). A fixed set of briefs with targets. A run has an agent produce
each effect; scoring combines metric conformance with a rubric-based visual review.
Run on every model or skill change and keep the results in the repository. This is how
"agent-native" is measured rather than claimed.

## 12. Asset library

The quality ceiling of agent-made effects is the library, so it is a product, not a
folder of leftovers.

- Textures: soft and hard glows, sparks and streaks, smoke and fire flipbooks, noise
  (perlin, voronoi, caustic), rings, slashes, cracks, gradients, masks.
- Procedural generators (`proc:`): noise, radial and linear gradients, SDF shapes.
- Meshes: billboard quad, ring, cone, cylinder, hemisphere, slash arcs, torus.
- Archetypes: complete, parameterized effects that `vfx_create` starts from.
- Every asset has an ID, tags, a preview and a provenance record (author, source,
  license). CC0 only. Target for the first public release: about 50 textures, 12
  meshes, 15 archetypes.

## 13. Repository layout

```
spec/                 normative schema, semantics, conformance corpus, CHANGELOG
addons/sparkwright/   compiler, runtime, import plugin, editor plugin, shader templates
library/              textures, meshes, archetypes, provenance
render/               Godot render project and daemon
tools/cli/            TypeScript CLI
tools/mcp/            MCP server (wraps the CLI core)
skills/               agent skill, generated from docs/design-guide
evals/                briefs, targets, scoring, recorded results
examples/             demo project with reference effects
docs/                 site source, design guide, ADRs
tests/                unit, conformance, golden-image tests
```

## 14. Quality

- **Unit tests** for the compiler and runtime, run headless in CI.
- **Conformance corpus** in `spec/tests/`: valid files, invalid files with the expected
  error, and one file per past format version that must still load.
- **Golden-image tests**: reference effects rendered in CI and compared with a
  perceptual threshold. This is what makes engine upgrades safe.
- **Performance budgets**: `stats` reports emitters, peak particles, estimated overdraw
  and draw calls; reference effects have ceilings checked in CI.
- **CI matrix**: supported Godot versions × Forward+ and Mobile.

## 15. Releases and compatibility

- Semantic versioning for the addon and the tools. The format has its own integer
  version.
- Addon published to the Godot Asset Library and as a GitHub release archive. CLI and
  MCP server published to npm. The skill ships as a folder and as a plugin.
- A deprecation lasts at least one minor release, with a lint warning that says what to
  use instead.

## 16. Open-source practice

- From the first public commit: `LICENSE` (MIT), `README`, `CONTRIBUTING`, a code of
  conduct, issue and pull-request templates, `SECURITY.md`.
- Format changes go through a short written proposal in `docs/rfcs/`.
- Maintainer decisions are ADRs. One page each: context, decision, consequences.
- A public roadmap that mirrors section 17.

## 17. Roadmap

Each milestone has an exit test. Do not start the next one until it passes.

**M0 — Foundations and spikes**
- Repository scaffold, license, CI skeleton, ADRs for D1–D16.
- Spikes: (a) `EditorImportPlugin` for `.vfx` producing a `PackedScene`; (b) offscreen
  deterministic render on macOS and on Linux CI with lavapipe; (c) five reference
  effects built by hand in `examples/` (hit spark, muzzle flash, explosion, slash,
  projectile trail); (d) shared emitter with `emit_particle()`.
- Exit: each spike has a written result; the reference effects exist and look right.

**M1 — Format v0 and compiler core**
- Schema, semantics document, conformance corpus, GDScript validator.
- Compiler for `particles`, `mesh`, `light`; timeline; parameters.
- Import plugin; runtime `spawn`, pooling, soft stop, prewarm.
- Exit: the five reference effects are re-expressed as `.vfx` files, match the
  hand-made versions side by side, and run in a real game.

**M2 — Render service and CLI**
- Render project, daemon, stage presets, sheets, metrics.
- CLI `validate`, `lint`, `render`, `stats`, `patch`, `migrate`.
- Golden-image tests in CI.
- Exit: one command turns a `.vfx` file into a labeled sheet and metrics in under two
  seconds warm; CI fails on a visual regression.

**M3 — Library and shaders**
- Texture and mesh library with provenance, procedural generators, six shader
  templates, fifteen archetypes, `catalog`.
- Exit: every archetype renders cleanly on all stage presets.

**M4 — Agent surface**
- Skill, MCP server, eval suite of about twenty briefs.
- Exit: an agent using only the skill and tools passes the agreed share of briefs
  without human help, and the result is recorded in `evals/`.

**M5 — Editor plugin**
- Preview dock, scrub, solo and mute, parameter and lint panel.
- Exit: a person can tune an agent-made effect without leaving the editor or opening
  the JSON.

**M6 — First public release (0.x)**
- Documentation site, Asset Library listing, npm packages, demo project, name and
  trademark check.
- Exit: a stranger installs it and gets an effect on screen in ten minutes from the
  README alone.

**M7 — Advanced layers**
- `trail`, `beam`, `shake`, `decal`, `cue`, shared-emitter instancing, quality levels,
  sub-emitters where Godot's are reliable.

**1.0**
- Format frozen as version 1 with the forever-readable promise; runtime API frozen;
  two Godot minor versions in CI; at least one shipped or publicly playable game uses it.

## 18. Risks

| Risk | Mitigation |
|---|---|
| The editor UI eats the project | Editor work is a ladder (section 9); rung 4 is after 1.0 |
| Format churn breaks users | Migrations and the conformance corpus from M1, not from 1.0 |
| Godot changes particle behavior between versions | Intent-level format, capability table, golden-image tests |
| Visual review by a model is unreliable | Metrics first; rubric review second; evals track both |
| GPU rendering in CI is flaky | lavapipe with perceptual thresholds; a small set of stable golden effects |
| Library contaminated by unclear licenses | CC0 only, provenance required, checked in CI |
| Single maintainer | ADRs, generated docs, small API surface, no native code |
| Agent tools drift from what people can do | MCP wraps the CLI; the editor uses the same patch operations |

## 19. Open questions

1. Final name. `sparkwright` had no Godot, GitHub or npm hits in a quick search on
   2026-12-04; do a proper check before M6.
2. Minimum Godot version at first release: 4.7 only, or 4.6 as well.
3. Whether the GDScript schema interpreter (D5) is hand-written or generated from the
   schema.
4. Whether looping effects need a separate `intro` / `loop` / `outro` structure in the
   format or whether `loop` plus soft stop is enough.
5. How parameters reach particle shaders per instance without breaking batching.
6. Web export: which features survive on the Compatibility renderer.

## 20. Facts checked on 2026-12-04 (Godot 4.7.2 stable, macOS)

Present in the engine, confirmed through `ClassDB`:

- `GPUParticles3D`: `use_fixed_seed`, `seed`, `amount_ratio`, `interp_to_end`,
  `trail_enabled`, signal `finished`, methods `emit_particle`, `request_particles_process`.
- `ParticleProcessMaterial`: `emission_curve`, `alpha_curve`, `radial_velocity_min`,
  `orbit_velocity_min`, `sub_emitter_mode`.
- `GeometryInstance3D.sorting_offset`; class `EditorImportPlugin`.
- `"a.vfx.json".get_extension()` returns `json`.

Not yet checked (do it in M0): import plugin behavior with a new extension, offscreen
rendering in CI, sub-emitter and trail reliability, behavior on the Compatibility
renderer.
