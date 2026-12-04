# ADR 0005: JSON Schema (restricted 2020-12 subset) is normative

- Status: Accepted
- Date: 2026-12-04
- Plan reference: D5

## Context

People validate effects in the Godot editor; agents validate them through the CLI.
They must get the same answer. A prose-only spec drifts; two hand-written validators
drift.

## Decision

`spec/schema/` holds JSON Schema draft 2020-12, restricted to a documented subset
(`type`, `properties`, `required`, `additionalProperties`, `items`, `prefixItems`,
`enum`, `const`, `minimum`/`maximum`, `exclusiveMinimum`, `minItems`/`maxItems`,
`pattern`, `oneOf`, `anyOf`, `$ref` to local `$defs`). The CLI validates with a
standard library (Ajv); the addon carries a small GDScript interpreter for the same
subset. Both run the shared conformance corpus in `spec/tests/` in CI.

## Consequences

- Schema features outside the subset are rejected by a schema lint, so the GDScript
  interpreter stays small.
- Error messages differ in wording between the two validators but agree on the
  failing JSON pointer; the corpus checks pointers, not wording.
