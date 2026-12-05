# Semantics of format 0

The schema says which documents are well formed. This document says what a well
formed document means. Where the compiler and this text disagree, this text is
right and the compiler has a bug.

## 1. Conventions

- **Units.** Time in seconds, distance in meters, angles in degrees, speeds in
  meters per second, angular speeds in degrees per second.
- **Axes.** Godot's: +Y is up, −Z is forward, +X is right. An effect that has a
  direction (a muzzle flash, a slash, a cone of sparks) is authored so that its
  "forward" is −Z or its "out of the surface" is +Y, and the game orients the
  effect with the spawn transform. Reference: `muzzle_flash` fires along −Z,
  `hit_spark` sprays along +Y (the surface normal).
- **Scalar.** A number, or `{ "min": a, "max": b }` meaning a uniform random
  value in `[a, b]` drawn per particle (inside particles) or per spawn (elsewhere).
  `min` must not exceed `max` (lint error).
- **Vec3.** `[x, y, z]`.
- **Color.** `#rrggbb` or `#rrggbbaa` in sRGB. Brightness above 1 is a separate
  `intensity` multiplier applied **in linear space** after the sRGB color is
  converted to linear. `intensity: 4` makes a color four times as bright in the
  linear HDR buffer, which glow then picks up. (Godot's `StandardMaterial3D`
  applies an over-range albedo before the sRGB conversion, which is not the
  same; Sparkwright does not follow that.)
- **References.** `lib:<id>` names an asset in the shipped library
  (`addons/sparkwright/library/manifest.json`), `proc:<generator>` a procedural
  texture or mesh, and `res://...` an asset in the game project. References that
  do not resolve, or that resolve to the wrong kind of resource, are errors.
  `res://` paths must not contain `..`.
- **Parameters.** A string `"$name"` in a place that accepts a parameter
  reference binds the value to the declared parameter `name`. The declared
  `default` is used when the game does not pass the parameter. Referencing an
  undeclared parameter is an error; declaring one that is never referenced is a
  warning.

## 2. Two clocks

- **`keys`** (in `animate`, `energy`, …) are `[time, value]` pairs in seconds on
  the **effect clock**: time 0 is when `play()` is called, for every layer,
  regardless of the layer's `start`. Keys must be in ascending time order. Before
  the first key the first value holds; after the last key the last value holds.
  `ease` applies to every segment of the track: the value goes from one key to the
  next along that easing curve. `hold` jumps at each key.
- **`over_life`** is normalized particle age: 0 at birth, 1 at death. It appears
  only inside particle layers (`size.over_life`, `color.over_life`).

The two names never mix, so an agent cannot confuse seconds with fractions.

> The effect clock was chosen over a per-layer clock because the reference effects
> are authored as one timeline (flash at 0, smoke at 0.03…), and keys that line up
> across layers are easier to read and to patch.

## 3. Effect

| Field | Meaning |
|---|---|
| `format` | Format version of this file. `0` until 1.0. |
| `id` | Effect identifier; the file name without `.vfx` should match (lint warning). Games spawn effects by id. |
| `duration` | Length of the authored timeline in seconds. For one-shot effects the effect is *finished* when the timeline has ended **and** the last particle has died (see §7). |
| `loop` | If true the timeline repeats every `duration` seconds until stopped. |
| `bounds_radius` | Radius in meters of a sphere around the origin that contains everything the effect draws. Used for culling; too small makes particles disappear while visible (lint warning with the estimated travel). Default 1.5. |
| `instancing` | *Experimental.* `pooled` (default): every spawn gets its own node tree, recycled through a pool. `shared`: every spawn of the effect feeds one set of world-space emitters through `emit_particle()`; spawns return no node and cannot be stopped or parameterized one by one. For effects spawned hundreds of times per second. Particles layers with a burst only, no sub-emitters (lint errors). |
| `importance` | *Experimental.* How much the effect matters to gameplay: `ambient`, `basic`, `defensive`, `damage`, `major`, `ultimate`. No effect on compiling; lint checks size, opacity and saturation against it (§11). |
| `area` | *Experimental.* The gameplay area the effect stands for, on the ground plane around the origin: `{shape: "circle", radius}` (default shape) or `{shape: "rect", size: [width along X, length along −Z]}`, meters. No effect on compiling; lint and render check that it is shown honestly (§11). |
| `priority` | 0–100, default 50. When the runtime budget is full, a new effect evicts the oldest live effect of lower or equal priority, or is refused. |
| `tags` | Free-form strings for catalogs and search. |
| `params` | Declared parameters (`color` or `float`) with `default` and, for floats, optional `min`/`max`. |
| `layers` | Ordered list of layers. Order does not affect drawing (see `sort`). |
| `ext` | Vendor extensions, preserved verbatim by every tool, ignored by the core compiler. |

