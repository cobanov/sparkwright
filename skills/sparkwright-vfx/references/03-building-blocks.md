# 3. Building blocks

Sparkwright effects are a list of layers. Each layer is one element with one job.

## Layer types

| Layer | Use it for | Notes |
|---|---|---|
| `particles` | Sparks, embers, smoke, debris, motes, flames | Burst (`emit.burst`) for one-shots, `emit.rate` for loops |
| `mesh` | Flashes, rings, shockwaves, slashes, shells, sigils, beams | Animate `scale`, `position`, `alpha`, `rotation`, `progress`, `color` |
| `light` | The light pulse of an impact, the glow of a fire | Short; `energy` as a track |
| `beam` | Lasers, rays, tethers between two points | `from`/`to` in meters; faces the camera around its axis; animate `width`, `alpha` |
| `trail` | Ribbons behind a moving projectile or weapon | Draws only while the effect moves; `lifetime` is its length in seconds |
| `decal` | Scorch marks, cracks, PBR craters, glowing runes on the ground | Projects down −Y; supports optional `normal` and `orm` PBR maps; animate `alpha` to fade; Forward+ and Mobile only |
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
| `flipbook` | Animated sheet; `flipbook.mode` = `over_life`, `random`, `fixed` | smoke_billow_4x4, fire_4x4, wisp_2x2, debris_2x2 |
| `dissolve` | Burns away by a noise threshold with a colored edge (`edge_intensity`); animate `progress` 0→1 | noise_fbm, noise_cells |
| `scroll_distort` | Scrolling, wobbling surface | noise_caustic, hex_grid, beam_noise |
| `fresnel` | Bright rim, clear center; shields, orbs | (no texture needed) |
| `sweep` | Head-first reveal along UV; slashes and swipes; animate `progress` 0→1+tail | noise_streaks, noise_perlin, slash_energy_hd |
| `distortion` | Screen-space heat haze / shockwave refraction (Forward+ & Mobile) | shockwave_burst_hd, glow_soft + noise_perlin |
| `lit_alpha` | Scene-lit volumetric smoke, clouds & debris with tangent normal map + backlight wrap | smoke_cloud_hd + normal_tex |
| `flow_map` | Dual-phase optical-flow / STMap UV advection with zero seam popping | fire_tongue_hd, smoke_cloud_hd + flow_tex |
| `sdf` | Signed-distance-field crisp runes, sigils & telegraphs with sharp outline & glow at any zoom | rune_sdf, telegraph_sdf (from `sparkwright svg-sdf`) |

Blend for non-fixed templates is set with `material.blend` (`add`, `alpha`, `mul`, or
`sub`; default `alpha` for `dissolve`, `lit_alpha`, `sdf`, `add` for the rest).

**Universal shader modifiers** (combinable on any template):
- `gradient`: 1D color-ramp LUT (`[[0.0, "#180400"], [0.5, "#e84808"], [1.0, "#fff6d8"]]`) mapping monochrome density to multi-temperature fire/plasma in one draw call.
- `erode`: threshold erosion (`0..1`) driven over particle life (`1 - COLOR.a`) or `sw_progress` so shapes dissolve organically from edges inward.
- `polar_uv`: converts planar UVs to polar `(angle, radius)` for seamless radial rings, shockwaves and vortexes.
- `flipbook.blend`: crossfades adjacent flipbook frames (`mix(f0, f1, fract)`) — add `motion_tex` for optical-flow frame warping without 4×4 stepping.
- `near_fade`: smooth fade in meters near the camera lens so particles never slap the viewport.

## Recipes

**Impact flash.** A camera-facing quad (`billboard: "camera"`) with `glow_soft`,
`star_flare` or `flare_6pt`; scale from 0.2 to 1.2 in 30 ms with `out_quad`, alpha to
0 by 80 ms. Pair with a `light` of the same length.

**Sparks.** Burst of 10–40, `motion.align: "velocity"` with `stretch` 3–6 so they read
as streaks, gravity pulling down, drag 2–4 so they slow. Color white → tint → dark red
over life with alpha fading at the end. Texture `spark_streak`.

**Smoke.** `flipbook` or `unlit_alpha` with `smoke_cloud_hd`, `smoke_billow_4x4` or `smoke_puff_2x2`,
random rotation, size growing to 1.5–2.5×, alpha rising quickly and falling slowly,
dark gray rather than black. Add `motion.turbulence` (`strength: 1.0–2.5, scale: 3–6, speed: 0.8–1.5`)
and a little upward gravity so plumes curl organically instead of clumping.

**Fireball.** Additive `flipbook` with `smoke_billow_4x4` tinted hot: white → orange →
deep red → transparent over life; large and short (0.4–0.8 s).

**Shockwave.** A flat `lib:plane` just above the ground with `shockwave` or
`ring_soft`; scale from 0.4 to 4–5 with `out_cubic`, alpha to 0.

**Slash.** `lib:slash_arc` with the `sweep` shader; animate `progress` from 0 to about
1 + `tail` with `out_quad`; a second, wider and dimmer arc lagging 20–40 ms behind
gives weight.

**Shield or orb.** `lib:sphere` with `fresnel`; add a second sphere slightly larger
with `scroll_distort` and `hex_grid` for a pattern.

**Ground sigil.** `lib:plane` with `sigil_ring`, slow `rotation` track, additive.

**Lightning.** A tall quad with `billboard: "y_axis"` and `lightning_bolt`; flicker
with alpha keys (1, 0.2, 1, 0.3, 0.9, 0) and a matching strobing light.

**Dissolve.** The object as a mesh with `dissolve`, `edge_color` hot, `progress`
0 → 1 with `in_quad`; ash particles from `sphere_surface` drifting up.

**Gathering & swirling (charge-up, portal, vortex).** Spawn on a sphere or ring shape,
set `motion.radial_speed` negative (for example -2) to pull particles inward, and add
`motion.orbit` (degrees/sec, e.g. `120–240`) so particles spiral around the center as they rise or converge.

**Bouncing sparks & debris.** Add `collision: {"mode": "bounce", "bounce": 0.45, "friction": 0.2}`
on `particles` layers so sparks and rubble bounce off scene `GPUParticlesCollision3D` floors (Forward+ and Mobile).

**Shockwave heat-haze.** Add a secondary `mesh` layer (`lib:quad`, `billboard: "camera"`,
`shader: "distortion"`, `texture: "lib:shockwave_burst_hd"`, `distortion: 0.04`) scaling out
fast with `alpha` fading to 0 for physical screen-space refraction.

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
