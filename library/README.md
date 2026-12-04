# Library

Sources and provenance for the asset library. The built assets ship inside the
addon at `addons/sparkwright/library/` so that installing stays "copy one folder".

- `manifest.json` — one entry per asset: id, kind, path, tags and a provenance
  record (author, source, license, date). License must be `CC0-1.0` (ADR 0013).
  CI fails for any file under `addons/sparkwright/library/` without an entry.
- `generators/` — scripts that produce procedural assets deterministically.

Regenerate textures:

```bash
godot --headless --path examples -s "$PWD/library/generators/gen_textures.gd"
```