## 4. Common layer fields

| Field | Meaning |
|---|---|
| `id` | Stable identifier, unique in the effect. Patches and lint messages address layers by id. |
| `type` | `particles`, `mesh`, `light`, `beam`, `trail`, `decal`, `shake`, `cue`, or `vendor:type` from a registry. |
| `start` | Effect-clock time at which the layer starts. Default 0. |
| `duration` | How long the layer is active. Default: until the end of the effect. A mesh or light is hidden outside `[start, start + duration)`. A particle layer with a `rate` emits during that window; a burst ignores it. |
| `transform` | `position` (vec3), `rotation` (vec3, Euler degrees applied in Y, X, Z order as Godot does), `scale` (number or vec3), relative to the effect origin. |
| `sort` | Draw-order bias among transparent layers (Godot `sorting_offset`): higher draws later (on top). Default 0. |
| `enabled` | `false` skips the layer at compile time. Default true. |
| `role` | *Experimental.* `primary` (the element that carries the gameplay message) or `secondary` (theme and richness). No effect on compiling; lint compares them (§11). |
| `min_quality` | *Experimental.* `low` (default), `medium` or `high`: the lowest runtime quality level (`Sparkwright.set_budget`) that shows the layer. Below it the layer stays compiled but draws nothing (render layers and light cull mask 0) and its events do not fire. |

## 5. `particles`

Compiles to `GPUParticles3D` with a `ParticleProcessMaterial` and a generated
draw shader.

**Emission.** Exactly one of `burst` and `rate` (lint error otherwise).

- `burst: N` emits N particles at `start`. `burst: {count, over}` spreads them
  evenly over `over` seconds. Compiled as `one_shot`, `amount = N`,
  `explosiveness = 1 − over / lifetime.max`.
- `rate: R` emits R particles per second from `start` for the layer's duration.
  Compiled as `amount = ceil(R × lifetime.max)`.
- `max_particles` caps the amount (a warning when the cap removes particles). The
  runtime quality level further scales the live count through `amount_ratio`.
- `shape`: `point` (default); `sphere` and `sphere_surface` (`radius`); `box`
  (`size` = full extents); `ring` (`radius`, `inner_radius`, in the XZ plane);
  `cone` (`angle` = half angle in degrees, `radius` of the base disc).
- `direction` (default `[0, 1, 0]`) and `spread` (half angle in degrees, default
  0) give the initial velocity direction. For `cone`, `angle` is the spread.
- `space`: `local` (default) particles move with the effect; `world` particles stay
  where they were born, which is what a trail behind a moving node needs.

**Life and motion.**

- `lifetime`: scalar, seconds.
- `motion.speed`: initial speed along the emission direction. Default 0.
- `motion.gravity`: constant acceleration, vec3, **default `[0, 0, 0]`**. Godot's
  engine default of −9.8 is never applied implicitly.
- `motion.drag`: linear damping in m/s² (speed decreases by `drag` per second
  until it reaches zero), Godot's `damping`.
