#include "res://addons/sparkwright/forms/math.gdshaderinc"
instance uniform float sw_clock = 0.0;
instance uniform float sw_alpha = 1.0;
uniform vec4 onset;
uniform vec4 span;
uniform float strength = 1.0;
uniform float gravity = 5.2;

// x growth, y opening, z pulse, w release
vec4 motion_age() {
	return vec4(sw_age(sw_clock,onset.x,span.x), sw_age(sw_clock,onset.y,span.y),
		sw_age(sw_clock,onset.z,span.z), sw_age(sw_clock,onset.w,span.w));
}
