"""blender -b -t 2 -P tools/thunderfall_cast.py. Local axes: Z up, -Y forward."""

import bpy, math
from math import sin, cos, pi, tau
from mathutils import Vector as V, Euler, Matrix
from pathlib import Path

out = Path(__file__).resolve().parents[1] / "examples/thunderfall"
bpy.ops.wm.read_factory_settings(use_empty=True)
ink = (0.014, 0.012, 0.036)
leather = (0.097, 0.032, 0.017)
copper = (0.56, 0.235, 0.059)
ivory = (0.74, 0.76, 0.87)
gold = (0.84, 0.49, 0.125)
steel = (0.145, 0.194, 0.32)
blue = (0.035, 0.058, 0.136)
gem = (0.97, 0.89, 1.0)
moss = (0.115, 0.285, 0.134)
sage = (0.255, 0.43, 0.186)
rust = (0.40, 0.046, 0.018)
cloth = (0.135, 0.018, 0.265)
axes = [(-1, "L"), (1, "R")]


# Cross sections are authored in the frame of their bone. Hard armour edges
# use closely spaced support loops. Creases and rolled hems have separate bands.
def shell(profiles, color, n=20, power=1.0, roll=0.0, smooth=True):
    start = len(verts)

    def shaped(x):
        return math.copysign(abs(x) ** power, x)

    for j, row in enumerate(profiles):
        z, x, y, w, d, *dip = row
        for i in range(n):
            a = tau * i / n
            dx = w * shaped(sin(a))
            dy = -d * shaped(cos(a))
            dz = (dip[0] if dip else 0) * max(0, cos(a)) ** 4
            verts.append(
                origin
                + V((x + dx * cos(roll) - dz * sin(roll), y + dy, z + dz * cos(roll) + dx * sin(roll)))
            )
            colors.append((*color, 1.0))
            groups.setdefault(key, []).append(len(verts) - 1)
            if j:
                k = start + j * n
                m = (i + 1) % n
                faces.append((k + i - n, k + m - n, k + m, k + i))
                shading.append(smooth)
    faces.extend([tuple(reversed(range(start, start + n))), tuple(range(len(verts) - n, len(verts)))])
    shading.extend([False, False])


def oval(x, y, z, w, d, h, c, tilt=0, n=16):
    rows = []
    for j in range(11):
        a = 0.015 + (pi - 0.03) * j / 10
        rows.append((z - h * cos(a), x + h * cos(a) * sin(tilt), y, w * sin(a), d * sin(a)))
    shell(rows, c, n, roll=tilt)


def band(z, w, d, h, c, tip=0, y=0):
    shell(
        [(z + f * h, 0, y, w * r, d * r, tip) for f, r in [(0, 0.95), (0.16, 1), (0.80, 1), (1, 0.95)]],
        c,
        24,
        0.84,
    )


def rod(p, q, r, c, end=0.02, n=10):
    a, b = V(p), V(q)
    spin = V((0, 0, 1)).rotation_difference(b - a)
    start = len(verts)
    shell([(0, 0, 0, r, r), ((b - a).length, 0, 0, end, end)], c, n)
    for i in range(start, len(verts)):
        verts[i] = origin + a + spin @ (verts[i] - origin)


