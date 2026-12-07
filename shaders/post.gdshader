shader_type canvas_item;
// Über allem: leichte Filmkurve, Vignette, feines Korn; bei wenig Leben rötet sich der Rand.

uniform sampler2D screen : hint_screen_texture, filter_nearest;  // ohne Mipmaps: sonst baut Godot jedes Bild eine Mip-Kette
uniform float hurt : hint_range(0.0, 1.0) = 0.0;
uniform float vignette = 0.45;
uniform float grain = 0.018;

float rand(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	// leichte S-Kurve: Tiefe in den Schatten
	c = clamp(c, 0.0, 1.0);
	c = mix(c, c * c * (3.0 - 2.0 * c), 0.25);
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, 0.96);
	float d = distance(SCREEN_UV, vec2(0.5));
	float v = smoothstep(0.4, 0.9, d);
	c *= 1.0 - v * vignette;
	c = mix(c, vec3(0.55, 0.05, 0.03), v * smoothstep(0.5, 1.0, hurt) * 0.6);
	c += (rand(SCREEN_UV * 731.0 + TIME) - 0.5) * grain;
	COLOR = vec4(c, 1.0);
}
