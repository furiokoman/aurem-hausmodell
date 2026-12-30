extends Node
## Autoload "Updater": sucht nach einem neueren Build und lädt ihn.
##
## GitHub Actions schreibt vor jedem Export res://build_info.gd (SHA, BUILD)
## und legt neben den Build im Release "pc-latest" eine version.json. Ist deren
## Nummer höher als unsere, lädt SelfUpdate den Build im Hintergrund und
## tauscht ihn beim Beenden aus. Der Knopf im Pausenmenü (ui/hud.gd) startet
## sofort neu. Im Editor gibt es keine build_info.gd, dann wird nie gesucht.

signal changed

const BUILD_INFO := "res://build_info.gd"
const VERSION_URL := "https://github.com/furiokoman/aurem-hausmodell/releases/download/pc-latest/version.json"
const CHECK_EVERY := 600.0   # Sekunden

var sha := ""
var build := 0
var pc: SelfUpdate

var _http: HTTPRequest
var _wait := 3.0
var _busy := false
var _shown := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if ResourceLoader.exists(BUILD_INFO):
		var info = load(BUILD_INFO)
		sha = String(info.SHA)
		build = int(info.BUILD)
		print("Aurem im Hausmodell, Build ", build)
	if sha == "" or not SelfUpdate.wanted():
		set_process(false)
		return
	pc = SelfUpdate.new()
	add_child(pc)
	_http = HTTPRequest.new()
	_http.timeout = 15.0
	add_child(_http)
	_http.request_completed.connect(_on_checked)


func _process(delta: float) -> void:
	# Echte Zeit: Bei Treffern steht die Spielzeit kurz still.
	_wait -= delta if delta > 0.0 else 0.016
	if _wait <= 0.0 and not _busy and pc.state == SelfUpdate.State.IDLE:
		_wait = CHECK_EVERY
		pc.clean()
		var url := OS.get_environment("AUREM_UPDATE_URL")   # tests/run_update.sh
		if url == "":
			url = VERSION_URL
		_busy = _http.request(url + "?t=%d" % Time.get_unix_time_from_system()) == OK
	if pc.state != _shown:
		_shown = pc.state
		changed.emit()
	if pc.state == SelfUpdate.State.READY and OS.get_environment("AUREM_UPDATE_URL") != "":
		apply()   # Update-Test: niemand da, der den Knopf drückt


func ready_to_apply() -> bool:
	return pc != null and pc.state in [SelfUpdate.State.READY, SelfUpdate.State.MANUAL]


func text() -> String:
	if sha == "":
		return "Lokaler Build"
	var t := "Build %d (%s)" % [build, sha.left(7)]
	if pc and pc.state == SelfUpdate.State.LOADING:
		t += "  ·  Update wird geladen, %d %%" % pc.percent()
	elif pc and pc.state == SelfUpdate.State.READY:
		t += "  ·  Update bereit, wird beim Beenden installiert"
	elif pc and pc.state == SelfUpdate.State.MANUAL:
		t += "  ·  Update verfügbar"
	return t


func apply() -> void:
	if pc.state == SelfUpdate.State.READY:
		pc.restart = true
		get_tree().quit()
	elif pc.state == SelfUpdate.State.MANUAL:
		pc.open_download_page()


func _on_checked(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_busy = false
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	var data = JSON.parse_string(body.get_string_from_utf8())
	if data is Dictionary:
		var entry = data.get(SelfUpdate.build_name())
		# Nur vorwärts, nie zurück auf einen älteren Build.
		if int(data.get("build", 0)) > build and entry is Dictionary:
			pc.download(entry)
