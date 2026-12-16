// Normalized phase age remains negative before onset, allowing delayed parts.
fn sw_age(clock: f32, onset: f32, span: f32) -> f32 {
    return (clock - onset) / max(span, 0.0001);
}

fn sw_unfold(age: f32, delay: f32) -> f32 {
    let local = (age - delay) * 2.0;
    let settle = max(0.0, local - 0.73);
    return smoothstep(0.0, 1.0, local) + 0.095 * sin(settle * 7.12) * exp(-2.67 * settle);
}

fn sw_width(u: f32, depth: f32, taper: f32) -> f32 {
    let arc = max(0.0001, sin(u * 3.14159265));
    return (0.68 - 0.28 * depth) * pow(arc, taper) * (0.67 + 0.62 * u);
}

fn sw_bend(u: f32, x: f32, depth: f32, amount: f32, curl: f32) -> f32 {
    let tip = 1.83 - 1.28 * depth + curl * u - 0.22 * x * x;
    return mix(0.32 - 0.24 * u, tip, amount);
}

fn sw_fall(age: f32, speed: f32, gravity: f32) -> f32 {
    return age * (speed - gravity * age * 0.5);
}

fn sw_pulse(age: f32) -> f32 {
    let x = (age - 0.5) * 3.0;
    return exp(-x * x);
}

fn sw_radius(u: f32, depth: f32, length_scale: f32, bend: f32) -> f32 {
    return 0.065 + 0.20 * (1.0 - depth) + length_scale * u * sin(bend) + 0.10 * sin(u * 3.14159265);
}

fn sw_height(u: f32, x: f32, seed: f32, length_scale: f32, bend: f32) -> f32 {
    let flute = 0.052 * sin(8.0 * x + seed * 12.0) * pow(u, 4.0);
    return length_scale * u * cos(bend) + 0.21 * x * x * u + flute;
}

// Curved shield in normalized local XY space. Front faces +Z.
fn sw_cap(radius: f32) -> f32 {
    return 0.34 * (1.0 - radius * radius);
}

fn sw_recoil(seconds: f32, distance_to_hit: f32) -> f32 {
    let age = max(0.0, seconds - 0.09 * distance_to_hit);
    let impulse = smoothstep(0.0, 0.079, age);
    let recovery = max(0.0, age - 0.079);
    return impulse * exp(-6.0 * recovery - 1.7 * distance_to_hit) * cos(recovery * 15.0);
}

fn sw_wave(seconds: f32, distance_to_hit: f32) -> f32 {
    let delta = (distance_to_hit - 3.15 * seconds) * 15.0;
    return exp(-delta * delta) * smoothstep(0.0, 0.02, seconds);
}
