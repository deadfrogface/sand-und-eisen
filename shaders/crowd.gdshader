shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Zuschauer im Tusche-Stil, hüpfen und reißen die Arme hoch je nach Stimmung.

#include "res://shaders/toon.gdshaderinc"
#include "res://shaders/crowd.gdshaderinc"

varying vec3 v_cloth;
varying float v_skin;

void vertex() {
	VERTEX = crowd_pose(VERTEX, UV, INSTANCE_CUSTOM.a, TIME);
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_cloth = INSTANCE_CUSTOM.rgb;
	v_skin = UV.x;
}

void fragment() {
	vec3 c = mix(v_cloth, COLOR.rgb, step(0.5, v_skin));
	ALBEDO = c * (0.9 + 0.1 * vnoise(v_world * 12.0));
}

void light() {
	vec3 d = vec3(0.0);
	vec3 s = vec3(0.0);
	toon_light(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION, ALBEDO, LIGHT_IS_DIRECTIONAL, d, s);
	DIFFUSE_LIGHT += d;
}
