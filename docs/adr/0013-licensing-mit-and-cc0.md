# ADR 0013: MIT code, CC0 assets with provenance

- Status: Accepted
- Date: 2026-12-04
- Plan reference: D13

## Context

Games ship the library assets. Any licensing ambiguity becomes the game's problem.
Godot itself is MIT.

## Decision

All code is MIT. Library assets (textures, meshes, archetypes) are CC0 only. Every
asset has a provenance record (`id`, `author`, `source`, `license`, `date`, `tool`)
next to it, and CI fails for an asset without one.

## Consequences

- Assets we generate ourselves are dedicated to CC0 by their contributors.
- Third-party CC0 assets must link to the original source.
- No CC-BY, even though it is permissive: attribution requirements burden shipping
  games.
