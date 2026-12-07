// Gemeinsames Rauschen für alle Materialien. Gebacken in assets/textures/noise.png (tools/bake_noise.gd), global als se_noise:
// eine Texturabfrage statt Dutzender Rechenschritte je Pixel (wichtig für schwache Grafikchips).
// R = fbm, G = einfaches Rauschen, B = grobes fbm, A = Zufall. 512 px = 64 Einheiten, nahtlos.
// v_world setzt jeder Shader im vertex().

// 1 = volle Details (Grafikstufe hoch), 0 = sparsam (SeQuality)
global uniform float se_detail;
global uniform sampler2D se_noise : filter_linear_mipmap, repeat_enable;

varying vec3 v_world;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

// 3D-Punkt auf die Textur legen (y schert schräg, damit Wände und Böden beide Muster bekommen)
vec2 _nuv(vec3 p) {
	return (p.xz + p.y * vec2(0.71, -0.43)) / 64.0;
}

float vnoise(vec3 p) {
	return texture(se_noise, _nuv(p)).g;
}

float fbm(vec3 p) {
	return texture(se_noise, _nuv(p)).r;
}
