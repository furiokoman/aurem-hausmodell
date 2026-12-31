extends Node3D
## Druckwelle einer Explosion, eines Hiebs oder des Willens (Lihins Wille).
## Der Schaden steht in den Regeln, hier ist nur zu sehen, wie weit es reicht.
## Aussehen: scripts/fx/wucht.gd.

var gp := Vector2.ZERO:
	set(v):
		gp = v
		position = Flat.at(v)
var radius := 120.0
var color := Color.WHITE
var thick := false          # der Wille: große Kuppel
var small := false          # nur ein leichter Stoß, ohne Feuer


func _ready() -> void:
	var r := radius / Flat.PX
	if thick:
		Wucht.wave(global_position, r, color)
	else:
		Wucht.blast(global_position, r, color, not small)
	queue_free()
