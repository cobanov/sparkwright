# 1. Principles

An effect is a message to the player: *something happened here, this big, this
dangerous, and it is over now*. Decoration comes second.

These rules follow Riot Games' public
[VFX guide for League of Legends](https://web.archive.org/web/20200312054129id_/https://nexus.leagueoflegends.com/wp-content/uploads/2017/10/VFX_Styleguide_final_public_hidpjqwx7lqyx0pjj3ss.pdf)
(2017), Sparkwright's main reference for readable effects (ADR 0018). The guide is
written for a game where ten characters cast at once; an effect that reads there
reads anywhere. Its goals, in priority order: clear gameplay, little clutter, then
theme, then surprise. When they conflict, clarity wins.

## Start with the gameplay sentence

Before choosing a texture, write one sentence: *what* happens, *where*, *how big*,
*when*, and *how important* it is. "An enemy ground slam stuns everyone within 2.3 m,
0.4 s after the wind-up." Put the numbers in the file: `area`, `importance`,
`duration`, the timing of the main beat.

## Primary and secondary

Split every effect into one **primary** element and its **secondary** elements, and
mark them with `role`.

| | Primary | Secondary |
|---|---|---|
| Job | Carries the gameplay sentence: where, how big, when | Theme, richness, flavor |
| Value | Highest in the effect, white-hot core | Lower |
| Opacity | High | Low (peak alpha about 0.7 or less) |
| Silhouette | Clear, strong shape | Soft, blurry, simple |
| Motion | The intense movement | Subtle |
| Color | One clear hue | Where extra hues and wider saturation may live |

For an area, the primary is the edge that shows the radius, not the swirl inside it.
For a projectile, it is the bright head, not the trail and flecks behind it. Small,
bright flecks are a normal secondary: what must not happen is a secondary of similar
size outshining the primary (lint warns).

## Show the true area

- An effect stands for a gameplay area or hitbox. Draw it at its **true size**: if
  the explosion cannot fill the radius, add a subtle ring that does.
- Mark areas **on the ground** (`decal`, or a `lib:plane` / `ring` / `disc` mesh
  without billboard). Tall or camera-facing shapes shift with the camera angle and
  lie about where the area ends.
- Declare `area` in the file. Lint then requires a ground-level marker and bounds
  that cover it, and `render` reports `area_fill` (drawn width / area width) and warns
  outside 0.8–1.35.

## Loudness follows importance

An effect is as loud as its gameplay impact, and no louder. If a basic hit is as loud
as the ultimate, players cannot tell them apart and the big moment feels flat. The
levers are size, shape, timing, value, saturation and opacity. Set `importance`:

| `importance` | The guide's tier | Looks like |
|---|---|---|
| `ambient` | Idle particle | Faint (peak alpha ≤ 0.6), soft shapes, subtle motion |
| `basic` | Basic attack | Small (bounds about 1.5 m or less) |
| `defensive` | Defensive spell | Low saturation, low opacity, soft shapes, calm motion |
| `damage` | Damage spell | Saturated, opaque, clear silhouette |
| `major` | Game changer | Saturated, opaque, wide value range, clear silhouette, intense motion |
| `ultimate` | Ultimate | The most of everything, the largest, the strongest animation |

Leave `importance` out for scenery (a campfire, a waterfall) that is not a gameplay
event. Note that defensive effects are deliberately *quieter* than damage effects.

## Value first, color second

The eye reads brightness before hue. Plan the effect in grayscale.

- **Effects sit above the world.** The environment is darkest and narrow in value,
  characters span a little more, effects span the widest range and peak brightest,
  and only UI is brighter. An effect whose mid tone is darker than the characters
  around it sinks into the scene.
- **Push value to the center.** A white-hot core inside a colored body tells the
  player where the damage is. An evenly lit orb has no center and falls into the
  background.
- **Glow** carries the magic: a soft glow card (`glow_soft`) or bloom on the core
  lifts the value range and also shows motion, direction and duration.
- **Avoid 0 % and 100 %.** Pure black reads as a hole, pure white fields and fully
  saturated colors read as UI. Keep pure white to the hottest few pixels.
- **Contrast makes focus.** If an effect cannot get enough contrast, a dark backing
  behind it helps, but use it rarely: dark backings fight other effects.
- Keep a dark or mid-value element (smoke, dust, a scorch) when the effect must read
  on bright backgrounds; additive light vanishes on the `bright` stage.
- **Grayscale test:** if the primary does not win on value alone, it does not win.
  Verify it directly with `sparkwright render --pass grayscale` (Rec. 709 luminance);
  saturated blues look bright in HSV value (`max(R,G,B)`) yet read dark in grayscale.

## Color

- **Analogous hues** (neighbors on the color wheel) read as one effect.
- **Complementary hues compete** for focus even at different values. If an effect
  needs both, one must be a quiet secondary: desaturated and transparent (lint warns
  on two strong layers more than 120° apart).
- **Lift the source palette.** An effect's colors come from its character or object,
  pushed higher and wider in value and saturation.
- **Shift hue as energy fades:** white → yellow → orange → deep red for fire; white →
  cyan → blue for electric. Hue can also be a timer: an outline that turns from cool
  to hot as a charge completes.
- **Keep team colors free.** If the game marks allies and enemies by color (often
  cyan-blue for friendly, red-pink for hostile), do not use those hues for ordinary
  spell color.
- `intensity` above about 3 on saturated colors pushes them toward white under tone
  mapping. Let glow and size carry brightness instead; the linter warns about this.

**Palette structure.** The guide's theme palettes all share one shape: a dominant hue
at about half the area, an analogous support at a quarter (darker or a neighbor), a
near-white highlight for the hot core, and at most one small off-hue accent. Example
palettes in that shape (original to Sparkwright, CC0):

| Theme | Dominant ~50 % | Support ~25 % | Core ~10 % | Accent ≤ 10 % |
|---|---|---|---|---|
| Fire | `#f08a1c` | `#b8320f` | `#fff2c4` | `#5a2a14` smoke |
| Frost | `#5fc8e8` | `#2a62d8` | `#e6fbff` | `#14207a` |
| Poison | `#3fd13a` | `#1a5c22` | `#e8ff9a` | `#5a2a6e` |
| Heal | `#7be86a` | `#c8e04a` | `#fbffd8` | `#f2c84a` |
| Arcane | `#4a6cd8` | `#2ae0e8` | `#e8f4ff` | `#a050f0` |
| Void | `#6a1a78` | `#3a24a0` | `#f0a8f4` | `#c83a3a` |
| Holy | `#f6d84a` | `#f0a830` | `#fffbe8` | `#e86aa0` |
| Nature | `#8ae05a` | `#e8d840` | `#f4f8d0` | `#2a9a3a` |
| Electric | `#58c8ff` | `#3a5af0` | `#f4fbff` | `#b070ff` |
| Shadow | `#3ad8b8` | `#1a8a80` | `#d8f8e8` | `#1a2a6a` |

## Shape

- **Shape language carries gameplay intent.** Pick silhouettes that match the spell's
  function before picking colors:

| Silhouette family | Gameplay message | Examples |
|---|---|---|
| **Circles, arcs, soft curves** | Safe, friendly, healing, defensive | Heal aura, bubble shield, buff ring, water wave |
| **Triangles, spikes, jagged streaks** | Aggressive, damage, danger, speed | Slash, lightning, fireburst, bleed, critical hit |
| **Squares, hexes, heavy blocks** | Sturdy, tank, earth, stun, barrier | Ground slam debris, hex shield, rock pillar, stasis |

- **Negative space keeps fights readable.** Never fill an AoE or particle mask with a
  solid opaque wall; punch open space into silhouettes and keep AoE interiors soft
  (peak alpha ≤ 0.45) while a crisp perimeter ring carries the true hitbox so
  characters fighting inside stay legible.
- **Concise detail, soft bodies with sharp edges.** Painted or procedural textures
  with a few clear forms; photo textures add noise. The library's textures follow
  this; prefer them to imported photos.
- **Simple silhouettes.** At gameplay distance an effect is a few pixels. Decide the
  overall shape first (a dome, a cone away from the hit, a flat ring) and check it on
  the `gameplay_far` camera. If it reads as a smudge, more detail will not help.
- **Motion blur through shape.** Fast particles drawn as points flicker and look
  like dropped frames. Stretch them along their velocity (`motion.align: "velocity"`,
  `stretch`), so they show where they travel.
- Give each layer a distinct job and shape; two soft blobs of the same size merge.
- Contrast big with small: one large soft element and many small sharp ones.
- Direction carries meaning: sparks fly away from the surface, heal motes rise.

## Additive versus alpha

- **Additive** (`unlit_additive`, or `blend: "add"`) brightens what is behind it. Use
  it for light, fire cores, sparks, magic. It disappears on white backgrounds.
- **Alpha** (`unlit_alpha`, `lit_alpha`, or `blend: "alpha"`) covers what is behind
  it. Use it for smoke, dust, debris, scorch marks. `lit_alpha` reacts to scene and
  explosion lights via a tangent-space normal map.
- **Multiply / Subtractive** (`blend: "mul"` or `"sub"`) darkens what is behind it.
  Use it for void/shadow corruption, ink effects, scorch halos and rare dark contrast
  backplates behind bright cores.
- An effect that only uses additive layers looks weightless. Add one alpha or multiply
  layer for substance.

## Get off the screen

- Every element **dissipates**: erode by noise/depth (`erode` or `dissolve`), fade
  alpha to 0, or shrink size to 0 at the end. Nothing pops off at full strength (lint
  warns). Stylized **erosion** dissolves fire, magic and smoke from jagged edges inward
  instead of flat ghost-fading.
- The **outro is secondary**: lower value, saturation and opacity than the main beat.
- **Short linger.** A layer that holds full opacity for long hides everything near it;
  keep some transparency even at the peak of large, lasting elements.
- Effects that play often (footsteps, bullet hits) should be small, short and vary
  per spawn (random rotation and lifetime ranges).
- Check the effect on all four stage backgrounds, at least `dark` and `bright`, and
  imagine four other effects on screen with it.
