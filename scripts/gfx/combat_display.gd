class_name SeCombatDisplay
extends Control
## Anzeigen über dem Bild (oder der Bildhälfte) eines Spielers, auch für projizierte Ziele. Im Koop zeichnet eine zweite
## Anzeige ohne Platz das Gemeinsame (Gunst, Gegner, Ruhm) in die Mitte.
## Feststehendes liegt auf _art und wird nur einmal gezeichnet: Kreise, Bögen und Vielecke legen bei jedem Zeichnen neue
## Grafikpuffer an (kostete im Kampf rund 9 ms je Bild). Was sich bewegt, besteht nur aus Linien, Rechtecken und Rauten.
## Lebensleiste mit Nachlauf, Ausrüstung, Gunst, Zielwechsel und Angriffshinweise.

const GOLD := Color("edc47a")
const IVORY := Color("fff0d3")
const DARK := Color("180f0c")
const EDGE := Color("b68549")
const RED := Color("ca3d30")
const ALERT := Color("ff6541")
const PALE := Color("ffdda2")
const METAL := Color("d3c4a4")

var arena: SeArena
var seat: SeSeat  # null = nur Gemeinsames
var shared := true
var _face: Font
var _hp_tail := 1.0
var _flash := 0.0
var _from := Vector3.ZERO
var _wash: GradientTexture2D
var _art: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_face = get_theme_default_font()
	_wash = GradientTexture2D.new()
	_wash.gradient = Gradient.new()
	_wash.gradient.colors = PackedColorArray([Color(DARK, 0.78), Color(DARK, 0.0)])
	_wash.fill_to = Vector2(0, 1)
	_art = Control.new()
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.show_behind_parent = true
	add_child(_art)
	_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_art.draw.connect(_paint)
	arena.hits.struck.connect(func(a: SeFighter, t: SeFighter, res: Dictionary, _ba: Array[String], _bt: Array[String]) -> void:
		_damage(a, t, float(res["damage"])))
	arena.hits.throw_struck.connect(func(a: SeFighter, t: SeFighter, _blocked: bool, damage: float) -> void:
		_damage(a, t, damage))


func _damage(a: SeFighter, t: SeFighter, damage: float) -> void:
	if seat != null and t == seat.fighter and damage > 0.0:
		_from = a.position - t.position
		_flash = 0.55


func _process(delta: float) -> void:
	queue_redraw()
	_art.visible = arena.result == ""
	if seat == null:
		return
	var hp := seat.fighter.hp / seat.fighter.max_hp
	_flash = maxf(0.0, _flash - delta)
	_hp_tail = maxf(hp, move_toward(_hp_tail, hp, delta * 0.48 if _flash < 0.35 else 0.0))


func _draw() -> void:
	if arena.result != "":
		return
	var two := arena.seats.size() > 1
	if shared:
		_favour()
		_count(two)
		if arena.message_t > 0.0:
			_text(Vector2(size.x * 0.5, 142 if two else 111), arena.message, 24, Color(PALE, minf(arena.message_t * 2.0, 1.0)))
	if seat == null:
		return
	# zu zweit stehen die Werte außen, damit die Mitte für die Gunst frei bleibt
	_status(seat.fighter, _left())
	_enemies()
	if two:
		_partner(seat.partner())
	if _flash > 0.0:
		_bearing(_from, Color(ALERT, _flash / 0.55), 148.0)
	if seat.message_t > 0.0:
		_text(Vector2(size.x * 0.5, 178), seat.message, 21, Color(PALE, minf(seat.message_t * 2.0, 1.0)))


## Linker Rand der Werte: Spieler 2 hat sie rechts außen.
func _left() -> float:
	return size.x - 364.0 if seat.index == 1 else 0.0


## Feststehendes: Verlauf, Lorbeer, Medaillon mit Helm.
func _paint() -> void:
	if shared:
		_art.draw_texture_rect(_wash, Rect2(0, 0, size.x, 138), false)
		for d: float in [-1.0, 1.0]:
			_laurel(Vector2(size.x * 0.5 + d * 119, 41), d)
	if seat == null:
		return
	var at := Vector2(_left() + 58, 60)
	_art.draw_circle(at, 35, DARK, true, -1.0, true)
	_art.draw_arc(at, 34, 0, TAU, 64, EDGE, 2.0, true)
	_crest(at, SeSeat.COLORS[seat.index] if arena.seats.size() > 1 else PALE)


## Vektor-Silhouette eines Helms mit Kamm, Wange und Nasenschutz.
func _crest(center: Vector2, c: Color) -> void:
	_art.draw_set_transform(center)
	_art.draw_colored_polygon(PackedVector2Array([Vector2(-19,-8), Vector2(-14,-18), Vector2(-4,-23), Vector2(9,-21),
		Vector2(18,-15), Vector2(14,-10), Vector2(6,-15), Vector2(-4,-16), Vector2(-13,-12)]), c)
	_art.draw_colored_polygon(PackedVector2Array([Vector2(-13,2), Vector2(-11,-7), Vector2(-4,-13), Vector2(6,-12),
		Vector2(13,-6), Vector2(14,0), Vector2(10,0), Vector2(12,9), Vector2(8,6), Vector2(6,-1),
		Vector2(-3,1), Vector2(4,4), Vector2(3,18), Vector2(-7,12), Vector2(-9,4), Vector2(-14,6)]), c)
	_art.draw_set_transform(Vector2.ZERO)


