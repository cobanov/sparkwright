import math
import os
import cv2
import numpy as np
from PIL import Image, ImageDraw

OUT_DIR = os.environ.get("OUT_DIR", os.path.expanduser("~/work/sparkwright-hero-tex"))
os.makedirs(OUT_DIR, exist_ok=True)


def make_sdf(binary_mask_u8, spread_px=32.0, out_size=1024):
    """Exact signed distance field centered at 0.5, range [0, 1]."""
    inside = (binary_mask_u8 > 127).astype(np.uint8)
    outside = 1 - inside
    d_in = cv2.distanceTransform(inside, cv2.DIST_L2, 5)
    d_out = cv2.distanceTransform(outside, cv2.DIST_L2, 5)
    signed = (d_in - d_out) / spread_px
    sdf = np.clip(0.5 + 0.5 * signed, 0.0, 1.0)
    sdf_img = Image.fromarray((sdf * 255.0).astype(np.uint8), mode="L")
    return sdf_img.resize((out_size, out_size), Image.Resampling.LANCZOS)


def gen_arcane_sigil():
    S = 2048
    cx = cy = S // 2
    img = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(img)

    def circle(r, w):
        d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=255, width=w)

    def poly(n, r, rot_deg, w):
        pts = []
        for i in range(n):
            a = math.radians(rot_deg + i * 360.0 / n)
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
        pts.append(pts[0])
        d.line(pts, fill=255, width=w, joint="curve")

    # Concentric precision rings
    circle(900, 14)
    circle(855, 6)
    circle(765, 10)
    circle(660, 6)
    circle(395, 8)
    circle(355, 5)

    # 72 fine astrolabe degree ticks between r=765 and r=855
    for i in range(72):
        a = math.radians(i * 5.0)
        is_major = (i % 6 == 0)
        is_mid = (i % 3 == 0)
        r0 = 765 if is_major else (785 if is_mid else 808)
        r1 = 855
        w = 10 if is_major else (6 if is_mid else 4)
        d.line([cx + r0 * math.cos(a), cy + r0 * math.sin(a),
                cx + r1 * math.cos(a), cy + r1 * math.sin(a)], fill=255, width=w)

    # 12 cardinal diamond nodes on outer rim
    for i in range(12):
        a = math.radians(i * 30.0)
        r_mid = 880 if (i % 2 == 0) else 765
        sz = 26 if (i % 2 == 0) else 18
        ca, sa = math.cos(a), math.sin(a)
        px, py = cx + r_mid * ca, cy + r_mid * sa
        pts = [
            (px + ca * sz * 1.3, py + sa * sz * 1.3),
            (px - sa * sz * 0.7, py + ca * sz * 0.7),
            (px - ca * sz * 1.3, py - sa * sz * 1.3),
            (px + sa * sz * 0.7, py - ca * sz * 0.7),
        ]
        d.polygon(pts, fill=255)

    # Interlocking sacred hexagrams (two overlapping triangles + rotated hexagons)
    poly(3, 755, -90, 11)
    poly(3, 755, 90, 11)
    poly(6, 755, 0, 6)
    poly(6, 660, 30, 8)

    # 6 satellite orbital circles with inner rune rings
    for i in range(6):
        a = math.radians(-90 + i * 60.0)
        sx, sy = cx + 530 * math.cos(a), cy + 530 * math.sin(a)
        r_sat = 95
        d.ellipse([sx - r_sat, sy - r_sat, sx + r_sat, sy + r_sat], outline=255, width=9)
        d.ellipse([sx - 52, sy - 52, sx + 52, sy + 52], outline=255, width=5)
        # Small glowing core dot
        d.ellipse([sx - 16, sy - 16, sx + 16, sy + 16], fill=255)

    # Inner clean negative-space 6-petal star arcs
    poly(3, 355, -90, 7)
    poly(3, 355, 90, 7)
    # 6 geometric arc dashes in the rune band (r=712)
    for i in range(12):
        ang0 = i * 30.0 + 7.0
        ang1 = i * 30.0 + 23.0
        d.arc([cx - 712, cy - 712, cx + 712, cy + 712], start=ang0, end=ang1, fill=255, width=8)
        # Small geometric glyph tick inside each band
        am = math.radians((ang0 + ang1) * 0.5)
        gx, gy = cx + 712 * math.cos(am), cy + 712 * math.sin(am)
        d.ellipse([gx - 10, gy - 10, gx + 10, gy + 10], fill=255)

    arr = np.array(img, dtype=np.uint8)
    sdf = make_sdf(arr, spread_px=38.0, out_size=1024)
    sdf.save(os.path.join(OUT_DIR, "arcane_sigil_hd_sdf.png"), optimize=True)

    # Also save crisp additive bloom version
    glow = cv2.GaussianBlur(arr.astype(np.float32) / 255.0, (0, 0), 14.0) * 0.65
    sharp = arr.astype(np.float32) / 255.0
    comb = np.clip(sharp + glow, 0.0, 1.0)
    rgba = np.zeros((S, S, 4), dtype=np.uint8)
    rgba[..., 0] = rgba[..., 1] = rgba[..., 2] = 255
    rgba[..., 3] = (comb * 255.0).astype(np.uint8)
    Image.fromarray(rgba, "RGBA").resize((1024, 1024), Image.Resampling.LANCZOS).save(
        os.path.join(OUT_DIR, "arcane_sigil_hd.png"), optimize=True
    )
    print("Generated arcane_sigil_hd_sdf.png & arcane_sigil_hd.png")


