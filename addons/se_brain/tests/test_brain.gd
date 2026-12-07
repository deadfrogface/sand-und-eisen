extends SeTestCase
## KI: Entscheidung (SeBrain) und Angriffs-Token (SeTokens) (nur dieses System + se_shared).


func test_brain() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	check_eq(SeBrain.decide({"dist": 5.0, "reach": 2.0, "fists": true, "pickup_dist": 3.0}, rng), SeBrain.FETCH, "ohne Waffe: Waffe holen")
	var s := {"dist": 1.8, "reach": 2.0, "has_token": true, "ready": true}
	var acts := {}
	for i in 50:
		acts[SeBrain.decide(s, rng)] = true
	check(acts.has(SeBrain.ATTACK) and acts.has(SeBrain.HEAVY) and acts.size() == 2, "mit Token in Reichweite: angreifen, manchmal schwer")
	check_eq(SeBrain.decide({"dist": 8.0, "reach": 2.0, "has_token": true}, rng), SeBrain.APPROACH, "mit Token: ran")
	check_eq(SeBrain.decide({"dist": 2.0, "reach": 2.0, "has_token": false}, rng), SeBrain.RETREAT, "ohne Token: Abstand")
	check_eq(SeBrain.decide({"dist": 4.0, "reach": 2.0, "has_token": false}, rng), SeBrain.CIRCLE, "ohne Token: kreisen")
	var blocks := 0
	for i in 200:
		if SeBrain.decide({"dist": 2.0, "reach": 2.0, "threatened": true, "has_shield": true}, rng) == SeBrain.BLOCK:
			blocks += 1
	check(blocks > 40 and blocks < 140, "blockt manchmal (%d/200)" % blocks)


func test_tokens_one_at_a_time() -> void:
	var t := SeTokens.new()
	var a := RefCounted.new()
	var b := RefCounted.new()
	t.add(a, 0)
	t.add(b, 1)
	var far := {a: 5.0, b: 2.0}
	var dist := func(m: Object) -> float: return float(far[m])
	check(t.grant([a, b], dist) == null, "am Anfang wartet jeder")
	t.cool([a, b], float(SeBrain.cfg()["startCooldown"]))
	check(t.grant([a, b], dist) == a, "erster Angreifer nach startCooldown")
	t.cool([a, b], 5.0)
	check(t.holder == a, "Token bleibt, bis abgegeben")
	t.mark_swung(a)
	check(t.has_swung(a), "hat zugeschlagen")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	t.release(rng)
	var cd: Array = SeBrain.cfg()["attackCooldown"]
	check(t.holder == null and not t.has_swung(a), "abgegeben")
	check(float(t.cooldowns[a]) >= float(cd[0]) and float(t.cooldowns[a]) <= float(cd[1]), "neue Abklingzeit")
	check(t.grant([a, b], dist) == b, "der Nächste ist dran")
