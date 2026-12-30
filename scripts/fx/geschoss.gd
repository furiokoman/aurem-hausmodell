class_name Geschoss
extends Node3D
## Alles, was fliegt: Leerenschnitt, Mahlstrom, Pfeile und Kugeln der Masken.

var o := {}
var velocity := Vector3.ZERO
var shooter: Node3D
var hostile := false
var _t := 0.0
var _tick := 0.0
var _hit: Array = []
var _spin: Node3D

static var _meshes := {}


static func fire(who: Node3D, at: Vector3, speed: Vector3, options: Dictionary) -> Geschoss:
	var g := Geschoss.new()
	g.shooter = who
	g.hostile = who is Enemy
	g.velocity = speed
	g.o = options
	GameFeel.fx_root.add_child(g)
	g.global_position = at
	if speed.length() > 0.1:
		g.look_at(at + speed, Vector3.UP if absf(speed.normalized().y) < 0.95 else Vector3.RIGHT)
	return g


func _ready() -> void:
	var size: float = o.get("size", 0.3)
	var color: Color = o.color
	_spin = Node3D.new()
	add_child(_spin)
	match o.get("shape", "kugel"):
		"sichel":
			var m := MeshInstance3D.new()
			m.mesh = _crescent()
			m.material_override = Kit.light(color)
			m.scale = Vector3.ONE * size
			add_child(m)
			var m2 := MeshInstance3D.new()
			m2.mesh = _crescent()
			m2.material_override = Kit.light(Color(1, 0.95, 0.95, 0.8))
			m2.scale = Vector3(0.8, 0.8, 0.9) * size
			add_child(m2)
		"wirbel":
			for i in 3:
				Kit.part(_spin, Kit.ball(0.42 * size), Kit.light(Color(color, 0.4)), Vector3.ZERO, Vector3(i * 60, i * 40, 0), Vector3(1.0 + i * 0.35, 0.35, 1.0 + i * 0.35))
			Kit.part(_spin, Kit.ball(0.3 * size), Kit.light(Color(1, 0.95, 0.85, 0.9)))
		"pfeil":
			Kit.part(self, Kit.spike(0.9, 0.05), Kit.toon(color, 1.4, 0.0), Vector3(0, 0, 0.3), Vector3(-90, 0, 0))
		_:
			Kit.part(self, Kit.ball(size), Kit.toon(color, 1.5, 0.0))
			Kit.part(self, Kit.ball(size * 1.5), Kit.light(Color(color, 0.25)))
	for v in find_children("*", "MeshInstance3D", true, false):
		v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _crescent() -> Mesh:
	if not _meshes.has("c"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in 21:
			var a := lerpf(-1.35, 1.35, i / 20.0)
			var fat := cos(a * 1.15) * 0.5
			for r: float in [1.0, 1.0 - fat]:
				st.set_color(Color(1, 1, 1, 1.0 if r == 1.0 else 0.0))
				st.add_vertex(Vector3(sin(a) * r, sin(a) * 0.25 * r, -cos(a) * r + 0.5))
		_meshes.c = st.commit()
	return _meshes.c


func _physics_process(delta: float) -> void:
	_t += delta
	_spin.rotation += Vector3(3, 14, 5) * delta
	if _t > o.get("life", 3.0):
		_end()
		return
	velocity.y -= o.get("gravity", 0.0) * delta
	var next := global_position + velocity * delta
	var ray := PhysicsRayQueryParameters3D.create(global_position, next + velocity.normalized() * 0.1, 1)
	var wall := get_world_3d().direct_space_state.intersect_ray(ray)
	if wall:
		if o.has("tick"):
			velocity = Vector3.ZERO     # der Mahlstrom bleibt an der Wand stehen
			next = global_position
		else:
			GameFeel.spark(wall.position, wall.normal, o.color, 0.7)
			_end()
			return
	global_position = next
	if hostile:
		_against_player()
	else:
		_against_enemies(delta)


func _against_player() -> void:
	var p: Player = GameFeel.player
	if p == null or not is_instance_valid(p):
		return
	if global_position.distance_to(p.center()) > o.get("size", 0.3) + 0.75:
		return
	if p._iframes > 0.0 and p.guard_flash <= 0.0:
		return
	if p.take_hit(o.damage, self, o.get("push", 4.0)):
		# Pariert: fliegt zurück
		hostile = false
		_t = 0.0
		var back = shooter.center() if is_instance_valid(shooter) else global_position - velocity
		velocity = (back - global_position).normalized() * maxf(20.0, velocity.length() * 1.4)
		look_at(global_position + velocity)
		o.damage *= 2.5
		return
	queue_free()


func _against_enemies(delta: float) -> void:
	_tick -= delta
	var now := _tick <= 0.0
	if now:
		_tick = o.get("tick", 0.0)
	for e: Enemy in get_tree().get_nodes_in_group("enemies"):
		if not e.is_alive():
			continue
		var d := e.center() - global_position
		var reach: float = o.get("size", 0.3) + e.radius + 0.5
		if o.has("pull") and d.length() < o.pull and not e is Boss:
			e.velocity -= d.normalized() * 30.0 * delta
		if o.has("tick"):
			if now and d.length() < reach + 0.8:
				e.take_hit(o.damage, Vector3.ZERO)
		elif d.length() < reach and not e in _hit:
			_hit.append(e)
			e.take_hit(o.damage, velocity.normalized() * 5.0)
			if not o.get("pierce", false):
				queue_free()
				return


func _end() -> void:
	if o.has("blast"):
		Warnkreis.wave(global_position - Vector3.UP * 0.6, 4.5, 0.3, o.color)
		Sfx.play("explosion")
		GameFeel.shake(0.3)
		for e: Enemy in get_tree().get_nodes_in_group("enemies"):
			if e.is_alive() and e.center().distance_to(global_position) < 4.5 + e.radius:
				e.take_hit(o.blast, (e.global_position - global_position).normalized() * 8.0 + Vector3.UP * 5.0, true)
	queue_free()
