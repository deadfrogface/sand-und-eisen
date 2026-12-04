extends SeTestCase
## Kampfregeln: Waffen nutzen sich ab und brechen, Treffer, Block, Parade, Gunst der Menge, KI-Entscheidungen, Input-Puffer.


func test_input_buffer() -> void:
	var b := SeInputBuffer.new()
	b.press("light", 1.0)
	check(not b.take("heavy", 1.1, 0.25), "andere Taste nicht")
	check(b.take("light", 1.2, 0.25), "kurz danach noch da")
	check(not b.take("light", 1.2, 0.25), "nur einmal")
	b.press("light", 1.0)
	check(not b.take("light", 1.5, 0.25), "zu alt")