def build(keyname):
    global key, origin
    key = keyname
    origin = rest[key]
    side = 1 if key.endswith("R") else -1
    s = side
    if key == "Hip":
        oval(0, 0, 0.005, 0.236, 0.159, 0.161, ink)
        band(0.03, 0.241, 0.179, 0.094, leather, -0.025)
        band(0.11, 0.234, 0.172, 0.016, copper, -0.025)
        oval(0, -0.19, 0.058, 0.067, 0.023, 0.056, gold)
        for j in (-1, 1):
            shell(
                [
                    (-0.255, j * 0.288, 0.028, 0.099, 0.166),
                    (-0.18, j * 0.269, 0.012, 0.115, 0.19),
                    (0.052, j * 0.208, 0, 0.066, 0.152),
                ],
                steel if knight else leather,
                12,
                0.71,
            )
            rod((j * 0.23, -0.15, 0.042), (j * 0.34, -0.101, -0.24), 0.015, copper, 0.008)
        shell(
            [
                (-0.39, 0, -0.16, 0.035, 0.016),
                (-0.25, 0, -0.166, 0.13, 0.023),
                (0.04, 0, -0.163, 0.154, 0.034),
            ],
            cloth if knight else rust,
            12,
        )
    elif key == "Chest":
        shell(
            [
                (-0.051, 0, 0, 0.195, 0.135),
                (0.13, 0, 0.01, 0.177, 0.131),
                (0.32, 0, 0.006, 0.298, 0.191),
                (0.45, 0, 0, 0.326, 0.155),
                (0.55, 0, 0, 0.116, 0.117),
            ],
            blue if knight else leather,
        )
        if knight:
            for j in range(3):
                band(0.062 + j * 0.072, 0.202 + j * 0.023, 0.159 + j * 0.016, 0.085, steel, -0.046)
            shell(
                [
                    (0.265, 0, -0.02, 0.246, 0.168, -0.11),
                    (0.32, 0, -0.02, 0.307, 0.21, -0.06),
                    (0.435, 0, 0, 0.364, 0.204),
                    (0.504, 0, 0, 0.241, 0.154),
                ],
                ivory,
                24,
                0.8,
            )
            band(0.266, 0.255, 0.18, 0.021, gold, -0.112, -0.02)
            for i in (-1, 1):
                rod((0, -0.239, 0.314), (i * 0.272, -0.17, 0.458), 0.021, gold, 0.011)
            oval(0, -0.232, 0.369, 0.076, 0.035, 0.096, blue)
            oval(0, -0.27, 0.372, 0.036, 0.019, 0.064, gem)
        else:
            for j in range(3):
                band(0.005 + j * 0.096, 0.222 + j * 0.021, 0.157 + j * 0.016, 0.092, leather, -0.022)
            rod((-0.245, -0.139, 0.05), (0.254, -0.175, 0.474), 0.046, copper, 0.054)
            for j in range(5):
                oval(-0.177 + 0.081 * j, -0.215, 0.125 + 0.067 * j, 0.018, 0.012, 0.018, gold)
        for j in range(3):
            band(
                0.456 + j * 0.04,
                0.235 - 0.019 * j,
                0.196 - 0.011 * j,
                0.062,
                cloth if knight else rust,
                -0.058,
            )
    elif key == "Crown":
        if knight:
            # Narrow, recessed visor with swept cheek guards and gilded crest.
            shell(
                [
                    (0.012, 0, -0.069, 0.072, 0.091),
                    (0.104, 0, -0.032, 0.149, 0.169),
                    (0.27, 0, 0, 0.166, 0.18),
                    (0.354, 0, 0.012, 0.113, 0.14),
                    (0.386, 0, 0.014, 0.039, 0.068),
                ],
                ink,
            )
            shell(
                [
                    (0.223, 0, 0, 0.177, 0.198, -0.032),
                    (0.256, 0, 0, 0.18, 0.198),
                    (0.334, 0, 0, 0.141, 0.16),
                    (0.393, 0, 0.03, 0.064, 0.081),
                ],
                steel,
                16,
                0.88,
            )
            band(0.219, 0.184, 0.203, 0.016, gold, -0.033)
            for i in (-1, 1):
                rod((i * 0.017, -0.204, 0.16), (i * 0.145, -0.134, 0.202), 0.016, gem, 0.006)
                shell(
                    [
                        (-0.004, i * 0.041, -0.165, 0.018, 0.025),
                        (0.102, i * 0.088, -0.12, 0.067, 0.083),
                        (0.176, i * 0.143, -0.032, 0.043, 0.124),
                        (0.271, i * 0.155, 0.035, 0.023, 0.079),
                    ],
                    ivory,
                    10,
                    0.77,
                )
                for j in range(3):
                    shell(
                        [
                            (0.174, i * 0.155, 0.034, 0.042, 0.079),
                            (0.302 + j * 0.02, i * (0.21 + 0.035 * j), 0.06, 0.046, 0.117),
                            (0.442 + j * 0.024, i * (0.278 + 0.052 * j), 0.15 + j * 0.04, 0.033, 0.067),
                            (0.64 - 0.04 * j, i * (0.293 + 0.065 * j), 0.27 + j * 0.072, 0.002, 0.004),
                        ],
                        gold if j == 0 else steel,
                        8,
                        smooth=False,
                    )
            shell(
                [
                    (0.066, 0, -0.222, 0.009, 0.015),
                    (0.244, 0, -0.177, 0.033, 0.059),
                    (0.384, 0, -0.03, 0.036, 0.123),
                    (0.484, 0, 0.204, 0.005, 0.013),
                ],
                gold,
                8,
                smooth=False,
            )
        else:
            # Broad brow, hooked nose, sunken sockets and underslung jaw.
            shell(
                [
                    (-0.058, 0, -0.131, 0.116, 0.125),
                    (0.014, 0, -0.103, 0.219, 0.197),
                    (0.147, 0, -0.09, 0.295, 0.252),
                    (0.292, 0, -0.049, 0.266, 0.219),
                    (0.39, 0, 0.004, 0.16, 0.143),
                    (0.417, 0, 0.016, 0.04, 0.052),
                ],
                moss,
                28,
            )
            oval(0, -0.245, 0.026, 0.179, 0.127, 0.111, sage)
            oval(0, -0.346, 0.057, 0.144, 0.036, 0.025, ink)
            shell(
                [
                    (0.07, 0, -0.423, 0.041, 0.064),
                    (0.113, 0, -0.369, 0.088, 0.127),
                    (0.231, 0, -0.309, 0.049, 0.043),
                ],
                sage,
            )
            for i in (-1, 1):
                oval(i * 0.123, -0.289, 0.186, 0.104, 0.056, 0.064, ink, i * 0.23)
                oval(i * 0.108, -0.327, 0.19, 0.061, 0.026, 0.037, (1.0, 0.46, 0.038), i * 0.2)
                oval(i * 0.099, -0.354, 0.19, 0.011, 0.007, 0.029, ink)
                oval(i * 0.139, -0.28, 0.243, 0.135, 0.065, 0.043, moss, i * 0.32)
                oval(i * 0.183, -0.245, 0.113, 0.092, 0.063, 0.047, sage, i * 0.26)
                rod((i * 0.114, -0.351, 0.015), (i * 0.154, -0.405, 0.132), 0.032, ivory, 0.003)
            for j in range(6):
                rod(
                    (0, -0.118 + 0.058 * j, 0.332),
                    (0, 0.023 + 0.083 * j, 0.59 - 0.036 * j),
                    0.068,
                    rust,
                    0.006,
                )
    elif key.startswith("Ear"):
        shell(
            [
                (-0.074, 0, 0, 0.062, 0.058),
                (0.023, s * 0.067, 0, 0.123, 0.061),
                (0.104, s * 0.173, 0.016, 0.104, 0.049),
                (0.227, s * 0.339, 0.064, 0.004, 0.004),
            ],
            moss,
            12,
        )
        shell(
            [
                (-0.025, s * 0.042, -0.044, 0.043, 0.017),
                (0.055, s * 0.102, -0.046, 0.079, 0.019),
                (0.165, s * 0.263, 0.0, 0.005, 0.006),
            ],
            (0.325, 0.145, 0.088),
            10,
        )
        if s < 0:
            for j in range(12):
                a = j * tau / 12
                oval(
                    s * 0.088 + 0.045 * sin(a),
                    -0.034,
                    -0.084 + 0.054 * cos(a),
                    0.012,
                    0.012,
                    0.015,
                    gold,
                    n=8,
                )
    elif key.startswith("Arm"):
        shell(
            [
                (-0.37, 0, 0, 0.073, 0.073),
                (-0.21, 0, 0, 0.095, 0.097),
                (-0.093, 0, 0, 0.122, 0.13),
                (0.045, 0, 0, 0.09, 0.097),
            ],
            ink if knight else moss,
        )
        if knight or s < 0:
            for j in range(3):
                z = -0.17 + 0.075 * j
                w = 0.147 + j * 0.025
                shell(
                    [
                        (z, 0, 0, w, 0.18),
                        (z + 0.033, 0, 0, w + 0.007, 0.193),
                        (z + 0.146, 0, 0, w * 0.65, 0.119),
                    ],
                    steel if j < 2 else (ivory if knight else leather),
                    16,
                    0.77,
                )
                band(z, w + 0.008, 0.196, 0.015, gold if knight else copper)
        else:
            band(-0.17, 0.117, 0.122, 0.078, rust)
    elif key.startswith("Elbow"):
        oval(0, 0, 0, 0.086, 0.087, 0.089, ink)
        shell(
            [
                (-0.335, 0, 0, 0.068, 0.072),
                (-0.22, 0, 0, 0.081, 0.086),
                (-0.066, 0, 0, 0.111, 0.105),
                (-0.028, 0, 0, 0.093, 0.095),
            ],
            steel if knight else leather,
        )
        for j in range(3):
            band(
                -0.313 + 0.105 * j,
                0.081 + 0.017 * j,
                0.083 + 0.014 * j,
                0.025,
                gold if knight else copper,
            )
    elif key.startswith("Palm"):
        oval(0, 0, -0.046, 0.079, 0.069, 0.096, ink if knight else moss)
        for j in range(4):
            x = (j - 1.5) * 0.036
            rod(
                (x, -0.028, -0.074),
                (x, -0.062, -0.147 + 0.01 * abs(j - 1)),
                0.022,
                steel if knight else sage,
                0.016,
            )
        oval(s * 0.061, -0.055, -0.064, 0.034, 0.036, 0.057, copper)
    elif key.startswith("Thigh"):
        shell(
            [
                (-0.47, 0, 0, 0.083, 0.091),
                (-0.276, 0, 0, 0.116, 0.123),
                (-0.065, 0, 0, 0.139, 0.14),
                (0.005, 0, 0, 0.109, 0.114),
            ],
            blue if knight else leather,
        )
        band(-0.304, 0.117, 0.124, 0.034, copper)
    elif key.startswith("Shin"):
        shell(
            [
                (-0.453, 0, 0, 0.077, 0.072),
                (-0.31, 0, 0.01, 0.081, 0.096),
                (-0.126, 0, 0.025, 0.116, 0.132),
                (-0.028, 0, 0, 0.105, 0.113),
            ],
            steel if knight else leather,
        )
        band(-0.094, 0.117, 0.139, 0.042, gold if knight else copper)
        oval(0, -0.07, 0, 0.11, 0.076, 0.124, ivory if knight else copper)
        rod((0, -0.128, -0.04), (0, -0.071, -0.403), 0.021, gold, 0.007)
    elif key.startswith("Foot"):
        shell(
            [
                (-0.105, 0, -0.061, 0.106, 0.199),
                (-0.063, 0, -0.069, 0.112, 0.218),
                (0.018, 0, -0.041, 0.103, 0.157),
                (0.073, 0, 0, 0.08, 0.082),
            ],
            ink,
            16,
            0.63,
        )
        oval(0, -0.162, -0.029, 0.108, 0.124, 0.056, steel if knight else leather)
    elif key.startswith("Cape"):
        j = int(key[-1])
        lane = int(key[4]) - 1

        def width(k):
            return [0.24, 0.36, 0.428, 0.46, 0.47, 0.426, 0.279, 0.022][k]

        # Overlap the hems to keep the trailing strips closed as they fold.
        for edge in [False, True]:
            if edge and lane == 0:
                continue
            rows = []
            for f in [-0.13, 0.25, 0.64, 1.11]:
                w = width(j) * (1 - f) + width(j + 1) * f
                x = lane * w * (0.95 if edge else 0.64)
                rows.append(
                    (
                        0.255 * f,
                        x,
                        0.046 * cos(6 * x) + (0.024 if edge else 0),
                        0.010 if edge else max(0.01, 0.381 * w),
                        0.012 if edge else 0.026,
                    )
                )
            shell(rows, gold if edge else (cloth if lane else (0.28, 0.037, 0.33)), 10)


