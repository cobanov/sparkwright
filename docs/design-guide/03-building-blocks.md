# 3. Building blocks

Sparkwright effects are a list of layers. Each layer is one element with one job.

## Layer types

| Layer | Use it for | Notes |
|---|---|---|
| `particles` | Sparks, embers, smoke, debris, motes, flames | Burst (`emit.burst`) for one-shots, `emit.rate` for loops |
| `mesh` | Flashes, rings, shockwaves, slashes, shells, sigils, beams | Animate `scale`, `alpha`, `rotation`, `progress`, `color` |
| `light` | The light pulse of an impact, the glow of a fire | Short; `energy` as a track |
| `beam` | Lasers, rays, tethers between two points | `from`/`to` in meters; faces the camera around its axis; animate `width`, `alpha` |
| `trail` | Ribbons behind a moving projectile or weapon | Draws only while the effect moves; `lifetime` is its length in seconds |
| `decal` | Scorch marks, cracks, glowing runes on the ground | Projects down −Y; animate `alpha` to fade; Forward+ and Mobile only |
| `shake` | Camera shake on heavy impacts | Cameras need an `SwCameraShake` child; `strength` 0.2–0.4 for hits, 0.6+ for slams |
| `cue` | Telling the game "the hit lands now" (sound, rumble) | `name` and `data` go to `effect_cue`; optional `sound` |

The last five are experimental in format 0. Any layer can carry `min_quality`
(`medium` or `high`) to be dropped on low-end settings: use it on secondary lights,
glow cards and extra particle layers, never on the layer that carries the read.

## Shader templates

| Template | Look | Typical textures |
|---|---|---|
| `unlit_additive` | Glowing, adds light | glows, flares, sparks, rings |
| `unlit_alpha` | Solid, covers what is behind | smoke, dust, debris, scorch, cracks |
| `flipbook` | Animated sheet; `flipbook.mode` = `over_life`, `random`, `fixed`; frames crossfade (`flipbook.blend`, default true) | smoke_billow_4x4, fire_4x4, wisp_2x2, debris_2x2 |
| `dissolve` | Burns away by a noise threshold with a colored edge; animate `progress` 0→1 | noise_fbm, noise_cells |
| `scroll_distort` | Scrolling, wobbling surface | noise_caustic, hex_grid, beam_noise |
| `fresnel` | Bright rim, clear center; shields, orbs | (no texture needed) |
| `sweep` | Head-first reveal along UV; slashes and swipes; animate `progress` 0→1+tail | noise_streaks, noise_perlin |
| `refract` | Bends the scene behind it: heat haze (`mode: noise`), shockwaves (`mode: radial`), EMP fringes (`chroma`); draws no light | glow_soft, ring_soft, shockwave (masks) |

Blend for `flipbook`, `dissolve`, `scroll_distort`, `fresnel` and `sweep` is set with
`material.blend` (`add` by default).

## Erosion, gradient maps and flow

Three material options work on every template (experimental in format 0). They are
what separates a game effect from a procedural one; fire, smoke and magic should
use all three.

**Erosion instead of fade.** A fade turns the whole element transparent at once,
and the eye reads that as a computer graphic. Real fire and smoke thin out: the thin
parts disappear first and the dense core lasts. `material.erosion` does that: the
texture's density (luminance × alpha) is compared with a threshold that rises over
the particle's life (`erosion.over_life`, 0 = whole, 1 = gone) or, on meshes and
beams, with an `animate.erosion` track.

- Keep `over_life` low for the first third to half of the life, then let it rise to
  1: `[[0, 0], [0.4, 0.05], [0.75, 0.3], [1, 1]]`. The element holds its shape, then
  burns away.
- The amount is compared with absolute density, so a thin texture erodes sooner.
  Smoke sheets are mostly low density (half their pixels are below 0.2): wait
  longer and erode at the very end, `[[0, 0], [0.6, 0.03], [0.85, 0.2], [1, 1]]`,
  or the smoke disappears before its lifetime ends.
- `softness` is the width of the burning edge: 0.1–0.2 for flames and magic (crisp,
  bright edges), 0.25–0.35 for smoke (soft, melting).
