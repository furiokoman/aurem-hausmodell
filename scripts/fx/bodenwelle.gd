class_name Bodenwelle
extends Blatt
## Welle am Boden, die von einem Punkt nach allen Seiten läuft. Wer springt
## oder fliegt, dem tut sie nichts. (Im 2D-Spiel: zwei Wellen, links und rechts.)

var speed := 480.0
var damage := 10
var reach := 760.0
var _t := 0.0
var _met: Array = []


func _ready() -> void:
	flat_mode = "boden"


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	_t += delta
	var r := (40.0 + speed * _t) / PX
	if r * PX > reach:
		queue_free()
		return
	queue_redraw()
	for pl in get_tree().get_nodes_in_group("targets"):
		if pl in _met or not pl.is_alive():
			continue
		var d: Vector3 = pl.global_position - global_position
		var high := d.y
		d.y = 0.0
		if absf(d.length() - r) < 0.55 and high < 0.9 and high > -1.5:
			_met.append(pl)
			var old := Flat.burst(Vector2.ZERO if false else gp)
			pl.take_hit(damage, Vector2(300.0 * (1.0 if pl.gp.x >= gp.x else -1.0), -350.0))
			Flat.leave(old)


func _draw() -> void:
	var r := 40.0 + speed * _t
	var a := clampf((reach - r) / 160.0, 0.0, 1.0)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 56, Color(0.95, 0.35, 0.4, 0.85 * a), 26.0)
	draw_arc(Vector2.ZERO, r + 9.0, 0.0, TAU, 56, Color(1.0, 0.85, 0.8, 0.95 * a), 7.0)
	draw_arc(Vector2.ZERO, maxf(4.0, r - 34.0), 0.0, TAU, 48, Color(0.95, 0.3, 0.4, 0.3 * a), 34.0)
