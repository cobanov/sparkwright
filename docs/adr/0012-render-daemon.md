# ADR 0012: Rendering through a long-running Godot daemon

- Status: Accepted
- Date: 2026-12-04
- Plan reference: D12, section 10

## Context

Starting Godot and compiling shaders costs seconds; an agent renders dozens of times
per effect. `--headless` uses the dummy renderer and produces no image.

## Decision

`render/` is a Godot project that runs as a daemon and accepts jobs over a local
socket (loopback only). Where a daemon is not available, one process per job is the
fallback. Capture uses a `SubViewport` inside a real (small) window with
`--fixed-fps`, fixed particle seeds and interpolation off.

## Consequences

- Warm renders avoid startup and shader compile costs.
- The daemon is a long-lived process to supervise (health check, restart on crash).
- Linux CI needs a virtual display plus GPU or lavapipe.

## Spike (b): deterministic offscreen rendering

_Pending._
