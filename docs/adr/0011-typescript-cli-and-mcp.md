# ADR 0011: CLI and MCP server in TypeScript; images and metrics made in Godot

- Status: Accepted
- Date: 2026-12-04
- Plan reference: D11

## Context

Agents use a CLI and an MCP server. Both need JSON Schema validation, JSON patching
and process management. The MCP ecosystem's reference SDK is TypeScript.

## Decision

The CLI is TypeScript; the MCP server only wraps CLI functions. Contact sheets,
GIFs' frames and metrics are produced inside the Godot render process, so the
TypeScript side needs no image library.

## Consequences

- One tool language and a small dependency set (a JSON Schema validator, the MCP SDK).
- Anything visual is testable in Godot alone.
