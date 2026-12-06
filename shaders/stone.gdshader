shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Mauerwerk mit echten Materialkarten (Poly Haven, CC0): Farbe, Normale, AO/Rauheit/Metall (arm), dreiseitig in
// Weltkoordinaten projiziert, damit Ringe und Bögen keine UVs brauchen. Große Flecken brechen die Wiederholung;
// unten Schmutz vom Sand. Optional bemaltes Band (Fries mit Mäander) auf dem Stein.

#include "res://shaders/noise.gdshaderinc"

uniform sampler2D tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_arm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 albedo : source_color = vec3(1.0);
uniform float tiling = 0.5;  // Wiederholungen je Meter
uniform float normal_strength = 1.2;
uniform float grime_height = 0.8;
uniform float band_lo = -100.0;
uniform float band_hi = -100.0;
uniform vec3 band_color : source_color = vec3(0.55, 0.14, 0.1);

varying vec3 v_wn;

vec3 unpack_n(vec4 t) {
	vec2 xy = t.xy * 2.0 - 1.0;
	return vec3(xy, sqrt(max(1.0 - dot(xy, xy), 0.0)));
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 wn = normalize(v_wn);
	vec3 w = pow(abs(wn), vec3(6.0));
	w /= (w.x + w.y + w.z);
	vec2 ux = vec2(v_world.z * sign(wn.x), -v_world.y) * tiling;
	vec2 uy = v_world.xz * tiling;
	vec2 uz = vec2(-v_world.x * sign(wn.z), -v_world.y) * tiling;
	vec3 c = texture(tex_albedo, ux).rgb * w.x + texture(tex_albedo, uy).rgb * w.y + texture(tex_albedo, uz).rgb * w.z;
	vec3 arm = texture(tex_arm, ux).rgb * w.x + texture(tex_arm, uy).rgb * w.y + texture(tex_arm, uz).rgb * w.z;
	// Normalen je Ebene in Weltkoordinaten (Whiteout-Mischung)
	vec3 nx = unpack_n(texture(tex_normal, ux));
	vec3 ny = unpack_n(texture(tex_normal, uy));
	vec3 nz = unpack_n(texture(tex_normal, uz));
	nx.xy *= normal_strength;
	ny.xy *= normal_strength;
	nz.xy *= normal_strength;
	vec3 tx = vec3(abs(nx.z) * wn.x, -nx.y + wn.y, nx.x * sign(wn.x) + wn.z);
	vec3 ty = vec3(ny.x + wn.x, abs(ny.z) * wn.y, ny.y + wn.z);
	vec3 tz = vec3(-nz.x * sign(wn.z) + wn.x, -nz.y + wn.y, abs(nz.z) * wn.z);
	vec3 nw = normalize(tx * w.x + ty * w.y + tz * w.z);

	// Wiederholung brechen: große, weiche Farb- und Helligkeitsflecken
	float big = fbm(v_world * 0.18);
	float mid = fbm(v_world * 0.9 + 7.0);
	c *= albedo * (0.82 + big * 0.3);
	c = mix(c, c * vec3(0.86, 0.8, 0.72), smoothstep(0.55, 0.75, mid) * 0.5);
	// Schmutz und Sand unten an der Mauer
	float g = 1.0 - smoothstep(0.0, grime_height, v_world.y + (mid - 0.5) * 0.4);
	c = mix(c, c * vec3(0.62, 0.52, 0.42), g * 0.7);
	float rough = mix(arm.g, 1.0, g * 0.5);

	if (v_world.y > band_lo && v_world.y < band_hi) {
		float h = (v_world.y - band_lo) / (band_hi - band_lo);
		float ang = atan(v_world.z, v_world.x) * length(v_world.xz);
		float hh = (h - 0.14) / 0.72;
		float x = ang / (band_hi - band_lo) * 0.75;
		int cx = int(floor(fract(x) * 8.0));
		int cy = int(floor(clamp(hh, 0.0, 0.999) * 6.0));
		int rows[6] = int[](225, 47, 41, 45, 33, 63);
		float m = (hh >= 0.0 && hh < 1.0) ? float((rows[cy] >> cx) & 1) : 0.0;
		// Farbe auf dem Stein, an Kanten und in Flecken abgeblättert
		float lum = dot(c, vec3(0.3, 0.59, 0.11));
		vec3 paint = mix(band_color, vec3(0.86, 0.76, 0.56), m) * (0.55 + lum * 0.9);
		float peel = smoothstep(0.35, 0.6, fbm(v_world * 4.0 + 3.0) + (1.0 - arm.r) * 0.6);
		c = mix(paint, c, peel * 0.55);
		float edge = step(abs(h - 0.04), 0.03) + step(abs(h - 0.96), 0.03);
		c = mix(c, c * 0.45, clamp(edge, 0.0, 1.0));
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = 0.0;
	AO = arm.r;
	AO_LIGHT_AFFECT = 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
}
