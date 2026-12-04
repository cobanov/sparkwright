# Security Policy

## Supported versions

Before 1.0 only the latest release receives fixes. From 1.0 on, the latest minor
release of the addon and of the CLI/MCP packages is supported.

## What counts as a vulnerability

Sparkwright reads effect files that may come from untrusted sources (downloaded
packs, agent output). The following are in scope:

- An effect file that makes the compiler, CLI, MCP server or render daemon read or
  write outside the configured project root.
- An effect file that causes script execution. Effect files are data; the toolchain
  must never execute code from them. `shader: "custom"` may only reference a
  `.gdshader` file that already exists in the project.
- The render daemon accepting jobs from anything but the local machine.
- Crashes or unbounded resource use triggered by a small effect file
  (for example `max_particles` or recursion limits not enforced).

## Reporting

Please do not open a public issue. Use GitHub's
[private vulnerability reporting](https://github.com/cobanov/sparkwright/security/advisories/new)
for this repository. You will get an acknowledgement within seven days and a fix or a
plan within thirty. Credit is given in the release notes unless you ask otherwise.
