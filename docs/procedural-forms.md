# Procedural forms and phase timing

Run `godot --path examples res://eclipse/demo.tscn` after importing the examples
project. The demo controls the camera and environment. The effect itself is a
[regular .vfx scene](../addons/sparkwright/forms/eclipse_bloom.vfx) that you can
instantiate on its own. These format 0 features are experimental.

## Retiming

Declare up to 64 ordered phases. Times are in seconds. Without a parent, the
offset is relative to the effect start. With `after`, it is relative to the end
of an earlier phase. Negative offsets overlap. Phase IDs must be unique and
the whole interval must fit within the effect. Forward references are invalid.

```json
"phases": [
  {"id":"bud","offset":0.08,"duration":1.16},
  {"id":"unfurl","after":"bud","offset":-0.22,"duration":1.78}
]
```

A standard layer can use `"phase":"unfurl"` in place of `start`. Here a cue
would fire at 1.02 seconds. The layer keeps its own duration and local keys.
The CLI checks the schema. Godot checks dependencies and resolves the schedule
before lint and compilation.

## Geometry and motion

A form maps four channels to phase IDs via `motion`. The AnimationPlayer drives
a per-instance clock. Each shader computes the phase age from its onset and
duration. Negative age means the phase has yet to start. Motion remains
seekable, including when two instances share a material.

- `grow` scales the bud and pulls the first particles inward.
- `open` drives staggered unfolding, settling and an outward light wave.
- `pulse` peaks halfway through the interval. It brightens petal edges and
  launches the second group of particles.
- `release` rolls and drops individual petals, then fades the remaining light.

Petals use 1–8 rings and 4–40 width segments per patch. The other dimension
uses eight more segments. Each ring has one fewer patch than the preceding
ring, starting at eleven. UV stores surface coordinates and UV2 stores
normalized ring depth and azimuth. Tune `curl` and `taper` to change the shape.
Pollen uses 1–2048 camera-facing quads. Both accept `gravity`, `strength`,
`transform` and `min_quality`. Stats count one mesh per form. The projected
area of a deformed surface is excluded from the overdraw estimate.

## Editing math

Edit [forms.wgsl](../tools/form-math/forms.wgsl), then regenerate and check.

```sh
cargo run --locked --manifest-path tools/form-math/Cargo.toml
cargo run --locked --manifest-path tools/form-math/Cargo.toml -- --check
godot --headless --path tests --import
godot --headless --path tests -s res://runner/run_tests.gd -- --filter test_forms
```

Naga parses and validates the WGSL library. The generator accepts the shared
scalar syntax used here, with single-line f32 signatures, let bindings,
return expressions and math functions supported by both languages. Godot
loads the checked-in shader include. No Rust toolchain is needed at runtime.
New surface families require a registered builder, shader and schema entry.
Effect documents cannot supply arbitrary WGSL.

## Prism Ward

Run `godot --path examples res://ward/demo.tscn` and click the shield to
replay contact at a different position. The demo intersects the curved
surface in its local XY plane. The shield faces +Z. The original dome
archetype remains available separately.

[Prism Ward](../addons/sparkwright/forms/prism_ward.vfx) uses the shield form.
The grow channel assembles 91 plates, open traces the seal, pulse starts
contact and release starts separation. The pulse and release onsets are
470 ms apart in this example. A local dent peaks after 79 ms. Each plate
keeps its local pattern as it tumbles. Contact sparks share the surface draw.

For a packed instance, call `ward.play({"hit_x": -0.36, "hit_y": 0.24})`.
The coordinates use the unit radius of the shield. The shader limits the
impact center to radius 0.88. Use `set_param` before the pulse to update
either coordinate. Timing is authored in the effect. The demo seeks the
animation player to contact when clicked.

## Isometric guard drill

Run `godot --path examples res://guard/arena.tscn`. The 8.5-second preview
loops automatically. Press M for manual play, move with WASD relative to
the camera, hold Space to guard and press R to restart. The player faces
the opponent automatically. Blue segments show guard energy, green ones
show health. Begin raising the shield about 0.4 seconds before contact.