- `motion.radial_speed`: meters per second away from the emitter origin, added to the launch velocity; negative values pull particles inward.
- `motion.spin`: angular velocity of the billboard, degrees per second.
- `motion.inherit_velocity`: fraction of the emitter's velocity given to new
  particles (only meaningful with `space: world`).
- `motion.align: velocity` orients each particle along its velocity and stretches
  it by `motion.stretch` (default 4) times its speed-dependent length; used for
  sparks and streaks. Otherwise particles face the camera.
- `rotation`: initial billboard rotation, scalar degrees (`{min: 0, max: 360}` for
  random).
- `motion.turbulence` *(experimental)*: `{strength, scale, speed, over_life}`.
  Each frame the particle's velocity direction is blended toward a curl noise
  field by `strength` (0–1, or `{min, max}` per particle); its speed is kept.
  `scale` is the noise feature size in meters (default 1, at least 0.25 is
  honored), `speed` (vec3, m/s, default zero) drifts the field, `over_life`
  multiplies the strength over the particle's life. Compiled to Godot's particle
  turbulence (influence, noise scale and speed converted from meters). The blend is
  per frame, so its effect depends on the frame rate; tuned at 60 fps.
- `motion.orbit` *(experimental)*: degrees per second around the layer's Y axis
  through the emitter origin, counter-clockwise seen from +Y; scalar or `{min,
  max}`. Compiled to `orbit_velocity` restricted to Y. Values below 3.6 (0.01
  turns/s) have no effect in Godot (lint warning).

**Appearance.**

- `size.base`: scalar, particle size in meters. Default 0.1.
- `size.over_life`: `[[age, multiplier], ...]`, multiplied with `base`.
- `color.base`: color (or parameter) for every particle.
- `color.over_life`: `[[age, color, alpha], ...]` gradient. Color stops may be
  parameters. Multiplied with `base` when both are present.
- `color.intensity`: HDR multiplier, number or parameter.
- `material`: see §8. Default `{ "shader": "unlit_additive" }`.
- `mesh`: draw mesh, default `lib:quad`. Quads are camera-facing.
- `sub_emitter` *(experimental)*: `{layer, on, amount, frequency, keep_velocity}`.
  Each particle of this layer spawns particles of the named particles layer:
  `on: end` emits `amount` (default 1) when the particle dies, `on: constant`
  emits `frequency` (default 10) per second while it lives. The target must be a
  `space: world` particles layer, must not have a sub-emitter of its own, and
  never emits by itself; its `emit` count is its particle budget. The effect
  finishes when the last sub-particle has died.
- `seed`: random seed. Default: a stable hash of `effect id / layer id`, so a
  compile is deterministic and two layers never share a sequence.

## 6. `mesh` and `light`

**`mesh`** compiles to a pivot `Node3D` (carrying `transform`) with a
`MeshInstance3D` child.

- `mesh`: a reference, or a procedural mesh `{ "proc": "arc" | "ring" | "disc" |
  "quad" | "cylinder" | "cone" | "hemisphere" | "torus", ... }`. Arcs lie in the
  XZ plane, centred on −Z; their UV.x runs along the arc (0 at the tail, 1 at the
  head) and UV.y across it.
- `size`: number or vec3, scales the mesh.
- `billboard`: `none` (default), `camera` (faces the camera; `animate.rotation`
  rolls it around the view axis), `y_axis` (turns around Y to face the camera).
- `animate`: tracks on the effect clock. `scale` (number or vec3), `alpha`
  (0–1, multiplies the material alpha), `intensity` (multiplies the material
  intensity), `color` (tints), `progress` (template input, e.g. `sweep` head
  position or `dissolve` amount), `rotation` (degrees: roll for `camera`
  billboards, rotation around local Y otherwise), `erosion` *(experimental, 0–1,
  needs `material.erosion`)*.

**`light`** compiles to an `OmniLight3D`.

- `color` (default white), `range` (meters, number or parameter, default 3),
  `energy` (number, parameter, or a `keys` track), `shadows` (default false).