- `noise` (0–1) breaks the edge into wisps and holes using the distortion noise.
  0.5–0.8 for fire and smoke. Without it, a smooth texture just shrinks.
- Alpha still multiplies. Let erosion do most of the work and keep the alpha curve
  for the fade-in and a gentle tail.
- Erosion running backwards (`animate.erosion` from 1 to 0) draws an element in:
  a sigil that writes itself before a spell.

Lint warns when a large (≥ 0.3 m) fire, smoke or magic element that lasts longer
than a flash fades out by alpha alone.

**Gradient-map color design.** With `material.gradient_map` the color comes from a
ramp indexed by the eroded density, not from tint × intensity. Dense, hot cores
take the top of the ramp; thin edges take the bottom. This fixes the most common
failure of additive effects: a saturated color pushed bright enough washes out to
flat white, so every element becomes a white blob with a colored halo.

- Design the ramp from dark to light: transparent black at 0, a dark saturated
  shade (deep red, indigo) at 0.15–0.3, the body color (`$tint`) at 0.5–0.65, a
  light warm or pale tint at 0.85–0.9, near-white only at the very top. The top
  10 % is the white-hot core; keep it small.
- Stops can be parameters (`"$tint"`, at most two different ones per ramp); spawns
  with other values still share one material.
- `heat_over_life` (particles) multiplies the index, so particles cool down the
  ramp as they age: `[[0, 1.2], [0.3, 1.0], [1, 0.5]]` gives a white-hot birth and
  dull red tips. Values above 1 push young particles toward white.
- `noise` varies the index inside the shape, so the color flows instead of sitting
  flat on a uniform texture.
- With a ramp, material `color` and the colors of `color.base` and `color.over_life`
  are ignored (lint warns); their alpha still applies. Keep `intensity` modest
  (1.5–3) and let the ramp make the white.
- Alpha-blended smoke takes a ramp too: dark at the thin edges, a lighter gray in
  the dense middle, with alpha in the stops.

**Flow (distortion).** `material.distort` holds one or two panning noise layers that
move the texture lookup: `noise` (default `lib:noise_perlin`), `scale` (tiling,
number or `[u, v]`), `scroll` (UV per second) and `strength` (UV offset, 0.02–0.1).
Two layers at different scales and speeds read as internal motion rather than a
sliding pattern. For flames stretch the noise vertically (`scale: [0.9, 0.45]`) and
scroll it up (positive V); for magic use `noise_caustic` with a slow diagonal
scroll; for smoke a slow `noise_fbm`. The same noise feeds `erosion.noise` and
`gradient_map.noise`.

## Bending the air (refract)

The `refract` template redraws the scene behind a layer with an offset, so the air
seems to bend. It draws no light: over a flat background it is invisible, so judge it
over textured ground (`render --background checker_ground`). The texture's density
times the layer's alpha is where it bends, so alpha curves and `animate.alpha` fade
it in and out like any other element.

- **Shockwave.** A camera-facing `lib:quad` with `ring_soft`, `refract: {mode:
  "radial", strength: 0.1}`, scale 0.3 → the blast diameter in 0.3–0.45 s with
  `out_cubic`, alpha held for the first 40 % then faded. Pair it with a flat
  `lib:plane` using `shockwave` for the ground (strength 0.08–0.1). Keep it quick:
  a slow shockwave reads as a lens, not as force.
- **Heat haze.** Camera-facing particles with `glow_soft`, `refract: {strength:
  0.03–0.05, scroll: [0, 0.8]}`, rising slowly above fire or after an explosion,
  alpha 0 → 0.85 → 0. The default noise `scale` 0.5 gives long, smooth ripples;
  larger values look grainy.
- **Pull.** A quad around a charging core with noise refraction that grows while the
  core gathers energy and shrinks just before the release: the air tightens.
- **EMP fringe.** `chroma` 0.3–0.7 on a radial ring splits the colors along the bend.
  Use it for electric and arcane pulses only; on fire it looks like a lens fault.
- `strength` is in meters and the same at any size: 0.02–0.05 for haze, 0.05–0.15
  for shockwaves. Large values tear the image and sample what is far away.

## Dressing: what makes an effect feel real

A main element alone reads as a graphic. Real effects carry a few small, cheap
secondary layers that react to it; add them after the primary works, and keep each
one darker, smaller or more transparent than the primary.

