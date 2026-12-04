# ADR 0014: Godot version and renderer support policy

- Status: Accepted
- Date: 2026-12-04
- Plan reference: D14

## Context

A small team cannot test every Godot version and renderer.

## Decision

Develop against Godot 4.7. After 1.0, support the latest two stable minor versions,
each tested in CI. Forward+ and Mobile are first-class; Compatibility is best-effort
with a published capability table.

## Consequences

- The compiler's capability table records per-feature support by version and
  renderer; unsupported features become lint warnings with the applied fallback.
- CI matrix: supported versions × Forward+ and Mobile.

## Note from spike (b), 2026-12-04

Forward+, Mobile and Compatibility all render `GPUParticles3D` effects
deterministically on macOS, but differ visibly: Mobile has lower HDR headroom and
weaker glow, Compatibility shows background colors brighter and delays particles by
one frame. The first published capability table entries come from these findings.
