extends SeTestCase
## Mesh-Baukasten: Flächen zeigen in die richtige Richtung (sonst stimmen Licht und Tuschekontur nicht).


func _avg_normal_dot(mesh: ArrayMesh, outward: Callable) -> float:
	var arr := mesh.surface_get_arrays(0)
	var v := arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var order := PackedInt32Array(range(v.size()))
	if arr[Mesh.ARRAY_INDEX] != null:
		order = arr[Mesh.ARRAY_INDEX]
	var sum := 0.0
	var n := 0
	for t in order.size() / 3:
		var a := v[order[t * 3]]
		var b := v[order[t * 3 + 1]]
		var c := v[order[t * 3 + 2]]
		# Godot: Vorderseite im Uhrzeigersinn -> Normale = (c - a) x (b - a)
		var nrm := (c - a).cross(b - a)
		if nrm.length() < 1e-6:
			continue
		sum += nrm.normalized().dot(outward.call((a + b + c) / 3.0))
		n += 1
	return sum / maxf(1.0, n)


func test_lathe_faces_outward_both_directions() -> void:
	var out := func(p: Vector3) -> Vector3: return Vector3(p.x, 0, p.z).normalized()
	var up := SeMesh.lathe(SeMesh.p([Vector2(0.3, 0.0), Vector2(0.3, 1.0)]), 16, 1.0, 1.0, 1.0, false)
	var down := SeMesh.lathe(SeMesh.p([Vector2(0.3, 1.0), Vector2(0.3, 0.0)]), 16, 1.0, 1.0, 1.0, false)
	check(_avg_normal_dot(up, out) > 0.9, "Profil aufwärts zeigt nach außen")
	check(_avg_normal_dot(down, out) > 0.9, "Profil abwärts zeigt nach außen")


func test_ring_faces_inward_for_walls() -> void:
	var inward := func(p: Vector3) -> Vector3: return -Vector3(p.x, 0, p.z).normalized()
	var wall := SeMesh.ring(SeMesh.p([Vector2(13.0, 0.0), Vector2(13.0, 3.0)]), 32)
	check(_avg_normal_dot(wall, inward) > 0.9, "Mauer zeigt zur Arena")
	var floor_ := SeMesh.ring(SeMesh.p([Vector2(13.0, 3.0), Vector2(14.0, 3.0)]), 32)
	check(_avg_normal_dot(floor_, func(_p: Vector3) -> Vector3: return Vector3.UP) > 0.9, "Stufe zeigt nach oben")


func test_merge_keeps_tags() -> void:
	var a := SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.0), Vector2(0.2, 0.5), Vector2(0.0, 1.0)]), 6)
	var m := SeMesh.merge([[a, Transform3D.IDENTITY, Vector2(0, 0)], [a, Transform3D(Basis.IDENTITY, Vector3(0, 2, 0)), Vector2(1, 0)]])
	var uv := m.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV] as PackedVector2Array
	check(uv.has(Vector2(0, 0)) and uv.has(Vector2(1, 0)), "beide Teile markiert")
