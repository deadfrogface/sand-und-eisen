shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Figuren, Waffen, Rüstung, Requisiten (PBR). Farbe über albedo, Metall über metal. Metall bekommt gehämmerte Dellen,
// Kratzer und Patina, Stoff/Leder/Holz feine Faser. wear = Abnutzung/Blut, flash = Aufblitzen bei Treffern.
// use_tex: Textur der Figur (Tripo/Mixamo), optional mit Normalen- und Rauheitskarte.

#include "res://shaders/noise.gdshaderinc"

uniform vec3 albedo : source_color = vec3(0.7, 0.5, 0.3);
uniform float metal : hint_range(0.0, 1.0) = 0.0;
uniform float rough = -1.0;  // < 0: aus metal ableiten
uniform float rim = 0.0;  // Restglühen (Kohle), sonst 0
uniform vec3 rim_color : source_color = vec3(1.0, 0.55, 0.2);
uniform float wear : hint_range(0.0, 1.0) = 0.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform bool vcol = false;
uniform bool use_tex = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_nrm = false;
uniform sampler2D normal_tex : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_metal = false;  // Metall aus dem Blau-Kanal der Rauheitskarte (glTF)
uniform bool use_rough = false;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tex_sat = 0.9;
uniform vec3 cloth_tint : source_color = vec3(0.0);

varying vec3 v_local;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_local = VERTEX;
}

void fragment() {
	vec3 base = vcol ? albedo * COLOR.rgb : albedo;
	if (use_tex) {
		vec3 t = texture(albedo_tex, UV).rgb;
		base = albedo * mix(vec3(dot(t, vec3(0.299, 0.587, 0.114))), t, tex_sat);
		// In der Tripo-Karte ist der Stoff karminrot. Sättigung und Helligkeit
		// trennen ihn von Haut und Lederriemen. Helligkeit und Falten übernehmen.
		if (cloth_tint.r > 0.0) {
			float red = t.r / max(0.003, t.g);
			float mask = smoothstep(8.0, 15.0, red) * smoothstep(0.06, 0.15, t.r);
			base = mix(base, cloth_tint * t.r * 2.4, mask);
		}
	}
	// Muster am Objekt (bewegt sich mit), nicht in der Welt
	vec3 q = v_local * 14.0;
	float n1 = fbm(q);
	float n2 = fbm(q * 3.1 + 5.0);
	float r = rough >= 0.0 ? rough : mix(0.72, 0.42, metal);
	vec3 c = base;
	if (metal > 0.3) {
		// Patina in Vertiefungen, blanke Kanten, Kratzer
		float pat = smoothstep(0.55, 0.8, n1) * 0.55;
		c = mix(c, c * vec3(0.55, 0.62, 0.5), pat);
		float scratch = smoothstep(0.92, 0.97, vnoise(vec3(v_local.x * 90.0, v_local.y * 6.0, v_local.z * 90.0)));
		r = clamp(r + (n2 - 0.5) * 0.25 + pat * 0.35 - scratch * 0.2, 0.12, 1.0);
		c = mix(c, c * 1.25, scratch * 0.5);
	} else {
		c *= 0.9 + 0.1 * vnoise(vec3(v_local.x * 60.0, v_local.y * 10.0, v_local.z * 60.0));
		r = clamp(r + (n2 - 0.5) * 0.15, 0.2, 1.0);
	}
	float mt = metal;
	if (use_rough) {
		vec4 rm = texture(rough_tex, UV);
		r = rm.g;
		if (use_metal) {
			mt = rm.b;
		}
	}
	float grime = smoothstep(0.45, 0.75, fbm(v_world * 9.0)) * wear;
	c = mix(c, c * vec3(0.32, 0.22, 0.18), grime);
	ALBEDO = c;
	METALLIC = mt * (1.0 - grime * 0.6);
	ROUGHNESS = mix(r, 0.85, grime * 0.5);
	SPECULAR = 0.5;
	if (use_nrm) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = 1.0;
	} else if (metal > 0.3) {
		// gehämmert: Dellen über die Normale
		float e = 0.02;
		float h0 = fbm(q * 0.6);
		vec3 g = vec3(fbm((q + vec3(e * 14.0, 0, 0)) * 0.6) - h0, fbm((q + vec3(0, e * 14.0, 0)) * 0.6) - h0, fbm((q + vec3(0, 0, e * 14.0)) * 0.6) - h0);
		NORMAL = normalize(NORMAL - (VIEW_MATRIX * MODEL_MATRIX * vec4(g * 2.5, 0.0)).xyz);
	}
	EMISSION = rim_color * rim * 2.0 + vec3(1.0, 0.9, 0.7) * flash * 1.5;
}
