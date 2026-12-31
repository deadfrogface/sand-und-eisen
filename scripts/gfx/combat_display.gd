class_name SeCombatDisplay
extends Control
## Anzeigen im Koordinatenraum des Viewports (auch für projizierte Ziele).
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
var _face: Font
var _hp_tail := 1.0
var _flash := 0.0
var _from := Vector3.ZERO
var _wash: GradientTexture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_face = get_theme_default_font()
	_wash = GradientTexture2D.new()
	_wash.gradient = Gradient.new()
	_wash.gradient.colors = PackedColorArray([Color(DARK, 0.78), Color(DARK, 0.0)])
	_wash.fill_to = Vector2(0, 1)
	arena.hits.struck.connect(func(a: SeFighter, t: SeFighter, res: Dictionary, _ba: Array[String], _bt: Array[String]) -> void:
		_damage(a, t, float(res["damage"])))
	arena.hits.throw_struck.connect(func(a: SeFighter, t: SeFighter, _blocked: bool, damage: float) -> void:
		_damage(a, t, damage))


func _damage(a: SeFighter, t: SeFighter, damage: float) -> void:
	if t == arena.player and damage > 0.0:
		_from = a.position - t.position
		_flash = 0.55


func _process(delta: float) -> void:
	var hp := arena.player.hp / arena.player.max_hp
	_flash = maxf(0.0, _flash - delta)
	_hp_tail = maxf(hp, move_toward(_hp_tail, hp, delta * 0.48 if _flash < 0.35 else 0.0))
	queue_redraw()


func _draw() -> void:
	if arena.result != "":
		return
	draw_texture_rect(_wash, Rect2(0, 0, size.x, 138), false)
	_status(arena.player)
	_favour()
	_enemies()
	if _flash > 0.0:
		_bearing(_from, Color(ALERT, _flash / 0.55), 148.0)
	if arena.message_t > 0.0:
		_text(Vector2(size.x * 0.5, 111), arena.message, 24, Color(PALE, minf(arena.message_t * 2.0, 1.0)))


## Vektor-Silhouette eines Helms mit Kamm, Wange und Nasenschutz.
func _crest(center: Vector2, c: Color) -> void:
	draw_set_transform(center)
	draw_colored_polygon(PackedVector2Array([Vector2(-19,-8), Vector2(-14,-18), Vector2(-4,-23), Vector2(9,-21),
		Vector2(18,-15), Vector2(14,-10), Vector2(6,-15), Vector2(-4,-16), Vector2(-13,-12)]), c)
	draw_colored_polygon(PackedVector2Array([Vector2(-13,2), Vector2(-11,-7), Vector2(-4,-13), Vector2(6,-12),
		Vector2(13,-6), Vector2(14,0), Vector2(10,0), Vector2(12,9), Vector2(8,6), Vector2(6,-1),
		Vector2(-3,1), Vector2(4,4), Vector2(3,18), Vector2(-7,12), Vector2(-9,4), Vector2(-14,6)]), c)
	draw_set_transform(Vector2.ZERO)


func _status(p: SeFighter) -> void:
	var at := Vector2(58, 60)
	draw_circle(at, 35, DARK, true, -1.0, true)
	draw_arc(at, 34, 0, TAU, 64, EDGE, 2.0, true)
	var armor := SeGore.helmet_max(p.look)
	if armor > 0.0:
		draw_arc(at, 29, -PI * 0.5, -PI * 0.5 + TAU * maxf(0, p.helmet) / armor, 64, GOLD, 2.0, true)
	_crest(at, PALE)
	var hp := p.hp / p.max_hp
	_text(Vector2(102, 39), tr("HUD_LIFE").to_upper(), 15, IVORY, HORIZONTAL_ALIGNMENT_LEFT)
	_text(Vector2(341, 39), "%d / %d" % [ceili(p.hp), int(p.max_hp)], 16, IVORY, HORIZONTAL_ALIGNMENT_RIGHT)
	_meter(Vector2(102, 47), 238, 12, hp, RED, _hp_tail)
	_gear(102, tr(String(p.weapon.def()["name"])), p.weapon)
	if p.shield != null:
		_gear(231, tr("WEAPON_SHIELD"), p.shield)


func _gear(x: float, title: String, item: SeWeapon) -> void:
	var worn := item.ratio() <= 0.25
	_text(Vector2(x, 81), title, 16, PALE if worn else IVORY, HORIZONTAL_ALIGNMENT_LEFT)
	if not item.unbreakable():
		_meter(Vector2(x, 87), 108, 4, item.ratio(), ALERT if worn else METAL)


