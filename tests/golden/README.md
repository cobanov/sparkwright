# Golden-image tests

`tools/ci/golden.mjs` renders the reference effects in `examples/fx/` and compares
each contact sheet with the image stored here, using the addon's comparison
(`addons/sparkwright/tools/bridge.gd compare`): luminance RMSE and the fraction of
pixels whose luminance changed by more than 0.1. CI fails when either exceeds the
thresholds in `golden.json`.

Goldens are renderer-specific and are only ever produced **on CI** (lavapipe,
Mesa llvmpipe), never on a developer machine: GPUs and drivers differ.

| Directory | Renderer |
|---|---|
| `lavapipe/forward_plus/` | Vulkan Forward+ on llvmpipe, ubuntu-24.04 |
| `lavapipe/mobile/` | Vulkan Mobile on llvmpipe, ubuntu-24.04 |

## Updating after an intended visual change

1. Run the CI workflow manually with **update goldens** checked
   (Actions → CI → Run workflow).
2. Download the `goldens` artifact, replace the files in this directory, review
   the diff images in the artifact, and commit them with the change that caused it.

## Does it catch regressions?

Checked on 2026-12-04 with a throwaway branch that changed only the spark tint of
`hit_spark` (orange to a slightly greener orange, a small part of the frame). CI run
[47260211681](https://github.com/cobanov/sparkwright/actions/runs/47260211681)
failed the golden job on Forward+ with
`hit_spark rmse=0.00276 changed=0.00019 max_tile=0.04622` (limit 0.015), while the
four untouched effects compared exactly (`rmse=0`). The whole-frame RMSE alone would
have passed; the per-tile limit is what catches small, local changes. Mobile on
lavapipe is not deterministic between runs, so its limits only catch large breakage
(see `thresholds_note` in `golden.json`).
