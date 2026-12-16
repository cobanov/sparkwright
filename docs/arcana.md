# Arcana 30

Run the [gallery](../examples/arcana/gallery.tscn) with Godot 4.7 Forward+.

```sh
godot --headless --path examples --import
godot --path examples res://arcana/gallery.tscn
```

Use left and right to select, L to loop one, R to replay, Space to pause
and S to toggle quarter speed. Each performance lasts three seconds.
The gallery uses a shared camera and an illuminated procedural floor.

## In a game

Add [effect.tscn](../addons/sparkwright/forms/arcana/effect.tscn) under a Node3D.
Choose Spell in the Inspector. Its local origin is the floor contact point.
Use uniform scale and an active Camera3D. Enable glow for the bright edges.
The floor, camera and title are gallery features. A one-shot instance clears
itself and emits finished at three seconds. Reuse it or free it on that signal.

```gdscript
var effect = preload("res://addons/sparkwright/forms/arcana/effect.tscn").instantiate()
add_child(effect)
effect.global_position = contact_point
effect.finished.connect(effect.queue_free)
effect.play(7) # Ember Seraph, zero-based
```

The effects form an experimental GDScript library using a dynamic ArrayMesh.
They do not implement gameplay, hit detection, audio or .vfx serialization.

## Lumen lighting and motion

Press B to switch between full quality and balanced rendering. Balanced uses
80% internal resolution, FXAA, a hard key shadow and no SSAO. It keeps the
same casts, light paths, material shading and volumetric fire. Start with
`ARCANA_BALANCED=1` to use this preset in the gallery or benchmark.

The effect now owns up to four pooled, unshadowed point lights. Turn off
`cast_light` on secondary instances when a level has a tight light budget.
The key casts soft directional shadows on opaque surfaces in the full gallery.
The slate shader approximates contact under floating forms with a soft mask.
The plume samples the noise field toward a light to approximate local shading.
Its cool smoke and warm core are art-directed gradients. Filament highlights
share one RGB compression factor to retain hue.

### Motion principles in the casts

1. Squash and stretch. The mercury transform scales Y by s and X/Z by
   1/√s. This preserves volume through the stretch, before surface ripples.
2. Anticipation. The priming ring expands a little before collapsing inward.
3. Staging. The shield surface catches a short flash at each point of contact.
4. Pose to pose and straight ahead. The wing has opening, lift and recovery
   poses. Sparks follow launch velocity, gravity and a rebound. The trajectories
   are evaluated analytically so seeking never depends on the previous frame.
5. Follow-through and overlap. Wing tips and satellite drops lag the body.
6. Slow in and out. Two time curves separate attacks from sustained spells.
7. Arcs. Comets and lanterns carry their lights along curved 3D paths.
8. Secondary action. The spark rebound loses vertical and lateral speed.
9. Timing. Starfall contacts occur at 0.74, 1.03, 1.32 and 1.61 seconds.
10. Exaggeration. Ice spikes briefly overshoot by up to 7.5%.
11. Solid drawing. Faceted ice, shadowed petals and metal droplets maintain
    volume as the camera changes angle.
12. Appeal. Dark petal roots, coral tips and a gold center separate layers
    without turning the flower into a uniform bright patch.

### Readability review

The visual cues communicate where a strike lands, which surface blocks it,
or where a sustained field persists. The gallery has no combat simulation.
Damage cues get a brief high peak. Sustained and defensive effects emphasize
the silhouette, with short accents for contact.

Run the following with an existing output directory to capture the shield
among ice, meteors, a flower and chained lightning at three times.

```sh
ARCANA_REVIEW_OUT=/tmp godot --path examples --resolution 960x540 -s res://arcana/readability.gd
```

