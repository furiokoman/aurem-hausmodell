class_name Smoke
extends CPUParticles3D
## Dunkler Leerenrauch, wenn ein Gegner erscheint oder zerfällt.

static var _ball: ArrayMesh


static func puff(root: Node3D, at: Vector3) -> void:
	if root == null:
		return
	var s := Smoke.new()
	root.add_child(s)
	s.global_position = at
	s.restart()


func _init() -> void:
	if _ball == null:
		_ball = Kit.ball(0.17)
		_ball.surface_set_material(0, Kit.toon(Color(0.16, 0.06, 0.2), 0.0, 0.0, 1.0))
	mesh = _ball
	emitting = false
	one_shot = true
	amount = 26
	lifetime = 0.8
	explosiveness = 0.85
	emission_shape = EMISSION_SHAPE_SPHERE
	emission_sphere_radius = 0.45
	direction = Vector3.UP
	spread = 70.0
	gravity = Vector3(0, 1.5, 0)
	initial_velocity_min = 0.6
	initial_velocity_max = 2.2
	var c := Curve.new()
	c.add_point(Vector2(0, 0.7))
	c.add_point(Vector2(0.2, 1.0))
	c.add_point(Vector2(1, 0))
	scale_amount_curve = c
	finished.connect(queue_free)
