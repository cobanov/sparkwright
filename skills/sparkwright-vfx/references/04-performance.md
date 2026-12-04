# 4. Performance

Effects run many times at once on all kinds of hardware. `sparkwright stats` reports the
cost of an effect; compare it with the budget for the effect's class:

| Budget (per effect instance) | Small / frequent | Medium | Large / rare |
|---|---|---|---|
| Emitters (particle layers) | ≤ 2 | ≤ 4 | ≤ 6 |
| Draw calls | ≤ 4 | ≤ 8 | ≤ 12 |
| Peak live particles | ≤ 50 | ≤ 200 | ≤ 600 |
| Peak overdraw estimate | ≤ 2 | ≤ 4 | ≤ 6 |
| Lights | ≤ 1, ≤ 150 ms | 1 | ≤ 2 |

## Where the cost goes

- **Overdraw** (many large, overlapping transparent sprites) is the usual GPU killer,
  not particle count. Fewer, smaller smoke sprites with good textures beat many big
  ones. `stats` estimates it as summed sprite area over the effect's footprint.
- **Draw calls**: every particle layer and mesh layer is at least one. Merge layers
  that share a material and timing.
- **Lights** with shadows are expensive; Sparkwright lights have shadows off by
  default. Keep them short.
- **max_particles** is allocated up front. Set it close to the real peak (`stats`
  reports `peak_particles`), not to a round large number.

## Habits

- Measure before and after every change that adds layers or particles.
- Prefer a texture that already contains detail (a flipbook, a streaked noise) over
  more particles.
- Frequent effects (bullet hits) get the smallest budget; spend on rare, important
  moments.
- Keep `bounds_radius` accurate: too small and the effect is culled while visible
  (lint warns), too large and it is never culled.
