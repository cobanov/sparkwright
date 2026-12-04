# Contributing to Sparkwright

Thanks for helping. Sparkwright is meant to be maintained for years by a small team,
so contributions are judged first on whether they stay cheap to maintain.

## Before you start

- **Read [PLAN.md](PLAN.md).** It is the source of truth for scope and milestone
  order. Work outside the current milestone is unlikely to be merged.
- **Decisions are recorded as ADRs** in [docs/adr/](docs/adr/). To reverse one, open
  a pull request that adds a new ADR superseding it, with the evidence.
- **Format changes need an RFC** in [docs/rfcs/](docs/rfcs/) first: a schema change,
  a migration with tests, new conformance cases, and an entry in
  [spec/CHANGELOG.md](spec/CHANGELOG.md).

## Ground rules

- All repository content is in English (ADR 0016).
- Pure GDScript and shaders in the addon. No GDExtension (ADR 0004), no runtime
  dependencies beyond Godot itself.
- Library assets are CC0 only, each with a provenance record (ADR 0013). Assets
  without provenance are rejected by CI.
- One implementation of each thing: the compiler lives only in the addon.
- Every user-visible behavior change comes with a test.

## Development setup

You need Godot 4.7.x on your `PATH` as `godot` and, for the CLI and MCP server,
Node.js 20 or later.

```bash
git clone https://github.com/cobanov/sparkwright
cd sparkwright
godot --headless --path tests --import        # first import
godot --headless --path tests -s res://runner/run_tests.gd
```

The Godot projects in `examples/`, `render/` and `tests/` reach the addon through a
symlink to the top-level `addons/sparkwright/`. On Windows, enable symlinks before
cloning (`git config --global core.symlinks true` and Developer Mode), or run
`tools/link-addon.sh` from Git Bash.

## Pull requests

- Keep them small and focused; one concern per pull request.
- Use clear commit messages in the imperative mood ("Add cone emission shape").
- CI must be green: unit tests, conformance corpus, and (once enabled) golden images.
- If a golden image changes on purpose, regenerate it in the same pull request and
  say why in the description.

## Reporting bugs

Open an issue with the effect file, the Godot version, the renderer
(Forward+, Mobile or Compatibility) and what you expected. Security issues go
through [SECURITY.md](SECURITY.md), not public issues.
