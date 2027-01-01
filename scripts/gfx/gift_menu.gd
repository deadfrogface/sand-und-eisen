class_name SeGiftMenu
extends CanvasLayer
## Auswahl der Gaben zwischen zwei Runden. Der Kampf steht so lange (SeArena.GIFT). Bedienbar mit Maus, Tastatur und
## Controller. Kurz gesperrt nach dem Öffnen, damit ein Schlag aus dem Kampf nicht gleich etwas auswählt.

signal chosen(id: String)

const GUARD := 0.45

var ui_theme: Theme
var _root: Control
var _title: Label
var _row: HBoxContainer
var _open_t := 0.0
var _device := SeInput.ANY  # nur dieses Gerät darf wählen


func _ready() -> void:
	layer = 3
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = ui_theme
	add_child(_root)
	var shade := ColorRect.new()
	shade.color = Color(SeLook.INK, 0.5)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 26)
	center.add_child(box)
	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 38)
	_title.add_theme_color_override("font_color", SeCombatDisplay.GOLD)
	box.add_child(_title)
	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 18)
	box.add_child(_row)
	hide()


## seat: wer wählt; named: Namen davor nennen (Koop).
func open(ids: Array[String], picks: int, seat: SeSeat, named: bool) -> void:
	_device = seat.device
	for c in _row.get_children():
		_row.remove_child(c)
		c.queue_free()
	_title.text = tr("GIFT_TITLE_TWO" if picks > 1 else "GIFT_TITLE")
	_title.add_theme_color_override("font_color", SeSeat.COLORS[seat.index] if named else SeCombatDisplay.GOLD)
	if named:
		_title.text = "%s: %s" % [tr("HUD_PLAYER") % (seat.index + 1), _title.text]
	for id in ids:
		_row.add_child(_card(id))
	_open_t = 0.0
	show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	focus()


## Der andere Spieler kann nicht mitwählen, aber pausieren.
func _input(e: InputEvent) -> void:
	if visible and not SeInput.owns(_device, e) and not e.is_action("pause"):
		get_viewport().set_input_as_handled()


func focus() -> void:
	if _row.get_child_count() > 0:
		(_row.get_child(0) as Button).grab_focus()


func _card(id: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(268, 168)
	b.pressed.connect(_pick.bind(id))
	b.mouse_entered.connect(b.grab_focus)
	for style: String in ["normal", "hover", "focus", "pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(SeLook.INK, 0.94) if style != "pressed" else Color(SeLook.BLOOD_RED, 0.9)
		s.border_color = SeLook.BRONZE if style == "normal" else SeCombatDisplay.GOLD
		s.set_border_width_all(2 if style == "normal" else 3)
		b.add_theme_stylebox_override(style, s)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 18)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 12)
	b.add_child(v)
	for line: Array in [["GIFT_" + id.to_upper(), 25, SeCombatDisplay.PALE], ["GIFT_" + id.to_upper() + "_INFO", 18, SeCombatDisplay.IVORY]]:
		var l := Label.new()
		l.text = tr(String(line[0]))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_size_override("font_size", int(line[1]))
		l.add_theme_color_override("font_color", line[2])
		v.add_child(l)
	return b


func _process(delta: float) -> void:
	if visible:
		_open_t += delta
		_root.modulate.a = smoothstep(0.0, 0.3, _open_t)


func _pick(id: String) -> void:
	if not visible or _open_t < GUARD:
		return
	hide()
	chosen.emit(id)
