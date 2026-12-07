shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled;
// Tuschekontur: Rückseiten in Bildschirm-Pixeln nach außen geschoben (gleich dick, egal wie weit weg), leicht zittrig wie Pinsel.

uniform vec3 ink : source_color = vec3(0.09, 0.05, 0.04);
uniform float width = 2.2;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 n = mat3(MODELVIEW_MATRIX) * NORMAL;
	vec2 off = (PROJECTION_MATRIX * vec4(n, 0.0)).xy;
	if (length(off) > 0.0001) {
		off = normalize(off);
	}
	float jitter = 0.75 + 0.5 * fract(sin(dot(VERTEX.xy + VERTEX.z, vec2(12.9898, 78.233))) * 43758.5453);
	clip.xy += off * width * jitter * clip.w * 2.0 / VIEWPORT_SIZE;
	POSITION = clip;
}

void fragment() {
	ALBEDO = ink;
}
