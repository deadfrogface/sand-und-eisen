shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Arena-Sand: Rippen vom Rechen, dunklere Flecken und Kiesel, zum Rand hin zertrampelt und dunkler.

#include "res://shaders/toon.gdshaderinc"

uniform vec3 albedo : source_color = vec3(0.76, 0.6, 0.42);
uniform float radius = 13.6;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_world.xz;
	float r = length(p);
	float n = fbm(vec3(p * 0.35, 0.0));
	float fine = fbm(vec3(p * 4.0, 1.0));
	float ripple = sin(r * 9.0 + n * 6.0) * 0.5 + 0.5;
	vec3 c = albedo * (0.86 + n * 0.22);
	c *= 1.0 - smoothstep(0.55, 0.95, ripple) * 0.06 * (1.0 - smoothstep(radius * 0.7, radius, r));
	c = mix(c, c * vec3(0.78, 0.7, 0.62), smoothstep(0.6, 0.75, fbm(vec3(p * 0.8, 5.0))) * 0.6);
	c = mix(c, c * 0.72, smoothstep(radius - 3.0, radius, r) * (0.5 + fine * 0.5));
	float pebble = step(0.86, hash3(vec3(floor(p * 7.0), 2.0))) * step(0.6, fine);
	c = mix(c, vec3(0.45, 0.38, 0.3), pebble * 0.6);
	// innerer Kreis aus dunklerem Sand
	c = mix(c, c * 0.88, smoothstep(0.05, 0.0, abs(r - radius * 0.38)) * 0.8);
	ALBEDO = c;
}

void light() {
	vec3 d = vec3(0.0);
	vec3 s = vec3(0.0);
	toon_light(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION, ALBEDO, LIGHT_IS_DIRECTIONAL, d, s);
	DIFFUSE_LIGHT += d;
}
