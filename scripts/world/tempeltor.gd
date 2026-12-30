extends Node3D
## Wooden temple gate of the prologue: closed it blocks the lane; it opens
## when the lesson before it is done, or bursts (Mahlstrom).

const HALF := 1.7
const H := 4.2

var _opening := false
var _body: StaticBody3D
var _door: Node3D


func _ready() -> void:
	var red := Kit.toon(Color(0.62, 0.2, 0.15))
	var wood := Kit.toon(Color(0.36, 0.25, 0.17))
	var dark := Kit.toon(Color(0.24, 0.16, 0.12))
	for s: float in [-1.0, 1.0]:
		Kit.part(self, Kit.box(Vector3(0.34, H, 0.34)), red, Vector3(0, H * 0.5, s * HALF))
		Kit.part(self, Kit.box(Vector3(0.6, 0.3, 0.6)), dark, Vector3(0, 0.15, s * HALF))
		# Niedrige Flügel, damit man die Bahn nicht verliert.
		Kit.part(self, Kit.box(Vector3(0.16, 1.1, 3.4)), wood, Vector3(0, 0.55, s * (HALF + 1.9)))
	Kit.part(self, Kit.box(Vector3(0.44, 0.34, HALF * 2.0 + 1.6)), red, Vector3(0, H, 0))
	Kit.part(self, Kit.box(Vector3(1.3, 0.2, HALF * 2.0 + 2.4)), dark, Vector3(0, H + 0.36, 0))
	_door = Node3D.new()
	add_child(_door)
	for i in 6:
		Kit.part(_door, Kit.box(Vector3(0.14, H - 0.3, HALF * 2.0 / 6.0 - 0.03)), wood, Vector3(0, H * 0.5 - 0.1, -HALF + (i + 0.5) * HALF * 2.0 / 6.0))
	for y: float in [1.0, 2.9]:
		Kit.part(_door, Kit.box(Vector3(0.2, 0.2, HALF * 2.0)), dark, Vector3(0, y, 0))
	_body = StaticBody3D.new()
	_body.collision_layer = 8   # hält Figuren, Licht geht durch (Lektion Sonnenlanze)
	_body.collision_mask = 0
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(0.4, 9.0, HALF * 2.0 + 7.6)
	c.shape = b
	c.position.y = 4.5
	_body.add_child(c)
	add_child(_body)


func open(burst := false, at_once := false) -> void:
	if _opening:
		return
	_opening = true
	_body.queue_free()
	if at_once:
		_door.visible = false
		return
	if burst:
		Sfx.play("explosion", 0.9)
		GameFeel.shake(8.0)
		for i in 4:
			GameFeel.hit_spark(Flat.see(global_position) + Vector2(0, -30 - i * 40), 1.0, Color(0.7, 0.5, 0.3), 1.8)
		var t := create_tween().set_parallel()
		for p: Node3D in _door.get_children():
			t.tween_property(p, "position", p.position * Vector3(1, 0, 1.6) + Vector3(randf_range(1.0, 3.0), 0.1, 0), 0.5).set_ease(Tween.EASE_OUT)
			t.tween_property(p, "rotation", Vector3(randf() * 2.0, randf() * 3.0, PI * 0.5), 0.5)
	else:
		Sfx.play("swing", 0.5)
		create_tween().tween_property(_door, "position:y", H - 0.5, 0.7)