func _status(p: SeFighter, x: float) -> void:
	var at := Vector2(x + 58, 60)
	var armor := SeGore.helmet_max(p.look)
	if armor > 0.0:
		_arc(at, 29, -PI * 0.5, TAU * maxf(0, p.helmet) / armor, GOLD, 2.0)
	var hp := p.hp / p.max_hp
	_text(Vector2(x + 102, 39), (tr("HUD_LIFE") if shared else tr("HUD_PLAYER") % (seat.index + 1)).to_upper(), 15, IVORY, HORIZONTAL_ALIGNMENT_LEFT)
	_text(Vector2(x + 341, 39), "%d / %d" % [ceili(p.hp), int(p.max_hp)], 16, IVORY, HORIZONTAL_ALIGNMENT_RIGHT)
	_meter(Vector2(x + 102, 47), 238, 12, hp, RED, _hp_tail)
	_gear(x + 102, tr(String(p.weapon.def()["name"])), p.weapon)
	if p.shield != null:
		_gear(x + 231, tr("WEAPON_SHIELD"), p.shield)


func _gear(x: float, title: String, item: SeWeapon) -> void:
	var worn := item.ratio() <= 0.25
	var px := 16
	while px > 11 and _face.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 120.0:
		px -= 1  # lange Namen („Abgetrenntes Glied“) laufen sonst in den Schild
	_text(Vector2(x, 81), title, px, PALE if worn else IVORY, HORIZONTAL_ALIGNMENT_LEFT)
	if not item.unbreakable():
		_meter(Vector2(x, 87), 108, 4, item.ratio(), ALERT if worn else METAL)


func _favour() -> void:
	var x := size.x * 0.5
	var boost := arena.crowd.boost_t
	var ready := arena.crowd.can_gift() and arena.crowd.appeal_cd <= 0.0
	var key := "HUD_BOOST" if boost > 0.0 else "HUD_FAVOR"
	_text(Vector2(x, 40), tr(key).to_upper(), 17, PALE if ready or boost > 0.0 else IVORY)
	_meter(Vector2(x - 134, 49), 268, 8, arena.crowd.favor * 0.01, PALE if ready else GOLD)
	var gate := float(SeCrowd.cfg()["giftAt"]) * 0.01
	_diamond(Vector2(x - 134 + 268 * gate, 53), 6.0, PALE if ready else EDGE)
	if boost > 0.0:
		_text(Vector2(x, 80), "%.1f s" % boost, 16, GOLD)


func _laurel(at: Vector2, d: float) -> void:
	for i in 5:
		var root := at + Vector2(i * d * 5.2, -i * i * 0.6)
		var end := root + Vector2(7.5 * d, -2 - i)
		_art.draw_line(root, end, EDGE, 1.2, true)
		_art.draw_colored_polygon(PackedVector2Array([root, root + Vector2(1 * d, -5), root + Vector2(-2 * d, -9)]), GOLD)
		_art.draw_colored_polygon(PackedVector2Array([root, root + Vector2(7 * d, 0), root + Vector2(10 * d, 2)]), GOLD)


