extends SeTestCase
## Gunst der Menge: Abwechslung, Langeweile, Geschenke, Anfeuern, Fänge und der Ablauf-Knoten (nur dieses System + se_shared).


func test_crowd_loves_variety() -> void:
	var c := SeCrowd.new()
	var a := c.event("hit")
	var b := c.event("hit")
	var d := c.event("hit")
	check(a > b and b > d, "dreimal dasselbe wird langweilig")
	check(c.event("parry") > d, "Abwechslung zählt")
	c.idle = 0.0
	var f := c.favor
	c.tick(1.0)
	check_eq(c.favor, f, "kurz nichts tun ist okay")
	c.tick(10.0)
	check(c.favor < f, "Langeweile kostet Gunst")
	c.event("hurt")
	c.favor = 70.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	check(c.can_gift(), "Geschenk ab 60")
	check(c.take_gift(rng) in ["sword", "club", "shield"], "wirft eine Waffe")
	check_eq(c.favor, 10.0, "kostet Gunst")
	check_eq(c.take_gift(rng), "", "nicht zweimal")


func test_crowd_appeal_boost_and_catch() -> void:
	var c := SeCrowd.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	c.favor = 5.0
	var r := c.appeal(rng)
	check(bool(r["ok"]) and String(r["gift"]) == "", "kalte Menge gibt nichts")
	check(not bool(c.appeal(rng)["ok"]), "Abklingzeit")
	c.tick(30.0)
	c.favor = 100.0
	var r2 := c.appeal(rng)
	check(String(r2["gift"]) != "" and c.boost_t > 0.0, "volle Gunst: Geschenk und Verdopplung")
	check(c.favor < 100.0, "Geschenk kostet Gunst")
	var f0 := c.favor
	c.event("hit")
	var boosted := c.favor - f0
	c.boost_t = 0.0
	c.recent.clear()
	var f1 := c.favor
	c.event("hit")
	check(boosted > c.favor - f1 + 0.01, "während der Verdopplung zählt mehr (%.1f)" % boosted)
	var d := SeCrowd.new()
	d.favor = 10.0
	d.catch_item("head", rng)
	var head_gain := d.favor - 10.0
	var e := SeCrowd.new()
	e.favor = 10.0
	e.catch_item("sword", rng)
	check(head_gain > e.favor - 10.0, "ein Kopf begeistert mehr als ein Schwert")
	var first := head_gain
	var before := d.favor
	d.catch_item("head", rng)
	check(d.favor - before < first, "Wiederholung langweilt")


func test_stage_signals() -> void:
	var st := SeCrowdStage.new()
	st.rng.seed = 4
	var got := {"cheer": 0, "gift": [], "ignored": 0, "caught": []}
	st.cheered.connect(func() -> void: got["cheer"] += 1)
	st.gift_thrown.connect(func(id: String) -> void: (got["gift"] as Array).append(id))
	st.appeal_ignored.connect(func() -> void: got["ignored"] += 1)
	st.caught.connect(func(id: String, excited: bool) -> void: (got["caught"] as Array).append([id, excited]))
	st.crowd.favor = 24.0
	st.event("kill")
	check_eq(int(got["cheer"]), 1, "Stimmung steigt: Jubel")
	st.crowd.favor = 0.0
	check_eq(st.appeal(), "", "kalte Menge: nichts")
	check_eq(int(got["ignored"]), 1, "Signal: nichts gekommen")
	check(not st.can_appeal(), "Abklingzeit")
	st.tick(30.0)
	st.crowd.favor = 100.0
	var g := st.appeal()
	check(g != "" and (got["gift"] as Array).has(g), "volle Gunst: Geschenk per Signal")
	st.catch_item("head")
	check_eq((got["caught"] as Array)[0], ["head", true], "Kopf gefangen, Menge begeistert")
	check_eq((got["gift"] as Array).size(), 2, "Kopf bringt immer eine Belohnung (catchReward 1.0)")
	st.free()
