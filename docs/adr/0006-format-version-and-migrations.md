# ADR 0006: Integer format version, forward-only lossless migrations

- Status: Accepted
- Date: 2026-12-04
- Plan reference: D6

## Context

The core longevity promise: an effect written today loads in five years.

## Decision

Every file carries `"format": <int>`. Migrations are functions `n → n+1`, chained,
forward-only and lossless. Tools read every past version and write only the current
one. Before 1.0 the format is version 0 and may break, but only through a migration.

## Consequences

- Each format change ships a migration, its tests, conformance cases and a changelog
  entry in `spec/CHANGELOG.md`.
- The conformance corpus keeps one file per past version that must still load.
- Migrations exist in two languages (GDScript in the addon, TypeScript in the CLI)
  and are checked against the same corpus. They are small, pure data transforms.
