# Sparkwright design guide

How to design game effects that read well, and how to build them with Sparkwright.
This folder is the single source for the agent skill in `skills/sparkwright-vfx/`
(built by `node tools/skills/build.mjs`), so people and agents learn the same rules.

| Chapter | What it covers |
|---|---|
| [1. Principles](01-principles.md) | Beats, shape, value, color, readability |
| [2. Timing](02-timing.md) | Timing tables per effect class |
| [3. Building blocks](03-building-blocks.md) | Which layers, shaders and textures make which look |
| [4. Performance](04-performance.md) | Budgets and how to stay inside them |
| [5. The edit loop](05-edit-loop.md) | Brief, target, render, critique, one patch, stop |
| [6. Critique checklist](06-checklist.md) | What to check on every render |
