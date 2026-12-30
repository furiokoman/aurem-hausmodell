class_name Schatten
extends Player
## Schattenwacht: eine Kopie der Wacht, die zehn Sekunden mitkämpft.

const LIFE := 10.0

var _life := LIFE
var _brain := Brain.new()


static func spawn(p: Player, at: Vector3) -> void:
	var s := Schatten.new()
	s.is_clone = true
	s.inp = s._brain
	p.get_parent().add_child(s)
	s.global_position = at + Vector3.UP * 0.1
	s.rotation.y = p.rotation.y
	s.collision_layer = 0
	s.collision_mask = 1 | 8
	Smoke.puff(GameFeel.fx_root, at + Vector3.UP)


func _ready() -> void:
	super()
	for m in look.mats:
		m.set_shader_parameter("color", Color(0.24, 0.13, 0.42))
		m.set_shader_parameter("glow", 0.25)
		m.set_shader_parameter("rim", Color(0.75, 0.5, 1.0))
		m.set_shader_parameter("rim_strength", 1.2)


func _physics_process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		Smoke.puff(GameFeel.fx_root, global_position + Vector3.UP)
		queue_free()
		return
	var foe := _nearest_enemy(24.0, 180.0, facing())
	_brain.move = Vector2.ZERO
	if foe:
		var d := foe.global_position - global_position
		if Vector2(d.x, d.z).length() > 1.7 + foe.radius:
			_brain.move = Vector2(d.x, d.z).normalized()
			if is_on_wall() and is_on_floor():
				_brain.press("jump")
		elif Engine.get_physics_frames() % 9 == 0:
			_brain.press("attack")
	super(delta)


class Brain:
	var move := Vector2.ZERO
	var _tapped := {}

	func press(a: String) -> void:
		_tapped[a] = Engine.get_physics_frames()

	func is_action_just_pressed(a: String) -> bool:
		return _tapped.get(a, -1) == Engine.get_physics_frames()

	func is_action_pressed(a: String) -> bool:
		return a == "jump"

	func get_vector(_l: String, _r: String, _f: String, _b: String) -> Vector2:
		return move
