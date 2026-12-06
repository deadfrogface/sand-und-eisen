shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Arena-Sand mit echten Materialkarten (Poly Haven „dense_sand“, CC0), zweimal in verschiedenem Maßstab und Winkel
// gemischt (keine sichtbare Wiederholung). Darüber Rechenrippen innen, Trittdellen zum Rand, dunkler Rand, Glitzerkörner.

#include "res://shaders/noise.gdshaderinc"

uniform sampler2D tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_arm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 albedo : source_color = vec3(1.0);
uniform float radius = 13.6;
uniform float relief = 0.6;
uniform float tiling = 0.42;

float sand_h(vec2 p) {
	float r = length(p);
	float n = fbm(vec3(p * 0.35, 0.0));
	float ripple = sin(r * 9.0 + n * 6.0);
	float inner = 1.0 - smoothstep(radius * 0.7, radius, r);
	float dents = fbm(vec3(p * 1.7, 9.0));
	return ripple * 0.012 * inner + (dents - 0.5) * 0.05 * (1.0 - inner * 0.6);
}

vec3 unpack_n(vec4 t) {
	vec2 xy = t.xy * 2.0 - 1.0;
	return vec3(xy, sqrt(max(1.0 - dot(xy, xy), 0.0)));
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_world.xz;
	float r = length(p);
	vec2 ua = p * tiling;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	vec2 ub = rot * p * tiling * 0.37 + 0.31;
	float mixk = smoothstep(0.35, 0.65, fbm(vec3(p * 0.15, 4.0)));
	vec3 c = mix(texture(tex_albedo, ua).rgb, texture(tex_albedo, ub).rgb, mixk);
	vec3 arm = mix(texture(tex_arm, ua).rgb, texture(tex_arm, ub).rgb, mixk);
	vec3 tn = normalize(mix(unpack_n(texture(tex_normal, ua)), unpack_n(texture(tex_normal, ub)), mixk));

	float n = fbm(vec3(p * 0.35, 0.0));
	c *= albedo * (0.88 + n * 0.22);
	// feuchte/dunkle Flecken, zum Rand hin zertrampelt und dunkler
	c = mix(c, c * vec3(0.8, 0.72, 0.64), smoothstep(0.6, 0.75, fbm(vec3(p * 0.8, 5.0))) * 0.5);
	c = mix(c, c * 0.7, smoothstep(radius - 3.0, radius, r) * 0.6);
	c = mix(c, c * 0.86, smoothstep(0.06, 0.0, abs(r - radius * 0.38)) * 0.8);
	ALBEDO = c;
	ROUGHNESS = clamp(arm.g * 1.05, 0.6, 1.0);
	AO = arm.r;
	AO_LIGHT_AFFECT = 0.4;

	// Normale: Textur (Tangentenraum = xz) plus Rechenrippen aus der Höhe
	float e = 0.03;
	float h0 = sand_h(p);
	vec2 grad = vec2(h0 - sand_h(p + vec2(e, 0.0)), h0 - sand_h(p + vec2(0.0, e))) * relief / e;
	vec3 nw = normalize(vec3(tn.x + grad.x, tn.z, -tn.y + grad.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	float g = hash3(vec3(floor(p * 60.0), floor(dot(VIEW, vec3(3.0)))));
	EMISSION = vec3(1.0, 0.85, 0.6) * step(0.997, g) * 0.3;
}