- **Sparks** (`spark_streak`, `align: velocity`): fast, 0.2–0.5 s, gravity and drag;
  a few dozen. They sell the force of an impact.
- **Debris with smoke trails**: a handful of dark `debris_2x2` chunks with spin and
  gravity, each with a `sub_emitter` (`on: constant`, 20–30 per second) of small
  eroding smoke puffs in world space. The trails show the arcs of the chunks.
- **Lingering smoke**: a little dark, eroding smoke after any blast or electric
  strike (ozone), drifting sideways with turbulence.
- **Bent air**: a shockwave at the release and heat haze afterwards (see above).
- **Electric crackle**: `lightning_bolt` particles with lifetimes of 0.04–0.09 s, a
  high rate (40–70 per second), random rotation and a fast `distort` jitter
  (`noise_turbulence`, scroll about `[3, 7]`, strength 0.04). Each lives a frame or
  five, so they flicker. Tint them toward the effect color (a pale start, then
  `$tint`); pure white arcs read as scratches. Put them around a charging core
  before the release and across the area after it.
- **Flash**: one short (0.1–0.2 s) `star_flare` or `glow_soft` at the release,
  together with a light spike.

## Motion: turbulence and orbit

**Turbulence.** `motion.turbulence` steers each particle's velocity through a curl
noise field, so particles meander instead of flying in straight lines; it keeps
their speed and only turns them. `strength` (0–1, or `{min, max}` to vary it per
particle) is how strongly they follow the field each frame: 0.03–0.08 for flames
and smoke, 0.1–0.2 for embers and drifting motes. `scale` is the feature size in
meters (at least 0.25): about the size of the element for a gentle sway, smaller
for jitter. `speed` drifts the field (`[0, 0.8, 0]` for rising heat, a sideways
component for wind); `over_life` multiplies the strength over life. Turbulence
only turns particles that move; give them some speed or gravity. It is applied
per frame and tuned at 60 fps.

**Orbit.** `motion.orbit` turns particles around the layer's up axis in degrees per
second, counter-clockwise seen from above (negative values turn clockwise). With a
negative `radial_speed` it makes a spiral pull-in; with upward speed, a rising
vortex.

**Variety.** Uniform particles read as pellets. Vary sizes strongly within a layer
(`{min, max}` a factor of 2–3 apart), and when an element needs a few large pieces
and many small ones, use two layers rather than one wide range: a few big flames or
wisps, many small licks or sparks.

## Recipes

**Impact flash.** A camera-facing quad (`billboard: "camera"`) with `glow_soft`,
`star_flare` or `flare_6pt`; scale from 0.2 to 1.2 in 30 ms with `out_quad`, alpha to
0 by 80 ms. Pair with a `light` of the same length.

**Sparks.** Burst of 10–40, `motion.align: "velocity"` with `stretch` 3–6 so they read
as streaks, gravity pulling down, drag 2–4 so they slow. Color white → tint → dark red
over life with alpha fading at the end. Texture `spark_streak`.

**Smoke.** `flipbook` (`blend: "alpha"`, `mode: "over_life"`) with `smoke_billow_4x4`
or `smoke_puff_2x2`, random rotation, size growing to 1.5–2.5×, alpha rising quickly,
then `erosion` (softness 0.25–0.35, noise 0.5–0.65) eating it away. A dark-to-gray
`gradient_map`, never black. A little upward gravity, high drag, light turbulence
with a sideways drift for wind.

**Fireball.** Additive `flipbook` with `smoke_billow_4x4`, a hot `gradient_map`
(transparent black → deep red → `$tint` → pale yellow → white at the top),
`heat_over_life` falling from about 1.2 to 0.5, and erosion with noise; large and
short (0.4–0.8 s).

**Campfire.** Two flame layers from `fire_4x4` (`over_life`): a few big flames
(0.75–1.05 m) and many small licks from a ring around the logs, both with the hot
ramp, erosion that waits until mid-life, vertically stretched flow noise and slight
turbulence; a delayed burst of three larger flames for an irregular flare-up;
velocity-stretched embers with turbulence and a rare burst of pops; eroding smoke
drifting sideways; a flickering light with uneven key spacing. See
`lib` archetype `campfire`.

