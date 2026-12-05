# ADR 0020: Screen-space refraction as a closed template

- Status: Accepted
- Date: 2026-12-05
- Plan reference: §6 (format), §8 (shader templates), §13 (design guide)

## Context

After erosion and gradient maps (ADR 0019) the effects still lacked what makes game
explosions and spells feel physical: the air bending around a blast, heat shimmering
above fire, a shockwave pushing the image outward, the colour fringe of an
electromagnetic pulse. These are screen-space distortions: they move what is already
behind the effect, so no texture or blend mode of the effect itself can produce them.
This was the last item of the phase 2 list of ADR 0019.

## Decision

1. Add a closed template `refract` (ADR 0009) with a `material.refract` object
   (`strength`, `mode`, `noise`, `scale`, `scroll`, `chroma`), experimental and
   optional in format 0, without a version bump or migration.
2. The template draws no light. The texture's density (luminance × alpha) times the
   layer's alpha (timeline and particle alpha) is a mask; where it is set, the scene
   is redrawn from Godot's screen texture with an offset. `mode: noise` takes the
   direction from a panning noise (heat haze), `mode: radial` points away from the
   element's UV center (shockwaves, bubbles). `chroma` samples the color channels at
   different offsets. Material `color` and `intensity` tint the bent image where the
   mask is set; white and 1 leave it unchanged.
3. `strength` is in meters, like every other length in the format. The shader turns a
   direction in the element's UV into a pixel step (inverse UV Jacobian), measures
   that step in view space (`dFdx`/`dFdy` of `VERTEX`) and on screen (of
   `SCREEN_UV`), so the scene moves by `strength` meters at any element size and
   camera distance. A first version scaled with the element's size; a ring growing
   to six meters then bent the image by almost a meter and sampled the sky.
4. Refraction materials get render priority −100, so they draw before every other
   transparent object. Godot's screen texture holds only opaque geometry; drawn later,
   a refraction quad would paint the effect's own glow over with that copy.
5. Lint and the readability checks treat refraction as lightless: it has no
   loudness, hue or role, does not count as an alpha-blended backing, needs no
   erosion and must not mark a gameplay area. It still must not pop off.

## Consequences

- Refraction is invisible over a flat background. Previews and critiques must look
  at it over textured ground (`--background checker_ground`).
- Other transparent objects behind a refraction layer (water, glass, other effects)
  are not bent. This is the usual trade-off of screen-texture refraction.
- Forward+ and Mobile both support the screen texture; both were checked.
- With velocity-aligned particles the vertex position is replaced in the vertex
  shader, so the offset in meters is approximate there; refraction is meant for
  camera-facing particles and meshes.
- Several archetypes gain refraction layers (shockwaves, heat haze, an EMP ring) and
  a new archetype, `emp_pulse`, shows the electric dressing: crackling arcs,
  chromatic air wave, ground ring and ozone smoke.
