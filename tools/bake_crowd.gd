extends SceneTree
## Backt die Zuschauer (SePeople) in zwei Bildbögen für das Publikum:
## assets/crowd/people_mask.png   R = Stoff-/Haarstruktur (hell/dunkel), G = Teil (0 Tunika, 0.33 Mantel, 0.66 Haar, 1 Haut), A = Deckung
## assets/crowd/people_normal.png RGB = Normale (Blick von vorn: x rechts, y oben, z zur Kamera)
## Zeilen = Varianten, Spalten = Haltungen. Braucht Grafik (nicht headless):
## godot --path . -s res://tools/bake_crowd.gd

const W := 256
const H := 512

const MASK := """
shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec3 v_p;
void vertex() { v_p = VERTEX; }
void fragment() {
	float k = UV.x;
	float s = 1.0;
	if (k < 0.5) {
		// Falten: senkrecht am Körper, entlang der Ärmel
		s = 0.86 + 0.14 * sin(v_p.x * 70.0 + sin(v_p.y * 11.0) * 2.5);
		s *= 0.9 + 0.1 * sin(v_p.y * 140.0 + v_p.x * 30.0);
	} else if (k < 0.83) {
		s = 0.78 + 0.22 * sin(v_p.x * 260.0 + v_p.y * 40.0);
	}
	ALBEDO = vec3(s, k, 1.0);
}
"""

const NORMAL_SH := """
shader_type spatial;
render_mode unshaded, cull_disabled;
void fragment() {
	// Schläuche aus SeMesh sind teils andersherum gewickelt: Normale immer zur Kamera hin drehen
	ALBEDO = normalize(FRONT_FACING ? NORMAL : -NORMAL) * 0.5 + 0.5;
}
"""


func _init() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(W, H)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.use_hdr_2d = true
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = SePeople.CELL.y
	cam.position = Vector3(0, SePeople.CELL.z + SePeople.CELL.y * 0.5, 3.0)
	vp.add_child(cam)
	var mi := MeshInstance3D.new()
	mi.rotation.y = PI  # Figur schaut nach −Z, Kamera blickt von +Z
	vp.add_child(mi)
	var mats: Array[ShaderMaterial] = []
	for code: String in [MASK, NORMAL_SH]:
		var sh := Shader.new()
		sh.code = code
		var m := ShaderMaterial.new()
		m.shader = sh
		mats.append(m)
	var outs: Array[Image] = []
	for k in 2:
		outs.append(Image.create(W * SePeople.POSES, H * SePeople.VARIANTS, false, Image.FORMAT_RGBA8))
	for v in SePeople.VARIANTS:
		for p in SePeople.POSES:
			mi.mesh = SePeople.figure(v, p)
			for k in 2:
				mi.material_override = mats[k]
				for f in 3:
					await process_frame
				await RenderingServer.frame_post_draw
				var img := vp.get_texture().get_image()
				img.convert(Image.FORMAT_RGBA8)
				outs[k].blit_rect(img, Rect2i(0, 0, W, H), Vector2i(p * W, v * H))
	DirAccess.make_dir_recursive_absolute("res://assets/crowd")
	outs[0].save_png("res://assets/crowd/people_mask.png")
	outs[1].save_png("res://assets/crowd/people_normal.png")
	var probe := outs[1].get_pixel(W / 2, int(H * 0.55))
	print("CROWD: ok ", outs[0].get_size(), " Normale Brustmitte ", probe)
	quit()
