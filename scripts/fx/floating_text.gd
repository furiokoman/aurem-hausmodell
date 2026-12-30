extends Label3D
## Schadenszahl oder Wort, steigt auf und verblasst.

var _t := 0.0
## Worte bleiben länger stehen als Zahlen.
var slow := false


func setup(what: String, color: Color, size: float) -> void:
	text = what
	modulate = color
	font_size = int(64 * size)
	outline_size = int(18 * size)
	outline_modulate = Color(0.04, 0.03, 0.08)
	pixel_size = 0.006
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true
	render_priority = 10
	outline_render_priority = 9


func _process(delta: float) -> void:
	_t += delta * (0.6 if slow else 1.0)
	position.y += (2.2 - _t * 2.4) * delta
	scale = Vector3.ONE * (1.0 + 0.6 * maxf(0.0, 1.0 - _t / 0.12))
	modulate.a = clampf((0.75 - _t) / 0.25, 0.0, 1.0)
	outline_modulate.a = modulate.a
	if _t > 0.75:
		queue_free()
