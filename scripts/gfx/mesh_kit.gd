class_name SeMesh
extends RefCounted
## Mesh-Baukasten im Code (keine Modell-Dateien): Drehkörper (Rümpfe, Helme, Säulen, Schilde), Schläuche entlang einer
## Kurve (Federbusch, Kämme, Gurte), Klingen. Normalen glatt, damit die Tuschekontur sauber umläuft.


## Drehkörper aus einem Profil (x = Radius, y = Höhe). sx/sz verformen den Querschnitt (z. B. breite Brust).
## bulge_z > 0 wölbt die Vorderseite (Brustmuskel, Gesicht) – Faktor auf negatives z.
static func lathe(profile: PackedVector2Array, seg: int = 20, sx: float = 1.0, sz: float = 1.0, front: float = 1.0, cap: bool = true) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := profile.size()
	for r in rows:
		for s in seg:
			var a := TAU * s / seg
			var x := sin(a) * profile[r].x * sx
			var z := cos(a) * profile[r].x * sz
			if z < 0.0:
				z *= front
			st.add_vertex(Vector3(x, profile[r].y, z))
	# Wicklung unabhängig davon, ob das Profil von oben nach unten oder umgekehrt läuft
	var up := profile[0].y < profile[rows - 1].y
	for r in rows - 1:
		for s in seg:
			var a := r * seg + s
			var b := r * seg + (s + 1) % seg
			var c := (r + 1) * seg + s
			var d := (r + 1) * seg + (s + 1) % seg
			if not up:
				var t := b
				b = c
				c = t
			st.add_index(a)
			st.add_index(c)
			st.add_index(b)
			st.add_index(b)
			st.add_index(c)
			st.add_index(d)
	if cap:
		for end: int in [0, rows - 1]:
			if profile[end].x < 0.001:
				continue
			st.add_vertex(Vector3(0, profile[end].y, 0))
	if cap:
		var k := rows * seg
		for end: int in [0, rows - 1]:
			if profile[end].x < 0.001:
				continue
			for s in seg:
				var a := end * seg + s
				var b := end * seg + (s + 1) % seg
				if (end == 0) == up:
					st.add_index(k)
					st.add_index(a)
					st.add_index(b)
				else:
					st.add_index(k)
					st.add_index(b)
					st.add_index(a)
			k += 1
	st.generate_normals()
	return st.commit()


## Schlauch entlang von Punkten mit Radien; flat < 1 macht ihn seitlich flach (Kamm, Federbusch, Klinge).
static func tube(points: Array[Vector3], radii: Array[float], seg: int = 10, flat: float = 1.0, up: Vector3 = Vector3.RIGHT) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := points.size()
	for i in n:
		var t := (points[mini(i + 1, n - 1)] - points[maxi(i - 1, 0)]).normalized()
		var side := up.cross(t).normalized()
		if side.length() < 0.01:
			side = Vector3.FORWARD.cross(t).normalized()
		var nrm := t.cross(side).normalized()
		for s in seg:
			var a := TAU * s / seg
			st.add_vertex(points[i] + (side * cos(a) * flat + nrm * sin(a)) * radii[i])
	for i in n - 1:
		for s in seg:
			var a := i * seg + s
			var b := i * seg + (s + 1) % seg
			var c := (i + 1) * seg + s
			var d := (i + 1) * seg + (s + 1) % seg
			st.add_index(a)
			st.add_index(b)
			st.add_index(c)
			st.add_index(b)
			st.add_index(d)
			st.add_index(c)
	st.generate_normals()
	return st.commit()


