# 6. Critique checklist

Go through this on every render. Report the single worst failure first.

**Read**
- [ ] The effect's class is obvious from the sheet without the brief.
- [ ] The impact frame is the brightest and lands within the target peak time
      (first 100 ms for hits).
- [ ] The silhouette reads on the `gameplay_far` camera.
- [ ] It is visible on both `dark` and `bright` backgrounds.

**Shape and value**
- [ ] Each layer has a distinct shape and job; no two layers merge into one blob.
- [ ] The core is brighter than the edges; values fall off as it cools.
- [ ] Directional elements point the right way (away from the surface, along the
      barrel, upward for heals).

**Color**
- [ ] One dominant hue plus white core and at most one accent.
- [ ] No saturated color blown to white (lint: intensity warnings).

**Timing**
- [ ] Peak and end times match the target (metrics: `peak_brightness_time`,
      `peak_coverage_time`, `last_visible_time`).
- [ ] Nothing pops: alpha fades rather than cuts, lifetimes vary.
- [ ] Loops have no visible seam.

**Cost and hygiene**
- [ ] `lint` is clean (no warnings).
- [ ] `stats` is inside the budget for the effect's class.
- [ ] `bounds_radius` covers the effect (`max_extent_m` / 2 ≤ radius).
