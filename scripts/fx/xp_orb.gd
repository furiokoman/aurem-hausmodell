extends Blatt
## XP / essence orb dropped by enemies. Pops out, falls to the ground, and is
## pulled to the player once inside the magnet radius.

signal collected(amount: int)

var amount := 1
## A Glutsplitter instead of essence.
var ember := false
var vel := Vector2.ZERO
var _t := 0.0
var _pulled := false


func _ready() -> void:
	aim_axis(Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU))
	vel = Vector2(randf_range(-160, 160), randf_range(-420, -260))


func pull() -> void:
	_pulled = true
	_t = maxf(_t, 0.35)


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	_t += delta
	see()
	var player = get_tree().get_first_node_in_group("player")
	if player and player.is_alive():
		var to: Vector3 = player.center3() - global_position
		var dist := to.length() * PX
		if _t > 0.35 and (dist < player.stat("magnet") or _pulled):
			_pulled = true
			global_position += to.normalized() * minf((500.0 + _t * 400.0) / PX * delta, to.length())
			if dist < 24.0:
				collected.emit(amount)
				queue_free()
				return
	if not _pulled:
		vel.y += 1400.0 * delta
		vel.x = move_toward(vel.x, 0.0, 200.0 * delta)
		var was := global_position
		gp += vel * delta
		if vel.y > 0.0 or Engine.get_physics_frames() % 4 == 0:
			var gy := MapGen.floor_at(gp.x, gp.y - 40.0) - 10.0
			if gp.y > gy and vel.y > 0.0:
				gp.y = gy
				vel.y = -vel.y * 0.3
		if not Flat.clear(was, global_position):
			global_position = was
			vel.x = -vel.x
	queue_redraw()


func _draw() -> void:
	var r := 6.0 + minf(amount, 10) * 0.6
	var pulse := 1.0 + sin(_t * 10.0) * 0.15
	if ember:
		draw_circle(Vector2.ZERO, 13.0 * pulse, Color(EconomyData.EMBER, 0.2))
		draw_set_transform(Vector2.ZERO, sin(_t * 3.0) * 0.4)
		draw_colored_polygon(PackedVector2Array([Vector2(0, -10), Vector2(6, -1), Vector2(1, 9), Vector2(-6, 2)]), EconomyData.EMBER)
		draw_colored_polygon(PackedVector2Array([Vector2(0, -10), Vector2(1, 9), Vector2(-6, 2)]), Color(1.0, 0.82, 0.5))
		draw_set_transform(Vector2.ZERO)
		return
	draw_circle(Vector2.ZERO, r * 2.0 * pulse, Color(0.4, 1.0, 0.7, 0.2))
	draw_circle(Vector2.ZERO, r, Color(0.5, 1.0, 0.75))
	draw_circle(Vector2(-r * 0.3, -r * 0.3), r * 0.35, Color(1, 1, 1, 0.9))
