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
| `spawn(id, xform := Transform3D.IDENTITY, params := {}) -> SwEffect` | Plays an effect at a world transform. Returns `null` if the id is unknown or the budget refused it. |
| `spawn_attached(id, node, params := {}, offset := Transform3D.IDENTITY) -> SwEffect` | Plays an effect as a child of `node`, following it. Freed with `node` if the node goes away first. |
| `prewarm(ids, count := 1)` | Loads effects, fills their pools and draws each once so shaders compile at level load, not on first spawn. |
| `set_budget(max_live := 256, quality := QUALITY_HIGH)` | Caps live effects (lower `priority` is evicted first, oldest first among equals) and scales particle counts (`QUALITY_LOW` 35 %, `QUALITY_MEDIUM` 65 %, `QUALITY_HIGH` 100 %). |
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
| `set_param(name, value)`, `get_param(name)` | Change a declared parameter while playing. Colors take `Color` or `"#rrggbb"`. |
| `is_playing()`, `is_stopping()`, `get_time()` | State. |
| `signal finished` | Emitted when a one-shot effect is completely done, or after a stop. |
| `effect_id`, `duration`, `loop`, `priority`, `bounds_radius` | Read-only values written by the compiler. |

A `.vfx` file can also be dragged into a scene like any `PackedScene`; it plays on
start (`autoplay`) and loops if the effect loops.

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
