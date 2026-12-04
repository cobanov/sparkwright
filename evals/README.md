# Evals

How "agent-native" is measured rather than claimed (PLAN section 11).

- `briefs/` — twenty briefs written the way a game designer would ask, each with a
  structured `target`: effect class, peak and end time windows, size window, budget,
  looping, and the backgrounds it must read on. The agent sees only the `brief` text.
- `score.mjs` — metric conformance of one effect against one target: lint, budget,
  visibility per background, peak time, end time, size. Score is the share of checks
  passed; at least 0.8 passes.
- `rubric.md` — the visual review, done in a separate context that sees the sheet, the
  metrics and the brief, never the file.
- `results/<date>-<setup>/` — recorded runs: the effects the agent made, the metric
  scores, the rubric scores and a summary.

## Running

1. Start the render daemon: `node tools/cli/src/cli.ts daemon start`.
2. Give an agent the skill (`skills/sparkwright-vfx/`) and either the CLI or the MCP
   server, a scratch directory inside a Godot project with the addon, and one brief's
   text. No other help.
3. Score each result: `node evals/score.mjs <effect.vfx> evals/briefs/<brief>.json`, or a
   whole run with `node evals/run_scores.mjs results/<run>` (expects `effects/<id>.vfx`).
   `workspace/` is a ready Godot project with the addon and an `sw` CLI wrapper.
4. Run the rubric review on the sheets.
5. Record everything under `results/` and update the table below.

Run on every model or skill change.

## Results

| Run | Setup | Briefs | Metric pass | Rubric ≥ 3 | Pass |
|---|---|---|---|---|---|
| [2026-12-04-baseline](results/2026-12-04-baseline/summary.md) | skill + CLI, 4 agents × 5 briefs | 20 | 19 | 14 | 13 |
