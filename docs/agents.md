# Working with an agent

Sparkwright gives an agent three things: tools that make and measure effects, a skill
that says how to use them well, and a render that turns an effect into a picture and
numbers. The agent never needs the Godot editor.

## Install the tools

The CLI (`sparkwright`) and the MCP server (`sparkwright-mcp`) need Node 22.18 or
newer and Godot 4.7 on `PATH` (or `SPARKWRIGHT_GODOT=/path/to/godot`). They are not on
the npm registry yet; install both from the release:

```bash
npm install -g https://github.com/cobanov/sparkwright/releases/download/v0.1.0/sparkwright-godot-0.1.0.tgz https://github.com/cobanov/sparkwright/releases/download/v0.1.0/sparkwright-godot-mcp-0.1.0.tgz
```

From a clone, `node tools/cli/src/cli.ts` runs the CLI without installing.

Both work on a Godot project that has `addons/sparkwright` (see the
[README quickstart](../README.md#quickstart-godot-editor-about-five-minutes)).

## The loop

```bash
sparkwright daemon start                       # warm renders: about 1-2 s each
sparkwright catalog archetype                  # pick a starting point
sparkwright new frost_hit --archetype impact_spark --dir fx --params '{"tint":"#9fe0ff"}'
sparkwright render fx/frost_hit.vfx            # labeled contact sheet + metrics
sparkwright get fx/frost_hit.vfx --json        # the effect and its rev
sparkwright patch fx/frost_hit.vfx --base-rev <rev> \
  --ops '[{"op":"set","path":"/layers/sparks/lifetime","value":[0.2,0.4]}]'
sparkwright render fx/frost_hit.vfx --compare-rev <rev>   # before/after sheet
sparkwright lint fx/frost_hit.vfx && sparkwright stats fx/frost_hit.vfx
```

Every command prints one JSON object with `--json`. Exit codes: 0 ok, 1 the effect has
errors or the operation was rejected, 2 bad usage.

The render returns a sheet (the first row is the first 100 ms, then even steps) and:
`peak_brightness_time`, `peak_coverage_time`, `last_visible_time`, `max_extent_m`,
`peak_coverage`, `peak_clipped`, the timing shape `attack_s`, `half_life_s` and
`linger_s`, and `area_fill` when the effect declares its gameplay `area`. Render on several stage presets
(`--camera`, `--background`) before calling an effect done.

## MCP

```json
{
  "mcpServers": {
    "sparkwright": { "command": "sparkwright-mcp", "args": ["--root", "/path/to/project"] }
  }
}
```

Tools: `vfx_catalog`, `vfx_schema`, `vfx_create`, `vfx_get`, `vfx_patch`,
`vfx_validate`, `vfx_render` (returns the sheet image), `vfx_export`. Paths are
confined to `--root`. Details: [tools/mcp/README.md](../tools/mcp/README.md).

## The skill

`skills/sparkwright-vfx/` (also `sparkwright-skill-0.1.0.zip` in the release) is a
standard agent skill folder: `SKILL.md` with the edit loop, timing table, budgets
and checklist, plus the full [design guide](design-guide/) under `references/`.
Copy it into your agent's skills directory (for Claude Code, `~/.claude/skills/`).

## Readability

Effects are judged by the readability rules of the design guide, which follow Riot's
public League of Legends VFX guide (ADR 0018). Give the agent the gameplay facts in
the brief (what, where, how big, when, how important): it records them as
`importance`, `area` and layer `role`, and lint and render check the result against
them.

## How well it works

The [eval suite](../evals/) has twenty briefs, an automatic metric score and a visual
rubric. The baseline run (skill and CLI only, no human help) passed 13 of 20 briefs;
the common weaknesses were effects drawn too small, missing secondary elements and
static motion.
