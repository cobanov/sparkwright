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

Run on 2026-12-04, Godot 4.7.2, Forward+ on Metal, Apple M4 Pro, 1280×720 window.
Code: `render/bench/shared_emitter_bench.gd`. Raw results:
`docs/spikes/shared-emitter-2026-12-04.jsonl`. The effect is the hit-spark burst
(24 particles, 0.5 s lifetime). Means over 6 s after 1 s warm-up; CPU times are per
frame (spawn = GDScript spawning cost; render CPU = viewport render plus frame
setup on the CPU).

| Mode | Spawns/s | Spawn CPU ms | Render CPU ms | Draw calls | Nodes |
|---|---|---|---|---|---|
| one emitter per effect (instantiate, free on `finished`) | 200 | 0.106 | 0.254 | 102 | 108 |
| pooled emitters (`restart()`) | 200 | 0.007 | 0.090 | 129 | 133 |
| shared emitter (`emit_particle()`) | 200 | 0.011 | 0.041 | 1 | 5 |
| per effect | 1000 | 0.336 | 0.978 | 502 | 518 |
| pooled | 1000 | 0.021 | 0.341 | 629 | 633 |
| shared | 1000 | 0.041 | 0.042 | 1 | 5 |
| per effect | 3000 | 1.688 | 5.291 | 1528 | 1587 |
| pooled | 3000 | 0.090 | 1.880 | 1879 | 1883 |
| shared | 3000 | 0.115 | 0.046 | 1 | 5 |

**Held.** At the target 200 spawns per second every mode costs well under a
millisecond of CPU, so pure GDScript is fast enough; no GDExtension is needed. The
shared emitter scales flat (1 draw call, ~0.05 ms render CPU even at 3000/s, i.e.
72 000 particles per second through `emit_particle()` from GDScript), while
per-effect emitters grow linearly in draw calls and render CPU.

Findings for the runtime (M1) and shared instancing (M7):

1. `emit_particle()` works while the emitter's `emitting` is `false`; the shared
   emitter then produces only the particles we push. Position and velocity flags are
   honored; the process material still applies gravity, damping, scale and color
   ramps.
2. Pooled emitters that have finished still cost one draw call each (129 draw calls
   for a 129-emitter pool at 200/s). The pool must set `visible = false` on idle
   instances.
3. The default (per-effect, pooled) instancing is fine for normal rates; `"shared"`
   instancing is worth it for effects spawned hundreds of times per second. It can
   only cover particle layers: mesh, light and timeline layers stay per instance.
4. GPU time could not be measured: `viewport_get_measured_render_time_gpu` returned 0
   on Metal. Frames were capped near 88 fps even with `--disable-vsync` (driver-level
   sync), so frame time is not a useful signal on this machine; CPU times and draw
   calls are. A GPU measurement on Linux/Vulkan is left for the CI performance job.
