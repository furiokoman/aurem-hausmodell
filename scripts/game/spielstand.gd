extends Node
## Autoload "Game": Fortschritt der Wacht und Speichern.

signal changed
signal level_up

const PATH := "user://spielstand.json"
const WEAPONS := ["Ordensklinge", "Eisenklinge", "Stahlklinge", "Glutschwert", "Flutklinge", "Himmelsklinge"]
const BELT_MAX := 8

var fresh := true
var chapter := 0          # Nummer in Kapitel.LIST, danach 5
var talked := false       # Oda hat das Kapitel erklärt
var cleared := {}         # besiegte Lager
var bosses := 0
var level := 1
var xp := 0.0
var ember := 0
var steel := 0
var weapon := 0
var belt := 3
var potions := 3
var skills: Array = []
var fires := {"kamin": true}
var chests := {}
var feathers := {}
var tilo := 0             # 0 offen, 1 angenommen, 2 fertig
var tilo_camps := {}
var last_fire := "kamin"
var playtime := 0.0
var options := {"mouse": 1.0, "music": 0.6, "sfx": 0.8, "full": true, "shadows": true, "grass": true}
var persist := true       # Tests schalten das Speichern ab


func _enter_tree() -> void:
	load_file()


func max_hp() -> float:
	return 100.0 + 12.0 * (level - 1)


func damage_mult() -> float:
	return 1.0 + 0.09 * (level - 1) + 0.16 * weapon


func max_stamina() -> float:
	return 100.0 + 15.0 * int(feathers.size() / 3.0)


func xp_need() -> float:
	return roundf(45.0 * pow(level, 1.4))


func add_xp(amount: float) -> void:
	xp += amount
	var up := false
	while xp >= xp_need():
		xp -= xp_need()
		level += 1
		up = true
	if up:
		level_up.emit()
	changed.emit()


func weapon_price() -> Array:
	return [60 + 90 * weapon * (weapon + 1), 2 + weapon * 2]   # Glut, Glutstahl


func has_skill(id: String) -> bool:
	return id in skills


const KEEP := ["chapter", "talked", "cleared", "bosses", "level", "xp", "ember", "steel", "weapon", "belt", "potions",
	"skills", "fires", "chests", "feathers", "tilo", "tilo_camps", "last_fire", "playtime", "options"]


func save() -> void:
	if not persist:
		return
	var d := {}
	for k: String in KEEP:
		d[k] = get(k)
	# Erst daneben schreiben: Ein Absturz mittendrin kostet so keinen Spielstand.
	var f := FileAccess.open(PATH + ".neu", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(d))
	f.close()
	DirAccess.rename_absolute(PATH + ".neu", PATH)
	fresh = false


func load_file() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not d is Dictionary:
		return
	for k: String in KEEP:
		if d.has(k) and typeof(d[k]) in [typeof(get(k)), TYPE_FLOAT, TYPE_INT]:
			if k == "options":
				options.merge(d.options, true)
			elif get(k) is int:
				set(k, int(d[k]))
			else:
				set(k, d[k])
	fresh = d.get("playtime", 0.0) < 1.0


func reset() -> void:
	var keep := options.duplicate()
	var new: Node = get_script().new()
	for k: String in KEEP:
		set(k, new.get(k))
	new.free()
	options = keep
	fresh = true
	changed.emit()
