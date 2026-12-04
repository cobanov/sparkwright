# 2. Timing

Times are from the effect's start. "Peak" is the frame of highest brightness; "end"
is when the last pixel is gone. Ranges, not exact values: shorter for frequent or
small effects, longer for rare or large ones.

| Effect class | Anticipation | Peak | Dissipation ends | Typical size (radius) |
|---|---|---|---|---|
| Bullet / small hit | none | 0–30 ms | 0.25–0.6 s | 0.3–1 m |
| Melee hit | none | 0–50 ms | 0.3–0.6 s | 0.5–1.5 m |
| Muzzle flash | none | 0–20 ms, gone by 60 ms | smoke to 0.5 s | 0.3–0.8 m |
| Sword slash | none | 50–150 ms (arc fully drawn) | 0.3–0.45 s | 1–2 m |
| Small explosion | 0–50 ms | 30–100 ms | 1.2–2 s | 2–4 m |
| Large explosion | 0–150 ms | 80–200 ms | 2–4 s | 5–10 m |
| Spell cast (burst) | 150–400 ms | right after anticipation | 0.6–1.2 s | 1–3 m |
| Lightning strike | 0–50 ms | 0–50 ms, with 2–4 flickers | 0.4–0.8 s | tall: 3–6 m |
| Pickup / collectible | — | looping, 1–2 s period | — | 0.3–0.8 m |
| Buff / aura | 0–300 ms fade-in | looping, 1.5–3 s period | 0.3 s fade-out | 0.8–1.5 m |
| Ambient (fire, smoke) | — | looping, 2–4 s period | — | 1–4 m |
| Death / dissolve | 0–200 ms | 100–300 ms | 1–2 s | object size |

## Rules of thumb

- **The first 100 ms decide the read.** Sparkwright's contact sheet shows dense frames
  there for this reason. A hit whose peak is after 100 ms feels laggy.
- **Ease out, not in.** Things that burst decelerate: use `out_quad`, `out_cubic` or
  `out_expo` for scale and speed. `in_*` eases suit anticipation (gathering).
- **Fade alpha late, shrink size early** for sparks; **grow size and fade alpha
  together** for smoke.
- **Particle lifetime ranges** of about ±30% avoid a visible "everything dies at once"
  edge.
- **Lights are the shortest layer.** A light pulse of 60–150 ms sells an impact; a
  light that lingers makes the scene flicker.
- **Looping effects** need a period with no visible seam: animate with keys whose last
  value equals the first, and use emitters with continuous `rate`.
- Keep `duration` honest: lint warns when layers outlive the effect, and the pool
  reclaims the node at `duration` plus the drain time.
