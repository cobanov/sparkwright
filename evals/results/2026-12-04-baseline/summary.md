# Baseline run, 2026-12-04

Setup: four agents, five briefs each, given only the skill (`skills/sparkwright-vfx/`)
and the CLI in `evals/workspace/`. Effects are in `effects/`, metric scores in
`scores.json`, rubric scores in `rubric.json`, renders in `renders/`.
The rubric was scored by a separate reviewer that saw only each brief and its
dark-stage contact sheet (chimney_smoke renders on mid only, so its mid sheet was used).

## Totals

- Metric pass (score ≥ 0.8): 19/20
- Rubric mean ≥ 3.0: 14/20 (mean of all scores 3.13)
- Both (brief passes): 13/20
- Rubric means per criterion: brief 3.1, read 3.15, value_color 3.3, timing 3.35, polish 2.75

## Per brief

| Brief | Metric | Metric pass | Rubric | Pass | Reviewer note |
|---|---|---|---|---|---|
| pistol_hit_metal | 0.91 | yes | 3.2 | yes | Right tiny fast spark flash but sparks are nearly invisible specks after 70 ms; reads as a dot. |
| rifle_hit_dirt | 0.91 | yes | 2.4 | no | A single soft tan blob slowly swells; no distinct clods thrown and falling, and the puff is slow, not a sharp impact. |
| shotgun_muzzle | 0.91 | yes | 3.2 | yes | Flash is narrow and tall rather than wide, and the smoke is a small gray ball that barely lingers. |
| grenade_explosion | 0.91 | yes | 2.8 | no | Good white flash and ring, but fireball is small and brief, smoke is weak, sparks missing and the ring is a thin line. |
| barrel_explosion_big | 0.91 | yes | 2.6 | no | Fireball is a low cluster of blobs, not tall, and the black smoke column is just faint gray wisps. |
| fireball_projectile | 1 | yes | 2.8 | no | Hot orange glow ball but no visible ember trail, so it reads as a static orb rather than a moving projectile. |
| ice_shard_impact | 1 | yes | 3.0 | yes | Shards and flash read but are tiny and white; frost mist and cyan color are weak. |
| sword_swing_fire | 0.91 | yes | 3.8 | yes | Fast fiery arc with bright leading edge reads well; the dot sparks look like uniform pellets and arc is hard-edged. |
| dagger_stab | 1 | yes | 3.4 | yes | Subtle white-red flash fits, but droplets are tiny pink specks, barely visible as blood. |
| heal_burst | 0.91 | yes | 3.6 | yes | Green beam, floor rune ring and motes read well and gentle; beam is a flat cylinder and the motes are sparse. |
| poison_cloud | 1 | yes | 3.2 | yes | Translucent green low cloud is on brief but is a static clump with spiky card edges and little visible motion. |
| shield_hit | 1 | yes | 3.6 | yes | Fresnel bubble with hex pattern and ripple ring looks good; the floor halo is odd and the pulse is not very punchy. |
| coin_pickup | 1 | yes | 4.0 | yes | Golden flash and star sparkles are cheerful and short; slightly small and the ground ring is a distraction. |
| level_up | 1 | yes | 3.0 | yes | Gold pillar and ring exist but the pillar is a hard-edged thin tube, the ring is small, and spiral sparkles are barely seen. |
| lightning_bolt | 1 | yes | 3.8 | yes | White-violet jagged bolt with ground sparks reads well; flicker is subtle and scorch is faint. |
| torch_flame | 0.78 | no | 3.2 | no | Warm flame is steady, but it is built from stacked triangle cards that look faceted, and the embers are orange triangles. |
| chimney_smoke | 1 | yes | 2.2 | no | Only a tiny horizontal smudge with no rise or drift; it does not read as a chimney plume. |
| teleport_out | 1 | yes | 3.0 | yes | Rune ring, inward motes and violet pop read as a sequence, but the pop is a big translucent sphere and the flash is soft. |
| enemy_death_dissolve | 1 | yes | 3.0 | yes | Lava-textured sphere with ash is a decent dissolve idea, but the stand-in body sits flat then pops to orange abruptly. |
| magic_missile_hit | 1 | yes | 2.8 | no | Pink flash and ring present but both tiny, with the ring a thin hairline and motes sparse white dots. |

## What this says

The metric gate is loose: almost every effect passes it while a third look weak.
The common rubric failures are scale (effects too small for the frame), missing
secondary elements (trails, clods, smoke columns) and static motion. The agents'
own reports of tool problems are in `agent-feedback.md`.
