class_name SeQuality
extends RefCounted
## Grafikstufen: 0 niedrig, 1 mittel, 2 hoch. Ohne gespeicherte Wahl: eingebaute Grafik (Laptop) → mittel, sonst hoch.
## F10 wechselt im Spiel, gespeichert in user://grafik.cfg.
## Gemessen auf Ryzen 5 4650U (Vega, 1280×720): hoch ≈ 29, mittel ≈ 57, niedrig ≈ 68 Bilder/s.

const NAMES: Array[String] = ["niedrig", "mittel", "hoch"]
const FILE := "user://grafik.cfg"


static func auto() -> int:
	return 1 if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU else 2


static func level() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(FILE) == OK:
		var v := int(cfg.get_value("grafik", "stufe", -1))
		if v >= 0 and v < NAMES.size():
			return v
	return auto()


static func save(lv: int) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("grafik", "stufe", lv)
	cfg.save(FILE)


## Stufe auf Bild, Umgebung und Sonne anwenden. Teuer sind auf schwacher Grafik vor allem Volumen-Staub, SSIL, SSAO
## und MSAA; mittel/niedrig rechnen in kleinerer Auflösung und skalieren mit FSR hoch.
static func apply(vp: Viewport, e: Environment, sun: DirectionalLight3D, lv: int) -> void:
	var high := lv >= 2
	e.ssil_enabled = high
	e.ssao_enabled = high
	e.volumetric_fog_enabled = high
	e.glow_enabled = lv >= 1
	# ohne Volumen-Staub etwas mehr einfacher Dunst, damit die Tiefe bleibt
	e.fog_density = 0.003 if high else 0.0045
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if lv == 0 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 30.0 if lv == 0 else 40.0
	if vp == null:
		return
	vp.msaa_3d = Viewport.MSAA_2X if high else Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if high else Viewport.SCREEN_SPACE_AA_FXAA
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if high else Viewport.SCALING_3D_MODE_FSR
	vp.scaling_3d_scale = [0.67, 0.75, 1.0][lv] as float