## 6a. `beam`, `trail` and `decal` *(experimental)*

**`beam`** compiles to a pivot (`transform`), an axis node placed at `from` and
turned so its Y axis points at `to`, and a `MeshInstance3D` quad that spans the
distance and turns around that axis to face the camera.

- `from` (default origin), `to`: end points in the layer's space, meters.
  Equal points are a lint error.
- `width`: meters, default 0.2. UV.x runs across the beam and UV.y along it, so a
  `scroll_distort` template with a `scroll` in V flows along the beam.
- `animate`: `alpha`, `intensity`, `color`, `erosion` as for meshes; `width`
  (multiplier of `width`) and `progress` (template input, as for meshes).

**`trail`** draws a ribbon behind the effect while it moves (`SwTrail`, an
`ImmediateMesh` rebuilt every frame in world space). A still effect draws nothing.

- `lifetime`: seconds a point lives; the trail's length in time.
- `width`: meters at the head. `width_over_length` and `alpha_over_length` are
  curves from head (0) to tail (1); defaults taper and fade to 0.
- `align`: `camera` (default, the ribbon faces the camera) or `flat` (lies in the
  layer's XZ plane). `max_points` caps the points kept (default 64).
- The trail records only while the layer is active; a soft stop stops recording
  and lets the existing points age out; a hard stop and `play()` clear it.

**`decal`** compiles to a `Decal`, projecting down the layer's −Y axis.

- `texture` (alpha is the mask), `size` (`[x, depth, z]` meters, or a number for
  `[n, 1, n]`), `color` (tint), `emission` (glow of the texture, default 0).
- `animate`: `alpha`, `scale`, `emission`. A soft stop fades the decal out.
- Decals draw in Forward+ and Mobile only (lint info).

## 6b. `shake` and `cue` *(experimental)*

Event layers draw nothing; they fire once at `start` on every pass of the
timeline. Events at the same time fire in layer order.

**`shake`** adds trauma to every camera that has an `SwCameraShake` child.
`strength` (0–1 at the source) falls off linearly to zero at `radius` meters
(default 15) and decays over `duration` (default 0.3 s); `frequency` (Hz,
default 18) sets the noise speed. The runtime also emits
`shake_requested(origin, strength, duration, frequency, radius)` for games with
their own camera code.

**`cue`** emits `cue(name, data)` on the effect and `effect_cue(effect, name,
data)` on the runtime, so gameplay code can play sounds, rumble a controller or
spawn decals of its own at the right moment. `sound` (an `AudioStream` in the
project; missing is a lint error) is played by an `AudioStreamPlayer3D` at the
layer's position, `volume_db` default 0.

## 7. Playback, finishing and stopping

- `play()` restarts every layer from effect time 0.
- A one-shot effect is **finished** at
  `max(duration, max over particle layers of (last emission time + lifetime.max))`.
  The runtime then returns it to the pool and emits `finished`.
- A looping effect never finishes by itself. **Soft stop** stops all emission,
  fades meshes and lights to zero over 0.15 s, lets living particles complete their
  lives, then finishes. **Hard stop** hides everything and finishes immediately.
- Lint warns when a particle lifetime extends past `duration` of a one-shot
  effect, because `finished` then arrives later than `duration` suggests.

## 8. Materials

`material.shader` picks a template; every template draws unlit and is
double-sided.

| Template | Blend | Inputs |
|---|---|---|
| `unlit_additive` | add | `texture`, `color`, `intensity` |
| `unlit_alpha` | alpha | `texture`, `color`, `intensity` |
| `flipbook` | `blend` (default add) | `texture`, `flipbook {columns, rows, mode, blend}` |
| `dissolve` | alpha | `texture`, `noise`, `edge_color`, `edge_width`; `animate.progress` 0→1 dissolves |
| `scroll_distort` | `blend` | `texture`, `noise`, `scroll [u, v]` (UV/s), `distortion` |
| `fresnel` | add | `color`, `intensity`, `fresnel_power`; bright at grazing angles (shields, rims) |
| `sweep` | add | `color`, `edge_color`, `tail`, `noise`; `animate.progress` moves the head along UV.x (slashes) |
| `refract` *(experimental)* | alpha | `texture` (mask), `refract {strength, mode, noise, scale, scroll, chroma}`, `color`, `intensity` (tint); bends the scene behind |
| `custom` | — | `path` to an existing `.gdshader` in the project. Lint warns; agents should not use it. |

- `texture` defaults to `proc:white`; its alpha channel masks the shape.
- `flipbook` metadata may come from the library manifest; `mode` is `random` (one
  frame per particle), `over_life` (plays once over the particle's life) or `fixed`.
  With `over_life`, `flipbook.blend` (default true) crossfades the two frames around
  the current position; `false` steps from frame to frame.
- `soft: d` fades the material out within `d` meters of opaque geometry behind it.
- Templates that do not use a field ignore it, and lint warns.

The following options work on every template except `custom` *(experimental)*.
They are applied in this order: distortion, texture sampling, erosion, gradient map,
then the template's own effect (dissolve, sweep, fresnel).

- `distort`: one or two noise layers `{noise, scale, scroll, strength}` that offset
  the texture lookup. `noise` defaults to `lib:noise_perlin`; `scale` (number or
  `[u, v]`, default 1) tiles it, `scroll` (`[u, v]` UV per second, default zero)
  pans it, `strength` (0–0.5) is the offset in UV. The first layer's noise is also
  the noise read by `erosion.noise` and `gradient_map.noise`; when those are set
  without any `distort` layer, an implicit still `lib:noise_perlin` layer with
  strength 0 is added.
- `erosion`: `{over_life, softness, noise}`. The density of a pixel is the
  texture's luminance (Rec. 709) times its alpha, multiplied by `1 − noise + noise ×
  n` where `n` is the distortion noise. The erosion amount `e` (0 = whole, 1 =
  gone) comes from `over_life` (`[[age, amount], ...]`, particles only, default
  `[[0, 0], [1, 1]]`) or, on meshes and beams, from `animate.erosion` (default 0).
  Opacity is multiplied by `smoothstep(lo, lo + softness, density)` with
  `lo = e × (1 + softness) − softness`, so `e = 0` keeps everything and `e = 1`
  removes everything. `softness` defaults to 0.1, `noise` to 0.
- `gradient_map`: `{stops, heat_over_life, noise}`. `stops` is a ramp of
  `[t, color, alpha?]` (2–16 stops, `t` ascending in 0–1); colors may be
  parameters, at most two different parameters per ramp (lint error otherwise).
  The ramp is interpolated in linear color. Its index is the eroded density (before
  the erosion mask) times `1 − noise + noise × n`, times the erosion mask, times
  `heat_over_life` sampled at the particle's age (particles only, values 0–2,
  default 1). The ramp color times `intensity` replaces the texture color, material
  `color` and the color of `color.base` and `color.over_life`; the ramp's alpha
  multiplies opacity, and the particle alpha still applies.
- Mesh and beam layers keep their erosion amount and ramp parameters in instance
  uniforms, so spawns with different parameter values share one material.

**`refract`** *(experimental)* draws no light of its own. Its mask is the texture's
density (luminance × alpha) times opacity (material and timeline alpha, and the
particle alpha of `color.base` and `color.over_life`, whose colors are ignored),
after erosion and the soft fade. Where the mask is set, the scene behind the layer is
redrawn from the screen with an offset of `refract.strength` meters (0–0.5, default
0.05) times the mask, along a direction in the element's UV:

- `mode: noise` (default): a panning noise, `noise` (default `lib:noise_perlin`)
  tiled by `scale` (number or `[u, v]`, default 0.5) and moved by `scroll` (UV per
  second, default `[0, 0.5]`); each channel mapped to −1…1.
- `mode: radial`: away from the UV center (0.5, 0.5), length 1.

`chroma` (0–1, default 0) shifts the red channel by `1 + chroma` times the offset and
blue by `1 − chroma`. `color` and `intensity` tint the redrawn scene in proportion to
the mask. Refraction layers draw before all other transparent objects and do not bend
them. `gradient_map` is ignored. Over a uniform background nothing is visible.

## 9. Determinism

A compile is a pure function of the file, the library version and the engine
version. Generated shaders and resources are named by content hash. Particle
randomness depends only on each layer's `seed`. The render service additionally
fixes the frame rate and seeds so frames are bit-identical between runs on the same
machine and renderer.

## 10. Errors and extension

- Unknown fields are errors everywhere except inside `ext` objects.
- `ext.<vendor>` (at the effect or layer level) is opaque: every tool preserves it
  verbatim and the core compiler ignores it.
- A layer whose `type` is `vendor:name` is compiled by a builder registered for
  that name (`SwRegistry.register_layer`); without one it is an error. Its fields
  beyond the common layer fields are validated by the registering vendor.

## 11. Readability checks

Lint runs these checks in addition to the semantic ones; all are warnings or
infos except a malformed `area`. `refract` layers draw no light, so they are left out
of the loudness, hue, role, importance and ground-marker checks, but not of
dissipation. They follow the readability rules in
`docs/design-guide/01-principles.md` (ADR 0018). Loudness of a drawn layer is
estimated from the file: the brightest color it reaches (max channel times
intensity) times its peak opacity; its size is the size of one element (a particle,
the mesh times its peak scale, a beam or trail width, the decal footprint).

| Check | Fires when |
|---|---|
| Roles | layers are `secondary` but none is `primary`; a secondary at least half the primary's size is louder than the loudest primary; such a secondary reaches full opacity (info) |
| Complements | two layers with saturation ≥ 0.45, value ≥ 0.3 and opacity > 0.2 have hues 120° or more apart, unless one is a secondary with saturation < 0.6 or opacity < 0.6 |
| Extremes (info) | a layer peaks at a fully saturated color; an alpha-blended layer is pure black |
| Dissipation (one-shot effects) | particles end their life with alpha > 0.1 and size > 0.2; a mesh, beam or decal ends with alpha > 0.1 and scale > 0.2 (a `dissolve` that completes counts as faded) |
| Linger (info) | a mesh, beam or decal holds alpha ≥ 0.9 for more than 0.5 s and 40 % of its track |
| Dynamic timing (info) | a mesh or beam `scale`/`width` track grows by more than 1.5× between its first keys with linear ease |
| Importance | `ambient`: primary peak alpha > 0.75; `basic`: `bounds_radius` > 1.5; `defensive`: primary saturation > 0.75 and alpha > 0.8; `damage`, `major`, `ultimate`: primary alpha < 0.6 (and saturation < 0.3, info); `ultimate`: `bounds_radius` < 2 (info). Without roles every drawn layer counts as primary. |
| Area | a circle without `radius` or a rect without `size` (error); the area reaches beyond `bounds_radius`; no ground-level layer (a decal, a flat trail, or a mesh without billboard using `lib:plane` or a `plane`, `ring` or `disc` proc mesh) |
| Erosion | a particles, mesh or beam layer without `material.erosion` (and not `dissolve`, `refract` or `custom`) belongs to fire, flame, smoke or magic (by its texture's tags or the effect's tags, and its texture is not a glow, spark, flash, streak, star, ring, orb or shockwave), is at least 0.3 m, ends with alpha ≤ 0.1 and takes at least 0.25 s for its last fade |

`render` adds measured checks: `area_fill` (drawn width over area width; warns below
0.8 and above 1.35), and the timing shape `attack_s`, `half_life_s` and `linger_s`
from the energy curve (mean luminance change against the empty stage).
