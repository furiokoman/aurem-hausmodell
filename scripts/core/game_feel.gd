extends Node
## Autoload "GameFeel": Wucht an einer Stelle.
##
##   GameFeel.hitstop(0.05)              # Spiel kurz einfrieren
##   GameFeel.shake(0.2)                 # Kamera wackeln (Meter)
##   GameFeel.number(pos, 42, true)      # Schadenszahl
##   GameFeel.text(pos, "PARIERT", farbe)
##   GameFeel.spark(pos, richtung, farbe)

const HitSpark := preload("res://scripts/fx/hit_spark.gd")
const FloatingText := preload("res://scripts/fx/floating_text.gd")

var fx_root: Node3D
var camera: Node
var player: Player

var _token := 0
var _until := 0


func hitstop(duration: float) -> void:
	var until := Time.get_ticks_msec() + int(duration * 1000.0)
	if until <= _until:
		return
	_until = until
	_token += 1
	var token := _token
	Engine.time_scale = 0.0
	await get_tree().create_timer(duration, true, false, true).timeout
	if token == _token:
		Engine.time_scale = 1.0


func shake(strength: float) -> void:
	if is_instance_valid(camera):
		camera.add_shake(strength)


func number(pos: Vector3, amount: float, crit := false) -> void:
	text(pos, str(roundi(amount)), Color(1.0, 0.78, 0.3) if crit else Color(1, 1, 1), 1.45 if crit else 1.0)


func text(pos: Vector3, what: String, color: Color, size := 1.0) -> void:
	if is_instance_valid(fx_root):
		var t := FloatingText.new()
		t.setup(what, color, size)
		fx_root.add_child(t)
		t.global_position = pos + Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2))


func spark(pos: Vector3, dir: Vector3, color: Color, size := 1.0) -> void:
	if is_instance_valid(fx_root):
		var s := HitSpark.new()
		s.setup(dir, color, size)
		fx_root.add_child(s)
		s.global_position = pos
