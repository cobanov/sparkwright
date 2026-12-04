# ADR 0003: The GDScript compiler in the addon is the only implementation

- Status: Accepted
- Date: 2026-12-04
- Plan reference: D3, tenet 4

## Context

The editor, a running game and the render daemon all need to turn an effect file into
nodes. A second implementation (for example in the TypeScript CLI) would drift.

## Decision

There is one compiler, written in GDScript, shipped inside `addons/sparkwright/`.
The CLI and MCP server never compile; they ask a Godot process (the render daemon) to
do it.

## Consequences

- Compiles from the CLI need a Godot process; the daemon (ADR 0012) keeps that cheap.
- Validation can still run without Godot because the schema is normative (ADR 0005)
  and a standard JSON Schema library validates it; semantics that need the compiler
  are lint in Godot.
- GDScript performance bounds compile time; effects are small, so this is acceptable.
