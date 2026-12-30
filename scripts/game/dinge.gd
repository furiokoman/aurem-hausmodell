class_name Dinge
## Wachfeuer, Truhen, Siegelsteine und Miras Federn.


static func flame(root: Node3D, at: Vector3, size: float) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.center_offset = Vector3(0, 0.5, 0)
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/fire.gdshader")
	var f := Kit.part(root, q, m, at)
	f.scale = Vector3(size * 0.8, size, 1)
	f.set_instance_shader_parameter("seed", randf() * 50.0)
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return f


class Fire extends Node3D:
	var id := ""
	var title := ""
	var lit := false
	var _flames := Node3D.new()
	var _light := OmniLight3D.new()
	var _t := randf() * 9.0

	func _ready() -> void:
		var stone := Kit.toon(Color(0.5, 0.48, 0.52), 0.0, 0.012)
		var wood := Kit.toon(Color(0.36, 0.22, 0.14), 0.0, 0.012)
		for i in 9:
			var a := TAU * i / 9.0
			Kit.part(self, Kit.ball(0.17, 0.7), stone, Vector3(sin(a) * 0.72, 0.06, cos(a) * 0.72))
		for i in 4:
			Kit.part(self, Kit.loft([[Vector3(0, -0.55, 0), 0.07, 0.07], [Vector3(0, 0.55, 0), 0.06, 0.06]], 8), wood, Vector3(0, 0.18, 0), Vector3(72, i * 45, 0))
		add_child(_flames)
		for i in 3:
			Dinge.flame(_flames, Vector3((i - 1) * 0.2, 0.1, (i % 2) * 0.2 - 0.1), 1.5 - absf(i - 1) * 0.4)
		_light.light_color = Color(1.0, 0.6, 0.28)
		_light.omni_range = 13.0
		_light.position.y = 1.4
		add_child(_light)
		light(lit)

	func light(on: bool) -> void:
		lit = on
		_flames.visible = on
		_light.visible = on

	func _process(delta: float) -> void:
		_t += delta
		_light.light_energy = 1.7 + sin(_t * 11.0) * 0.15 + sin(_t * 23.7) * 0.1


class Chest extends Node3D:
	var data := {}
	var open := false
	var _lid: Node3D
	var _glow: MeshInstance3D

	func _ready() -> void:
		var wood := Kit.toon(Color(0.45, 0.27, 0.17), 0.0, 0.014)
		var gold := Kit.toon(Color(0.92, 0.72, 0.32), 0.25, 0.01)
		Kit.part(self, Kit.box(Vector3(1.0, 0.5, 0.66)), wood, Vector3(0, 0.25, 0))
		for x: float in [-0.4, 0.4]:
			Kit.part(self, Kit.box(Vector3(0.09, 0.52, 0.70)), gold, Vector3(x, 0.26, 0))
		_lid = Kit.joint(self, Vector3(0, 0.5, 0.33))
		Kit.part(_lid, Kit.box(Vector3(1.02, 0.2, 0.68)), wood, Vector3(0, 0.1, -0.33))
		for x: float in [-0.4, 0.4]:
			Kit.part(_lid, Kit.box(Vector3(0.09, 0.23, 0.72)), gold, Vector3(x, 0.1, -0.33))
		Kit.part(_lid, Kit.box(Vector3(0.16, 0.18, 0.06)), gold, Vector3(0, 0.02, -0.68))
		_glow = Kit.part(self, Kit.loft([[Vector3.ZERO, 0.16, 0.16], [Vector3(0, 7, 0), 0.04, 0.04]], 8), Kit.light(Color(1.0, 0.8, 0.35, 0.28)))
		_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if open:
			set_open(false)

	func set_open(animated := true) -> void:
		open = true
		_glow.hide()
		if animated:
			create_tween().tween_property(_lid, "rotation_degrees:x", 105.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			_lid.rotation_degrees.x = 105.0


class Feather extends Node3D:
	var id := ""
	var _t := randf() * 9.0
	var _f: Node3D

	func _ready() -> void:
		_f = Kit.joint(self, Vector3(0, 0.9, 0))
		var white := Kit.toon(Color(0.95, 0.93, 0.85), 0.5, 0.01)
		var tip := Kit.toon(Color(0.62, 0.42, 0.25), 0.3, 0.01)
		Kit.part(_f, Kit.loft([[Vector3(0, -0.5, 0), 0.015, 0.015], [Vector3(0, -0.2, 0), 0.10, 0.02], [Vector3(0, 0.2, 0), 0.13, 0.02], [Vector3(0, 0.42, 0), 0.08, 0.015]], 8), white)
		Kit.part(_f, Kit.spike(0.24, 0.08), tip, Vector3(0, 0.40, 0), Vector3.ZERO, Vector3(1, 1, 0.2))
		var glow := Kit.part(self, Kit.loft([[Vector3.ZERO, 0.3, 0.3], [Vector3(0, 5, 0), 0.05, 0.05]], 8), Kit.light(Color(0.6, 0.85, 1.0, 0.2)))
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	func _process(delta: float) -> void:
		_t += delta
		_f.rotation = Vector3(0.3, _t * 1.4, 0)
		_f.position.y = 0.95 + sin(_t * 2.0) * 0.12


class Stone extends Node3D:
	var color := Color.WHITE
	var ready_now := false
	var _t := 0.0
	var _core: Node3D
	var _mat: ShaderMaterial
	var _light := OmniLight3D.new()
	var _beam: MeshInstance3D

	func _ready() -> void:
		var stone := Kit.toon(Color(0.42, 0.41, 0.48), 0.0, 0.018)
		Kit.part(self, Kit.loft([[Vector3(0, 0, 0), 1.1, 1.1], [Vector3(0, 0.25, 0), 1.0, 1.0], [Vector3(0, 0.3, 0), 0.6, 0.6], [Vector3(0, 0.7, 0), 0.45, 0.45]], 8), stone)
		_core = Kit.joint(self, Vector3(0, 1.9, 0))
		_mat = Kit.toon(color, 0.8, 0.018)
		Kit.part(_core, Kit.loft([[Vector3(0, -0.8, 0), 0.0, 0.0], [Vector3(0, -0.1, 0), 0.42, 0.42], [Vector3(0, 0.25, 0), 0.38, 0.38], [Vector3(0, 0.85, 0), 0.0, 0.0]], 5), _mat)
		_light.light_color = color
		_light.omni_range = 9.0
		_light.position.y = 2.0
		add_child(_light)
		_beam = Kit.part(self, Kit.loft([[Vector3.ZERO, 0.5, 0.5], [Vector3(0, 24, 0), 0.25, 0.25]], 10), Kit.light(Color(color, 0.18)))
		_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	func _process(delta: float) -> void:
		_t += delta
		_core.rotation.y = _t * 0.8
		_core.position.y = 1.9 + sin(_t * 1.6) * 0.12
		var k := 1.0 if ready_now else 0.25
		_mat.set_shader_parameter("glow", k * (1.0 + sin(_t * 3.0) * 0.3))
		_light.light_energy = 1.6 * k
		_beam.visible = ready_now
