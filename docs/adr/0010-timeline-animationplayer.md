# ADR 0010: Timeline compiles to one AnimationPlayer

- Status: Accepted
- Date: 2026-12-04
- Plan reference: D10

## Context

Effects animate scale, alpha, light energy and emission over time. A custom timeline
engine would be invisible in the editor and need its own maintenance.

## Decision

The compiler emits one `AnimationPlayer` with an animation named `play` that holds
every keyed property (node visibility, `emitting`, shader parameters, light energy).
A small runtime script on the effect root applies declared parameters through a
generated binding table (parameter name → list of node paths and properties).

## Consequences

- The compiled timeline is inspectable and scrub-able in the editor.
- Parameters that feed animated values must be resolved at compile time into the
  keys, or applied as multipliers by the runtime script; the binding table records
  which.
- Easing must map onto Godot's per-key transitions or be baked into extra keys.
