shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Figuren, Waffen, Requisiten. Farbe über albedo, Metall über metal; Kontur kommt als zweiter Durchgang (outline.gdshader).

#include "res://shaders/toon.gdshaderinc"

uniform vec3 albedo : source_color = vec3(0.7, 0.5, 0.3);
uniform vec3 rim_color : source_color = vec3(1.0, 0.78, 0.5);
uniform float rim = 0.35;
uniform float wear : hint_range(0.0, 1.0) = 0.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform bool vcol = false;  // MultiMesh-Farbe (Publikum)
uniform bool use_tex = false;  // Textur der Figur (Mixamo-Modelle), albedo färbt sie ein
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float tex_sat = 0.75;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float grime = smoothstep(0.45, 0.75, fbm(v_world * 9.0)) * wear;
	vec3 base = vcol ? albedo * COLOR.rgb : albedo;
	if (use_tex) {
		// Textur flacher machen (gemalter Look): Werte zu Stufen ziehen, Farbe behalten
		vec3 t = texture(albedo_tex, UV).rgb;
		float tl = dot(t, vec3(0.299, 0.587, 0.114));
		float q = floor(tl * 5.0 + 0.5) / 5.0;
		base = albedo * mix(t, t * (q / max(tl, 0.01)), 0.45);
		// KI-Texturen sind oft zu satt: etwas entsättigen, damit Haut nicht orange wird
		base = mix(vec3(dot(base, vec3(0.299, 0.587, 0.114))), base, tex_sat);
	}
	vec3 c = mix(base, base * vec3(0.35, 0.28, 0.22), grime);
	// feine Pinselstriche quer, damit Flächen nicht wie Plastik wirken
	c *= 0.92 + 0.08 * vnoise(vec3(v_world.x * 40.0, v_world.y * 6.0, v_world.z * 40.0));
	ALBEDO = c;
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = rim_color * smoothstep(0.45, 0.55, fr) * rim * (0.6 + metal * 0.6) + vec3(1.0, 0.9, 0.7) * flash * 1.5;
}

void light() {
	vec3 d = vec3(0.0);
	vec3 s = vec3(0.0);
	toon_light(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION, ALBEDO, LIGHT_IS_DIRECTIONAL, d, s);
	DIFFUSE_LIGHT += d;
	SPECULAR_LIGHT += s;
}
