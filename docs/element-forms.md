# Four Forms

Play the [showcase](../examples/elements/showcase.tscn) in Godot 4.7.
Each four-second clip contains its own anticipation, release, follow-through
and return to the same stance. The default actor uses the rigged Quaternius Superhero Male model.
Set FORMS_TEMPEST=1 to play the original Tempest version.

```sh
godot --headless --path examples --import
godot --path examples res://elements/showcase.tscn
```

Use 1–4 to loop a single form, A to play all four, Space to pause, S for
quarter speed and the arrow keys to step one frame. R replays the current
form. C fixes the camera. V toggles a closer movement study with the
element trails, target and reaction lighting hidden.

| Key | Motion | Element |
| --- | --- | --- |
| 1 | Step, punch, transfer weight and extend a high kick | Two bursts launched from the leading palm and rear foot |
| 2 | Lead with one wrist, sink into a lateral shift and sweep upward | Two looping streams converge at the target |
| 3 | Coil, jump into a full rotation, sweep the leading foot and absorb the landing | A rising spiral releases a travelling ring |
| 4 | Stamp, sink, draw both palms up and drive forward | Five main stones and smaller fragments rise, travel and fall |

## Rebuild or adapt

### Human

The mesh, skin weights, skeleton and skin maps come from the CC0
[Quaternius Universal Base Characters](https://quaternius.com/packs/universalbasecharacters)
pack via this [GLB distribution](https://github.com/Seyamalam/blood-league-kickoff/tree/aa02a4e6d8337a0604d2da131bcbbeb1f01badf0/public/assets/vendor/quaternius).
Rebuild from the repository root with Blender 5.2.

```sh
curl -fL https://raw.githubusercontent.com/Seyamalam/blood-league-kickoff/aa02a4e6d8337a0604d2da131bcbbeb1f01badf0/public/assets/vendor/quaternius/night-striker.glb -o /tmp/sw-human.glb
echo 'a466828c67a4acc9b2413212ce6d9cde235e3aed9b675680c14fd9673858f118  /tmp/sw-human.glb' | shasum -a 256 -c - &&
blender -b -t 3 -P tools/human_forms.py -- /tmp/sw-human.glb
godot --headless --path examples --import
```

The solver uses the source limb lengths and rest orientations to bake four
named actions in human.glb. The performance data uses stage sides, so
positive X maps to the character's anatomical left. UV2 stores bind-space
coordinates for training.gdshader. Open showcase.tscn to see the suit.
The GLB alone has the base material.

The water spray and wind profiles draw on the motion ideas in
[Spiraling Water Dragon Vortex](https://github.com/gokayfem/glsl-studies/blob/main/vfx_animated/lib/08_spiraling_water_dragon_vortex.glsl)
and [Jade Wind Tornado Ribbons](https://github.com/gokayfem/glsl-studies/blob/main/vfx_stylized/lib/09_jade_wind_tornado_ribbons.glsl).
The wind uses the ribbon batch. Water uses a separate swept mesh.

### Water study

Press 2 to loop the four-second study. C keeps the camera fixed for
inspection. The moving camera follows the gather, then opens out to the
target before contact at 2.92 seconds. The figure stays at its original scale.

* water.gd builds a single indexed surface from flattened 12-sided sections.
  The local frame follows the path and the topology cache is bounded.
* water.gdshader samples the opaque screen color with a normal offset.
  Local radius and view angle approximate thickness. This is screen-space
  refraction and cannot show offscreen objects or other transparent layers.
* showcase.gd samples wrist paths, adds smaller crests and reconstructs
  ballistic spray from release velocity. The impact fans collapse toward
  the floor. ring.gdshader supplies wet highlights and expanding ripples.

The effect is procedural. It does not simulate fluid collisions.
The check script reports a separate 240-frame water sample including
the arena and actor. It also checks for finite vertices and mesh cleanup.

### Tempest

Run `blender -b -t 2 -P tools/element_forms.py` from the repository root.
The generator shares the rig, pose solver and exporter with Thunderfall.
Start at frame 0 and end at 240 inclusive. The last key is the next
loop's first pose. Keep the Godot glTF import rate at 60 Hz.

The showcase samples each imported wrist and ankle track into world space
at startup. The actor transforms remain fixed. Rebuild the samples or
transform paths to actor space if moving an actor in a game. The target and
contact times are choreographed. They do not implement collision or damage.
The Godot scene drives the four GLB clips and the effects directly. The
ribbon batch lives in addons/sparkwright/forms/elements/streams.gd.

## Check and capture

```sh
godot --path examples --resolution 1920x1080 --disable-vsync -s res://elements/check.gd
```

This checks clip length, pose continuity, kick height, air time, foot
contact and effect visibility. It warms up for one loop before measuring
960 frames on a graphics device. The result excludes initial rig sampling.

Set FORMS_FRAMES to an existing directory to capture 960 JPEG frames.
FORMS_STUDY=1 captures the movement study. FORMS_TEST=1 selects key poses.
