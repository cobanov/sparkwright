"""blender -b -t 2 -P tools/element_forms.py. Four original 4 s performances."""

import math, sys
from math import pi, sin, cos, tau
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.dont_write_bytecode = True
from thunderfall_cast import V, ramp, orient, two_bone, aim, place, export_actor

out = Path(__file__).resolve().parents[1] / "examples/elements"
out.mkdir(exist_ok=True)


def pulse(t, a, b, c, d):
    return ramp(a, b, t) - ramp(c, d, t)


def perform(t, humanoid=None):
    # Shared neutral stance at both boundaries. X is lateral, -Y is forward.
    active = pulse(t, 0.04, 0.52, 3.15, 3.92)
    hip = V((0, 0, 0.925))
    feet = [V((s * 0.246, -s * 0.245, 0.105)) for s in [-1, 1]]
    hands = [V((s * 0.08, -0.31, -0.43)) for s in [-1, 1]]
    turn = twist = lean = bank = lift = kick = 0.0
    if style == "fire":
        draw = pulse(t, 0.04, 0.58, 0.67, 0.90)
        jab = pulse(t, 0.66, 0.88, 0.99, 1.34)
        gather = pulse(t, 1.04, 1.52, 1.65, 1.94)
        kick = pulse(t, 1.56, 1.80, 2.10, 2.48)
        snap = pulse(t, 1.8, 1.99, 2.05, 2.30)
        land = pulse(t, 2.21, 2.48, 2.53, 3.04)
        step = pulse(t, 0.48, 0.81, 2.63, 3.34)
        feet[1].y -= 0.32 * step
        feet[1].z += 0.15 * sin(pi * step)
        feet[0] += V((-0.02 * kick, -0.62 * kick - 0.99 * snap, 0.65 * kick + 0.52 * snap))
        hip += V(
            (
                0.16 * kick,
                0.145 * draw - 0.25 * jab - 0.46 * kick - 0.16 * land,
                -0.22 * draw - 0.15 * jab - 0.22 * gather + 0.055 * kick - 0.29 * land,
            )
        )
        twist = 0.82 * draw - 0.77 * jab + 0.58 * gather + 0.58 * kick - 0.37 * land
        lean = -0.16 * draw + 0.36 * jab + 0.32 * gather - 0.58 * snap + 0.41 * land
        bank = 0.26 * kick
        hands[1] += V(
            (
                0.13 * draw - 0.30 * jab,
                0.52 * draw - 0.45 * jab + 0.27 * kick,
                0.24 * draw + 0.48 * jab + 0.29 * kick,
            )
        )
        hands[0] += V(
            (
                -0.34 * draw + 0.34 * jab - 0.41 * kick,
                -0.23 * draw + 0.37 * jab - 0.17 * kick,
                0.35 * active + 0.18 * gather,
            )
        )
    elif style == "water":
        # Wide circles with the leading wrist half a beat ahead of the other.
        shift = sin((t - 0.39) * 2.65) * active
        scoop = pulse(t, 0.18, 0.97, 1.03, 1.74)
        push = pulse(t, 1.88, 2.43, 2.53, 3.30)
        hip += V((0.275 * shift, 0.22 * scoop - 0.26 * push, -0.15 * active - 0.23 * scoop - 0.13 * push))
        feet[0].x -= 0.24 * active
        feet[0].z += 0.105 * sin(pi * active)
        feet[1].y -= 0.13 * active
        feet[1].z += 0.09 * sin(pi * active)
        twist = 0.86 * shift - 0.25 * push
        lean = 0.34 * scoop - 0.17 * sin(t * 3.4) * active + 0.18 * push
        bank = 0.23 * shift
        for i, s in enumerate([-1, 1]):
            a = 2.65 * t - 0.56 * i - 0.56
            circle = V((0.46 * cos(a), -0.35 - 0.19 * sin(a * 0.78), -0.04 + 0.52 * sin(a)))
            hands[i] = hands[i].lerp(circle, active).lerp(V((-0.18 * s, -0.715, 0.08 * s)), push)
    elif style == "air":
        coil = pulse(t, 0.08, 0.70, 0.74, 1.08)
        lift = sin(pi * max(0.0, min(1.0, (t - 1.02) / 1.07)))
        spread = pulse(t, 0.6, 1.19, 1.94, 2.60)
        kick = pulse(t, 1.39, 1.75, 1.90, 2.09)
        landing = pulse(t, 1.96, 2.17, 2.25, 2.97)
        turn = tau * ramp(0.86, 2.12, t)
        twist = -0.87 * coil + 0.50 * spread - 0.46 * landing
        hip += V((0.15 * sin(turn), 0.11 * coil - 0.16 * landing, -0.31 * coil - 0.36 * landing))
        bank = 0.36 * sin(turn) - 0.37 * kick
        lean = 0.46 * coil - 0.30 * lift + 0.58 * landing
        feet[0] += V((-0.06, -0.16, 0.34)) * lift
        feet[1] += V((0.36 * kick, -0.62 * kick, 1.11 * kick + 0.11 * lift))
        for i, s in enumerate([-1, 1]):
            hands[i] = hands[i].lerp(V((-0.19 * s, -0.31, 0.28 * s)), coil)
            hands[i] = hands[i].lerp(V((0.68 * s, -0.18, 0.20 * s * cos(turn))), spread)
            hands[i] += V((s * 0.18, 0.03, 0.09 * s)) * landing
    else:
        # Weighted heel drop, two-handed pull and short double palm release.
        load = pulse(t, 0.06, 0.59, 0.68, 0.94)
        stamp = pulse(t, 0.21, 0.65, 0.71, 0.905)
        crush = pulse(t, 0.69, 0.965, 1.22, 1.82)
        pull = pulse(t, 1.24, 1.88, 2.05, 2.44)
        push = pulse(t, 2.14, 2.39, 2.62, 3.20)
        settle = pulse(t, 2.44, 2.72, 2.74, 3.36)
        wide = pulse(t, 0.64, 0.90, 3.08, 3.80)
        feet[1] += V((0.28 * wide, -0.13 * wide, 0.52 * stamp + 0.13 * sin(pi * wide)))
        feet[0].x -= 0.16 * active
        feet[0].z += 0.08 * sin(pi * active)
        hip += V(
            (
                -0.23 * load + 0.15 * crush,
                -0.16 * push,
                -0.16 * active - 0.25 * crush + 0.12 * pull - 0.13 * push - 0.12 * settle,
            )
        )
        lean = -0.21 * load + 0.65 * crush - 0.32 * pull + 0.49 * push + 0.14 * settle
        twist = 0.47 * load - 0.17 * crush + 0.11 * pull
        for i, s in enumerate([-1, 1]):
            hands[i] += V(
                (s * (0.27 * load + 0.16 * crush), 0.11 * load - 0.07 * crush, 0.89 * load - 0.22 * crush)
            )
            hands[i] = hands[i].lerp(V((s * 0.14, -0.36, 0.47)), pull)
            hands[i] = hands[i].lerp(V((-0.05 * s, -0.73, 0.015)), push)
    # Match hip height to reachable foot positions before solving joint angles.
    for i, s in enumerate([-1, 1]):
        delta = feet[i] - hip - V((s * 0.142, 0, 0))
        if feet[i].z < 0.19:
            hip.z = min(hip.z, feet[i].z + math.sqrt(max(0.24, 0.964**2 - delta.x**2 - delta.y**2)))
    yaw = orient(0, 0, turn)
    hip = yaw @ hip + V((0, 0, 0.77 * lift))
    torso = yaw @ orient(lean, bank, twist)
    if humanoid:
        return humanoid(hip, yaw, torso, feet, hands, lift, twist, kick, style, active)
    place("Hip", hip, yaw @ orient(0, 0, 0.35 * twist))
    chest = hip + V((0, 0, 0.107))
    place("Chest", chest, torso)
    place(
        "Crown",
        chest + torso @ V((0, -0.025, 0.536)),
        yaw @ orient(0.07 + 0.14 * lean, 0.18 * bank, 0.34 * twist),
    )
    for i, (s, h) in enumerate([(-1, "L"), (1, "R")]):
        pelvis = hip + yaw @ V((s * 0.142, 0, 0))
        goal = yaw @ feet[i] + V((0, 0, 0.77 * lift))
        knee, ankle = two_bone(pelvis, goal, yaw @ V((s * 0.48, -1.0, 0.11)), 0.49, 0.48)

        def axis(a, b):
            return yaw @ aim(V((0, 0, 0)), yaw.inverted() @ (b - a))

        place("Thigh" + h, pelvis, axis(pelvis, knee))
        place("Shin" + h, knee, axis(knee, ankle))
        place(
            "Foot" + h,
            ankle,
            yaw
            @ orient(
                -0.71 * kick
                if (style == "fire" and i == 0) or (style == "air" and i == 1)
                else 0.16 * lift,
                0,
                s * 0.16,
            ),
        )
        shoulder = chest + torso @ V((s * 0.33, 0, 0.432))
        arm_yaw = yaw @ orient(0, 0, 0.31 * twist)
        elbow, hand = two_bone(
            shoulder, shoulder + arm_yaw @ hands[i], arm_yaw @ V((s * 0.7, 0.78, -0.68)), 0.39, 0.36
        )
        place("Arm" + h, shoulder, axis(shoulder, elbow))
        place("Elbow" + h, elbow, axis(elbow, hand))
        place("Palm" + h, hand, axis(elbow, hand))
    for lane in [-1, 0, 1]:
        anchor = chest + torso @ V((0, 0.16, 0.46))
        for j in range(7):
            d = t - j * (0.043 + 0.007 * lane)
            sweep = {
                "fire": pulse(d, 0.55, 0.89, 1.0, 1.48) + pulse(d, 1.65, 1.96, 2.24, 2.9),
                "water": 0.48 + 0.43 * sin(d * 3.1),
                "air": pulse(d, 0.69, 1.20, 2.08, 2.89),
                "earth": pulse(d, 0.68, 0.91, 1.0, 1.56) + pulse(d, 2.08, 2.40, 2.52, 3.15),
            }[style]
            angle = -2.09 - 0.07 * j + active * (0.90 * sweep + 0.19 * sin(7 * d - j * 0.3))
            if anchor.z < 0.25:
                angle = max(angle, -1.59)
            tail = tau * ramp(0.86, 2.12, d) if style == "air" else 0
            q = orient(angle, lane * 0.08, tail + 0.26 * twist + active * 0.23 * sin(4 * d))
            place("Cape" + str(lane + 1) + str(j), anchor, q)
            anchor += q @ V((0, 0, 0.255))


if __name__ == "__main__":
    for style in ["fire", "water", "air", "earth"]:
        export_actor(True, out / (style + ".glb"), 240, perform, start_frame=0)
