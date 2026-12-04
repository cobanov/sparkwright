# ADR 0009: Materials come from a closed set of shader templates

- Status: Accepted
- Date: 2026-12-04
- Plan reference: D9

## Context

Free-form shader code is the easiest way for an agent to produce something broken or
slow, and the hardest to validate. Artists still need an escape hatch.

## Decision

A material names a template (`unlit_additive`, `unlit_alpha`, `flipbook`, `dissolve`,
`scroll_distort`, `fresnel`) and sets its typed inputs. `shader: "custom"` with a
`res://` path to an existing `.gdshader` is allowed; lint flags it and tools never
generate it.

## Consequences

- Blend mode is a compile-time `render_mode`; the compiler generates variants from
  templates and caches them by content hash.
- Template inputs are part of the schema and versioned with the format.
- Custom shaders get no validation of their uniforms beyond existence of the file.