**Shockwave.** A flat `lib:plane` just above the ground with `shockwave` or
`ring_soft`; scale from 0.4 to 4–5 with `out_cubic`, alpha to 0.

**Slash.** `lib:slash_arc` with the `sweep` shader; animate `progress` from 0 to about
1 + `tail` with `out_quad`; a second, wider and dimmer arc lagging 20–40 ms behind
gives weight.

**Shield or orb.** `lib:sphere` with `fresnel`; add a second sphere slightly larger
with `scroll_distort` and `hex_grid` for a pattern.

**Ground sigil.** `lib:plane` with `sigil_ring`, slow `rotation` track, additive.

**Lightning.** A tall quad with `billboard: "y_axis"` and `lightning_bolt`; flicker
with alpha keys (1, 0.2, 1, 0.3, 0.9, 0) and a matching strobing light. Dress the
impact with crackling arcs on a ring around it for 0.3 s, a chromatic radial
refraction ring and a little ozone smoke.

**EMP or electric pulse.** Anticipation: a small core that charges in uneven steps
(scale and alpha keys that jitter), arcs on a sphere around it, a pull refraction.
Release: a short flash, a chromatic air ring and a radial ground refraction grown to
the area, an additive ground ring that erodes, sparks, then arcs crackling across the
area for half a second, slow motes and faint ozone smoke. See archetype
`emp_pulse`.

**Dissolve.** The object as a mesh with `dissolve`, `edge_color` hot, `progress`
0 → 1 with `in_quad`; ash particles from `sphere_surface` drifting up.

**Gathering (charge-up, teleport-in).** Spawn on a sphere or ring shape and set
`motion.radial_speed` negative (for example -2) with little or no launch speed, so
particles pull toward the center; keep lifetime close to radius / speed so they
arrive and vanish. Add `motion.orbit` (150–250 degrees per second) to make the
pull-in a spiral.

**Spell release.** Anticipation, release, tail: a sigil drawn in by reverse erosion
while motes spiral into a growing core; the core pulls in slightly just before the
release (a squash of 20–30 %), then a short flash, a lopsided burst (emission
`direction` tilted off vertical, `spread` under 90) of a few big eroding wisps and
many small streaks, and a ground shockwave that erodes as it expands; dark
alpha-blended smoke and slow motes linger while the sigil burns away. See
archetype `magic_burst`.

**Laser.** Two `beam` layers on the same axis: a narrow white-hot core
(`beam_core`, width 0.06–0.1) and a wider tinted sheath (`scroll_distort` with
`beam_noise`, scroll in V). Snap `width` on in 20 ms, then thin it to 0.2× while
`alpha` fades; sparks at `to` sell the hit.

**Ground slam.** A `decal` with `crack_radial` (emission 2–3 that fades to 0), a
dust ring from a `ring` shape with low `radial_speed`, debris with a
`sub_emitter` (`on: "end"`) that puffs where each chunk lands, a `shake` of
0.6–0.8 and a `cue` named `impact` at the moment of contact.

**Comet or missile.** A looping effect spawned with `spawn_attached` on the moving
node: a hot head (glow card plus a short-lived ember burst), a `trail` of 0.4–0.8 s
tapering to 0, and `space: "world"` sparks so they stay behind.

**Bullet-impact spam.** One particles layer with a burst and
`"instancing": "shared"`: hundreds of spawns draw as one emitter. No meshes,
lights or per-spawn parameters.

**Ground decals.** `lib:plane` lies flat on the ground. Do not give it a `billboard`
(that turns it edge-on to the camera); use `lib:quad` for camera-facing cards.

## Parameters

Expose what a game designer will want to change: usually `tint` (color) and
`power` (float, for intensity or light energy). Reference them as `"$tint"` in
material colors, particle colors and gradients, intensities and light energy/range.
Archetypes already expose these; keep the names consistent across effects.

## Library references

- `lib:<id>` refers to a library texture or mesh; `sparkwright catalog texture` lists
  them (with previews), `--query` filters.
- `proc:<name>` generates a texture or mesh at compile time.
- `res://...` uses a project asset; only Texture2D, Mesh and Shader resources.
