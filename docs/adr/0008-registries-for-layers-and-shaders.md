# ADR 0008: Layer types and shader templates are registries

- Status: Accepted
- Date: 2026-12-04
- Plan reference: D8

## Context

Users will want layer types and materials the core does not ship. Forking the
compiler for each is not sustainable.

## Decision

The compiler looks up layer builders and shader templates in registries. Core
registers a closed set (`particles`, `mesh`, `light`, … and `unlit_additive`, …).
Third parties register namespaced entries `vendor:type` from their own addon.

## Consequences

- Core type names are unprefixed and reserved; a colon marks a third-party type.
- The schema validates core types strictly; a `vendor:type` layer is validated by
  the vendor's registered schema fragment or, if none, only its common fields.
- Lint flags effects that depend on unregistered third-party types.