def ramp(a, b, t):
    u = min(1, max(0, (t - a) / (b - a)))
    return u * u * (3 - 2 * u)


def keys(t, *pairs):
    for (a, x), (b, y) in zip(pairs, pairs[1:]):
        if t <= b:
            return x + (y - x) * ramp(a, b, t)
    return pairs[-1][1]


def orient(x=0, y=0, z=0):
    return Euler((x, y, z)).to_quaternion()


def two_bone(base, goal, pole, L, M):
    line = goal - base
    d = min(line.length, L + M - 0.0001)
    direction = line.normalized()
    along = (L * L - M * M + d * d) / (2 * d)
    across = (pole - direction * pole.dot(direction)).normalized()
    joint = base + direction * along + across * math.sqrt(max(0, L * L - along * along))
    return joint, base + direction * d


def aim(p, q):
    return V((0, 0, -1)).rotation_difference(q - p)


def place(k, point, rotation):
    # Store absolute poses in parent-relative channels, preserving joint frames.
    matrix = Matrix.LocRotScale(point, rotation, None)
    absolute[k] = matrix
    b = rig.pose.bones[k]
    if b.parent:
        local = absolute[b.parent.name].inverted() @ matrix
        local = b.bone.matrix_local.inverted() @ b.parent.bone.matrix_local @ local
    else:
        local = b.bone.matrix_local.inverted() @ matrix
    q = local.to_quaternion()
    if q.dot(b.rotation_quaternion) < 0:
        q.negate()
    b.location = local.to_translation()
    b.rotation_quaternion = q
    for channel in ["location", "rotation_quaternion"]:
        b.keyframe_insert(data_path=channel)


