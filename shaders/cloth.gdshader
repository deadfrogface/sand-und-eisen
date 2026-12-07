shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
// Stoff (Sonnensegel, Banner): Streifen, leichtes Wehen im Wind.

#include "res://shaders/toon.gdshaderinc"

uniform vec3 color_a : source_color = vec3(0.61, 0.17, 0.13);
uniform vec3 color_b : source_color = vec3(0.89, 0.84, 0.71);
uniform float stripes = 2.0;
uniform float wave = 0.15;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += NORMAL * sin(TIME * 1.3 + w.x * 0.4 + w.z * 0.3 + UV.y * 2.0) * wave * UV.y;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float s = step(0.5, fract(UV.x * stripes));
	vec3 c = mix(color_a, color_b, s) * (0.9 + fbm(v_world * 2.0) * 0.2);
	c *= 1.0 - smoothstep(0.92, 1.0, UV.y) * 0.3;
	ALBEDO = c;
}

void light() {
	vec3 d = vec3(0.0);
	vec3 s = vec3(0.0);
	toon_light(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION, ALBEDO, LIGHT_IS_DIRECTIONAL, d, s);
	DIFFUSE_LIGHT += d;
}
