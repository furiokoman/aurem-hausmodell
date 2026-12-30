class_name Boss
extends Enemy
## Ein Boss: ein großer Gegner mit eigenen Angriffen. Welche er kann, steht in
## data/kapitel.gd ("moves"). Ab halbem Leben wird er schneller.
##
##   hieb    Klauen- oder Schwertschlag aus der Nähe
##   sturm   rast durch die Arena
##   sprung  springt auf die Wacht, der Aufprall schickt eine Welle
##   welle   Welle am Boden, darüber springen
##   faecher mehrere Kugeln auf einmal, parierbar
##   regen   Einschläge unter der Wacht
##   rufen   holt Maskenkrieger

signal calls(count: int)

var info: Dictionary
var angry := false
var _move := ""
var _last := ""
var _left := 0
var _wait := 1.2
var _aim := Vector3.ZERO


func setup_boss(d: Dictionary, who: Player) -> void:
	info = d
	setup("grunt", who, 1)
	type_key = d.kind
	level = d.level
	max_hp = d.hp
	hp = max_hp
	var s: float = d.size
	data.merge({"damage": d.damage, "speed": d.speed, "body": d.body, "accent": d.accent, "size": s, "weight": 9.0, "attack_range": 1.7 + s * 0.9,
		"hit_range": 2.2 + s * 1.0, "hit_angle": 65.0, "windup": 0.62, "recover": 0.7, "lunge": 8.0, "knockback": 9.0, "xp": 90 + 45 * int(d.level),
		"ember": 60 + 30 * int(d.level), "steady": true}, true)
	radius = 0.36 * s
	awake = true


func _pace() -> float:
	return 1.35 if angry else 1.0


func _flinches() -> bool:
	return false


func take_hit(damage: float, knockback: Vector3, crit := false) -> void:
	super(damage, knockback, crit)
	if not angry and ai != AI.DEAD and hp < max_hp * 0.5:
		angry = true
		Warnkreis.wave(global_position, 9.0, 0.5, data.accent)
		GameFeel.text(center() + Vector3.UP * 2.0, "Die Maske bekommt Risse!", data.accent, 1.2)
		GameFeel.shake(0.5)
		Sfx.play("explosion", 0.6)
		data.windup = 0.48


func _chase(to: Vector3, dist: float, up: float, delta: float) -> void:
	_face(1.0 - exp(-7.0 * delta))
	_wait -= delta * _pace()
	if _wait <= 0.0:
		_choose(dist, up)
		return
	var dir := to.normalized()
	var go := dir if dist > data.attack_range + 0.5 else dir.cross(Vector3.UP) * _side * 0.6
	if is_on_wall() and is_on_floor():
		_stuck += delta
		if _stuck > 0.4:
			_stuck = 0.0
			velocity.y = 12.0
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(go * float(data.speed) * _pace(), 26.0 * delta)
	velocity.x = flat.x
	velocity.z = flat.z


func _choose(dist: float, up: float) -> void:
	var can: Array = info.moves.filter(func(m: String) -> bool:
		if m == _last and info.moves.size() > 2:
			return false
		match m:
			"hieb": return dist < data.attack_range + 1.5 and absf(up) < 2.5
			"sturm": return dist > 3.5 and absf(up) < 3.0
			"sprung": return dist > 3.0
			"welle": return absf(up) < 2.5
			"rufen": return get_tree().get_nodes_in_group("enemies").size() < 3
		return true)
	if can.is_empty():
		_wait = 0.4
		return
	_move = can.pick_random()
	_last = _move
	_wait = randf_range(0.7, 1.5)
	if _move == "hieb":
		_left = 3 if angry else 2
		_to(AI.WINDUP)
		return
	_to(AI.MOVE)
	_left = {"faecher": 2 if angry else 1, "regen": 5 if angry else 3, "sturm": 2 if angry else 1}.get(_move, 1)
	_aim = player.global_position
	_hit_done = false
	match _move:
		"sprung":
			var flat := _aim - global_position
			flat.y = 0.0
			flat -= flat.normalized() * minf(flat.length(), radius + 0.4)
			velocity = flat.limit_length(16.0) + Vector3.UP * 15.0
			Warnkreis.warn(_floor_below(_aim), 3.2 * float(data.size) * 0.6, 1.0, data.accent, Callable())
			Sfx.play("jump", 0.5)
		"sturm":
			Sfx.play("warning", 1.4)
		"rufen":
			Sfx.play("bell")
			calls.emit(2 if not angry else 3)
			GameFeel.text(center() + Vector3.UP * 2.0, "Zu mir!", data.accent, 1.1)