def animate(t):
    wind = ramp(0.05, 0.67, t) - ramp(0.89, 1.19, t)
    drive = ramp(0.94, 1.2, t)
    squash = ramp(1.17, 1.31, t) - ramp(1.31, 1.63, t)
    load = ramp(2.23, 3.75, t) - ramp(3.89, 4.08, t)
    release = ramp(3.91, 4.14, t)
    rebound = ramp(4.14, 4.39, t) - ramp(4.4, 4.97, t)
    tension = ramp(1.4, 3.95, t)
    if knight:
        # Settle, coil, extend, plant, compress, recover and brace once more.
        height = keys(
            t,
            (0, 0.95),
            (0.59, 0.71),
            (0.92, 0.74),
            (1.18, 0.875),
            (1.32, 0.565),
            (1.65, 0.814),
            (1.93, 0.761),
            (2.67, 0.822),
            (3.77, 0.623),
            (3.92, 0.62),
            (4.14, 0.938),
            (4.39, 0.645),
            (4.78, 0.909),
            (5.12, 0.85),
            (5.5, 0.89),
        )
        push = keys(
            t,
            (0, 0),
            (0.74, 0.15),
            (1.17, -0.09),
            (1.34, -0.205),
            (1.68, -0.078),
            (2.74, -0.12),
            (3.86, -0.206),
            (4.18, 0.14),
            (4.57, 0.025),
            (5.5, 0),
        )
        # Limit pelvis height by the reach of both planted legs.
        x = 0.043 * sin(3 * t)
        for s, y in [(1, -0.469), (-1, 0.435)]:
            reach = 0.105 + math.sqrt(0.961**2 - (y - push) ** 2 - (0.128 * s - x) ** 2)
            height = min(height, reach)
        hip = V((x, push, height))
        twist = 0.58 * wind - 0.31 * drive + 0.58 * load + 0.18 * release
        lean = (
            0.06
            - 0.31 * wind
            + 0.28 * drive
            + 0.32 * squash
            + 0.19 * load
            - 0.47 * release
            + 0.44 * rebound
        )
        chest_rot = orient(lean, 0.12 * wind - 0.13 * load, twist)
        head_rot = orient(
            0.12 + 0.36 * wind + 0.32 * squash - 0.17 * load + 0.18 * rebound,
            0,
            -0.23 + 0.09 * sin(t * 4),
        )
    else:
        stride = min(t, 1.2) / 0.4
        recoil = ramp(1.21, 1.36, t) - ramp(1.36, 1.84, t)
        lift = ramp(1.94, 3.64, t)
        strain = 0.034 * sin(25 * t) * tension
        advance = 1.38 - 0.46 * stride
        height = (
            0.927
            + 0.037 * sin(pi * stride) ** 2
            - 0.17 * ramp(0.88, 1.1, t)
            + 0.15 * recoil
            + 0.23 * lift
            + strain
        )
        hip = V((0.049 * cos(pi * stride), advance + 0.22 * recoil + 0.13 * lift, height))
        twist = 0.15 * sin(pi * stride) + 0.31 * recoil + 0.16 * sin(7 * t) * tension
        chest_rot = orient(
            0.27 - 0.84 * recoil - 0.51 * lift + 0.13 * sin(t * 14) * tension, 0.29 * recoil, twist
        )
        surprise = ramp(0.59, 0.94, t)
        head_rot = orient(
            0.16 - 0.82 * surprise - 0.23 * recoil + 0.37 * lift,
            0.16 * sin(6 * t) * tension,
            0.21 * surprise,
        )
    place("Hip", hip, orient(0, 0, -0.26 * twist))
    chest = hip + V((0, 0, 0.107))
    place("Chest", chest, chest_rot)
    crown = chest + chest_rot @ V((0, -0.025, 0.536))
    place("Crown", crown, head_rot)
    for s, h in axes:
        base = hip + V((s * 0.142, 0, 0))
        if knight:
            air = 1 - ramp(0.84, 1.198, t)
            y = (-0.469 if s == 1 else 0.435) + air * (0.34 if s == 1 else 0.24)
            foot = V((s * 0.27, y, 0.105 + air * (0.62 if s == 1 else 0.39)))
        else:
            # Alternating contacts, with the support foot fixed in stage space.
            if s == 1:
                y = 1.15 - 0.92 * ramp(1.0, 2.0, stride)
            else:
                y = 1.61 - 0.92 * ramp(0.0, 1.0, stride) - 0.92 * ramp(2.0, 3.0, stride)
            lift_foot = 0.168 * max(0.0, -s * sin(pi * stride))
            foot = V(
                (
                    s * 0.225,
                    y + lift * 0.21,
                    0.105 + lift_foot + lift * (0.33 + s * 0.115) + recoil * (0.17 - 0.13 * s),
                )
            )
        knee, ankle = two_bone(base, foot, V((s * 0.38, -1, 0)), 0.49, 0.48)
        place("Thigh" + h, base, aim(base, knee))
        place("Shin" + h, knee, aim(knee, ankle))
        place("Foot" + h, ankle, orient(0.58 * air if knight else 0.53 * lift, 0, s * 0.114))
        if not knight:
            anchor = crown + head_rot @ V((s * 0.216, -0.037, 0.158))
            flap = 0.4 * sin(15 * t) * recoil + 0.44 * sin(7 * t - 0.71) * tension
            place("Ear" + h, anchor, head_rot @ orient(0.12, -s * (flap - 0.21 * surprise), 0))
        shoulder = chest + chest_rot @ V((s * 0.33, 0, 0.432))
        if knight:
            if s == 1:
                amount = ramp(0.22, 0.84, t) - ramp(0.95, 1.16, t)
                reach = ramp(1.01, 1.2, t) - ramp(3.95, 4.36, t)
                hand = shoulder + V(
                    (
                        0.26 - 0.48 * reach,
                        0.12 + 0.12 * amount - 0.85 * reach + 0.26 * load - 0.18 * release,
                        -0.41
                        + 0.98 * amount
                        + 0.21 * reach
                        - 0.25 * squash
                        + 0.39 * load
                        - 0.15 * rebound,
                    )
                )
            else:
                hand = shoulder + V(
                    (
                        -0.31 - 0.27 * wind,
                        0.14 + 0.21 * drive - 0.79 * release - 0.59 * load,
                        -0.43 + 0.58 * wind + 0.04 * drive + 0.16 * load + 0.08 * release,
                    )
                )
        else:
            walk = sin(pi * stride)
            hand = shoulder + V(
                (
                    s * (0.175 + 0.37 * recoil + 0.27 * lift),
                    -0.17 + s * 0.385 * walk + 0.23 * recoil - 0.24 * lift,
                    -0.55
                    + 0.23 * surprise
                    + 0.38 * recoil
                    + 0.32 * lift
                    + 0.14 * sin(t * 11 + s) * tension,
                )
            )
        elbow, wrist = two_bone(shoulder, hand, V((s * 0.64, 0.91, -0.45)), 0.39, 0.36)
        place("Arm" + h, shoulder, aim(shoulder, elbow))
        place("Elbow" + h, elbow, aim(elbow, wrist))
        place("Palm" + h, wrist, aim(elbow, wrist))
    if knight:
        for lane in [-1, 0, 1]:
            anchor = chest + chest_rot @ V((0, 0.159, 0.465))
            for j in range(7):
                delay = t - j * (0.054 + 0.009 * lane)
                # The wave travels along the hem after each change of direction.
                angle = keys(
                    delay,
                    (0, -2.06),
                    (0.64, -1.28),
                    (0.94, -0.76),
                    (1.22, -0.48),
                    (1.62, -2.17),
                    (2.06, -1.43),
                    (2.47, -1.84),
                    (3.8, -1.08),
                    (4.21, -2.35),
                    (4.63, -1.51),
                    (5.4, -2.03),
                )
                angle += 0.32 * sin(delay * 8 - j * 0.54) + 0.14 * lane * sin(delay * 13) - 0.082 * j
                angle = max(angle, -1.63) if anchor.z < 0.28 else angle
                q = orient(
                    angle, 0.10 * sin(delay * 4) + lane * 0.02 * j, 0.26 * sin(delay * 5) + lane * 0.09
                )
                place("Cape" + str(lane + 1) + str(j), anchor, q)
                anchor += q @ V((0, 0, 0.255))