| Riot VFX criterion | Five-cast observation |
| --- | --- |
| Primary action | Pass. In the 0.59 s frame the shield silhouette and incoming meteor directions are visible. |
| Area | Partial. Ground marks show visual positions. Hitboxes are unavailable for comparison. |
| Intensity tier | Partial. The shield stays quiet until struck. The lotus still draws attention at full bloom. |
| Value | Pass. Shield contacts and ice tips remain visible in greyscale. |
| Color | Partial. Warm strikes separate from blue ice. Team palettes remain untested. |
| Shape | Partial. Motion trails support the main shapes. Scanned stone is a deliberate PBR choice. |
| Timing | Pass. Four spaced meteor contacts leave individual fading pools. |
| Noise | Partial. At 1.58 s the shield outline survives but the relay and meteors compete. |

## PBR materials

The gallery uses a directional key with shadows, a cool rim, effect-driven
point lights and an HDR environment. The camera background stays
dark. In your own scene supply a sky or reflection probe and direct light.
The standalone effect combines its local lights with level lighting.

* matter.gdshader handles the opaque shard and plate mesh. Rock uses a
  scanned base color, OpenGL normal and packed ambient occlusion and
  roughness. The cut faces vary with angle. Ice uses a frosted dielectric
  with approximate transmission based on facet UVs. Metal uses a microfacet
  response with fine roughness variation.
* quicksilver.gdshader deforms the center of a 19-instance sphere batch and
  estimates the surface normal from adjacent positions. Satellites remain
  separate spheres. This does not simulate fluid merging.
* liquid.gdshader shades the crown with screen-space refraction. It samples
  opaque scene color only. The underlying floor is not a planar reflection.
* ink.gdshader keeps light trails emissive and mixes surface lighting into
  petals, smoke and orbs. Small flares and dust use layered cards that
  can intersect at unusual view angles.
* plume.gdshader integrates a turbulent field through a local volume in
  48 front-to-back steps. Depth clips the integration at opaque surfaces.
  The five volume presets are 01, 03, 08, 20 and 23. Disable volumetric_fire
  on an instance to use the lighter fallback.
* membrane.gdshader paints a spherical cellular shell on presets 03, 13 and
  22. The contact wave follows the angular position of the animated strike.
  A fresh instance inherits light, shadows and reflections from your level.

### Rustlab technique review

