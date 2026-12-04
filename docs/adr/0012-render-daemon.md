# ADR 0012: Rendering through a long-running Godot daemon

- Status: Accepted
- Date: 2026-12-04
- Plan reference: D12, section 10

## Context

Starting Godot and compiling shaders costs seconds; an agent renders dozens of times
per effect. `--headless` uses the dummy renderer and produces no image.

## Decision

`render/` is a Godot project that runs as a daemon and accepts jobs over a local
socket (loopback only). Where a daemon is not available, one process per job is the
fallback. Capture uses a `SubViewport` inside a real (small) window with
`--fixed-fps`, fixed particle seeds and interpolation off.

## Consequences

- Warm renders avoid startup and shader compile costs.
- The daemon is a long-lived process to supervise (health check, restart on crash).
- Linux CI needs a virtual display plus GPU or lavapipe.

## Spike (b): deterministic offscreen rendering

Run on 2026-12-04, Godot 4.7.2, macOS, Apple M4 Pro. Code: `render/core/capture.gd`,
`render/core/stage.gd`, `render/main.gd`.

**Held on macOS.** Method: a small real window (320×180), the effect inside a
`SubViewport` (`own_world_3d`, `UPDATE_ALWAYS`, MSAA 4×), the process started with
`--fixed-fps 60`, every `GPUParticles3D` forced to `use_fixed_seed`, `interpolate`
off and `fixed_fps` equal to the capture rate, four warm-up frames, then for each frame
`await process_frame` + `await RenderingServer.frame_post_draw` and
`SubViewport.get_texture().get_image()`.

1. Two runs produce **bit-identical** PNG frames (all 48 frames, same MD5) on Forward+
   (Metal), Mobile (Metal) and Compatibility (OpenGL). `--rendering-driver vulkan`
   gave the same bytes as Metal, so it most likely fell back to Metal on this build.
2. Renderers differ from each other, as expected: Mobile clips HDR earlier and glows
   less; Compatibility shows the background color brighter (color-space handling of
   `BG_COLOR`) and shows particles one frame later. Particle positions are identical
   across renderers (same seed). Golden images therefore need one baseline per
   renderer.
3. A one-shot render of a 0.8 s effect (48 frames at 384×384, contact sheet and
   metrics) takes about 1.1 s wall time including Godot startup; most of it is
   startup and shader compilation, which the daemon removes.
4. Contact sheets with time labels are composed inside Godot (a Control tree in a
   second `SubViewport`, default font), so the TypeScript side needs no image library
   (ADR 0011 holds).
5. `--headless` cannot render (dummy driver) — confirmed, as the plan states.
6. **Design consequence:** effects that reference the game's own `res://` assets can
   only be rendered inside that game's project. The capture and stage code will move
   into the addon (`addons/sparkwright/render/`) so the same code runs in the
   repository's `render/` project and in any game project via
   `godot --path <game> res://addons/sparkwright/render/render_main.tscn`.

### Linux CI with lavapipe

- Runner `ubuntu-24.04`; install `mesa-vulkan-drivers` (provides lavapipe),
  `xvfb`, `libvulkan1`, `libgl1`, plus the official Godot 4.7.2 Linux build.
- Force the software ICD: `VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json`
  (`VK_DRIVER_FILES` on newer loaders).
- Run under a virtual display: `xvfb-run -a -s "-screen 0 1280x720x24" godot
  --rendering-driver vulkan --rendering-method forward_plus --fixed-fps 60 ...`.
  Repeat with `--rendering-method mobile`.
- Expect lavapipe images to differ from macOS/Metal; golden images for CI are
  generated on CI (lavapipe) and compared with a perceptual threshold, never against
  images from a developer machine.
- Determinism on lavapipe is checked by rendering twice in the same job and comparing
  hashes; a mismatch fails the job.
- The `render-smoke` job in `.github/workflows/ci.yml` implements this plan.

Result (GitHub run 47247273286, 2026-12-04, ubuntu-24.04, Mesa llvmpipe LLVM 20.1.2):

- The ICD file on Ubuntu 24.04 is `lvp_icd.json`. With the wrong name the Vulkan
  loader found no device and Godot **silently fell back to OpenGL (Compatibility)**,
  and the job still passed. `main.gd --expect-driver vulkan` now exits 3 when the
  driver in use differs, so a fallback fails CI.
- Godot reports `Vulkan 1.4.318 - Forward+ - Using Device #0: Unknown - llvmpipe`.
- Forward+ and Mobile both render; two runs in the same job are **bit-identical**
  (sha256 of all frames), so determinism holds on lavapipe as on Metal.
- Cost: first render 6.6 s (Forward+) / 5.4 s (Mobile) including shader
  compilation; a second run with the shader cache warm takes 2.1 s / 1.3 s for a
  1 s effect at 256×256. Golden-image tests on CI are affordable.

## M2 follow-up: particle seeds and determinism (2026-12-04)

Compiled effects first rendered differently on every run while the hand-built
references were bit-identical. Cause, checked on Godot 4.7.2: a `GPUParticles3D`
that is *loaded* with `use_fixed_seed = false` draws a fresh random seed, and
setting `use_fixed_seed = true` afterwards (as the render service did) does not
bring the stored seed back. Also, `restart()` draws a new seed unless called as
`restart(true)`.

Decision: the compiler always saves `use_fixed_seed = true` with a stable seed
derived from `effect id / layer id`. Variety between spawns in a game comes from
`SwEffect.vary_seed` (default on), which assigns a random seed before
`restart(true)`. The render service sets `vary_seed = false`. After the change,
two renders of every reference effect are bit-identical (golden RMSE 0).

The render core moved into the addon (`addons/sparkwright/render/`) so it runs in
any game project with its own `res://` assets; `render/` is now a thin project
whose main scene is `render_main.tscn`. A daemon mode (`--serve`, loopback TCP,
newline-delimited JSON) keeps shaders warm: a contact sheet of a 0.65 s effect
takes about 0.5 s warm versus 1.2 s for a new process on the M4 Pro.
