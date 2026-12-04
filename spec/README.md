# Sparkwright effect format: specification

This directory is the normative definition of the `.vfx` format. It has the
strongest stability promise in the project: once the format reaches version 1,
every file that was valid in any released version loads forever.

| File | What it is |
|---|---|
| [`schema/effect-0.schema.json`](schema/effect-0.schema.json) | JSON Schema for format version 0 (the current version) |
| [`schema/SUBSET.md`](schema/SUBSET.md) | The JSON Schema keywords the schema may use; both validators implement exactly these |
| [`semantics.md`](semantics.md) | What each field means: units, clocks, defaults, how fields combine |
| [`tests/`](tests/) | Conformance corpus every validator and compiler must pass |
| [`CHANGELOG.md`](CHANGELOG.md) | Every change to the format, with its migration |

The addon carries a byte-identical copy of the schema at
`addons/sparkwright/spec/effect-0.schema.json`; CI fails if they differ.

## Changing the format

A change needs, in one pull request:

1. An accepted RFC in [`docs/rfcs/`](../docs/rfcs/).
2. The schema change, with an `x-stability` tag on every new field.
3. A migration in `addons/sparkwright/compiler/migrations.gd` with tests, if
   existing files change meaning or shape (always, for `stable` fields).
4. New conformance cases in `tests/`.
5. An entry in `CHANGELOG.md`.
