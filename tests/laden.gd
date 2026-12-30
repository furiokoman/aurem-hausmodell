extends Node
## Lädt alle Skripte, damit Fehler beim Übersetzen auffallen.
func _ready() -> void:
	for d: String in ["res://data", "res://scripts"]:
		_dir(d)
	get_tree().quit()

func _dir(d: String) -> void:
	for f in DirAccess.get_files_at(d):
		if f.ends_with(".gd"):
			var s = load(d + "/" + f)
			if s == null or not s.can_instantiate():
				print("KAPUTT ", d, "/", f)
	for q in DirAccess.get_directories_at(d):
		_dir(d + "/" + q)
