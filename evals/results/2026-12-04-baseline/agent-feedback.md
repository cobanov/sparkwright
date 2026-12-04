# Agent feedback, baseline run (2026-12-04)

Condensed from the four eval agents' reports. Each item is something the agent hit while
working only from the skill and the CLI. Status is what changed afterwards.

| # | Problem reported | Reported by | Status |
|---|---|---|---|
| 1 | No large-explosion or smoke-column archetype; scaling explosion_small up took 6+ ops | A | open |
| 2 | Additive layers vanish or wash out on `bright`; no metric or lint flags it | A, B, C | open |
| 3 | `peak_brightness_time` (mean luminance) peaks late when smoke dominates; disagrees with `stats.peak_time` | A, B | open |
| 4 | Bounds "may travel" estimate looked too large next to the measured extent | A | open |
| 5 | Patch path forms only shown by one example (`/layers/sparks/lifetime`) | A | open |
| 6 | Small effects hard to judge in the default sheet (no zoom/crop) | A | open |
| 7 | `get` output needs parsing to chain patches | A | open |
| 8 | Option values starting with `-` crash the CLI (`--position -2,0,0`) | B | open |
| 9 | World-space trails need `--position/--move-to` to judge; the skill does not say so | B | open |
| 10 | Patches apply with warnings; easy to miss | B, C | open |
| 11 | Archetypes hard-code colors outside params (impact_spark fade to red) | B | open |
| 12 | No per-layer metrics; `--solo` is the only way | B, C | open |
| 13 | Multi-word catalog queries are AND-matched; `droplet` not found | B | open |
| 14 | `billboard: "camera"` on `lib:plane` lints ok but does nothing | C | open |
| 15 | No swirl/orbit motion; `radial_speed` units unclear | C | open |
| 16 | Renders of the same rev with other options overwrite one sheet path | C | open |
| 17 | Track/key format has to be inferred from the long schema | C | open |
| 18 | Auto-framed sheets hide absolute size; only `max_extent_m` tells it | D | open |
| 19 | "One change per patch" unclear when one fix needs several ops | D | open |
| 20 | Dissolve `intensity` brightens the body with the edge; wants `edge_intensity` | D | open |
| 21 | Gathering/inward motion (`radial_speed` < 0) not in the skill | D, C | open |
| 22 | Created effects keep the archetype's description | D | open |
