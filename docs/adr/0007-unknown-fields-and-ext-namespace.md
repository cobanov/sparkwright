# ADR 0007: Unknown core fields are errors; `ext.<vendor>` is preserved

- Status: Accepted
- Date: 2026-12-04
- Plan reference: D7, tenet 5

## Context

Agents misspell fields. A permissive format silently ignores `"lifetim"`. Third
parties still need room for their own data.

## Decision

Every core object sets `additionalProperties: false`. An `ext` object may appear on
the effect and on each layer; its keys are vendor names and its contents are opaque
and preserved verbatim by every tool (patch, migrate, format).

## Consequences

- Typos are errors that name the path and the nearest valid field.
- Vendors cannot collide with future core fields.
- Migrations must never touch `ext`.
