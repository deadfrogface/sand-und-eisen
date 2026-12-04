shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Gemauerter Stein in Weltkoordinaten (Quader mit Tuschefugen, jeder Stein leicht anders), optional bemaltes Band (Fries mit Mäander).

#include "res://shaders/toon.gdshaderinc"

uniform vec3 albedo : source_color = vec3(0.72, 0.64, 0.52);
uniform vec2 brick = vec2(0.9, 0.42);
uniform float band_lo = -100.0;
uniform float band_hi = -100.0;
uniform vec3 band_color : source_color = vec3(0.6, 0.17, 0.13);
uniform bool plain = false;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec2 uv;
	if (abs(wn.y) > 0.7) {
		uv = v_world.xz;
	} else {
		vec2 t = normalize(vec2(-wn.z, wn.x));
		uv = vec2(dot(v_world.xz, t), v_world.y);
	}
	vec2 b = uv / brick;
	b.x += step(1.0, mod(floor(b.y), 2.0)) * 0.5;
	vec2 id = floor(b);
	vec2 f = fract(b);
	float edge = min(min(f.x, 1.0 - f.x) * brick.x, min(f.y, 1.0 - f.y) * brick.y);
	float n = fbm(v_world * 3.0);
	float mortar = 1.0 - smoothstep(0.012, 0.03 + n * 0.02, edge);
	float var_ = hash3(vec3(id, 3.0));
	vec3 c = albedo * (0.82 + var_ * 0.25) * (0.88 + n * 0.24);
	c = mix(c, c * 0.72, smoothstep(0.035, 0.07, edge) * 0.0 + (1.0 - smoothstep(0.03, 0.09, edge)) * 0.35);
	if (plain) {
		mortar = 0.0;
		c = albedo * (0.85 + n * 0.3);
	}
	if (v_world.y > band_lo && v_world.y < band_hi) {
		float h = (v_world.y - band_lo) / (band_hi - band_lo);
		// Mäander (griechischer Schlüssel) als 8×6-Bitmuster je Einheit
		float hh = (h - 0.14) / 0.72;
		float x = uv.x / (band_hi - band_lo) * 0.75;
		int cx = int(floor(fract(x) * 8.0));
		int cy = int(floor(clamp(hh, 0.0, 0.999) * 6.0));
		int rows[6] = int[](225, 47, 41, 45, 33, 63);
		float m = (hh >= 0.0 && hh < 1.0) ? float((rows[cy] >> cx) & 1) : 0.0;
		c = mix(band_color * (0.9 + n * 0.2), vec3(0.93, 0.85, 0.66), clamp(m, 0.0, 1.0));
		mortar = step(abs(h - 0.04), 0.03) + step(abs(h - 0.96), 0.03);
	}
	ALBEDO = mix(c, vec3(0.09, 0.05, 0.04), clamp(mortar, 0.0, 1.0) * 0.85);
}

void light() {
	vec3 d = vec3(0.0);
	vec3 s = vec3(0.0);
	toon_light(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION, ALBEDO, LIGHT_IS_DIRECTIONAL, d, s);
	DIFFUSE_LIGHT += d;
}