Reviewed [SFX Lab at 87ede4e](https://github.com/octopus7/rustlab/tree/87ede4e/sfxlab).
The original Rustlab shader previews were rendered separately for comparison,
with a 64³ noise lattice, 12-degree camera pitch and a three-second sample.
The Godot effects have their own timing and geometry. Matching numbers refer
to similar subjects or techniques. They do not imply identical compositions.
See the [upstream MIT license](https://github.com/octopus7/rustlab/blob/87ede4e/LICENSE).

| Arcana | Study | Technique applied |
| --- | --- | --- |
| 01 | [Inferno](https://github.com/octopus7/rustlab/blob/87ede4e/sfxlab/effects/inferno/effect.wgsl) | Separate extinction and color, slow eddies and fast rising detail |
| 03 | [Ball Lightning](https://github.com/octopus7/rustlab/blob/87ede4e/sfxlab/effects/ball-lightning/effect.wgsl) | Attach branching arcs to points on the same moving sphere |
| 08 | [Phoenix Rebirth](https://github.com/octopus7/rustlab/blob/87ede4e/sfxlab/effects/phoenix-rebirth/effect.wgsl) | Longitudinal shafts, angled barbs and a warm tip gradient |
| 09 | [Black Rose](https://github.com/octopus7/rustlab/blob/87ede4e/sfxlab/effects/black-rose/effect.wgsl) | Curved petal surfaces with rolled edges, veins and delayed opening |
| 13 | [Amber Aegis](https://github.com/octopus7/rustlab/blob/87ede4e/sfxlab/effects/amber-aegis/effect.wgsl) | Two-sided shell and a pulse across neighboring cells |
| 28 | [Chain Lightning](https://github.com/octopus7/rustlab/blob/87ede4e/sfxlab/effects/chain-lightning/effect.wgsl) | Slow carrier bend with rapidly varying twigs |
| 30 | [Kilonova](https://github.com/octopus7/rustlab/blob/87ede4e/sfxlab/effects/kilonova/effect.wgsl) | Two accelerating orbital tracks followed by collision and expansion |

### Material sources

All seven 1K assets are [CC0 from Poly Haven](https://polyhaven.com/license).
The reference shader previews in the earlier comparison are separate.

| Asset | Author | Use |
| --- | --- | --- |
| [Studio Small 09](https://polyhaven.com/a/studio_small_09) | Sergej Majboroda | Studio panorama for image-based lighting |
| [Slate Floor 02](https://polyhaven.com/a/slate_floor_02) | Dimitrios Savva | Gallery floor, diffuse, nor_gl and arm |
| [Rock Face 03](https://polyhaven.com/a/rock_face_03) | Dario Barresi and Rico Cilliers | Stone plates, diffuse, nor_gl and arm |

Only the stone maps are required by the reusable scene. The HDR and floor
maps live under examples/arcana/studio.

## Visual review

The following studies were used as visual references for motion, shape and
material response. Several pairs share just one property. Source previews are
at a different resolution and camera angle. The offline comparison pairs
three-second loops and includes the original project's MIT notice.
See [GLSL Studies credits](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/credit.md).

| ID | Effect | Reference | Median ms | p95 ms |
| --- | --- | --- | ---: | ---: |
| 01 | Cinder Crown | [fuel air fireball explosion](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/vfx_realistic/lib/01_fuel_air_fireball_explosion.glsl) | 24.79 | 33.47 |
| 02 | Glacier Choir | [frost teal ice nova spikes](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/vfx_stylized/lib/05_frost_teal_ice_nova_spikes.glsl) | 15.92 | 22.74 |
| 03 | Plasma Bloom | [neon magenta plasma grenade](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/vfx_stylized/lib/08_neon_magenta_plasma_grenade.glsl) | 24.26 | 34.90 |
| 04 | Fault Line | [amber earth seismic fissure](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/vfx_stylized/lib/06_amber_earth_seismic_fissure.glsl) | 17.06 | 26.12 |
| 05 | Tidal Bell | [impact splash crown](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/liquids/lib/01_impact_splash_crown.glsl) | 16.48 | 21.77 |
| 06 | Starfall | [arcane meteor impact dome](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/vfx_palette/lib/08_arcane_meteor_impact_dome.glsl) | 15.85 | 24.34 |
| 07 | Event Horizon | [violet void blackhole pull](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/vfx_stylized/lib/04_violet_void_blackhole_pull.glsl) | 15.47 | 21.81 |
| 08 | Ember Seraph | [rising phoenix wing flare](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/vfx_animated/lib/06_rising_phoenix_wing_flare.glsl) | 20.36 | 27.01 |
| 09 | Moon Lotus | [sakura pink healing blossom](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/vfx_stylized/lib/07_sakura_pink_healing_blossom.glsl) | 14.44 | 21.02 |
| 10 | Sun Gate | [summoning circle ascension pillar](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/vfx_animated/lib/10_summoning_circle_ascension_pillar.glsl) | 18.26 | 24.93 |
| 11 | Stormroot | [arcane chain lightning arc](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/vfx_palette/lib/09_arcane_chain_lightning_arc.glsl) | 22.48 | 32.40 |
| 12 | Sands of Time | [orbiting elemental trinity rings](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/vfx_animated/lib/02_orbiting_elemental_trinity_rings.glsl) | 16.17 | 22.12 |
| 13 | Prism Aegis | [arcane shield hex barrier](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/vfx_palette/lib/02_arcane_shield_hex_barrier.glsl) | 16.47 | 21.68 |
| 14 | Mirror Passage | [arcane portal rift vortex](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/vfx_palette/lib/10_arcane_portal_rift_vortex.glsl) | 17.50 | 25.29 |
| 15 | Twin Comets | [arcane homing orb trail](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/vfx_palette/lib/05_arcane_homing_orb_trail.glsl) | 18.13 | 24.45 |
| 16 | Crosscut | [rapid combo slash flurry](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/vfx_animated/lib/05_rapid_combo_slash_flurry.glsl) | 17.04 | 23.22 |
| 17 | Wind Spire | [jade wind tornado ribbons](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/vfx_stylized/lib/09_jade_wind_tornado_ribbons.glsl) | 17.01 | 24.32 |
| 18 | Koi Lanterns | [spiraling water dragon vortex](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/vfx_animated/lib/08_spiraling_water_dragon_vortex.glsl) | 17.92 | 27.05 |
| 19 | Briar Snare | [sakura pink healing blossom](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/vfx_stylized/lib/07_sakura_pink_healing_blossom.glsl) | 16.82 | 24.87 |
| 20 | Solar Prominence | [breathing nebula magic sphere](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/vfx_animated/lib/04_breathing_nebula_magic_sphere.glsl) | 19.98 | 29.54 |
| 21 | Quicksilver | [morphing liquid mercury singularity](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/vfx_animated/lib/09_morphing_liquid_mercury_singularity.glsl) | 15.97 | 21.32 |
| 22 | Faraday Cage | [pulsing emp electromagnetic grid](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/vfx_animated/lib/07_pulsing_emp_electromagnetic_grid.glsl) | 17.13 | 22.32 |
| 23 | Lava Fountain | [propagating flame wave corridor](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/vfx_animated/lib/03_propagating_flame_wave_corridor.glsl) | 17.53 | 25.69 |
| 24 | Glass Break | [frost teal ice nova spikes](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/vfx_stylized/lib/05_frost_teal_ice_nova_spikes.glsl) | 14.91 | 21.86 |
| 25 | Verdant Pulse | [arcane buff aura vortex](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/vfx_palette/lib/07_arcane_buff_aura_vortex.glsl) | 15.92 | 22.66 |
| 26 | Polar Veil | [breathing nebula magic sphere](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/vfx_animated/lib/04_breathing_nebula_magic_sphere.glsl) | 17.05 | 22.94 |
| 27 | Gravity Lens | [violet void blackhole pull](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/vfx_stylized/lib/04_violet_void_blackhole_pull.glsl) | 14.99 | 21.00 |
| 28 | Storm Relay | [arcane chain lightning arc](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/vfx_palette/lib/09_arcane_chain_lightning_arc.glsl) | 17.06 | 23.58 |
| 29 | Blade Mandala | [orbiting elemental trinity rings](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/vfx_animated/lib/02_orbiting_elemental_trinity_rings.glsl) | 15.79 | 21.65 |
| 30 | Astral Collapse | [charge and release energy nova](https://github.com/gokayfem/glsl-studies/blob/fbd8580b87b6b29578f3a4a0f9249128a7de64c9/vfx_animated/lib/01_charge_and_release_energy_nova.glsl) | 17.11 | 25.23 |

## Validation

The table reports full quality frame intervals with a single effect, gallery floor and
post-processing on M4 Pro at 1920×1080, VSync disabled. Each effect is
sampled at 60 evenly spaced points across its three seconds after shader
warmup. These are wall-clock intervals including presentation and CPU work.
Lumen at full quality recorded 17.04 ms median, 26.67 ms p95 and 956
intervals above 16.67 ms. Balanced recorded 9.48 ms median, 16.30 ms p95
and 75 intervals above budget at 1536×864 internal resolution.
The previous PBR capture had a median of 11.59 ms and p95 of 19.40 ms. 247 of
1,800 intervals exceeded 16.67 ms. The earlier unlit capture recorded
8.69 ms, 15.85 ms and 74 intervals over budget under the same test settings.
These separate runs include geometry and lighting changes.
Profile again on target hardware with actual gameplay and concurrent effects.

```sh
godot --headless --path examples -s res://arcana/instance_check.gd
godot --path examples --resolution 1920x1080 --disable-vsync -s res://arcana/check.gd
```

Set ARCANA_BALANCED=1 before the benchmark command for the lighter profile.
Set ARCANA_OUT to an existing directory and ARCANA_FPS to 60 to record
numbered JPEGs. ARCANA_BEATS=0.35,1.3,2.4 selects specific times in seconds
for each effect instead. Capture FPS controls sampling only.
