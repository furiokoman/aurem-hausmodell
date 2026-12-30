class_name SelfUpdate
extends Node
## Hält die Windows-Version aktuell. Übernommen aus dem 2D-Spiel. Kind des
## Autoloads "Updater", der herausfindet, ob es einen neueren Build gibt.
##
##   1. download() lädt das Zip des neuen Builds im Hintergrund neben das
##      laufende Spiel ("AuremHaus.exe.download") und prüft die SHA-256-Summe.
##   2. Ein Thread entpackt daraus das Spiel nach "AuremHaus.exe.new".
##   3. Beim Beenden tauschen die Dateien den Platz. Ein laufendes Programm
##      lässt sich unter Windows nicht überschreiben, aber umbenennen: Das alte
##      wird "AuremHaus.exe.old", der nächste Start löscht es.
##
## Darf das Spiel nicht in seinen Ordner schreiben, wird `state` MANUAL, und
## der Knopf öffnet stattdessen den Download im Browser.

enum State { IDLE, LOADING, READY, MANUAL }

var state := State.IDLE
## Neue Version nach dem Beenden gleich starten (Knopf gedrückt).
var restart := false

var _exe := OS.get_executable_path()
var _http: HTTPRequest
var _thread: Thread
var _build: Dictionary   # der Eintrag aus version.json, siehe tools/version.py


## Aktualisiert sich diese Kopie selbst? Im Editor nicht.
static func wanted() -> bool:
	if not OS.has_feature("pc") or OS.has_feature("web") or OS.has_feature("editor"):
		return false
	# Ohne Fenster ist es ein Test. Nur der Update-Test will Updates.
	return DisplayServer.get_name() != "headless" or OS.get_environment("AUREM_UPDATE_URL") != ""


## Welcher Eintrag in version.json zu dieser Kopie gehört.
static func build_name() -> String:
	return ("windows" if OS.has_feature("windows") else "linux")


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.use_threads = true
	_http.timeout = 1800.0
	add_child(_http)
	_http.request_completed.connect(_on_downloaded)


## Reste des letzten Updates. Das alte Spiel braucht evtl. noch einen Moment.
func clean() -> void:
	for ending: String in [".old", ".download"]:
		if state != State.LOADING and FileAccess.file_exists(_exe + ending):
			DirAccess.remove_absolute(_exe + ending)


func download(entry: Dictionary) -> void:
	if state == State.LOADING or state == State.READY:
		return
	_build = entry
	# Direkt aus dem Zip gestartet: Windows nutzt dann eine Wegwerf-Kopie.
	if _exe.get_base_dir().to_lower().contains(".zip"):
		state = State.MANUAL
		return
	state = State.LOADING
	_http.download_file = _exe + ".download"
	if _http.request(String(entry.get("url", ""))) != OK:
		state = State.IDLE


## 0 bis 100
func percent() -> int:
	var size := int(_build.get("size", 0))
	return clampi(int(100.0 * _http.get_downloaded_bytes() / size), 0, 100) if size > 0 else 0


func open_download_page() -> void:
	OS.shell_open(String(_build.get("url", "")))


func _on_downloaded(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_DOWNLOAD_FILE_CANT_OPEN or result == HTTPRequest.RESULT_DOWNLOAD_FILE_WRITE_ERROR:
		_finish(State.MANUAL)
	elif result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_finish(State.IDLE)   # keine Verbindung: Updater versucht es später wieder
	else:
		_thread = Thread.new()
		_thread.start(_unpack)


## (Thread) Prüft den Download und legt das neue Spiel neben das alte.
func _unpack() -> void:
	var zip_path := _exe + ".download"
	var new_path := _exe + ".new"
	var done := State.IDLE
	if FileAccess.get_sha256(zip_path) == String(_build.get("sha256", "")):
		var zip := ZIPReader.new()
		if zip.open(zip_path) == OK:
			var data := zip.read_file(String(_build.get("file", "")))
			zip.close()
			var file := FileAccess.open(new_path, FileAccess.WRITE)
			var written := file != null and not data.is_empty() and file.store_buffer(data)
			if file:
				file.close()
			if written and FileAccess.get_sha256(new_path) == String(_build.get("file_sha256", "")):
				if not OS.has_feature("windows"):
					FileAccess.set_unix_permissions(new_path, FileAccess.get_unix_permissions(_exe))
				done = State.READY
			else:
				done = State.MANUAL   # Platte voll oder gesperrt
				DirAccess.remove_absolute(new_path)
	DirAccess.remove_absolute(zip_path)
	_finish.call_deferred(done)


func _finish(new_state: State) -> void:
	if _thread:
		_thread.wait_to_finish()
		_thread = null
	state = new_state


func _notification(what: int) -> void:
	# Der letzte Moment des Spiels: es wird nichts mehr geladen.
	if what == NOTIFICATION_PREDELETE:
		if _thread:
			_thread.wait_to_finish()
		if state == State.READY:
			_install()


func _install() -> void:
	var old_path := _exe + ".old"
	if FileAccess.file_exists(old_path):
		DirAccess.remove_absolute(old_path)
	if DirAccess.rename_absolute(_exe, old_path) == OK:
		if DirAccess.rename_absolute(_exe + ".new", _exe) != OK:
			DirAccess.rename_absolute(old_path, _exe)
	if restart:
		var args := OS.get_cmdline_args()
		if DisplayServer.get_name() == "headless":
			args = PackedStringArray(["--headless", "--quit-after", "2000"])   # Update-Test
		OS.create_process(_exe, args)
