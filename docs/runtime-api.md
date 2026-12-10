# Runtime API

Enabling the plugin adds the `Sparkwright` autoload. Games use only this API and the
`SwEffect` nodes it returns; nothing else in the addon is public.

## Finding effects

Effects are found by file name: `res://**/hit_spark.vfx` has id `hit_spark`. The scan
skips `res://addons/` and folders starting with a dot. To scan other roots, set the
project setting `sparkwright/runtime/effect_paths` (a `PackedStringArray`). For effects
that are not `.vfx` files in the project, call `register`.

## `Sparkwright` (autoload)

| Call | Does |
|---|---|
| `spawn(id, xform := Transform3D.IDENTITY, params := {}) -> SwEffect` | Plays an effect at a world transform. Returns `null` if the id is unknown or the budget refused it, and always for `instancing: shared` effects (see below). |
| `spawn_attached(id, node, params := {}, offset := Transform3D.IDENTITY) -> SwEffect` | Plays an effect as a child of `node`, following it. Freed with `node` if the node goes away first. |
| `prewarm(ids, count := 1)` | Loads effects, fills their pools and draws each once so shaders compile at level load, not on first spawn. |
| `set_budget(max_live := 256, quality := QUALITY_HIGH)` | Caps live effects (lower `priority` is evicted first, oldest first among equals) and scales particle counts (`QUALITY_LOW` 35 %, `QUALITY_MEDIUM` 65 %, `QUALITY_HIGH` 100 %). Layers with a `min_quality` above the level are hidden and their `cue`/`shake` events suppressed. |
| `max_pool_per_effect := 32`, `clear_pools()` | Caps pooled idle instances per effect id and frees all pooled instances plus the particle material variant cache (call on level unload). |
| `request_shake(origin, strength, duration, frequency := 18.0, radius := 15.0)` | What a `shake` layer calls: adds trauma to every `SwCameraShake` in range and emits `shake_requested`. |
| `signal effect_cue(effect, name, data)` | A `cue` layer fired. `effect` is the `SwEffect`. |
| `signal shake_requested(origin, strength, duration, frequency, radius)` | A shake was requested, for games that move their cameras themselves. |
| `stop_all(mode := STOP_HARD)` | Stops every live effect. |
| `register(id, source)` | Maps an id to a `.vfx` path, a compiled scene path or a `PackedScene`. |
| `has_effect(id) -> bool`, `live_count() -> int`, `pooled_count(id := &"") -> int` | Introspection. |

Finished one-shot effects go back to a pool and are reused by the next `spawn`; do not
free them yourself.

## `SwEffect` (the root of every compiled effect)

| Member | Does |
|---|---|
| `play(params := {})` | Starts or restarts. `params` overrides the declared defaults. |
| `stop(mode := SwEffect.StopMode.SOFT)` | `SOFT` stops emitting and fades meshes and lights while living particles finish; `HARD` ends now. Use `Sparkwright.STOP_SOFT` / `STOP_HARD`. |
| `set_param(name, value)`, `get_param(name)` | Change a declared parameter while playing. Colors take `Color` or `"#rrggbb"`. Pooled spawns automatically reset omitted parameters back to defaults. |
| `set_beam(layer_id, from, to, world_space := false)` | Dynamically retargets a `beam` layer's endpoints at runtime (safe alongside `animate.width`). |
| `speed_scale` | Playback speed multiplier (`0.0` pauses, `< 1.0` slow-mo / hitstop, `> 1.0` fast-forward) across timeline, particles and trails. |
| `is_playing()`, `is_stopping()`, `get_time()` | State. |
| `signal cue(name, data)` | A `cue` layer of this effect fired. |
| `signal finished` | Emitted when a one-shot effect is completely done, or after a stop. |
| `effect_id`, `duration`, `loop`, `priority`, `bounds_radius`, `importance`, `layer_count` | Read-only values written by the compiler. |

A `.vfx` file can also be dragged into a scene like any `PackedScene`; it plays on
start (`autoplay`) and loops if the effect loops.

## Camera shake

`shake` layers move only cameras that opt in: add an `SwCameraShake` node as a child
of a `Camera3D`. It offsets the camera's `h_offset`/`v_offset` with noise, so it
works with any camera controller. `max_offset` (meters at full trauma) and
`sensitivity` (multiplier, 0 to ignore shakes) are exported; `trauma()` reads the
current amount.

## Shared instancing (experimental)

An effect with `"instancing": "shared"` is drawn by one hidden host instance whose
particle layers live in world space; every `spawn` pushes its burst into those
emitters with `emit_particle()`. That makes hundreds of spawns per second cost one
set of draw calls, at a price: `spawn` returns `null`, a spawn cannot be stopped,
moved or given its own parameters, and only particle layers with a burst are
allowed. Use it for bullet impacts and similar spam; keep `pooled` otherwise.

## Example

```gdscript
func _on_bullet_hit(pos: Vector3) -> void:
    Sparkwright.spawn(&"hit_spark", Transform3D(Basis(), pos), {tint = Color("#ffb040")})

func _on_fire() -> void:
    Sparkwright.spawn_attached(&"muzzle_flash", $Muzzle)

func _ready() -> void:
    Sparkwright.prewarm([&"hit_spark", &"muzzle_flash"], 4)
    Sparkwright.set_budget(200, Sparkwright.QUALITY_MEDIUM)
```