## Punkte auf einem Bogen (für Kämme und Federbüsche).
static func arc(center: Vector3, radius: float, from_deg: float, to_deg: float, steps: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in steps + 1:
		var a := deg_to_rad(lerpf(from_deg, to_deg, float(i) / steps))
		out.append(center + Vector3(0, sin(a), cos(a)) * radius)
	return out


static func p(pts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v: Vector2 in pts:
		out.append(v)
	return out


static func inst(mesh: Mesh, mat: Material, parent: Node3D, pos: Vector3 = Vector3.ZERO, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.rotation_degrees = rot_deg
	m.scale = scl
	parent.add_child(m)
	return m


## Ring aus einem Profil (x = Radius, y = Höhe) mit harten Kanten (Stufen, Mauern, Gesimse). Jede Fläche zeigt nach
## links vom Profil (Normale = (−dy, dx)): ein Profil, das nach außen/oben läuft, zeigt also zur Mitte und nach oben.
## a0/a1 schneiden einen Bogen heraus (Bogenmaß um +Y, 0 = +Z).
static func ring(profile: PackedVector2Array, seg: int = 96, a0: float = 0.0, a1: float = TAU) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in profile.size() - 1:
		var p0 := profile[r]
		var p1 := profile[r + 1]
		var d := (p1 - p0).normalized()
		var n2 := Vector2(-d.y, d.x)
		for s in seg:
			var aa := lerpf(a0, a1, float(s) / seg)
			var ab := lerpf(a0, a1, float(s + 1) / seg)
			var q: Array[Vector3] = [
				Vector3(sin(aa) * p0.x, p0.y, cos(aa) * p0.x), Vector3(sin(ab) * p0.x, p0.y, cos(ab) * p0.x),
				Vector3(sin(ab) * p1.x, p1.y, cos(ab) * p1.x), Vector3(sin(aa) * p1.x, p1.y, cos(aa) * p1.x)]
			var am := (aa + ab) * 0.5
			var nrm := Vector3(sin(am) * n2.x, n2.y, cos(am) * n2.x).normalized()
			var tri: Array[int] = [0, 1, 2, 0, 2, 3]
			if (q[1] - q[0]).cross(q[2] - q[0]).dot(nrm) > 0.0:
				tri = [0, 2, 1, 0, 3, 2]
			for i in tri:
				st.set_normal(nrm)
				st.set_uv(Vector2(float(s) / seg, float(r) / maxf(1.0, profile.size() - 1.0)))
				st.add_vertex(q[i])
	return st.commit()


## Stoffbahn als Gitter in der XY-Ebene, oben (y = 0) befestigt, hängt bis −h. UV.y = Abstand von der Kante (0..1),
## daran hängt das Wehen im Stoff-Shader. Normale +Z.
static func sheet(w: float, h: float, nx: int = 6, ny: int = 8, sag: float = 0.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in ny + 1:
		for i in nx + 1:
			var u := float(i) / nx
			var v := float(j) / ny
			st.set_uv(Vector2(u, v))
			st.set_normal(Vector3.BACK)
			st.add_vertex(Vector3((u - 0.5) * w, -v * h, sin(u * PI) * sag * v))
	for j in ny:
		for i in nx:
			var a := j * (nx + 1) + i
			st.add_index(a)
			st.add_index(a + nx + 1)
			st.add_index(a + 1)
			st.add_index(a + 1)
			st.add_index(a + nx + 1)
			st.add_index(a + nx + 2)
	st.generate_normals()
	return st.commit()


## Mehrere Meshes zu einem zusammenfügen (für MultiMesh). parts: [[mesh, transform, uv2]] – uv2 markiert Teile im Shader.
static func merge(parts: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part: Array in parts:
		var mesh := part[0] as ArrayMesh
		var xf := part[1] as Transform3D
		var tag := part[2] as Vector2
		var arr := mesh.surface_get_arrays(0)
		var verts := arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var norms := arr[Mesh.ARRAY_NORMAL] as PackedVector3Array
		var order := PackedInt32Array(range(verts.size()))
		if arr[Mesh.ARRAY_INDEX] != null:
			order = arr[Mesh.ARRAY_INDEX]
		for i in order:
			st.set_normal((xf.basis * norms[i]).normalized())
			st.set_uv(tag)
			st.add_vertex(xf * verts[i])
	return st.commit()
