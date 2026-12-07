shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, world_vertex_coords, cull_disabled;
// Publikum als Karten: je Zuschauer ein Viereck, das sich um die Hochachse zur Kamera dreht. Bild und Normale kommen
// aus dem gebackenen Bogen (tools/bake_crowd.gd, Zeilen = Varianten, Spalten = Haltungen), so wirkt jede Karte im
// Licht wie eine Figur. INSTANCE_CUSTOM = Tunika-Farbe (rgb) + Phase (a), Instanz-Farbe = Hautton.
// Stimmung: hüpfen (amp, speed), Anteil der Jubelnden und Wechsel der Haltung (cheer).

uniform sampler2D mask_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_tex : filter_linear_mipmap, repeat_disable;
uniform vec3 cell = vec3(0.66, 1.32, -0.06);  // Breite, Höhe, Unterkante (SePeople.CELL)
uniform float amp = 0.03;
uniform float speed = 4.0;
uniform float cheer = 0.0;

const float GRID = 4.0;

varying vec3 v_cloth;
varying vec3 v_mantle;
varying float v_phase;
varying vec2 v_cell;
varying vec3 v_r;
varying vec3 v_f;

void vertex() {
	float ph = INSTANCE_CUSTOM.a;
	vec3 o = MODEL_MATRIX[3].xyz;
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	vec3 f = INV_VIEW_MATRIX[3].xyz - o;
	f.y = 0.0;
	f = normalize(f + vec3(0.0001, 0.0, 0.0));
	vec3 r = vec3(f.z, 0.0, -f.x);
	float bob = abs(sin(TIME * speed + ph * 6.28)) * amp;
	vec2 q = vec2((UV.x - 0.5) * cell.x * sx, ((1.0 - UV.y) * cell.y + cell.z) * sy);
	VERTEX = o + r * q.x + vec3(0.0, q.y + bob, 0.0);
	NORMAL = f;
	TANGENT = r;
	BINORMAL = vec3(0.0, 1.0, 0.0);
	v_r = r;
	v_f = f;

	// Haltung: ein Teil jubelt (je nach Stimmung), wechselt zwischen Faust, Arme hoch und Klatschen
	float pose = 0.0;
	float k = fract(ph * 7.13);
	if (k < cheer) {
		float t = TIME * (0.9 + fract(ph * 3.1) * 0.8) + ph * 17.0;
		pose = 1.0 + mod(floor(t), 3.0);
	} else if (k > 0.93) {
		pose = 3.0 * step(0.5, fract(TIME * 0.4 + ph * 5.0));
	}
	float variant = floor(fract(ph * 11.3) * GRID);
	v_cell = vec2(pose, variant);
	v_cloth = INSTANCE_CUSTOM.rgb;
	// Mantel/Hut: gedeckte Farbe je Person
	float m = fract(ph * 23.7);
	v_mantle = m < 0.25 ? vec3(0.78, 0.72, 0.6) : m < 0.5 ? vec3(0.42, 0.16, 0.12) : m < 0.75 ? vec3(0.55, 0.45, 0.3) : vec3(0.3, 0.27, 0.24);
	v_phase = ph;
}

void fragment() {
	vec2 uv = (v_cell + UV) / GRID;
	vec4 m = texture(mask_tex, uv);
	ALPHA = m.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	float kind = m.g;
	vec3 hc = mix(vec3(0.06, 0.04, 0.03), vec3(0.25, 0.16, 0.09), fract(v_phase * 13.7));
	hc = mix(hc, vec3(0.55, 0.52, 0.48), step(0.88, fract(v_phase * 5.3)));
	vec3 c = kind < 0.17 ? v_cloth : kind < 0.5 ? v_mantle : kind < 0.83 ? hc : COLOR.rgb;
	c *= m.r * 0.78;
	// die Reihe davor wirft Schatten, unten dicht gedrängt
	float h = 1.0 - UV.y;
	c *= mix(0.3, 1.0, smoothstep(0.05, 0.45, h));
	ALBEDO = c;
	ROUGHNESS = mix(0.9, 0.55, step(0.83, kind));
	vec3 n = texture(normal_tex, uv).xyz * 2.0 - 1.0;
	vec3 wn = normalize(v_r * n.x + vec3(0.0, n.y, 0.0) + v_f * n.z);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
