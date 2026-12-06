shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
// Stoff (Sonnensegel, Banner): Streifen, Webstruktur, Licht scheint durch, leichtes Wehen im Wind.

#include "res://shaders/noise.gdshaderinc"

uniform vec3 color_a : source_color = vec3(0.61, 0.17, 0.13);
uniform vec3 color_b : source_color = vec3(0.89, 0.84, 0.71);
uniform float stripes = 2.0;
uniform float wave = 0.15;
uniform float folds = 0.0;  // senkrechte Falten (Banner)
uniform float translucent = 0.55;  // Licht scheint durch (Segel), Banner an der Mauer 0

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += NORMAL * sin(UV.x * folds * 6.2832) * 0.035 * step(0.5, folds);
	VERTEX += NORMAL * sin(TIME * 1.3 + w.x * 0.4 + w.z * 0.3 + UV.y * 2.0) * wave * UV.y;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float s = step(0.5, fract(UV.x * stripes));
	vec3 c = mix(color_a, color_b, s) * (0.86 + fbm(v_world * 2.0) * 0.24);
	// Webstruktur und Saum
	float weave = sin(UV.x * 900.0) * sin(UV.y * 900.0);
	c *= 0.94 + weave * 0.04;
	c *= 1.0 - smoothstep(0.92, 1.0, UV.y) * 0.35;
	c = mix(c, c * 0.7, smoothstep(0.6, 0.8, fbm(v_world * 0.9 + 2.0)) * 0.4);
	// Falten: Normale kippen, Täler dunkler; Saum mit Bronzefaden
	float fp = UV.x * folds * 6.2832;
	if (folds > 0.5) {
		NORMAL = normalize(NORMAL + TANGENT * cos(fp) * 0.55);
		c *= 0.8 + 0.2 * (sin(fp) * 0.5 + 0.5);
		float hem = step(UV.x, 0.04) + step(0.96, UV.x) + step(0.95, UV.y);
		c = mix(c, vec3(0.6, 0.45, 0.2), clamp(hem, 0.0, 1.0) * 0.8);
	}
	ALBEDO = c;
	ROUGHNESS = 0.92;
	BACKLIGHT = c * translucent;
}
