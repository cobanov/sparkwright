# ADR 0004: No GDExtension in v1

- Status: Accepted
- Date: 2026-12-04
- Plan reference: D4, tenet 8

## Context

Native extensions need binaries per platform and architecture, break on web export
unless built specially, and must be rebuilt for engine API changes. Installing would
stop being "copy a folder".

## Decision

The addon is pure GDScript and shader code. No GDExtension before 1.0; revisit only
with a measured need that GDScript plus native nodes cannot meet.

## Consequences

- Works on every platform Godot exports to, including web.
- Hot paths (spawning, pooling) must be designed to keep work in native nodes; the
  shared-emitter spike measures whether GDScript is fast enough at the target rate.

## Spike (d): shared emitter versus one emitter per effect

_Pending._
