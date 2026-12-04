# ADR 0019: Erosion, gradient maps, distortion and turbulence stay in format 0

- Status: Accepted
- Date: 2026-12-05
- Plan reference: §6 (format), §8 (shader templates), §11 (lint), §13 (design guide)

## Context

Effects made with Sparkwright looked procedural next to real-time game effects. The
causes were in the draw shader and the motion, not only in the textures:

- Every template computed `texture × color × tint × intensity` and faded by alpha.
  A whole element turned transparent at once instead of burning away from its thin
  parts, and a saturated color pushed to HDR washed out to flat white.
- Flipbooks stepped from frame to frame (`floor`), which reads as stutter on slow,
  large elements such as flames and smoke.
- Textures never moved inside the shape unless the template was `scroll_distort`.
- Particles flew in straight lines: Godot's turbulence and orbit were not exposed
  (eval feedback #15), so gathering effects faked their swirl.
- The archetypes shared one recipe: uniform sizes, symmetric bursts, no
  anticipation.

Game VFX solve the first three with standard shader techniques: alpha erosion
(thresholding a density texture by age), gradient maps (color from a ramp indexed by
density) and UV distortion from panning noise. They need no new textures.

## Decision

1. Add these as optional, experimental fields in format 0, without a version bump
   or migration, following the M7 precedent (ADR 0018 and the format changelog):
   - material `erosion` (`over_life`, `softness`, `noise`), `gradient_map`
     (`stops`, `heat_over_life`, `noise`) and `distort` (one or two noise layers),
     on every template except `custom`;
   - `flipbook.blend`;
   - `motion.turbulence` (`strength`, `scale`, `speed`, `over_life`) and
     `motion.orbit`;
   - `animate.erosion` on mesh and beam layers.

   Every field is optional and every file written before stays valid and means the
   same, with one exception below. No RFC: format 0 is pre-1.0 and additive
   experimental fields have not needed one.
2. Flipbook crossfade is on by default. Stepping frames was never specified as
   intended behavior, and every library flipbook looks better blended. This
   changes the look of existing `over_life` flipbooks; `"blend": false` restores
   it. Listed in the format changelog as a visible change. The compiler version is
   bumped so imported effects reimport.
3. Shaders stay a closed, generated set (ADR 0009). The new options are variant
   flags of the generator: a variant is still a pure function of the material
   options, named by its hash, and cached by code. Values that differ between
   spawns stay out of the shader code:
   - particles read their age from `INSTANCE_CUSTOM` and sample one curve texture
     (erosion in x, heat in y), so erosion needs no per-instance data;
   - meshes and beams keep the erosion amount in an instance uniform, animated by
     the timeline;
   - a gradient map with parameter stops is split into a fixed ramp (parameter
     stops black) and a weight ramp; the shader adds `weight × sw_rampN`, an
     instance uniform. Both ramps interpolate in linear color, so the sum equals
     the ramp with the parameter colors in place. This caps a ramp at two different
     parameters (lint error beyond).
4. Turbulence is specified in meters and seconds, not in Godot's slider units. The
   compiler converts, using Godot 4.7.2's process shader (checked in its generated
   code): the noise frequency is `pow(s, 0.25) × 4 / pow(10, 0.25) − 4` for slider
   `s`, the field moves by `TIME × speed` in noise space, and `influence` blends the
   velocity direction per frame while keeping its magnitude. Features below 0.25 m
   cannot be expressed (lint warning).
5. Orbit is in degrees per second around the layer's Y axis. Godot's 3D orbit turns
   around all three axes unless `orbit_velocity_curve` is a `CurveXYZTexture`; the
   compiler sets it to (0, 1, 0). Godot ignores orbits below 0.01 turns per second
   (lint warning).
6. Lint warns when a fire, smoke or magic layer (by texture or effect tags, not a
   point light such as a glow or spark) of at least 0.3 m fades out by alpha alone
   over at least 0.25 s. Short flashes and small glows may fade.

## Consequences

- Existing effects compile unchanged except for flipbook crossfading. The golden
  images change for that reason and because the example explosion and muzzle flash
  gained erosion to satisfy the new lint check.
- `campfire` and `magic_burst` are rewritten with the new fields; the other fire and
  smoke archetypes gain minimal erosion.
- Turbulence is per frame in Godot, so its look depends on the frame rate. Render
  and goldens run at a fixed 60 fps.
- Erosion and gradient maps can only work with the density the texture has. Flat
  textures such as the current `fire_4x4` frames need the distortion noise to make
  edges; better density textures (simulated flipbooks) are phase 2.
- Two parameters per ramp is a limit of the instance-uniform scheme. Raising it
  costs one instance uniform per parameter.
