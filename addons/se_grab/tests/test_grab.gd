extends SeTestCase
## Packen und Finisher: nur die Regel (se_grab + se_shared).


func _a(pos := Vector3.ZERO, facing := Vector3(0, 0, 1)) -> Dictionary:
	return {"pos": pos, "facing": facing, "hands": 2, "free": true}


func test_grab_needs_weak_target_in_front() -> void:
	var front := Vector3(0, 0, 1.0)
	check(not SeGrab.can_grab(_a(), {"pos": front, "hp_ratio": 0.9}), "gesunder Gegner lässt sich nicht packen")
	check(SeGrab.can_grab(_a(), {"pos": front, "staggered": true}), "wankend: packen")
	check(SeGrab.can_grab(_a(), {"pos": front, "hp_ratio": 0.2}), "wenig Leben: packen")
	check(SeGrab.can_grab(_a(), {"pos": front, "legs_broken": true, "hp_ratio": 0.9}), "Bein gebrochen: packen")
	check(not SeGrab.can_grab(_a(), {"pos": Vector3(0, 0, -1.0), "staggered": true}), "nicht von hinten")
	check(not SeGrab.can_grab(_a(), {"pos": Vector3(0, 0, 4.0), "staggered": true}), "nicht zu weit")
	var no_hands := _a()
	no_hands["hands"] = 0
	check(not SeGrab.can_grab(no_hands, {"pos": front, "staggered": true}), "ohne Hände kein Griff")
	check(not SeGrab.can_grab(_a(), {"pos": front, "staggered": true, "alive": false}), "Tote nicht")


func test_escape_depends_on_life() -> void:
	var strong := SeGrab.escape_chance(1.0, false, 0.1)
	var weak := SeGrab.escape_chance(0.1, false, 0.1)
	check(strong > weak and weak > 0.0, "mit viel Leben reißt er sich eher los (%.3f > %.3f)" % [strong, weak])
	check(SeGrab.escape_chance(1.0, true, 0.1) < strong, "gebrochenes Bein hält ihn fest")


func test_finisher_kind_by_weapon() -> void:
	check_eq(SeGrab.finisher("blade", true), SeGrab.BEHEAD, "Klinge: Kopf ab")
	check_eq(SeGrab.finisher("blunt", true), SeGrab.CRUSH, "Wucht: Schädel")
	check_eq(SeGrab.finisher("none", true), SeGrab.NECK, "ohne Waffe: Genick")
	check_eq(SeGrab.finisher("blade", false), "", "ohne Kopf kein Finisher")
	check(SeGrab.can_finish(0.3) and not SeGrab.can_finish(0.9), "Finisher erst bei wenig Leben")
