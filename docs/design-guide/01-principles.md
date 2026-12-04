# 1. Principles

An effect is a message to the player: *something happened here, this big, this
dangerous, and it is over now*. Everything below serves that message.

## Three beats

Most one-shot effects have three beats. Design them separately, then check that they
hand over cleanly.

1. **Anticipation** (optional, 0–300 ms). A short build-up that tells the player
   something is coming: a gathering glow, a sigil drawing itself, sparks pulled
   inward. Skip it for instant events such as bullet hits.
2. **Impact** (one to three frames at peak). The brightest, largest, simplest moment.
   A flash, a ring, a burst. It must land on the gameplay event, not after it. If the
   player cannot tell when the hit happened, the impact is too soft or too late.
3. **Dissipation** (the long tail). Smoke, embers, fading rings, debris settling. It
   carries the aftermath, keeps the screen from snapping back to empty, and must get
   out of the way of the next event.

A useful rule of thumb: the impact is short and bright, the dissipation is long and
dim. An effect that stays bright for its whole life reads as a light source, not an
event.

## Shape before detail

At gameplay distance an effect is a silhouette of a few pixels. Decide the overall
shape first (a dome, a cone pointing away from the hit, a vertical column, a flat
ring on the ground) and only then add texture. Check the shape by rendering with the
`gameplay_far` camera: if it reads as a smudge there, more detail will not help.

- Give each layer a distinct job and a distinct shape. Two layers that are both soft
  round blobs of the same size merge into one.
- Contrast big with small: one large soft element plus many small sharp ones reads
  better than many medium ones.
- Direction carries meaning. Sparks fly away from the surface that was hit; a muzzle
  flash points along the barrel; heal motes rise.

## Value first, color second

The eye reads brightness before hue. Plan the effect in grayscale:

- The impact frame should contain the brightest values of the whole effect.
- The core is brighter than the edges. Hot centers fade to cooler, darker rims.
- Keep a dark or mid-value element (smoke, dust, a scorch) when the effect sits on a
  bright background, otherwise it vanishes on the `bright` stage preset.

Then color:

- One dominant hue per effect, plus white for the hottest core and at most one accent.
- Shift hue as things cool: white → yellow → orange → deep red for fire; white →
  cyan → blue for electric.
- `intensity` above about 3 on saturated colors pushes them toward white under tone
  mapping. Let glow and size carry brightness instead; the linter warns about this.

## Additive versus alpha

- **Additive** (`unlit_additive`, or `blend: "add"`) brightens what is behind it. Use
  it for light, fire cores, sparks, magic. It disappears on white backgrounds.
- **Alpha** (`unlit_alpha`, or `blend: "alpha"`) covers what is behind it. Use it for
  smoke, dust, debris, scorch marks. It can darken, additive cannot.
- An effect that only uses additive layers looks weightless. Add one alpha layer for
  substance.

## Readability rules

- The effect must be readable on all four stage backgrounds (`dark`, `mid`, `bright`,
  `checker_ground`). Check at least `dark` and `bright`.
- Gameplay effects must not hide the thing the player needs to see. Keep long-lived
  smoke low in opacity and out of the line of fire.
- Size communicates power. A small enemy's hit and a boss's slam should not differ
  only in color.
- Repetition breeds fatigue. Effects that play often (footsteps, bullet hits) should
  be small, short and vary per spawn (`SwEffect.vary_seed`, random rotation and
  lifetime ranges).
