shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Flammen als Billboard-Zungen (Partikel), gemalt mit hartem Kern.

uniform vec3 core : source_color = vec3(1.0, 0.86, 0.45);
uniform vec3 edge : source_color = vec3(0.95, 0.35, 0.08);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, length(MODEL_MATRIX[2].xyz), 0), vec4(0, 0, 0, 1));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float tongue = 1.0 - length(vec2(p.x * (1.4 + p.y * 0.8), p.y * 0.9 + 0.1));
	float a = smoothstep(0.0, 0.25, tongue) * COLOR.a;
	ALBEDO = mix(edge, core, smoothstep(0.3, 0.7, tongue)) * a * 1.6;
}
