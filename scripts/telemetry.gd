extends Node
## Playtest-Telemetrie (nur lokal, nichts wird gesendet): Sitzungen, Tode, Siege, Brüche, Geschenke, Leerlauf als CSV in
## user://playtest.csv – für den Spieltest mit 5 Leuten (docs/spieltest.md).

const PATH := "user://playtest.csv"
var session := ""


func _ready() -> void:
	session = "%d" % Time.get_unix_time_from_system()
	if not FileAccess.file_exists(PATH):
		var f := FileAccess.open(PATH, FileAccess.WRITE)
		if f != null:
			f.store_csv_line(PackedStringArray(["session", "zeit", "ereignis", "detail"]))


func log_event(event: String, detail: String, t: float) -> void:
	var f := FileAccess.open(PATH, FileAccess.READ_WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_csv_line(PackedStringArray([session, "%.2f" % t, event, detail]))
