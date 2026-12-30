class_name Dinge
## Wachfeuer und die Truhen mit den geheimen Funden.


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
	var no := 0              # die wievielte der Stage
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


	## Aufgemacht wird im Vorbeigehen. Was sich nur einmal zu finden lohnt
	## (Erinnerung, Schub für eine Meisterung), ist nur beim ersten Mal drin;
	## Leben, Energie und XP gibt es jedes Mal.
	func _physics_process(_delta: float) -> void:
		var p: Node = get_tree().get_first_node_in_group("player")
		if open or p == null or not p.is_alive() or p.global_position.distance_to(global_position) > 1.6:
			return
		set_open()
		var rich := no == 1
		var first := GameState.find_secret(no)
		p.see()
		var at := Flat.see(global_position)
		var gold := Color(1.0, 0.83, 0.4)
		Sfx.play("levelup", 1.2)
		GameFeel.hit_spark(at + Vector2(0, -30), 0.0, gold, 3.0 if rich else 2.0)
		GameFeel.text_popup(at + Vector2(0, -70), "Geheimer Fund", gold)
		p.heal(p.stats.max_hp * (0.5 if rich else 0.3))
		p.add_energy(p.stats.max_energy)
		var main := get_tree().current_scene
		if not main.has_method("give_material"):
			return
		main._on_xp_collected(int(round((26.0 if rich else 14.0) * GameState.enemy_mult())))
		main.give_material(EconomyData.MATS_RICH if rich else EconomyData.MATS_TREASURE, at)
		if not first or not rich:
			return
		if (GameState.stage + no) % 3 == 0 and not StoryData.next_memory(GameState.stage, GameState.memories).is_empty():
			main.show_memory()
			return
		var m := GameState.best_mastery()
		if m != "":
			GameState.add_prof(m, int(MasteryData.prof_xp_for(GameState.prof_level(m)) * 0.5))
			GameFeel.text_popup(at + Vector2(0, -100), "Meisterung wächst", Color(0.7, 1.0, 0.75))
