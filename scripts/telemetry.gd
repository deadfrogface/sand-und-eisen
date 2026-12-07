extends Node
## Playtest-Telemetrie (nur lokal, nichts wird gesendet): Sitzungen, Tode, Siege, Brüche, Geschenke, Leerlauf als CSV in
## user://playtest.csv – für den Spieltest mit 5 Leuten (docs/spieltest.md).

const PATH := "user://playtest.csv"
var session := ""
var _file: FileAccess  # bleibt offen: Datei je Ereignis neu öffnen kostete bei Treffern spürbar Zeit (Virenscanner)


func _ready() -> void:
	session = "%d" % Time.get_unix_time_from_system()
	if not FileAccess.file_exists(PATH):
		var f := FileAccess.open(PATH, FileAccess.WRITE)
		if f != null:
			f.store_csv_line(PackedStringArray(["session", "zeit", "ereignis", "detail"]))


func log_event(event: String, detail: String, t: float) -> void:
	if _file == null:
		_file = FileAccess.open(PATH, FileAccess.READ_WRITE)
		if _file == null:
			return
		_file.seek_end()
	_file.store_csv_line(PackedStringArray([session, "%.2f" % t, event, detail]))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		if _file != null:
			_file.flush()
