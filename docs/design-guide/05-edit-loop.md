# 5. The edit loop

How an agent (or a person) turns a brief into a finished effect.

## 1. Turn the brief into a target

Before touching a file, write down a structured target:

- **gameplay sentence** — what, where, how big, when (chapter 1); set `area` when it
  stands for an area;
- **importance** — `ambient` to `ultimate`; set it in the file;
- **primary** — the one element that carries the sentence; every other layer is
  `role: secondary`;
- **class** — which row of the timing table (chapter 2) it belongs to;
- **beats** — anticipation, impact, dissipation: what each looks like;
- **peak time** and **end time** in seconds;
- **size** — radius in meters at peak;
- **palette** — dominant hue, core, accent;
- **budget** — small, medium or large (chapter 4);
- **looping** or one-shot.

## 2. Start from an archetype

Never write an effect from an empty file. Pick the nearest archetype
(`sparkwright catalog archetype`, or `vfx_catalog` with `kind: archetype`) and create
the effect from it (`sparkwright new <id> --archetype <name> --params '{...}'`, or
`vfx_create`). Set its parameters first; they often get you most of the way.

## 3. Render and look

Render (`sparkwright render <file>`, or `vfx_render`). Look at the contact sheet and
the metrics: `peak_brightness_time`, `peak_coverage_time`, `last_visible_time`,
`max_extent_m`, `peak_coverage`, the timing shape `attack_s` (to peak energy),
`half_life_s` (peak to half) and `linger_s` (peak to gone), and `area_fill` when the
effect declares an `area`. Compare them with the target.
`peak_brightness_time` is the brightest frame on average, so a large gray smoke
cloud can move it late; read the flash from the sheet's first row in that case.
`peak_coverage_time` is when the effect fills the most screen.

The sheet frames the effect automatically, so read absolute size from `max_extent_m`
(the 1 m capsule gives scale). Effects that leave world-space trails (projectiles,
thrown debris) only show them when the emitter moves: render with
`--position x,y,z --move-to x,y,z`. Use `--pass grayscale` to verify value-first
hierarchy, `--pass overdraw` to spot fill-rate stacks, and `--solo <layer>` to
isolate one layer; renders with different options go to different folders.

## 4. Critique

Critique the render against the brief and the checklist (chapter 6), ideally in a
separate pass that sees only the images, the metrics and the brief, not the file. Name
the single biggest problem.

## 5. One patch

Fix that one problem with one patch (`sparkwright patch`, or `vfx_patch`, at most
8 operations, addressed by layer id: `/layers/sparks/lifetime`). Always pass the
`base_rev` you last read; a stale revision is rejected so you never overwrite someone
else's change. One change per iteration, so you can tell what each change did. A
change may take several operations (scaling a layer means size, speed and bounds);
what matters is that they all serve one visible fix.

Paths are JSON Pointers with layers addressed by id:

| Want | Path |
|---|---|
| A layer field | `/layers/sparks/lifetime`, `/layers/flash/start` |
| A nested field | `/layers/sparks/motion/speed`, `/layers/flash/material/color` |
| An animated track's keys | `/layers/flash/animate/scale/keys` (`[[time, value], ...]`, time in **seconds** on the layer's clock; only `over_life`/`over_length` use 0–1) |
| A param default | `/params/tint/default` |
| Effect fields | `/duration`, `/bounds_radius`, `/description` |

`sparkwright get <file> --json` prints `rev` and the effect; pass that `rev` as
`--base-rev`. Patches that leave warnings still apply: read the printed lint and fix
them in the next patch.

## 6. Compare

Render again with `--compare-rev <previous rev>` (or `--pass diff`) to get a
before/after sheet. Keep the change if it moved toward the target, otherwise revert
by patching back. Before calling a gameplay effect done, run a final 3-way check:
`--camera gameplay_far`, `--background bright`, and `--pass grayscale`.

## 7. Stop

Stop when the render meets the target and passes the checklist, or after **five
rounds**. Then report what is done and what is still off, and ask a person. Endless
small tweaks rarely converge.

## Command reference

| Step | CLI | MCP tool |
|---|---|---|
| Find assets | `sparkwright catalog <kind> [--query]` | `vfx_catalog` |
| Schema of one layer type | `sparkwright schema particles` | `vfx_schema` |
| Create from archetype | `sparkwright new <id> --archetype <a> [--params]` | `vfx_create` |
| Read with revision | `sparkwright get <file> [--layers a,b]` | `vfx_get` |
| Edit | `sparkwright patch <file> --base-rev R --ops '[...]'` | `vfx_patch` |
| Check | `sparkwright lint <file>` | `vfx_validate` |
| Render | `sparkwright render <file> [--camera] [--background] [--pass rgb\|grayscale\|overdraw\|alpha\|diff] [--compare-rev] [--solo] [--mute] [--position] [--move-to] [--yaw]` | `vfx_render` |
| Cost | `sparkwright stats <file>` | (in `vfx_validate`) |
| Pack channels | `sparkwright pack --r R --g G --b B [--a A] --out OUT.png` | — |
| Vector SDF | `sparkwright svg-sdf <in.svg> --out OUT.png [--size 128]` | — |
| Ship | `sparkwright export <file> --to <project>` | `vfx_export` |

Patch operations: `set` and `remove` (JSON pointer `path`, layers addressable by id),
`add_layer` (`layer`, optional `before`/`after`), `remove_layer` (`id`),
`move_layer` (`id`, `before`/`after`).
