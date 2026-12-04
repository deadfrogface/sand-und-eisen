shader_type canvas_item;
// Gemeinsamer Stil über allem: warme Abendfarbe, Vignette, feines Korn; bei wenig Leben rötet sich der Rand.

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float hurt : hint_range(0.0, 1.0) = 0.0;
uniform float vignette = 0.45;
uniform float grain = 0.035;

float rand(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	c = mix(c, c * vec3(1.06, 0.98, 0.86), 0.6);
	float d = distance(SCREEN_UV, vec2(0.5));
	float v = smoothstep(0.35, 0.85, d);
	c *= 1.0 - v * vignette;
	c = mix(c, vec3(0.55, 0.05, 0.03), v * smoothstep(0.5, 1.0, hurt) * 0.6);
	c += (rand(SCREEN_UV * 731.0 + TIME) - 0.5) * grain;
	COLOR = vec4(c, 1.0);
}
