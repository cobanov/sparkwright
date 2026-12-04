# ADR 0018: Riot's VFX guide is the readability reference

- Status: Accepted
- Date: 2026-12-04
- Plan reference: §11 (lint), §13 (design guide), §15 (evals)

## Context

Sparkwright exists so that agents and people make effects that *read* in a game, not
just effects that look busy. The design guide had sound but home-grown rules. The
maintainer named one public document as the most important reference for the
project: Riot Games' *The Complete Guide to Creating Visual Effects within League of
Legends* (League of Legends VFX discipline, October 2017,
[archived PDF](https://web.archive.org/web/20200312054129id_/https://nexus.leagueoflegends.com/wp-content/uploads/2017/10/VFX_Styleguide_final_public_hidpjqwx7lqyx0pjj3ss.pdf)).
It is written for a competitive game where many effects overlap, which is the hard
case for readability, and its rules are concrete enough to check by machine.

## Decision

1. The guide's rules are the yardstick for the design guide, the skill, lint, render
   metrics, the archetypes and the eval rubric. The design guide restates them in our
   own words, links the guide, and says where Sparkwright extends them.
2. Rules that can be checked become format hints and lint checks (all experimental
   in format 0, no migration needed because every field is optional):

   | Guide rule | Sparkwright |
   |---|---|
   | Primary element carries gameplay; secondary is darker, softer, more transparent | layer `role` (`primary` / `secondary`); lint warns when a secondary of comparable size is louder than the primary |
   | Opposite hues compete; a complement must be the quiet secondary | lint warns on two strong layers more than 120 HSV degrees apart unless one is a quiet secondary |
   | Avoid 0 % and 100 % value and saturation | lint info on pure-black alpha layers and fully saturated peaks |
   | Effects show their true area, at ground level | effect `area`; lint requires a ground-level marker and covering bounds; `render` reports `area_fill` and warns outside 0.8–1.35 |
   | Loudness matches importance (idle → ultimate) | effect `importance` (`ambient`, `basic`, `defensive`, `damage`, `major`, `ultimate`) with lint checks on size, opacity and saturation |
   | Anticipation, main beat, dissipation; outros quieter | lint warns when particles or meshes end at full strength (pop) |
   | Dynamic timing (ease-out) beats linear | lint info on linear growth of scale or width |
   | Short linger, transparency at peak | lint info on long holds near full opacity; `render` reports `attack_s`, `half_life_s`, `linger_s` |

3. Riot's palettes, screenshots and text are not shipped. The library is CC0 with
   provenance (ADR 0013), and a palette copied from the guide would carry a false
   license. The design guide describes the palette *structure* the guide shows (one
   dominant hue at about half, an analogous support, small near-white and accent
   shares) and gives original example palettes.

## Consequences

- Every archetype carries `importance`, `role` on its drawn layers and, where it
  stands for an area, `area`. All archetypes lint clean under the new checks.
- The thresholds are judgment calls tuned on the library; they are lint warnings, so
  an author can override them with a reason.
- The checks estimate loudness from colors, intensity, alpha and element size in the
  file. They cannot see textures or overdraw; the render metrics and the critique
  checklist cover what the file cannot.
