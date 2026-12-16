// Generated from tools/form-math/forms.wgsl. Do not edit.
// Normalized phase age remains negative before onset, allowing delayed parts.
float sw_age(float clock, float onset, float span) {
    return (clock - onset) / max(span, 0.0001);
}

float sw_unfold(float age, float delay) {
    float local = (age - delay) * 2.0;
    float settle = max(0.0, local - 0.73);
    return smoothstep(0.0, 1.0, local) + 0.095 * sin(settle * 7.12) * exp(-2.67 * settle);
}

float sw_width(float u, float depth, float taper) {
    float arc = max(0.0001, sin(u * 3.14159265));
    return (0.68 - 0.28 * depth) * pow(arc, taper) * (0.67 + 0.62 * u);
}

float sw_bend(float u, float x, float depth, float amount, float curl) {
    float tip = 1.83 - 1.28 * depth + curl * u - 0.22 * x * x;
    return mix(0.32 - 0.24 * u, tip, amount);
}

float sw_fall(float age, float speed, float gravity) {
    return age * (speed - gravity * age * 0.5);
}

float sw_pulse(float age) {
    float x = (age - 0.5) * 3.0;
    return exp(-x * x);
}

float sw_radius(float u, float depth, float length_scale, float bend) {
    return 0.065 + 0.20 * (1.0 - depth) + length_scale * u * sin(bend) + 0.10 * sin(u * 3.14159265);
}

float sw_height(float u, float x, float seed, float length_scale, float bend) {
    float flute = 0.052 * sin(8.0 * x + seed * 12.0) * pow(u, 4.0);
    return length_scale * u * cos(bend) + 0.21 * x * x * u + flute;
}

// Curved shield in normalized local XY space. Front faces +Z.
float sw_cap(float radius) {
    return 0.34 * (1.0 - radius * radius);
}

float sw_recoil(float seconds, float distance_to_hit) {
    float age = max(0.0, seconds - 0.09 * distance_to_hit);
    float impulse = smoothstep(0.0, 0.079, age);
    float recovery = max(0.0, age - 0.079);
    return impulse * exp(-6.0 * recovery - 1.7 * distance_to_hit) * cos(recovery * 15.0);
}

float sw_wave(float seconds, float distance_to_hit) {
    float delta = (distance_to_hit - 3.15 * seconds) * 15.0;
    return exp(-delta * delta) * smoothstep(0.0, 0.02, seconds);
}
