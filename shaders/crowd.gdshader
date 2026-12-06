shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Zuschauer: hüpfen und reißen die Arme hoch je nach Stimmung. UV.x: 0 Stoff, 0.5 Haar, 1 Haut.
// Unten dunkler (dicht gedrängt, die Reihe davor wirft Schatten), Haarfarbe je Person aus der Phase.

#include "res://shaders/noise.gdshaderinc"
#include "res://shaders/crowd.gdshaderinc"

varying vec3 v_cloth;
varying float v_kind;
varying float v_h;
varying float v_phase;

void vertex() {
	v_h = VERTEX.y;
	VERTEX = crowd_pose(VERTEX, UV, INSTANCE_CUSTOM.a, TIME);
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_cloth = INSTANCE_CUSTOM.rgb;
	v_kind = UV.x;
	v_phase = INSTANCE_CUSTOM.a;
}

void fragment() {
	float skin = step(0.75, v_kind);
	float hair = step(0.25, v_kind) * (1.0 - skin);
	vec3 hc = mix(vec3(0.06, 0.04, 0.03), vec3(0.25, 0.16, 0.09), fract(v_phase * 13.7));
	hc = mix(hc, vec3(0.55, 0.52, 0.48), step(0.88, fract(v_phase * 5.3)));
	vec3 c = mix(v_cloth, COLOR.rgb, skin);
	c = mix(c, hc, hair);
	c *= 0.85 + 0.15 * vnoise(v_world * 14.0);
	// Falten der Tunika und Schatten der Reihe davor
	c *= mix(0.4, 1.0, smoothstep(0.0, 0.5, v_h));
	ALBEDO = c;
	ROUGHNESS = mix(0.92, 0.5, skin);
	SSS_STRENGTH = skin * 0.3;
}
