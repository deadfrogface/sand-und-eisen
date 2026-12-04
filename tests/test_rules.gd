extends SeTestCase
## Kampfregeln: Waffen nutzen sich ab und brechen, Treffer, Block, Parade, Gunst der Menge, KI-Entscheidungen, Input-Puffer.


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


func test_input_buffer() -> void:
	var b := SeInputBuffer.new()
	b.press("light", 1.0)
	check(not b.take("heavy", 1.1, 0.25), "andere Taste nicht")
	check(b.take("light", 1.2, 0.25), "kurz danach noch da")
	check(not b.take("light", 1.2, 0.25), "nur einmal")
	b.press("light", 1.0)
	check(not b.take("light", 1.5, 0.25), "zu alt")
