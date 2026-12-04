# 5. The edit loop

How an agent (or a person) turns a brief into a finished effect.

## 1. Turn the brief into a target

Before touching a file, write down a structured target:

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
the metrics: `peak_brightness_time`, `last_visible_time`, `max_extent_m`,
`peak_coverage`. Compare them with the target.

## 4. Critique

Critique the render against the brief and the checklist (chapter 6), ideally in a
separate pass that sees only the images, the metrics and the brief, not the file. Name
the single biggest problem.

## 5. One patch

Fix that one problem with one patch (`sparkwright patch`, or `vfx_patch`, at most
8 operations, addressed by layer id: `/layers/sparks/lifetime`). Always pass the
`base_rev` you last read; a stale revision is rejected so you never overwrite someone
else's change. One change per iteration, so you can tell what each change did.

## 6. Compare

Render again with `--compare-rev <previous rev>` to get a before/after sheet. Keep
the change if it moved toward the target, otherwise revert by patching back.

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
| Render | `sparkwright render <file> [--camera] [--background] [--compare-rev]` | `vfx_render` |
| Cost | `sparkwright stats <file>` | (in `vfx_validate`) |
| Ship | `sparkwright export <file> --to <project>` | `vfx_export` |

Patch operations: `set` and `remove` (JSON pointer `path`, layers addressable by id),
`add_layer` (`layer`, optional `before`/`after`), `remove_layer` (`id`),
`move_layer` (`id`, `before`/`after`).
