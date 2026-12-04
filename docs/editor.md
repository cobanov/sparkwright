# Editor

Enable the plugin in **Project → Project Settings → Plugins**. It registers:

- the `.vfx` import plugin: every `.vfx` file imports as a `PackedScene` built from
  native nodes, and reimports when it changes;
- the `Sparkwright` autoload (see the [runtime API](runtime-api.md));
- the **Sparkwright** preview dock (top right);
- **Project → Tools → Sparkwright: Reimport all effects**.

## Preview dock

Select a `.vfx` file in the FileSystem dock (or double-click it) and the dock plays it
on the same stage the render service uses.

| Control | Does |
|---|---|
| Camera, background | Stage presets: `three_quarter`, `top_down`, `side`, `gameplay_far`; `dark`, `mid`, `bright`, `checker_ground`. Check the bright background: additive effects wash out there. |
| Play/Pause, Restart, Loop, speed | Transport. Speed goes from 0.1× to 2×. |
| Timeline slider | Scrub. Particles are fast-forwarded to the scrubbed time, so a paused frame is what the effect looks like then. |
| Layers tab | Mute (checkbox) or solo (**S**) a layer to see what it adds. |
| Params tab | Change declared parameters live. **Save as defaults** writes them into the file (checked first; nothing is written if the result would not validate). |
| Lint tab | Diagnostics with fixes, and cost stats (emitters, draw calls, peak particles, overdraw). |

The dock reloads when the file changes on disk, so an agent's patches show up while
you watch. Everything the dock writes is also possible with `sparkwright patch`, and
the other way round.
