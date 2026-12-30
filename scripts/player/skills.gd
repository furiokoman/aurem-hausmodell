class_name Skills
## Die fünf Pfade. Werte stehen in data/kapitel.gd (SKILLS).


static func use(p: Player, id: String) -> bool:
	var d: Dictionary = Kapitel.SKILLS[id]
	if not Game.has_skill(id) or p.state not in [Player.State.NORMAL, Player.State.ATTACK, Player.State.GLIDE] or p.broken > 0.0:
		return false
	if p.cooldowns.get(id, 0.0) > 0.0 or p.energy < d.cost:
		Sfx.play("no")
		return false
	p.energy -= d.cost
	p.cooldowns[id] = d.cd
	var dir := aim(p)
	var flat := Vector3(dir.x, 0, dir.z)
	if flat.length() > 0.1:
		p.rotation.y = atan2(-flat.x, -flat.z)
	p.look.hit_flash(d.color, 0.7)
	match id:
		"schnitt":
			Geschoss.fire(p, p.center() + dir * 0.8, dir * 26.0, {"damage": 30.0 * p.power(), "color": d.color, "pierce": true, "size": 1.3, "life": 1.3, "shape": "sichel"})
			Sfx.play("swing", 0.6)
		"wille":
			p.rage = 9.0
			p._iframes = maxf(p._iframes, 0.5)
			Warnkreis.wave(p.global_position, 11.0, 0.45, d.color)
			for e: Enemy in p.get_tree().get_nodes_in_group("enemies"):
				if e.is_alive() and e.global_position.distance_to(p.global_position) < 11.0:
					e.take_hit(8.0 * p.power(), (e.global_position - p.global_position).normalized() * 7.0 + Vector3.UP * 3.0)
					e.stun(1.0 if e is Boss else 2.6)
			GameFeel.shake(0.35)
			Sfx.play("explosion", 0.8)
		"lanze":
			_beam(p, dir, d.color)
		"mahlstrom":
			Geschoss.fire(p, p.center() + dir * 1.2, dir * 6.0, {"damage": 7.0 * p.power(), "color": d.color, "tick": 0.18, "pull": 6.0, "pierce": true,
				"size": 1.1, "life": 2.4, "shape": "wirbel", "blast": 34.0 * p.power()})
			Sfx.play("dash", 0.6)
		"schatten":
			for s: float in [-1.0, 1.0]:
				Schatten.spawn(p, p.global_position + p.global_basis.x * s * 1.3)
			Sfx.play("dash", 0.8)
	return true


## Zum anvisierten Gegner, sonst zum passendsten vor der Kamera.
static func aim(p: Player) -> Vector3:
	var foe := p.lock_target
	var view := Vector3.FORWARD.rotated(Vector3.UP, p.camera.yaw) if p.camera else p.facing()
	if foe == null or not is_instance_valid(foe):
		foe = p._nearest_enemy(26.0, 28.0, view)
	if foe and is_instance_valid(foe):
		return (foe.center() - p.center()).normalized()
	return view


static func _beam(p: Player, dir: Vector3, color: Color) -> void:
	var from := p.center() + dir * 0.7
	var length := 30.0
	var ray := PhysicsRayQueryParameters3D.create(from, from + dir * length, 1)
	var hit := p.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit:
		length = from.distance_to(hit.position)
		GameFeel.spark(hit.position, -dir, color, 2.0)
	for e: Enemy in p.get_tree().get_nodes_in_group("enemies"):
		if not e.is_alive():
			continue
		var along := clampf((e.center() - from).dot(dir), 0.0, length)
		if (from + dir * along).distance_to(e.center()) < 1.1 + e.radius:
			e.take_hit(62.0 * p.power(), dir * 9.0 + Vector3.UP * 2.0, true)
	var m := CylinderMesh.new()
	m.top_radius = 0.42
	m.bottom_radius = 0.30
	m.height = length
	for q: Array in [[1.0, Color(color, 0.55)], [0.45, Color(1, 1, 0.92, 0.95)]]:
		var b := Kit.part(GameFeel.fx_root, m, Kit.light(q[1]))
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var up := dir
		var x := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
		b.global_transform = Transform3D(Basis(x * q[0], up, x.cross(up) * q[0]), from + dir * length * 0.5)
		var t := b.create_tween()
		t.tween_property(b, "scale", Vector3(0.02, 1, 0.02), 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		t.tween_callback(b.queue_free)
	GameFeel.shake(0.4)
	GameFeel.hitstop(0.06)
	Sfx.play("beam", 1.0)
