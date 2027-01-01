class_name SeEntrance
extends Control
## Erster Blick in die Arena: allein oder zu zweit (jeder meldet sich mit seinem Gerät an, SeInput.party). Die Kamera zeigt denselben Kämpfer wie im Spiel.
## Während die Arena warm läuft, bleiben Gegner und Kampfzeit stehen.

signal entered

static var seen := false
var arena: SeArena
var _camera: Camera3D
var _time := 0.0
var _fade := 0.0
var _starting := false
var _two := false  # „Zu zweit“ gewählt
var _first := SeInput.ANY  # Gerät des ersten Spielers, während der zweite sich anmeldet
var _face: Font
var _shade: GradientTexture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_face = arena.hud.ui_theme.default_font
	_shade = GradientTexture2D.new()
	_shade.gradient = Gradient.new()
	_shade.gradient.offsets = PackedFloat32Array([0.0, 0.23, 0.48, 0.72, 1.0])
	_shade.gradient.colors = PackedColorArray([Color("110b09fc"), Color("150d0be8"), Color("150d0b99"), Color("150d0b00"), Color("150d0b00")])
	_camera = Camera3D.new()
	arena.add_child(_camera)
	_camera.fov = 41.0
	_camera.make_current()
	_frame()
	# Nahes, warmes Licht für Gesicht und Metall. Es verlässt die Arena mit der Titelkamera.
	var key := OmniLight3D.new()
	key.light_color = Color("ffdbb0")
	key.light_energy = 2.1
	key.omni_range = 3.8
	key.light_volumetric_fog_energy = 0.0
	_camera.add_child(key)
	key.global_position = arena.player.global_position + Vector3(1.0, 2.4, -1.65)


func _frame() -> void:
	var angle := 0.172 + sin(_time * 0.22) * 0.061
	var back := Vector3(sin(angle), 0.0, -cos(angle))
	var focus := arena.player.position + Vector3.UP * 1.015 - Vector3.UP.cross(back) * 1.04
	_camera.look_at_from_position(focus + back * (3.61 + cos(_time * 0.33) * 0.065) + Vector3.UP * 0.22, focus)


func _process(delta: float) -> void:
	_time += delta
	if _starting:
		_fade = minf(1.0, _fade + delta * 4.0)
		if _fade >= 1.0:
			_camera.queue_free()
			entered.emit()
			return
	_frame()
	for f in arena.fighters():
		f.step(delta)
	arena.view.world.animate(0, _time)
	queue_redraw()


## Eingabe am Titel. Rückgabe: true, wenn sie verbraucht ist.
func handle(e: InputEvent) -> bool:
	if _starting:
		return true
	var ok := e.is_action_pressed("ui_accept") or e.is_action_pressed("light") or e.is_action_pressed("pickup")
	if _first != SeInput.ANY:
		if e.is_action_pressed("ui_cancel") or e.is_action_pressed("pause"):
			_first = SeInput.ANY
		elif ok and SeInput.device_of(e) != _first:
			SeInput.party = [_first, SeInput.device_of(e)]
			begin()
		return true
	if e is InputEventMouseMotion:
		var at := (e as InputEventMouseMotion).position
		for i in 2:
			if absf(at.y - _row(i) + 8.0) < 19.0 and absf(at.x - size.x * 0.28) < 190.0:
				_two = i == 1
		return false
	if e.is_action_pressed("ui_down") or e.is_action_pressed("move_back"):
		_two = true
	elif e.is_action_pressed("ui_up") or e.is_action_pressed("move_forward"):
		_two = false
	elif ok and _two:
		_first = SeInput.device_of(e)
	elif ok:
		SeInput.party.clear()
		begin()
	else:
		return false
	return true


## Wartet auf das Gerät des zweiten Spielers.
func joining() -> bool:
	return _first != SeInput.ANY and not _starting


func _row(i: int) -> float:
	return size.y * 0.48 + 212 + i * 42


func begin() -> void:
	if not _starting:
		_starting = true
		seen = true


func _draw() -> void:
	var x := size.x * 0.28
	var y := size.y * 0.48
	var gold := Color("e6ba71")
	draw_texture_rect(_shade, Rect2(Vector2.ZERO, size), false)
	# Die Gladius-Silhouette trennt Schriftzug und Eingabe.
	_line_title("SAND", Vector2(x, y - 47), 100, 14.0, Color("fff0d3"))
	_line_title("UND", Vector2(x, y), 22, 8.0, gold)
	_line_title("EISEN", Vector2(x, y + 100), 100, 9.0, Color("fff0d3"))
	for side: float in [-1.0, 1.0]:
		var inner := Vector2(x + 70 * side, y - 8)
		var outer := Vector2(x + 208 * side, y - 8)
		draw_line(inner, outer, gold, 1.3, true)
		draw_circle(inner, 2.6, gold, true, -1.0, true)
	var h := Vector2(x - 59, y + 148)
	draw_colored_polygon(PackedVector2Array([h, h + Vector2(102,-4), h + Vector2(124,0), h + Vector2(102,4)]), gold)
	draw_line(h, h + Vector2(124,0), SeLook.BRONZE_DARK, 1.0)
	draw_line(h - Vector2(0,10), h + Vector2(0,10), gold, 4)
	draw_line(h - Vector2(31,0), h, gold, 4)
	draw_circle(h - Vector2(31,0), 5, gold, true, -1.0, true)
	if _first != SeInput.ANY:
		_line_title(tr("JOIN_FIRST") % tr("DEVICE_KEYS" if _first == SeInput.KEYBOARD else "DEVICE_PAD"), Vector2(x, _row(0)), 19, 1.0, SeSeat.COLORS[0])
		var pads := Input.get_connected_joypads().size()
		var ask := "JOIN_PAD" if _first == SeInput.KEYBOARD else "JOIN_ANY"
		if _first == SeInput.KEYBOARD and pads == 0:
			ask = "JOIN_PLUG"
		_line_title(tr(ask), Vector2(x, _row(1)), 19, 1.0, Color(SeSeat.COLORS[1], 0.72 + 0.28 * sin(_time * 4.0)))
		_line_title(tr("JOIN_BACK"), Vector2(x, y + 298), 15, 1.0, gold)
	else:
		for i in 2:
			var on := _two == (i == 1)
			_line_title(tr("ENTER_TWO" if i == 1 else "ENTER_ONE"), Vector2(x, _row(i)), 22 if on else 19, 2.0, Color("fff0d3") if on else Color("b99f7c"))
			if on:
				for side: float in [-1.0, 1.0]:
					var at := Vector2(x + 172 * side, _row(i) - 7)
					draw_colored_polygon(PackedVector2Array([at - Vector2(0, 6), at + Vector2(5, 0), at + Vector2(0, 6), at - Vector2(5, 0)]), gold)
		_line_title(tr("ENTER_MENU_PAD" if SeInput.pad else "ENTER_MENU"), Vector2(x, y + 298), 15, 1.0, gold)
	if _fade > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(SeLook.INK, _fade))


func _line_title(value: String, baseline: Vector2, px: int, spacing: float, color: Color) -> void:
	var widths := PackedFloat32Array()
	var total := -spacing
	for ch in value:
		var w := _face.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		widths.append(w)
		total += w + spacing
	var at := baseline - Vector2(total * 0.5, 0)
	for i in value.length():
		draw_string(_face, at.round() + Vector2(0, 3), value[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(SeLook.INK, 0.85))
		draw_string(_face, at.round(), value[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
		at.x += widths[i] + spacing