func _floor_below(at: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 12.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.position if hit else at


func _physics_process(delta: float) -> void:
	if ai == AI.MOVE:
		_act(delta)
	elif ai == AI.RECOVER and _move == "hieb" and time > 0.22 and _left > 1 and player.global_position.distance_to(global_position) < data.attack_range + 2.0:
		_left -= 1
		_to(AI.WINDUP)
		time = data.windup * 0.45
	super(delta)


func _act(delta: float) -> void:
	match _move:
		"sprung":
			# Fliegt mit eigener Kurve (die Schwerkraft zieht super() ab).
			if time > 0.35 and (is_on_floor() or time > 2.0):
				Warnkreis.wave(global_position, 9.0, 0.8, data.accent, data.damage * 0.8, self)
				GameFeel.shake(0.5)
				Sfx.play("explosion")
				if player.global_position.distance_to(global_position) < 1.9 * float(data.size):
					player.take_hit(data.damage, self, 10.0)
				_done()
		"welle":
			_brake(delta)
			_face(1.0 - exp(-7.0 * delta))
			if time > 0.7 / _pace():
				Warnkreis.wave(global_position, 15.0, 1.3, data.accent, data.damage, self)
				GameFeel.shake(0.3)
				Sfx.play("explosion", 1.2)
				_done()
		"faecher":
			_brake(delta)
			_face(1.0 - exp(-7.0 * delta))
			if time > 0.6 / _pace():
				var n := 7 if angry else 5
				var from := center() + facing() * (0.6 + radius)
				var dir := (player.center() - from).normalized()
				for i in n:
					Geschoss.fire(self, from, dir.rotated(Vector3.UP, (i - (n - 1) * 0.5) * 0.2) * 13.0,
						{"damage": data.damage * 0.7, "color": data.accent, "size": 0.3, "push": 5.0, "life": 2.5})
				Sfx.play("shot", 0.7)
				_again()
		"regen":
			_brake(delta)
			_face(1.0 - exp(-7.0 * delta))
			if time > 0.4 / _pace():
				var at := _floor_below(player.global_position + Vector3(player.velocity.x, 0, player.velocity.z) * 0.35)
				var who := self
				var color: Color = data.accent
				var dmg: float = data.damage
				Warnkreis.warn(at, 2.4, 0.95, color, func() -> void:
					Warnkreis.wave(at, 2.6, 0.25, color)
					var m := Kit.part(GameFeel.fx_root, Kit.loft([[Vector3.ZERO, 1.6, 1.6], [Vector3(0, 9, 0), 0.5, 0.5]], 14), Kit.light(Color(color, 0.6)))
					m.global_position = at
					var t := m.create_tween()
					t.tween_property(m, "scale", Vector3(0.05, 1, 0.05), 0.35)
					t.tween_callback(m.queue_free)
					Sfx.play("explosion", 1.3)
					var p: Player = GameFeel.player
					var d := p.global_position - at
					if Vector2(d.x, d.z).length() < 2.4 and d.y > -1.0 and d.y < 4.0 and is_instance_valid(who):
						p.take_hit(dmg, m, 6.0))
				_again()
		"sturm":
			if time < 0.55 / _pace():
				_brake(delta)
				_face(1.0 - exp(-10.0 * delta))
			elif time < 0.55 / _pace() + 0.55:
				velocity.x = facing().x * 21.0
				velocity.z = facing().z * 21.0
				if Engine.get_physics_frames() % 4 == 0:
					Afterimage.of(look, GameFeel.fx_root, Color(data.accent, 0.3))
				if not _hit_done:
					var to := player.global_position - global_position
					if Vector2(to.x, to.z).length() < radius + 1.0 and to.y < 1.8 * float(data.size) and to.y > -1.0:
						_hit_done = true
						if player.take_hit(data.damage, self, 10.0):
							stun(1.6)
			else:
				_brake(delta, 60.0)
				_hit_done = false
				_again()
		_:
			_brake(delta)
			if time > 0.8:
				_done()


func _again() -> void:
	_left -= 1
	if _left <= 0:
		_done()
	else:
		time = 0.0


func _done() -> void:
	_to(AI.RECOVER)
