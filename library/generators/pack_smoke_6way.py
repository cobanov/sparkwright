import os
import cv2
import numpy as np
from PIL import Image

OUT_DIR = os.environ.get("OUT_DIR", os.path.expanduser("~/work/sparkwright-smoke/out"))
RLT_DIR = os.path.join(OUT_DIR, "rlt")
BFB_DIR = os.path.join(OUT_DIR, "bfb")
COLS, ROWS = 8, 8
N = COLS * ROWS
CELL = 256

rlt_frames = []
bfb_frames = []
for i in range(N):
    rlt = np.array(Image.open(os.path.join(RLT_DIR, f"frame_{i:03d}.png")).convert("RGBA"), dtype=np.float32) / 255.0
    bfb = np.array(Image.open(os.path.join(BFB_DIR, f"frame_{i:03d}.png")).convert("RGBA"), dtype=np.float32) / 255.0
    rlt_frames.append(rlt)
    bfb_frames.append(bfb)

rlt_stack = np.stack(rlt_frames, axis=0)  # (N, H, W, 4)
bfb_stack = np.stack(bfb_frames, axis=0)

# Normalize directional irradiance channels cleanly so peak hits ~0.95 without clipping
rgb_max = max(
    float(np.percentile(rlt_stack[..., :3], 99.8)),
    float(np.percentile(bfb_stack[..., :3], 99.8)),
    0.1,
)
gain = 0.95 / rgb_max
print(f"Light channel 99.8th percentile={rgb_max:.3f}, applying gain={gain:.3f}")

rlt_rgb = np.clip(rlt_stack[..., :3] * gain, 0.0, 1.0)
bfb_rgb = np.clip(bfb_stack[..., :3] * gain, 0.0, 1.0)

# Clean alpha with gentle edge feathering so tile borders never clip
alpha = rlt_stack[..., 3]
yy, xx = np.mgrid[0:CELL, 0:CELL].astype(np.float32) / (CELL - 1)
edge_x = np.minimum(xx, 1.0 - xx)
edge_y = np.minimum(yy, 1.0 - yy)
border_fade = np.clip(np.minimum(edge_x, edge_y) / 0.06, 0.0, 1.0)
alpha = np.clip(alpha * border_fade[None, :, :], 0.0, 1.0)

# Smooth fade-out over the last 8 frames so particle death never pops
fade_tail = np.ones(N, dtype=np.float32)
fade_tail[-10:] = np.linspace(1.0, 0.0, 10)
alpha = alpha * fade_tail[:, None, None]

# Compute dense Farneback optical flow for smooth frame blending
mv_frames = np.full((N, CELL, CELL, 3), 0.5, dtype=np.float32)
mv_frames[..., 2] = 0.0
max_flow = 14.0  # pixels per frame mapped to [-1, 1]
for i in range(N):
    j = min(i + 1, N - 1)
    g0 = np.clip((alpha[i] * 0.5 + bfb_rgb[i, ..., 1] * 0.5) * 255.0, 0, 255).astype(np.uint8)
    g1 = np.clip((alpha[j] * 0.5 + bfb_rgb[j, ..., 1] * 0.5) * 255.0, 0, 255).astype(np.uint8)
    flow = cv2.calcOpticalFlowFarneback(
        g0, g1, None,
        pyr_scale=0.5, levels=3, winsize=15, iterations=3, poly_n=5, poly_sigma=1.2, flags=0
    )
    # Mask flow by alpha so empty background stays neutral (0.5, 0.5)
    mask = np.clip(alpha[i] * 3.0, 0.0, 1.0)[..., None]
    flow_norm = np.clip(flow / max_flow, -1.0, 1.0) * mask
    mv_frames[i, ..., 0] = flow_norm[..., 0] * 0.5 + 0.5
    mv_frames[i, ..., 1] = flow_norm[..., 1] * 0.5 + 0.5

# Stitch 8x8 atlases (2048x2048)
def stitch(arr, mode):
    ch = 4 if mode == "RGBA" else 3
    atlas = np.zeros((ROWS * CELL, COLS * CELL, ch), dtype=np.uint8)
    for idx in range(N):
        r, c = divmod(idx, COLS)
        tile = np.clip(arr[idx] * 255.0, 0, 255).astype(np.uint8)
        atlas[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL] = tile
    return Image.fromarray(atlas, mode=mode)

rlt_out = np.concatenate([rlt_rgb, alpha[..., None]], axis=-1)
stitch(rlt_out, "RGBA").save(os.path.join(OUT_DIR, "smoke_6way_rlt_8x8.png"), optimize=True)
stitch(bfb_rgb, "RGB").save(os.path.join(OUT_DIR, "smoke_6way_bfb_8x8.png"), optimize=True)
stitch(mv_frames, "RGB").save(os.path.join(OUT_DIR, "smoke_6way_mv_8x8.png"), optimize=True)

# Diagnostic preview of frames 4, 16, 32, 48: RLT | BFB | Alpha | Motion
picks = [4, 16, 32, 48]
prev = np.zeros((4 * CELL, 4 * CELL, 3), dtype=np.uint8)
for row, idx in enumerate(picks):
    a3 = np.repeat(alpha[idx, ..., None], 3, axis=-1)
    cols = [
        rlt_rgb[idx] * a3,
        bfb_rgb[idx] * a3,
        a3,
        mv_frames[idx],
    ]
    for col, img in enumerate(cols):
        prev[row * CELL:(row + 1) * CELL, col * CELL:(col + 1) * CELL] = np.clip(img * 255.0, 0, 255).astype(np.uint8)
Image.fromarray(prev, mode="RGB").save(os.path.join(OUT_DIR, "smoke_6way_preview.png"))
print("Packed 2048x2048 8x8 atlases + diagnostic preview successfully!")
