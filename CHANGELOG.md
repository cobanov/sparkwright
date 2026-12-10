# Changelog

Releases of the addon, CLI, MCP server and skill. The `.vfx` format has its own
changelog in [spec/CHANGELOG.md](spec/CHANGELOG.md).

## 0.3.0 — 2026-12-11

- **Runtime hardening & production API**:
  - Pooled spawns now reset omitted parameters back to their declared defaults on reuse.
  - `SwEffect.set_beam(layer_id, from, to, world_space)` dynamically retargets beam endpoints at runtime alongside `animate.width`.
  - `SwEffect.speed_scale` scales timeline, particle and trail speed for slow-mo and hitstop.
  - `Sparkwright.max_pool_per_effect` (default 32), `Sparkwright.clear_pools()`, and bounded `SwEffect._variant_cache` (256 entries + `clear_variant_cache()`).
  - `prewarm()` suppresses cue/shake events while warming shaders and releases instances synchronously.
  - `min_quality` now suppresses `cue` and `shake` events as specified; soft-stopping particle-only effects no longer creates an empty `Tween`; `SwCameraShake` preserves external `h_offset`/`v_offset`; `register()` clears stale pools/shared hosts; unknown spawns log once.
- **Format & shader upgrades (format 0, optional experimental additions)**:
  - Particle `motion.orbit` (deg/s), `motion.turbulence` (3D curl noise), and `collision` (`bounce`/`hide` against `GPUParticlesCollision3D`).
  - `material.edge_intensity` for HDR dissolve/sweep edges without blowing out the body; runtime `sw_edge_color` instance uniform so `edge_color: "$param"` updates live.
  - New `distortion` shader template (screen-space heat haze / shockwave refraction).
  - `mesh` `animate.position` track; `SwCapabilities` renderer capability table (`forward_plus`, `mobile`, `compatibility`); NaN-safe billboard `cross()` guards; `unlit_alpha`/`dissolve` blend defaults aligned with spec; `SwStats` delayed-layer clock fix; `spec/semantics.md` §2 aligned with layer clock.
- **Library (63 textures, 25 archetypes)**:
  - 8 new HD CC0 VFX alpha-mask textures (`fire_tongue_hd`, `smoke_cloud_hd`, `rune_arcane_hd`, `ground_crater_hd`, `slash_energy_hd`, `electric_bolt_hd`, `shockwave_burst_hd`, `flare_starburst_hd`).
  - Upgraded 11 existing archetypes with HD textures, curl turbulence, orbit and `edge_intensity`.
  - Added 7 new archetypes: `explosion_large`, `smoke_column`, `telegraph_circle`, `telegraph_cone`, `hit_dirt`, `buff_loop`, `water_splash`.
- **Editor & Demos**:
  - Preview dock adds interactive mouse-drag orbit + scroll zoom, a live Quality selector, safe stats on invalid files, throttled file polling and `preprocess` reset on restart.
  - Showcase and Combat Range demos upgraded with ACES tonemapping, 3-point studio lighting, soft shadows, depth fog, reflective slate floor, floor particle collisions, interactive orbit/tint/slow-mo controls, live `set_beam()` laser turret and click-to-spawn combat testing.
- **CLI, MCP, Security & CI**:
  - Blocked prototype pollution in `vfx_patch` and `compare_rev` path traversal in `vfx_render`; added per-session auth token for the render daemon.
  - Fixed Windows path containment/`PATH` lookup and paths containing spaces in `renderOnce`.
  - Bundled archetypes in `sparkwright-godot` npm assets and fixed `dist/server.js` executable bit.
  - MCP `vfx_schema` and `vfx_render` now cover all 8 layer types and trail/choreography render flags (`position`, `move_to`, `yaw`, `mute`, `duration`, `size`).
  - Added Windows CI matrix for CLI/MCP and `.github/workflows/release.yml` for tag releases.
  - Compiler version bumped to 5.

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