def export_actor(is_knight, destination, frames, pose, start_frame=1):
    """Build a fresh rig and bake a pose function at 60 Hz."""
    global knight, rig, rest, verts, faces, colors, groups, shading, absolute
    knight = is_knight
    bpy.ops.wm.read_factory_settings(use_empty=True)
    name = "Tempest" if knight else "Briar"
    scene = bpy.context.scene
    scene.render.fps = 60
    scene.frame_start, scene.frame_end = start_frame, frames + start_frame
    rig = bpy.data.objects.new(name, bpy.data.armatures.new(name))
    scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    rest = {}

    def bone(k, p, parent=None):
        rest[k] = V(p)
        b = rig.data.edit_bones.new(k)
        b.head = p
        b.tail = V(p) + V((0, 0.1, 0))
        if parent:
            b.parent = rig.data.edit_bones[parent]

    bone("Hip", (0, 0, 1))
    bone("Chest", (0, 0, 1.107), "Hip")
    bone("Crown", (0, -0.025, 1.643), "Chest")
    for s, h in axes:
        bone("Thigh" + h, (s * 0.142, 0, 1), "Hip")
        bone("Shin" + h, (s * 0.142, 0, 0.51), "Thigh" + h)
        bone("Foot" + h, (s * 0.142, 0, 0.03), "Shin" + h)
        bone("Arm" + h, (s * 0.33, 0, 1.539), "Chest")
        bone("Elbow" + h, (s * 0.33, 0, 1.149), "Arm" + h)
        bone("Palm" + h, (s * 0.33, 0, 0.789), "Elbow" + h)
        if not knight:
            bone("Ear" + h, (s * 0.216, -0.062, 1.801), "Crown")
    if knight:
        for strip in ["Cape0", "Cape1", "Cape2"]:
            for j in range(7):
                bone(
                    strip + str(j),
                    (0, 0.159, 1.572 + j * 0.255),
                    "Chest" if not j else strip + str(j - 1),
                )
    bpy.ops.object.mode_set(mode="OBJECT")
    verts, faces, colors, groups, shading = [], [], [], {}, []
    for k in rest:
        build(k)
    mesh = bpy.data.meshes.new("Shell")
    mesh.from_pydata(verts, [], faces)
    for f, smooth in zip(mesh.polygons, shading):
        f.use_smooth = smooth
    attr = mesh.color_attributes.new(name="Color", type="FLOAT_COLOR", domain="POINT")
    for i, c in enumerate(colors):
        attr.data[i].color = c
    obj = bpy.data.objects.new("Shell", mesh)
    scene.collection.objects.link(obj)
    obj.parent = rig
    for k, indices in groups.items():
        obj.vertex_groups.new(name=k).add(indices, 1.0, "REPLACE")
    obj.modifiers.new("Pose", "ARMATURE").object = rig
    for frame in range(frames + 1):
        scene.frame_set(frame + start_frame)
        absolute = {}
        pose(frame / 60)
    bpy.ops.export_scene.gltf(
        filepath=str(destination),
        export_format="GLB",
        export_vertex_color="ACTIVE",
        export_animations=True,
        export_animation_mode="SCENE",
        export_frame_range=True,
        export_optimize_animation_size=False,
    )


if __name__ == "__main__":
    for is_knight, file in [(True, "tempest.glb"), (False, "briar.glb")]:
        export_actor(is_knight, out / file, 330, animate)