## Gegner und Ruhm: allein rechts oben, zu zweit unter der Gunst.
func _count(two: bool) -> void:
	var foes := arena.alive_enemies()
	if two:
		var mid := size.x * 0.5
		for i in arena.enemies.size():
			_diamond(Vector2(mid + (i - (arena.enemies.size() - 1) * 0.5) * 21, 78), 6, GOLD if i < foes.size() else Color("524031"))
		if not arena.duel:
			_text(Vector2(mid, 107), tr("HUD_FAME") % arena.run.fame, 16, GOLD)
		return
	_text(Vector2(size.x - 31, 40), (tr("HUD_LEFT") % foes.size()).to_upper(), 17, IVORY, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in arena.enemies.size():
		_diamond(Vector2(size.x - 39 - i * 23, 58), 7, GOLD if i < foes.size() else Color("524031"))
	if not arena.duel:
		_text(Vector2(size.x - 31, 88), tr("HUD_FAME") % arena.run.fame, 17, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)


## Punkt der Welt in dieser Anzeige; INF, wenn er hinter der Kamera oder am Rand liegt.
func _project(world: Vector3) -> Vector2:
	var camera := seat.cam.lens()
	if not camera.is_inside_tree() or camera.is_position_behind(world):
		return Vector2.INF
	var at := camera.unproject_position(world) * size / camera.get_viewport().get_visible_rect().size
	return at if Rect2(Vector2(62, 108), size - Vector2(124, 132)).has_point(at) else Vector2.INF


## Mitspieler: Name über dem Kopf, gefallen mit Fortschritt beim Aufhelfen; außerhalb des Bilds eine Richtung.
func _partner(p: SeSeat) -> void:
	var f := p.fighter
	var tint: Color = SeSeat.COLORS[p.index]
	var down := not f.alive()
	if down and not f.can_rise():
		return
	var at := _project(f.position + Vector3.UP * (0.9 if down else 2.25))
	if at == Vector2.INF:
		_bearing(f.position - seat.fighter.position, tint, 170.0)
		return
	if down:
		_arc(at, 19, 0, TAU, Color(DARK, 0.75), 9.0)
		_arc(at, 19, 0, TAU, Color(tint, 0.45), 3.0)
		_arc(at, 19, -PI * 0.5, TAU * arena.rescue.share(f), tint, 5.0)
		draw_line(at - Vector2(8, 0), at + Vector2(8, 0), tint, 4.0)
		draw_line(at - Vector2(0, 8), at + Vector2(0, 8), tint, 4.0)
		return
	_text(at, tr("HUD_PLAYER") % (p.index + 1), 14, tint)
	_meter(at + Vector2(-26, 5), 52, 4, f.hp / f.max_hp, tint)


func _enemies() -> void:
	var foes := arena.alive_enemies()
	for f in foes:
		var attack := f.state == SeFighter.WINDUP or f.state == SeFighter.ACTIVE
		var focused := seat.lock == f
		if not focused and not attack:
			continue
		var anchor := _project(f.position + Vector3.UP * 2.22)
		if anchor == Vector2.INF:
			_bearing(f.position - seat.fighter.position, ALERT if attack else GOLD, 126.0)
			continue
		if focused:
			_meter(anchor - Vector2(52, 4), 104, 6, f.hp / f.max_hp, RED)
		var at := anchor - Vector2(0, 18 if focused else 0)
		if attack:
			var k := f.phase() if f.state == SeFighter.WINDUP else 1.0
			_arc(at, 16, -PI, PI, DARK, 6.0)
			_arc(at, 16, -PI, PI * k, ALERT, 3.0)
		_diamond(at, 7.0 if focused else 5.0, ALERT if attack else PALE)


func _bearing(offset: Vector3, c: Color, radius: float) -> void:
	var rel := offset.rotated(Vector3.UP, -seat.cam.yaw)
	var angle := Vector2(rel.x, rel.z).angle()
	var center := size * Vector2(0.5, 0.58)
	_arc(center, radius, angle - 0.19, 0.38, Color(DARK, c.a), 7)
	_arc(center, radius, angle - 0.19, 0.38, c, 4)
	_diamond(center + Vector2.from_angle(angle) * (radius + 8.0), 5, c)


## Bogen aus kurzen Linien (ohne eigenen Grafikpuffer).
func _arc(center: Vector2, r: float, from: float, sweep: float, c: Color, width: float) -> void:
	var n := maxi(1, ceili(absf(sweep) * sqrt(r) * 1.1))
	var last := center + Vector2.from_angle(from) * r
	for i in n:
		var next := center + Vector2.from_angle(from + sweep * float(i + 1) / n) * r
		draw_line(last, next, c, width)
		last = next


func _diamond(at: Vector2, r: float, c: Color) -> void:
	for layer: Array in [[r + 1.6, Color(DARK, c.a)], [r, c]]:
		var q := float(layer[0])
		var col: Color = layer[1]
		draw_primitive(PackedVector2Array([at - Vector2(0, q), at + Vector2(q * 0.78, 0), at + Vector2(0, q), at - Vector2(q * 0.78, 0)]),
			PackedColorArray([col, col, col, col]), PackedVector2Array())


func _meter(at: Vector2, width: float, h: float, value: float, color: Color, tail: float = 0.0) -> void:
	var bg := Rect2(at, Vector2(width, h))
	draw_rect(bg.grow(2.0), DARK)
	draw_rect(bg.grow(1.2), EDGE)  # Rahmen als volle Fläche: ein leerer Rahmen wäre wieder ein Vieleck
	draw_rect(bg, DARK)
	if tail > value:
		draw_rect(Rect2(at, Vector2(width * tail, h)), PALE)
	if value <= 0.0:
		return
	var end := width * minf(value, 1.0)
	draw_rect(Rect2(at, Vector2(end, h)), color)
	draw_line(at + Vector2(0, 1), at + Vector2(end, 1), color.lightened(0.3), 1.5)
	draw_line(at + Vector2(0, h - 1), at + Vector2(end, h - 1), color.darkened(0.35), 1.5)


func _text(at: Vector2, value: String, px: int, c: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var w := _face.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		at.x -= w * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		at.x -= w
	draw_string_outline(_face, at.round(), value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, Color(DARK, c.a * 0.8))
	draw_string(_face, at.round(), value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)
