shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled;
// Tuschekontur fürs Publikum (gleiche Bewegung wie crowd.gdshader).

#include "res://shaders/crowd.gdshaderinc"

uniform vec3 ink : source_color = vec3(0.09, 0.05, 0.04);
uniform float width = 1.3;

void vertex() {
	vec3 v = crowd_pose(VERTEX, UV, INSTANCE_CUSTOM.a, TIME);
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(v, 1.0);
	vec2 off = (PROJECTION_MATRIX * vec4(mat3(MODELVIEW_MATRIX) * NORMAL, 0.0)).xy;
	if (length(off) > 0.0001) {
		off = normalize(off);
	}
	clip.xy += off * width * clip.w * 2.0 / VIEWPORT_SIZE;
	POSITION = clip;
}

void fragment() {
	ALBEDO = ink;
}
