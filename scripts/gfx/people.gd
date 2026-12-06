class_name SePeople
extends RefCounted
## Zuschauer-Figuren für das Publikum. Sie werden nicht im Spiel gezeichnet, sondern einmal in einen Bildbogen gebacken
## (tools/bake_crowd.gd → assets/crowd/), das Spiel zeigt sie als Karten (shaders/crowd.gdshader).
## Vorn = −Z, Hüfte bei y = 0. UV.x markiert das Teil: 0 Tunika, 0.33 Mantel/Hut, 0.66 Haar, 1 Haut.

const VARIANTS := 4  # Zeilen: Mann, Frau, älterer Mann mit Toga, Mann mit Hut
const POSES := 4  # Spalten: ruhig, Faust hoch, beide Arme hoch, klatschen
const TUNIC := 0.0
const MANTLE := 0.33
const HAIR := 0.66
const SKIN := 1.0
## Ausschnitt einer Zelle in Metern (Breite, Höhe, Unterkante) – gleich im Back-Werkzeug und im Shader
const CELL := Vector3(0.66, 1.32, -0.06)


static func figure(variant: int, pose: int) -> ArrayMesh:
	var woman := variant == 1
	var parts: Array = []
	var sx := 0.9 if woman else 1.0
	var torso := SeMesh.lathe(SeMesh.p([Vector2(0.0, -0.02), Vector2(0.2, -0.02), Vector2(0.215, 0.1), Vector2(0.19, 0.24),
		Vector2(0.205, 0.38), Vector2(0.22, 0.47), Vector2(0.21, 0.53), Vector2(0.17, 0.575), Vector2(0.09, 0.6), Vector2(0.0, 0.605)]),
		18, sx, 0.62, 1.08)
	parts.append([torso, Transform3D.IDENTITY, Vector2(TUNIC, 0)])
	# Gürtel
	parts.append([SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.2), Vector2(0.197, 0.2), Vector2(0.197, 0.235), Vector2(0.0, 0.235)]), 18, sx, 0.64, 1.08),
		Transform3D.IDENTITY, Vector2(MANTLE if variant != 2 else TUNIC, 0)])
	parts.append([SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.56), Vector2(0.048, 0.56), Vector2(0.05, 0.66), Vector2(0.0, 0.66)]), 10),
		Transform3D.IDENTITY, Vector2(SKIN, 0)])
	# Kopf mit Kinn, Nase, Ohren
	var head := SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.63), Vector2(0.04, 0.635), Vector2(0.07, 0.665), Vector2(0.088, 0.71),
		Vector2(0.095, 0.77), Vector2(0.092, 0.82), Vector2(0.078, 0.865), Vector2(0.045, 0.892), Vector2(0.0, 0.9)]), 16, 0.92, 1.05, 1.08)
	parts.append([head, Transform3D.IDENTITY, Vector2(SKIN, 0)])
	parts.append([SeMesh.tube([Vector3(0, 0.79, -0.092), Vector3(0, 0.755, -0.112)] as Array[Vector3], [0.014, 0.017] as Array[float], 6),
		Transform3D.IDENTITY, Vector2(SKIN, 0)])
	for side: float in [-1.0, 1.0]:
		parts.append([SeMesh.lathe(SeMesh.p([Vector2(0.0, -0.025), Vector2(0.018, -0.02), Vector2(0.02, 0.02), Vector2(0.0, 0.03)]), 6, 0.6),
			Transform3D(Basis.IDENTITY, Vector3(side * 0.088, 0.77, 0.0)), Vector2(SKIN, 0)])
	_hair(parts, variant)
	if variant == 2:
		# Toga: gerollter Stoff über die linke Schulter, quer über die Brust
		parts.append([SeMesh.tube([Vector3(-0.12, 0.08, 0.15), Vector3(-0.17, 0.4, 0.13), Vector3(-0.16, 0.58, 0.03), Vector3(-0.1, 0.55, -0.1),
			Vector3(0.0, 0.42, -0.16), Vector3(0.12, 0.26, -0.16), Vector3(0.2, 0.1, -0.13)] as Array[Vector3],
			[0.06, 0.07, 0.075, 0.075, 0.075, 0.07, 0.06] as Array[float], 10), Transform3D.IDENTITY, Vector2(MANTLE, 0)])
	if woman:
		# Palla: Tuch über beide Schultern
		parts.append([SeMesh.tube([Vector3(-0.2, 0.3, -0.05), Vector3(-0.19, 0.53, -0.02), Vector3(-0.1, 0.6, 0.05), Vector3(0.1, 0.6, 0.05),
			Vector3(0.19, 0.53, -0.02), Vector3(0.2, 0.3, -0.05)] as Array[Vector3],
			[0.04, 0.05, 0.055, 0.055, 0.05, 0.04] as Array[float], 10), Transform3D.IDENTITY, Vector2(MANTLE, 0)])
	for side: float in [-1.0, 1.0]:
		_arm(parts, side, pose, woman)
	return SeMesh.merge(parts)


