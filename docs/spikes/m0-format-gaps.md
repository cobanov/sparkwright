# What the reference effects need that the section 6 format cannot express yet

Input for M1 (format v0). Source: the five hand-built reference effects in
`examples/reference/` (spike c, 2026-12-04). Each item names the effect that needs it.
This list does not decide the syntax; that is M1's schema work.

## Layer placement

1. **Layer transform.** Layers need `position`, `rotation` (degrees) and `scale`
   relative to the effect root: explosion flash at 0.6 m height, shockwave lying flat
   at 0.04 m, slash arc tilted (40°, 0°, −25°), muzzle petals rolled around the barrel,
   light offsets. Section 6 has no transform on any layer.
2. **Orientation convention.** Effects point along −Z (Godot forward) and "up" is +Y.
   The muzzle flash and slash depend on it; it must be written into the semantics.
3. **Repeated layers.** The muzzle flash uses the same petal twice, rolled 90° apart.
   Either a `copies` / `radial_array` field or two layers.

## Particles

4. **Emission direction.** `shape: cone` has an angle but no axis. Hit sparks spray
   along +Y, muzzle sparks along −Z. Needs `direction` (vector) plus `spread`.
5. **More emission shapes.** `sphere` (explosion fireball, radius 0.4) and `point`
   are used; `ring`/`box` will be wanted soon.
6. **Burst spread over time.** Muzzle smoke uses explosiveness 0.8, i.e. a burst
   spread over a fraction of the lifetime. Section 6 has only `burst: N`.
7. **Continuous rate and world space.** The projectile trail emits 200 particles/s in
   world space (`local_coords = false`) for a looping effect. Needs `emit.rate` and a
   `space: "world" | "local"` field on particle layers.
8. **Random rotation and flipbook frame.** Smoke and fire puffs use random
   `angle` (0–360°) and a random start frame of a 2×2 flipbook. Needs
   `rotation: {min, max}` and flipbook metadata on texture references
   (`lib:smoke_puff_2x2` must carry its 2×2 layout, or the layer must state it).
9. **Velocity stretch.** `align: "velocity"` exists, but the stretched look also
   needs a length factor (`stretch: 4–5`). Without it sparks look like dots.
10. **Size over life above 1.** Smoke grows to 2.6× and fire to 1.3×. Fine in
    `over_life`, but the semantics must say that values are multipliers of `base` and
    are not clamped to 1.
11. **Explicit gravity.** Godot's default gravity is −9.8 m/s²; the format's default
    must be stated (proposal: zero) and the compiler must always write it.

## Meshes and materials

12. **Billboard modes on mesh layers.** Flashes are camera-facing; petals, shockwave
    ring and slash arc are not. Needs `billboard: "none" | "camera" | "y_axis"`.
13. **Parameterized procedural meshes.** The slash arc is generated from inner and
    outer radius, sweep degrees, segment count and taper. `proc:<generator>` needs
    parameters (for example `{"mesh": {"proc": "arc", "inner": 0.62, ...}}`).
14. **Animating template inputs.** The slash animates shader inputs `progress` and
    `fade`; `animate` must accept any declared input of the material template, not
    only `scale` and `alpha`.
15. **Per-axis scale.** Muzzle petals stretch along the barrel only; `scale` keys must
    accept a vector as well as a scalar.
16. **Texture inputs besides the main texture.** The slash template samples a noise
    texture; templates need named texture inputs.
17. **Draw order between layers.** Fire must draw over smoke (`sorting_offset`).
    Needs a `sort` / `order` field or a rule that later layers draw on top.

## Timeline and lights

18. **Per-key easing.** The reference uses a different ease per key in some tracks;
    one `ease` per track (section 6) is probably enough, but the semantics must say how
    it maps to Godot transitions.
19. **Light position.** Covered by item 1.

## Not part of the format, but needed by the render service

20. **Preview motion.** A trail only reads when the effect moves. The render job needs
    a stage option that moves the effect along a path (`motion: "line"`), since
    choreography must not live in the effect file.
21. **Preview orientation.** The muzzle flash is rendered with `yaw: -90` so it points
    across a side camera; render jobs need `yaw` and `position`.

## Deferred to M7 by the plan, confirmed needed

- Camera shake for the explosion (`shake` layer).
- A ribbon trail (`trail` layer) would read better than the particle stream for the
  projectile; the particle stream was enough for M0.

## Found in M1 (re-expressing the reference effects and the demo)

- **Linear intensity.** `intensity` multiplies linear color. The hand-built
  references used `StandardMaterial3D` with an over-range sRGB albedo, which Godot
  converts to linear after the multiplication, so their flashes are hotter at the
  same number. The `.vfx` versions are slightly dimmer; this is the intended
  semantics (spec/semantics.md §1), not a bug.
- **Fast world-space trails bead.** In the demo, a bolt at 14 m/s leaves a
  dotted trail: GPU particles are emitted at the emitter's position once per
  frame. The `trail` layer (M7) should be a ribbon, not particles.
- **Preview motion lives in the render job,** not in the effect: `--position` and
  `--move-to` carry an effect along a line for the sheet (projectile trail).
