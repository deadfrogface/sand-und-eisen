// Gemeinsame Tusche-und-Bronze-Beleuchtung (Stil: gemalte 3D-Figuren mit Tuschekontur, wie ein Holzschnitt in Farbe).
// Drei weiche Lichtstufen, Pinselrauschen in den Übergängen, harte Glanzkante für Metall, warmes Randlicht.

uniform float metal : hint_range(0.0, 1.0) = 0.0;
uniform float brush_scale = 7.0;
uniform vec3 shadow_tint : source_color = vec3(0.42, 0.26, 0.24);

varying vec3 v_world;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	return vnoise(p) * 0.55 + vnoise(p * 2.1) * 0.3 + vnoise(p * 4.3) * 0.15;
}

// directional = false (Fackeln): auch die Schattenstufe fällt mit der Entfernung ab, sonst hellt jedes Licht
// ganze Bildkacheln auf (Forward+ rechnet Lichter je Kachel).
void toon_light(vec3 normal, vec3 light, vec3 view, vec3 light_color, float attenuation, vec3 albedo,
		bool directional, inout vec3 diffuse, inout vec3 specular) {
	float ndl = dot(normal, light);
	float n = fbm(v_world * brush_scale) - 0.5;
	float l = ndl * 0.5 + 0.5 + n * 0.22;
	l *= mix(0.35, 1.0, attenuation);
	float band = smoothstep(0.40, 0.46, l) * 0.4 + smoothstep(0.66, 0.71, l) * 0.25 + 0.35;
	vec3 shade = mix(shadow_tint, vec3(1.0), band);
	diffuse += light_color * shade * band / PI * (directional ? 1.0 : attenuation);
	vec3 h = normalize(light + view);
	float sp = pow(max(dot(normal, h), 0.0), mix(16.0, 60.0, metal));
	specular += light_color / PI * smoothstep(0.55, 0.6, sp + n * 0.1) * mix(0.06, 0.9, metal) * attenuation;
}