static func _hair(parts: Array, variant: int) -> void:
	match variant:
		1:
			parts.append([SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.915), Vector2(0.07, 0.9), Vector2(0.102, 0.85), Vector2(0.108, 0.78),
				Vector2(0.1, 0.74), Vector2(0.06, 0.78), Vector2(0.0, 0.8)]), 16, 0.95, 1.12), Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.012)), Vector2(HAIR, 0)])
			# Knoten hinten
			parts.append([SeMesh.lathe(SeMesh.p([Vector2(0.0, -0.04), Vector2(0.04, -0.03), Vector2(0.045, 0.01), Vector2(0.03, 0.04), Vector2(0.0, 0.045)]), 10),
				Transform3D(Basis.IDENTITY, Vector3(0, 0.8, 0.1)), Vector2(HAIR, 0)])
		2:
			# Glatze mit Haarkranz
			parts.append([SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.8), Vector2(0.099, 0.76), Vector2(0.1, 0.81), Vector2(0.09, 0.835), Vector2(0.0, 0.84)]), 16, 0.95, 1.1, 0.2),
				Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.01)), Vector2(HAIR, 0)])
		3:
			parts.append([SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.89), Vector2(0.06, 0.885), Vector2(0.1, 0.82), Vector2(0.098, 0.77), Vector2(0.0, 0.8)]), 16, 0.97, 1.1, 0.9),
				Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.012)), Vector2(HAIR, 0)])
			# Petasos: flacher Hut mit Krempe
			parts.append([SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.975), Vector2(0.075, 0.965), Vector2(0.09, 0.9), Vector2(0.185, 0.865),
				Vector2(0.19, 0.855), Vector2(0.1, 0.87), Vector2(0.0, 0.88)]), 18), Transform3D(Basis.IDENTITY, Vector3(0, 0.01, 0.01)), Vector2(MANTLE, 0)])
		_:
			parts.append([SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.915), Vector2(0.065, 0.9), Vector2(0.098, 0.855), Vector2(0.103, 0.8),
				Vector2(0.09, 0.785), Vector2(0.0, 0.83)]), 16, 0.97, 1.12, 0.92), Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.012)), Vector2(HAIR, 0)])


## Ellbogen und Handgelenk je Haltung (side = +1 rechts im Bild)
static func _joints(side: float, pose: int) -> Array[Vector3]:
	match pose:
		1:
			if side > 0.0:
				return [Vector3(0.27, 0.74, -0.04), Vector3(0.23, 0.98, -0.08)]
		2:
			return [Vector3(side * 0.27, 0.74, -0.03), Vector3(side * 0.25, 0.99, -0.06)]
		3:
			return [Vector3(side * 0.24, 0.38, -0.1), Vector3(side * 0.04, 0.5, -0.24)]
	return [Vector3(side * 0.235, 0.33, -0.05), Vector3(side * 0.16, 0.2, -0.19)]


static func _arm(parts: Array, side: float, pose: int, woman: bool) -> void:
	var sh := Vector3(side * (0.18 if woman else 0.195), 0.53, 0.0)
	var j := _joints(side, pose)
	var el := j[0]
	var wr := j[1]
	var r := 0.9 if woman else 1.0
	# Ärmel bis zur Mitte des Oberarms, dann Haut
	var mid := sh.lerp(el, 0.55)
	parts.append([SeMesh.tube([sh, mid] as Array[Vector3], [0.068 * r, 0.06 * r] as Array[float], 10), Transform3D.IDENTITY, Vector2(TUNIC, 1)])
	parts.append([SeMesh.tube([mid, el, wr] as Array[Vector3], [0.05 * r, 0.043 * r, 0.032 * r] as Array[float], 8), Transform3D.IDENTITY, Vector2(SKIN, 1)])
	var d := (wr - el).normalized()
	var hand := SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.0), Vector2(0.03, 0.01), Vector2(0.036, 0.045), Vector2(0.03, 0.075), Vector2(0.0, 0.085)]), 8, 1.0, 0.6)
	var b := Basis(Quaternion(Vector3.UP, d))
	parts.append([hand, Transform3D(b, wr - d * 0.01), Vector2(SKIN, 1)])
