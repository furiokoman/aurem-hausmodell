extends "res://scripts/player/aura_blatt.gd"
## Das Aufladen vor den Händen, in Schussrichtung geneigt.


func _process(_delta: float) -> void:
	visible = p.skills != null and p.skills.charge_t >= 0.0
	if visible:
		rot = -p.skills.aim * p._facing
		queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2(0, 48))
	_draw_charge(p._facing)
