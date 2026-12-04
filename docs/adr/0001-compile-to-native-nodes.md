# ADR 0001: Compile to native Godot nodes

- Status: Accepted
- Date: 2026-12-04
- Plan reference: D1, tenet 2

## Context

A VFX toolkit can either run its own simulation and renderer, interpret an effect at
runtime, or generate ordinary engine objects. Our own renderer would duplicate
Godot's lighting, post processing, culling and profiling and would have to be
maintained across engine versions by a small team.

## Decision

The compiler turns an effect file into a tree of native nodes: `GPUParticles3D` with
`ParticleProcessMaterial` (or a generated particle shader), `MeshInstance3D` with a
template shader, `OmniLight3D`, and one `AnimationPlayer`. Nothing interprets the
effect in the hot path.

## Consequences

- Effects work with the engine's glow, fog, shadows, culling and profiler for free.
- The format can only express what native nodes plus shaders and small procedural
  meshes can do; anything else is out of scope (PLAN section 3).
- Godot changes to particle behavior affect us; mitigated by the intent-level format,
  the capability table and golden-image tests.

## Spike (c): five reference effects built by hand

Run on 2026-12-04, Godot 4.7.2, Forward+ on Metal (Apple M4 Pro).
Scenes: `examples/reference/*.tscn`, built by `examples/reference/build_reference.gd`
from native nodes only (`GPUParticles3D` + `ParticleProcessMaterial`,
`MeshInstance3D` + `StandardMaterial3D` or a small spatial shader, `OmniLight3D`, one
`AnimationPlayer` with a `play` animation). Contact sheets:
`examples/reference/sheets/`.

**Held.** All five effects (hit spark, muzzle flash, explosion, melee slash,
projectile trail) were built from native nodes, two small spatial shaders
(a velocity-stretched particle quad and a slash-arc reveal) and procedural CC0
textures. Nothing needed a custom renderer or runtime interpreter; the timeline fit in
one `AnimationPlayer` (ADR 0010). The first renders exposed real authoring mistakes
(muzzle pointing away from the camera, slash plane edge-on, sparks too thin, explosion
flash blown out, sparks washed to white by HDR intensity 6 under filmic tone mapping),
which is evidence for the plan's "agents get numbers and pictures" tenet: none of
these were visible in the scene file.

What the format must express that the section 6 example cannot yet:
[docs/spikes/m0-format-gaps.md](../spikes/m0-format-gaps.md).

Engine facts learned: `ParticleProcessMaterial.gravity` defaults to `(0, -9.8, 0)`, so
the compiler must always write gravity explicitly; HDR intensity above about 3
desaturates toward white with filmic tone mapping, so lint should warn on high
`intensity` with saturated colors; idle `GPUParticles3D` nodes still cost a draw call
(see ADR 0004), so pooled effects must be hidden when idle.
