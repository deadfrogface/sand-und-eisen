// Publikum (MultiMesh): INSTANCE_CUSTOM = Tunika-Farbe (rgb) + Phase (a), Instanz-Farbe = Hautton.
// UV.x = 1 markiert Haut, UV.y = 1 markiert Arme (heben sich beim Jubeln).

uniform float amp = 0.03;
uniform float speed = 4.0;
uniform float cheer = 0.0;

vec3 crowd_pose(vec3 v, vec2 uv, float phase, float time) {
	if (uv.y > 0.5) {
		float side = sign(v.x);
		vec3 pivot = vec3(side * 0.17, 0.55, 0.0);
		float up = cheer * step(0.35, fract(phase * 7.13)) * (0.75 + 0.25 * sin(time * 5.0 + phase * 6.28));
		float a = -up * 2.7;
		vec3 q = v - pivot;
		q = vec3(q.x + side * up * 0.06, q.y * cos(a) - q.z * sin(a), q.y * sin(a) + q.z * cos(a));
		v = pivot + q;
	}
	v.y += abs(sin(time * speed + phase * 6.28)) * amp;
	return v;
}
