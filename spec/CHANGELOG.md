# Format changelog

Every change to the `.vfx` format is listed here, newest first, with the
migration that upgrades older files. Tools read every past version and write only
the current one.

## Format 0 — 2026-12-05 refraction (pre-1.0)

Experimental, optional, no migration (ADR 0020).

- Shader template `refract` and material field `refract` (`strength` in meters,
  `mode` noise or radial, `noise`, `scale`, `scroll`, `chroma`): bends the scene
  behind the layer (heat haze, shockwaves, EMP fringes).

## Format 0 — 2026-12-05 additions (pre-1.0)

Experimental shading and motion fields (ADR 0019). All are optional, so no
migration is needed and files written before stay valid. Marked
`"x-stability": "experimental"` in the schema.

- Material, on every template except `custom`: `erosion` (`over_life`,
  `softness`, `noise`), `gradient_map` (`stops`, `heat_over_life`, `noise`),
  `distort` (one or two noise layers: `noise`, `scale`, `scroll`, `strength`).
- `flipbook.blend` (boolean, default true).
- `motion.turbulence` (`strength`, `scale`, `speed`, `over_life`) and
  `motion.orbit`.
- `animate.erosion` on `mesh` and `beam` layers.

One visible change for existing files: `over_life` flipbooks now crossfade between
frames instead of stepping. Set `"blend": false` in `flipbook` to keep the old look.

## Format 0 — 2026-12-04 (pre-1.0)

First published version. Before 1.0 the format stays at version 0 and may change
incompatibly; each such change bumps nothing but is listed here with a migration
note. At 1.0 the format becomes version 1 and the forever-readable promise starts.

- Top level: `format`, `id`, `description`, `space` (`3d`), `duration`, `loop`,
  `bounds_radius`, `priority`, `tags`, `params`, `layers`, `ext`.
- Layer types: `particles`, `mesh`, `light`; `vendor:type` layers from registries.
- Shader templates: `unlit_additive`, `unlit_alpha`, `flipbook`, `dissolve`,
  `scroll_distort`, `fresnel`, `sweep`, and `custom`.
- Additions over the example in PLAN.md §6, found by the M0 reference effects
  (docs/spikes/m0-format-gaps.md): layer `transform`, emission `direction` and
  `spread`, emission shapes `sphere`, `sphere_surface`, `box`, `ring`, `cone`,
  burst spread over time (`burst.over`), particle `space`, random `rotation`,
  `motion.stretch`, `motion.spin`, `motion.radial_speed`,
  `motion.inherit_velocity`, flipbook metadata, mesh `billboard` modes,
  procedural meshes (`{"proc": ...}`), mesh `size` per axis, `animate.progress`,
  `animate.rotation`, `animate.color`, `material.noise`, layer `sort`.
- Experimental additions for M7 (may change before 1.0): layer types `beam`,
  `trail`, `decal`, `shake`, `cue`; common layer field `min_quality`; particle
  `sub_emitter`; top-level `instancing` (`pooled` | `shared`). All are optional,
  so no migration is needed. Marked `"x-stability": "experimental"` in the schema.
- Experimental readability hints (ADR 0018): effect `importance` and `area`, layer
  `role`. They do not change compiled output; lint and render check them. Optional,
  no migration.
- Gravity defaults to zero (no implicit engine gravity).
