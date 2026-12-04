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

_Pending._