def gen_electric_arc_2x2():
    """4 distinct jagged branching Tesla/Gauss lightning arcs in a 2x2 flipbook."""
    CELL = 512
    atlas = np.zeros((CELL * 2, CELL * 2), dtype=np.float32)
    rng = np.random.default_rng(77)

    def midpoint_bolt(p0, p1, depth, disp, jitter_decay=0.55):
        pts = [np.array(p0, dtype=np.float32), np.array(p1, dtype=np.float32)]
        cur_disp = disp
        for _ in range(depth):
            new_pts = [pts[0]]
            for a, b in zip(pts[:-1], pts[1:]):
                mid = 0.5 * (a + b)
                seg = b - a
                perp = np.array([-seg[1], seg[0]], dtype=np.float32)
                nlen = np.linalg.norm(perp) + 1e-6
                perp /= nlen
                offset = rng.uniform(-cur_disp, cur_disp)
                new_pts.append(mid + perp * offset)
                new_pts.append(b)
            pts = new_pts
            cur_disp *= jitter_decay
        return pts

    def draw_bolt(canvas, pts, thickness, brightness):
        ipts = np.round(np.array(pts)).astype(np.int32).reshape((-1, 1, 2))
        tmp = np.zeros_like(canvas)
        cv2.polylines(tmp, [ipts], False, float(brightness), thickness=thickness, lineType=cv2.LINE_AA)
        canvas += tmp

    for q in range(4):
        r, c = divmod(q, 2)
        tile = np.zeros((CELL, CELL), dtype=np.float32)
        y_mid = CELL * 0.5 + rng.uniform(-18, 18)
        # Main primary bolt left -> right
        main_pts = midpoint_bolt((14, y_mid), (CELL - 14, y_mid + rng.uniform(-16, 16)), depth=6, disp=62.0)
        # Clamp Y inside safe margin [40, CELL-40]
        for pt in main_pts:
            pt[1] = np.clip(pt[1], 44, CELL - 44)
        draw_bolt(tile, main_pts, thickness=4, brightness=1.0)

        # Secondary parallel helical ionized strand
        strand_pts = midpoint_bolt((24, y_mid + rng.uniform(-24, 24)), (CELL - 24, y_mid + rng.uniform(-24, 24)), depth=5, disp=48.0)
        for pt in strand_pts:
            pt[1] = np.clip(pt[1], 48, CELL - 48)
        draw_bolt(tile, strand_pts, thickness=2, brightness=0.65)

        # 5 jagged branching forks off the main bolt
        for _ in range(5):
            idx = int(rng.integers(len(main_pts) // 6, 5 * len(main_pts) // 6))
            origin = main_pts[idx].copy()
            angle = rng.uniform(-0.95, 0.95)
            length = rng.uniform(70, 145)
            end = origin + np.array([math.cos(angle) * length * rng.choice([-0.4, 1.0]), math.sin(angle) * length], dtype=np.float32)
            end[0] = np.clip(end[0], 30, CELL - 30)
            end[1] = np.clip(end[1], 42, CELL - 42)
            b_pts = midpoint_bolt(origin, end, depth=4, disp=26.0)
            draw_bolt(tile, b_pts, thickness=2, brightness=0.72)
            # Sub-fork
            if rng.random() > 0.35:
                sub_o = b_pts[len(b_pts) // 2]
                sub_e = sub_o + rng.uniform(-45, 45, size=2)
                sub_e = np.clip(sub_e, 36, CELL - 36)
                sb_pts = midpoint_bolt(sub_o, sub_e, depth=3, disp=12.0)
                draw_bolt(tile, sb_pts, thickness=1, brightness=0.45)

        # Crisp core + multi-scale plasma corona glow
        core = np.clip(tile, 0.0, 1.0)
        glow1 = cv2.GaussianBlur(core, (0, 0), 4.5) * 0.9
        glow2 = cv2.GaussianBlur(core, (0, 0), 16.0) * 0.55
        final = np.clip(core * 1.15 + glow1 + glow2, 0.0, 1.0)

        # Soft fade at left/right & top/bottom cell edges so flipbook tiles never clip
        yy, xx = np.mgrid[0:CELL, 0:CELL].astype(np.float32) / (CELL - 1)
        vy = np.clip(np.minimum(yy, 1.0 - yy) / 0.12, 0.0, 1.0)
        vx = np.clip(np.minimum(xx, 1.0 - xx) / 0.05, 0.0, 1.0)
        final *= (vy * vx)
        atlas[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL] = final

    # Colorize subtly: blazing white core, electric cyan outer plasma corona
    rgba = np.zeros((CELL * 2, CELL * 2, 4), dtype=np.uint8)
    rgba[..., 0] = np.clip(np.power(atlas, 1.45) * 255.0, 0, 255).astype(np.uint8)
    rgba[..., 1] = np.clip(np.power(atlas, 1.08) * 255.0, 0, 255).astype(np.uint8)
    rgba[..., 2] = np.clip(np.power(atlas, 0.85) * 255.0, 0, 255).astype(np.uint8)
    rgba[..., 3] = np.clip(atlas * 255.0, 0, 255).astype(np.uint8)
    Image.fromarray(rgba, "RGBA").save(os.path.join(OUT_DIR, "electric_arc_2x2.png"), optimize=True)
    print("Generated electric_arc_2x2.png")


def gen_gauss_shock_ring():
    """Razor-sharp supersonic Gauss shockwave ring with directional plasma streaks."""
    S = 1024
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32) / (S - 1) * 2.0 - 1.0
    r = np.sqrt(xx * xx + yy * yy)
    ang = np.arctan2(yy, xx)

    # Multi-frequency angular streaks
    rng = np.random.default_rng(19)
    streak = np.zeros_like(ang)
    for freq in [7, 13, 23, 41, 67, 113]:
        phase = rng.uniform(0, 2 * math.pi)
        amp = 1.0 / math.sqrt(freq)
        streak += amp * np.sin(ang * freq + phase)
    streak = np.clip(0.5 + 0.5 * streak, 0.0, 1.0)

    # Sharp primary Mach shock ring at r = 0.62
    ring_core = np.exp(-np.power((r - 0.62) / 0.022, 2.0))
    # Secondary inner magnetic compression ring at r = 0.52
    ring_in = np.exp(-np.power((r - 0.52) / 0.012, 2.0)) * 0.55
    # Outward kinetic plasma tail tapering from r = 0.62 -> 0.94
    tail = np.clip((r - 0.58) / 0.04, 0.0, 1.0) * np.exp(-np.maximum(r - 0.62, 0.0) * 9.5) * (0.35 + 0.95 * np.power(streak, 1.8))
    # Edge safety fade
    edge_fade = np.clip((0.96 - r) / 0.08, 0.0, 1.0)
    val = np.clip((ring_core * (0.8 + 0.35 * streak) + ring_in + tail * 0.9) * edge_fade, 0.0, 1.0)

    rgba = np.zeros((S, S, 4), dtype=np.uint8)
    rgba[..., 0] = np.clip(np.power(val, 1.35) * 255.0, 0, 255).astype(np.uint8)
    rgba[..., 1] = np.clip(np.power(val, 1.05) * 255.0, 0, 255).astype(np.uint8)
    rgba[..., 2] = np.clip(np.power(val, 0.85) * 255.0, 0, 255).astype(np.uint8)
    rgba[..., 3] = np.clip(val * 255.0, 0, 255).astype(np.uint8)
    Image.fromarray(rgba, "RGBA").save(os.path.join(OUT_DIR, "gauss_shock_ring.png"), optimize=True)
    print("Generated gauss_shock_ring.png")


def gen_energy_shards_2x2():
    """2x2 flipbook of 4 crisp sci-fi/arcane geometric energy particles (hex plate, shard, 4pt star, rune chevron)."""
    CELL = 512
    atlas = np.zeros((CELL * 2, CELL * 2), dtype=np.float32)

    def render_tile(fn):
        im = Image.new("L", (CELL, CELL), 0)
        d = ImageDraw.Draw(im)
        fn(d, CELL // 2, CELL // 2)
        arr = np.array(im, dtype=np.float32) / 255.0
        glow = cv2.GaussianBlur(arr, (0, 0), 10.0) * 0.6
        return np.clip(arr + glow, 0.0, 1.0)

    # Q0: Hollow glowing hex plate
    def q0(d, cx, cy):
        pts = [(cx + 150 * math.cos(math.radians(i * 60 + 30)), cy + 150 * math.sin(math.radians(i * 60 + 30))) for i in range(6)]
        pts.append(pts[0])
        d.line(pts, fill=255, width=18, joint="curve")
        pts2 = [(cx + 90 * math.cos(math.radians(i * 60 + 30)), cy + 90 * math.sin(math.radians(i * 60 + 30))) for i in range(6)]
        d.polygon(pts2, fill=90)

    # Q1: Elongated crystal diamond shard
    def q1(d, cx, cy):
        d.polygon([(cx, cy - 175), (cx + 55, cy), (cx, cy + 175), (cx - 55, cy)], fill=255)
        d.polygon([(cx, cy - 125), (cx + 22, cy), (cx, cy + 125), (cx - 22, cy)], fill=255)

    # Q2: Crisp 4-point arcane star diamond
    def q2(d, cx, cy):
        pts = []
        for i in range(8):
            a = math.radians(i * 45)
            rad = 175 if i % 2 == 0 else 44
            pts.append((cx + rad * math.cos(a), cy + rad * math.sin(a)))
        d.polygon(pts, fill=255)

    # Q3: Double sci-fi chevron glyph
    def q3(d, cx, cy):
        for dy in [-45, 45]:
            d.line([(cx - 110, cy + dy + 55), (cx, cy + dy - 55), (cx + 110, cy + dy + 55)], fill=255, width=20, joint="curve")

    tiles = [render_tile(f) for f in (q0, q1, q2, q3)]
    for i, t in enumerate(tiles):
        r, c = divmod(i, 2)
        atlas[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL] = t

    rgba = np.zeros((CELL * 2, CELL * 2, 4), dtype=np.uint8)
    rgba[..., 0] = rgba[..., 1] = rgba[..., 2] = 255
    rgba[..., 3] = np.clip(atlas * 255.0, 0, 255).astype(np.uint8)
    Image.fromarray(rgba, "RGBA").save(os.path.join(OUT_DIR, "energy_shards_2x2.png"), optimize=True)
    print("Generated energy_shards_2x2.png")


if __name__ == "__main__":
    gen_arcane_sigil()
    gen_electric_arc_2x2()
    gen_gauss_shock_ring()
    gen_energy_shards_2x2()

    # Diagnostic 2x2 preview board
    names = ["arcane_sigil_hd.png", "electric_arc_2x2.png", "gauss_shock_ring.png", "energy_shards_2x2.png"]
    board = Image.new("RGB", (1024, 1024), (8, 10, 14))
    for i, name in enumerate(names):
        im = Image.open(os.path.join(OUT_DIR, name)).convert("RGBA").resize((512, 512), Image.Resampling.LANCZOS)
        bg = Image.new("RGBA", (512, 512), (8, 10, 14, 255))
        comp = Image.alpha_composite(bg, im).convert("RGB")
        r, c = divmod(i, 2)
        board.paste(comp, (c * 512, r * 512))
    board.save(os.path.join(OUT_DIR, "hero_textures_preview.png"))
    print("Saved hero_textures_preview.png")