func _favour() -> void:
	var x := size.x * 0.5
	var boost := arena.crowd.boost_t
	var ready := arena.crowd.can_gift() and arena.crowd.appeal_cd <= 0.0
	var key := "HUD_BOOST" if boost > 0.0 else "HUD_FAVOR"
	_text(Vector2(x, 40), tr(key).to_upper(), 17, PALE if ready or boost > 0.0 else IVORY)
	for d: float in [-1.0, 1.0]:
		_laurel(Vector2(x + d * 119, 41), d)
	_meter(Vector2(x - 134, 49), 268, 8, arena.crowd.favor * 0.01, PALE if ready else GOLD)
	var gate := float(SeCrowd.cfg()["giftAt"]) * 0.01
	_diamond(Vector2(x - 134 + 268 * gate, 53), 6.0, PALE if ready else EDGE)
	if boost > 0.0:
		_text(Vector2(x, 80), "%.1f s" % boost, 16, GOLD)


func _laurel(at: Vector2, d: float) -> void:
	for i in 5:
		var root := at + Vector2(i * d * 5.2, -i * i * 0.6)
		var end := root + Vector2(7.5 * d, -2 - i)
		draw_line(root, end, EDGE, 1.2, true)
		draw_colored_polygon(PackedVector2Array([root, root + Vector2(1 * d, -5), root + Vector2(-2 * d, -9)]), GOLD)
		draw_colored_polygon(PackedVector2Array([root, root + Vector2(7 * d, 0), root + Vector2(10 * d, 2)]), GOLD)


func _enemies() -> void:
	var foes := arena.alive_enemies()
	_text(Vector2(size.x - 31, 40), (tr("HUD_LEFT") % foes.size()).to_upper(), 17, IVORY, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in arena.enemies.size():
		_diamond(Vector2(size.x - 39 - i * 23, 58), 7, GOLD if i < foes.size() else Color("524031"))
	if not arena.duel:
		_text(Vector2(size.x - 31, 88), tr("HUD_FAME") % arena.run.fame, 17, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	for f in foes:
		var attack := f.state == SeFighter.WINDUP or f.state == SeFighter.ACTIVE
		var focused := arena.lock == f
		if not focused and not attack:
			continue
		var world := f.position + Vector3.UP * 2.22
		var anchor := camera.unproject_position(world)
		if camera.is_position_behind(world) or not Rect2(Vector2(62, 108), size - Vector2(124, 132)).has_point(anchor):
			_bearing(f.position - arena.player.position, ALERT if attack else GOLD, 126.0)
			continue
		if focused:
			_meter(anchor - Vector2(52, 4), 104, 6, f.hp / f.max_hp, RED)
		var at := anchor - Vector2(0, 18 if focused else 0)
		if attack:
			var k := f.phase() if f.state == SeFighter.WINDUP else 1.0
			draw_arc(at, 16, -PI, 0, 24, DARK, 6.0, true)
			draw_arc(at, 16, -PI, -PI + PI * k, 24, ALERT, 3.0, true)
		_diamond(at, 7.0 if focused else 5.0, ALERT if attack else PALE)


func _bearing(offset: Vector3, c: Color, radius: float) -> void:
	var rel := offset.rotated(Vector3.UP, -arena.cam.yaw)
	var angle := Vector2(rel.x, rel.z).angle()
	var center := size * Vector2(0.5, 0.58)
	draw_arc(center, radius, angle - 0.19, angle + 0.19, 16, Color(DARK, c.a), 7, true)
	draw_arc(center, radius, angle - 0.19, angle + 0.19, 16, c, 4, true)
	_diamond(center + Vector2.from_angle(angle) * (radius + 8.0), 5, c)


func _diamond(at: Vector2, r: float, c: Color) -> void:
	var points := PackedVector2Array([at - Vector2(0, r), at + Vector2(r * 0.78, 0), at + Vector2(0, r), at - Vector2(r * 0.78, 0)])
	draw_colored_polygon(points, c)
	points.append(points[0])
	draw_polyline(points, Color(DARK, c.a), 1.6, true)


func _meter(at: Vector2, width: float, h: float, value: float, color: Color, tail: float = 0.0) -> void:
	var bg := Rect2(at, Vector2(width, h))
	draw_rect(bg.grow(2.0), DARK)
	draw_rect(bg.grow(1.0), EDGE, false, 1)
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
