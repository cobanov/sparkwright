# 6. Critique checklist

Go through this on every render. Report the single worst failure first.

**Gameplay**
- [ ] The gameplay sentence (what, where, how big, when) reads in under a second.
- [ ] One `primary` layer carries it; no secondary of similar size outshines it.
- [ ] Areas are drawn at their true size at ground level (`area_fill` 0.8–1.35).
- [ ] Loudness matches `importance`: a basic hit is small, a defensive effect is
      quieter than a damage effect, only an ultimate is the loudest on every axis.
- [ ] It would still read with four other effects on screen.

**Read**
- [ ] The effect's class is obvious from the sheet without the brief.
- [ ] The impact frame is the brightest and lands within the target peak time
      (first 100 ms for hits).
- [ ] The silhouette reads on the `gameplay_far` camera.
- [ ] It is visible on both `dark` and `bright` backgrounds.

**Shape and value**
- [ ] Each layer has a distinct shape and job; no two layers merge into one blob.
- [ ] The core is brighter than the edges; values fall off as it cools.
- [ ] Hot cores come from a `gradient_map`, not from intensity: the body keeps its
      hue, edges are saturated and darker, white is only the very core.
- [ ] Fire, smoke and magic burn away (`erosion`) instead of turning transparent as
      a whole; they have internal flow (`distort`).
- [ ] No uniform pellets: sizes vary (a few big, many small), particles meander
      (`turbulence`) unless they must fly straight, shapes are not radially
      symmetric unless the gameplay shape is.
- [ ] Impacts and releases are dressed: sparks, a little debris or smoke, bent air
      (`refract` shockwave or haze, checked over textured ground), crackle for
      electric effects; each quieter than the primary.
- [ ] Directional elements point the right way (away from the surface, along the
      barrel, upward for heals).

**Color**
- [ ] One dominant hue plus white core and at most one accent.
- [ ] No two strong complementary hues; a complement is a quiet secondary.
- [ ] No pure black fields, no fully saturated or pure white areas; team colors free.
- [ ] No saturated color blown to white (lint: intensity warnings).

**Timing**
- [ ] Peak and end times match the target (metrics: `peak_brightness_time`,
      `peak_coverage_time`, `last_visible_time`).
- [ ] Anticipation (where it fits), an eased main beat, a quieter dissipation.
- [ ] Nothing pops: alpha fades rather than cuts, lifetimes vary.
- [ ] Short linger: `half_life_s` small for hits; large lasting layers keep some
      transparency at their peak.
- [ ] Loops have no visible seam.

**Cost and hygiene**
- [ ] `lint` is clean (no warnings).
- [ ] `stats` is inside the budget for the effect's class.
- [ ] `bounds_radius` covers the effect (`max_extent_m` / 2 ≤ radius).
