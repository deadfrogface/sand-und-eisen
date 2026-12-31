class_name SePauseMenu
extends CanvasLayer
## Pausenmenü (Esc / Options): Weiter, Neu starten, Grafikstufe, Steuerung, Beenden. Hält den Baum an
## (get_tree().paused), läuft selbst weiter. Bedienbar mit Maus, Tastatur und Controller (Fokus auf dem ersten Knopf).

signal closed

var arena: SeArena
var _menu: Control
var _panel: PanelContainer
var _buttons: VBoxContainer
var _quality: Button
var _music: Button
var _shake: Button
var _controls: Label
var _first: Button
var _closing := false
var _owns_close := false


func _ready() -> void:
	layer = 5
	_owns_close = arena != null and arena == get_tree().current_scene
	if _owns_close:
		get_tree().auto_accept_quit = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_menu = Control.new()
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	if arena != null and arena.hud != null:
		_menu.theme = arena.hud.ui_theme
	add_child(_menu)
	var shade := ColorRect.new()
	shade.color = Color(0.04, 0.02, 0.01, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(440, 0)
	center.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_panel.add_child(box)
	var title := Label.new()
	title.text = tr("PAUSE_TITLE")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Color("e2b45a"))
	box.add_child(title)
	_buttons = VBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 8)
	box.add_child(_buttons)
	_first = _button(tr("PAUSE_RESUME"), close)
	_button(tr("PAUSE_RESTART"), _restart)
	_button(tr("PAUSE_TO_TITLE"), _to_title)
	_quality = _button("", _cycle_quality)
	_music = _button("", _toggle_music)
	_shake = _button("", _toggle_shake)
	_button(tr("PAUSE_CONTROLS"), _toggle_controls)
	_button(tr("PAUSE_QUIT"), quit_game)
	_controls = Label.new()
	_controls.visible = false
	_controls.add_theme_font_size_override("font_size", 18)
	box.add_child(_controls)
	_refresh()
	visible = false


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 46)
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(cb)
	_buttons.add_child(b)
	return b


func open() -> void:
	if visible:
		return
	visible = true
	_controls.visible = false
	_refresh()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_first.grab_focus()


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = false
	if arena.phase == SeArena.GIFT:
		arena.gifts.focus()
	elif arena.entrance == null:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


func _unhandled_input(e: InputEvent) -> void:
	if _closing or not visible:
		return
	SeInput.note(e)
	if e.is_action_pressed("pause") or (e.is_action_pressed("ui_cancel") and not e.is_action_pressed("pause")):
		if _controls.visible:
			_toggle_controls()
		else:
			close()
		get_viewport().set_input_as_handled()


## Zurück zum Titel: dort lässt sich zwischen allein und zu zweit wechseln.
func _to_title() -> void:
	SeInput.party.clear()
	_reload(false)


func _restart() -> void:
	_reload(true)


func _reload(skip_title: bool) -> void:
	SeEntrance.seen = skip_title
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()


func _cycle_quality() -> void:
	var lv := (SeQuality.level() + 1) % SeQuality.NAMES.size()
	SeQuality.save(lv)
	if arena != null and arena.view != null:
		arena.view.world.set_quality(lv)
	_refresh()


func _toggle_shake() -> void:
	arena.cam.toggle_shake()
	for s in arena.seats:
		if s.cam.shake_enabled != arena.cam.shake_enabled:
			s.cam.toggle_shake()
	_refresh()


func _toggle_music() -> void:
	arena.score.toggle()
	_refresh()


func _toggle_controls() -> void:
	_controls.visible = not _controls.visible
	var first := "HUD_HELP_PAD" if SeInput.pad else "HUD_HELP"
	var second := "HUD_HELP" if SeInput.pad else "HUD_HELP_PAD"
	_controls.text = "%s\n\n%s\n\n%s" % [tr(first), tr(second), tr("PAUSE_BACK")]
	_buttons.visible = not _controls.visible
	if not _controls.visible:
		_first.grab_focus()


func _refresh() -> void:
	_shake.text = tr("PAUSE_SHAKE_ON" if arena.cam.shake_enabled else "PAUSE_SHAKE_OFF")
	_music.text = tr("PAUSE_MUSIC_ON" if arena.score.enabled else "PAUSE_MUSIC_OFF")
	var lv := SeQuality.level()
	_quality.text = tr("PAUSE_QUALITY") % SeQuality.NAMES[lv]
	if SeQuality.needs_restart(lv):
		_quality.text += " " + tr("PAUSE_RESTART_NEEDED")


func _exit_tree() -> void:
	if _owns_close:
		get_tree().auto_accept_quit = true


func _notification(what: int) -> void:
	if not _owns_close or _closing:
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game.call_deferred()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and arena.entrance == null and arena.result == "":
		for s in arena.seats:
			s.buffer.clear()
		open()


## Die Audioausgabe verarbeitet das Stoppen asynchron. Während der kurzen
## Abblende bleibt der Baum aktiv, damit der Mixer seine Streams freigibt.
func quit_game() -> void:
	if _closing:
		return
	_closing = true
	var tree := get_tree()
	tree.paused = true
	arena.score.stop()
	var sounds := get_node_or_null("/root/Sfx")
	if sounds != null:
		sounds.call("stop_all")
	var fade := ColorRect.new()
	fade.color = Color(SeLook.INK, 0.0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fade)
	_menu.hide()
	show()
	var tween := create_tween().set_ignore_time_scale(true)
	tween.tween_property(fade, "color:a", 1.0, 0.22)
	await tween.finished
	tree.quit()