Each pulse travels independently from the caster toward the character's
position at launch. Move sideways to evade. The arena checks the segment
between frames against the moving shield's local paraboloid, then checks
the character using a spherical hurt volume. The curved face uses a circular
boundary approximation, not individual plate colliders. The first four
blocks use the hold_guard instance uniform. After the fifth block the
shield breaks and stays at its last transform. Five hits end the attack.

Run `godot --headless --path examples -s res://guard/test_guard.gd` for
the 30, 60 and 120 Hz checks. To capture 510 frames set GUARD_FRAMES to
an existing output directory before running the scene.

## Measuring forms

Run from the repository root with an active display and no capture job.

```sh
godot --path examples --resolution 1920x1080 --disable-vsync -s res://guard/bench_forms.gd
```

The harness freezes the arena, hides the original shield and samples the
same one-second animation window for each instance. Each of three passes
uses 60 warmup frames and 240 samples per case. Order reverses between
passes. Cases include a baseline, 1/8/24 wards, 1/8 blooms and 8 blooms
with eight width segments instead of 22. The last case changes only the
benchmark copy. The 24-ward case stacks three instances on each of eight
locations to stress transparent overlap.

Each BENCH line reports pass, effect, count, then median and p95 pairs for
elapsed frame time, viewport GPU time, render CPU time (all in milliseconds),
draw calls and primitives. A GPU timer stuck at zero is unavailable.
Compare runs at the same viewport size and settings. Display pacing can
mask small changes. These numbers exclude loading, compilation, spawn cost,
gameplay and the rest of the effect lifecycle.

## Thunderfall

After importing examples, run the original two-character vignette with
`godot --path examples res://thunderfall/demo.tscn`. Space pauses, S toggles
quarter speed, the arrow keys step one frame, R restarts and C switches
between the moving camera and a fixed tactical view. The sequence contains
brief bright flashes at impact and release.

[Thunderfall](../addons/sparkwright/forms/thunderfall.vfx) provides the ground
layer and the shared timing. The complete performance lives in the demo scene.
The Blender clips and the 330-frame capture use a 5.5 s timeline. When
retiming the choreography, update the two clips and the capture window too.
Both GLBs are authored at 60 Hz. Keep animation/fps at 60 in their import
settings. Tempest uses 36 bones including three independently delayed cape
strips. Briar uses 17 including ears and independent feet. The two-segment
limb solver holds the feet on the floor while the pelvis absorbs the fall.

The airborne wind-up starts at 0.05 s, with the drop at 0.81 s and first
contact at 1.20 s. Only character poses freeze for three frames. The field
and camera keep their original clock. A second compression peaks just
before the release at 4 s. The fixed camera (C) is useful for checking
weight shifts without the tracking shot. The scene check measures planted
foot drift and checks the pose hold after importing the GLBs.

Rebuild the original rigs with `blender -b -t 2 -P tools/thunderfall_cast.py`.

- The storm_floor form maps grow/open/pulse/release to descent, surge,
  constriction and afterglow. Its mesh is a quad in the local XZ plane.
- The demo samples PalmR, Crown and other bones after seeking each clip.
  The world-space arc batch expects an identity transform. Use begin, bolt
  and finish once per batch. Branch jitter updates at 22 Hz in the demo.
- The shell shader uses cellular edges and a noise threshold for heat
  and erosion. Scatter samples the posed shell by triangle area once just
  before release, then reuses those origins for a GPU-driven MultiMesh.
  Rebuild that snapshot if the character's final pose or transform changes.
- The haze uses seven density samples on each billboard. It approximates
  volume. Debris follows analytic paths with a floor clamp. Refraction
  samples the opaque screen texture during the two short shock waves.

Run `godot --path examples --resolution 1920x1080 --disable-vsync -s res://thunderfall/check.gd`
for a warmed-up three-loop timing and pose check on a graphics device.
This measures the whole scene with no disk capture. Set STORM_FRAMES to
an existing folder when running the demo scene to capture 330 PNG frames.
