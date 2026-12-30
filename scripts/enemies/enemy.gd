class_name Enemy
extends CharacterBody3D
## Ein Gegner: steht in seinem Lager, verfolgt, umkreist, holt sichtbar aus,
## schlägt oder schießt. Werte: data/enemy_data.gd, Aussehen: grunt_look.gd.

signal died(enemy: Enemy)
signal noticed

enum AI { SPAWN, CHASE, WINDUP, ATTACK, RECOVER, HURT, STUNNED, DEAD, IDLE, MOVE }

const GRAVITY := 30.0
const SEE := 17.0
const LEASH := 42.0

var type_key := "grunt"
var data: Dictionary
var ai := AI.SPAWN
var hp := 1.0
var max_hp := 1.0
var level := 1
var radius := 0.4
var time := 0.0
var player: Player
var look: GruntLook
var awake := false
var home := Vector3.ZERO

var _side := 1.0
var _think := 0.0
var _hit_done := false
var _cooldown := 0.0
var _stun := 0.0
var _stuck := 0.0
var _walk := Vector3.ZERO
var _bob := randf() * TAU
var _lift := 0.0


func setup(key: String, who: Player, lvl := 1) -> void:
	type_key = key
	data = EnemyData.TYPES[key].duplicate()
	level = lvl
	max_hp = data.hp * EnemyData.hp_mult(lvl)
	data.damage *= EnemyData.damage_mult(lvl)
	hp = max_hp
	radius = data.radius
	player = who


func _make_look() -> void:
	look = GruntLook.new()
	look.body_color = data.body
	look.accent = data.accent
	look.size = data.size
	look.kind = type_key
	add_child(look)


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 4
	collision_mask = 1 | 2 | 4 | 8
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.3
	var shape := CollisionShape3D.new()
	var body := CylinderShape3D.new()
	body.radius = radius
	body.height = 1.75 * float(data.size)
	shape.shape = body
	shape.position.y = body.height * 0.5
	add_child(shape)
	_make_look()
	home = global_position
	_side = 1.0 if randf() < 0.5 else -1.0
	_cooldown = randf_range(0.4, 1.4)
	rotation.y = randf() * TAU
	Smoke.puff(GameFeel.fx_root, center())


func is_alive() -> bool:
	return ai != AI.DEAD


func is_attacking() -> bool:
	return ai in [AI.WINDUP, AI.ATTACK]


func center() -> Vector3:
	return global_position + Vector3(0, 1.0 * float(data.size) + _lift, 0)


func facing() -> Vector3:
	return -global_basis.z


func wake() -> void:
	if not awake:
		awake = true
		noticed.emit()
		if ai in [AI.IDLE, AI.SPAWN]:
			_to(AI.CHASE)


func _to(next: AI) -> void:
	ai = next
	time = 0.0


func _physics_process(delta: float) -> void:
	time += delta
	_cooldown -= delta
	var to := player.global_position - global_position
	var up := to.y
	to.y = 0.0
	var dist := to.length()
	match ai:
		AI.SPAWN:
			_brake(delta)
			if time > 0.7:
				_to(AI.CHASE if awake else AI.IDLE)
		AI.IDLE:
			_idle(delta)
			if dist < SEE and absf(up) < 6.0 and player.is_alive() and (dist < 7.0 or facing().dot(to.normalized()) > -0.2):
				wake()
		AI.CHASE:
			if global_position.distance_to(home) > LEASH or not player.is_alive() or (dist > 34.0 and not self is Boss):
				awake = false
				_walk = home
				_to(AI.IDLE)
			else:
				_chase(to, dist, up, delta)
		AI.WINDUP:
			_brake(delta)
			# Dreht noch mit, kurz vor dem Schlag nicht mehr: dann kann man ausweichen.
			if time < data.windup * 0.7 or data.has("shot"):
				_face(1.0 - exp(-9.0 * delta))
			if time >= data.windup:
				_to(AI.ATTACK)
				_hit_done = false
				if data.has("shot"):
					_shoot()
				else:
					velocity = facing() * data.lunge
					Sfx.play("swing", 0.6)
		AI.ATTACK:
			_brake(delta, 14.0)
			if not _hit_done and not data.has("shot"):
				_try_hit(to, dist)
			if ai == AI.ATTACK and time >= data.active:
				_to(AI.RECOVER)
		AI.RECOVER:
			_brake(delta)
			if time >= data.recover:
				_cooldown = randf_range(0.7, 1.8)
				_to(AI.CHASE)
		AI.HURT:
			_brake(delta, 16.0)
			if time > 0.38 and (is_on_floor() or time > 1.5):
				_to(AI.CHASE)
		AI.STUNNED:
			_brake(delta)
			if time > _stun:
				_to(AI.CHASE)
		AI.DEAD:
			_brake(delta, 10.0)
			if time > 1.1:
				queue_free()
	velocity.y -= GRAVITY * delta
	if ai == AI.DEAD:
		velocity.y = maxf(velocity.y, -6.0)
	var step := Schritt.up(self, delta, 0.8)
	Schritt.slide(self)
	_fly(delta, step)
	if global_position.y < Haus.p(0, 0, -3.2).y:
		global_position = home + Vector3.UP
		velocity = Vector3.ZERO
	look.animate(delta, self)


## Flatterer schweben über ihrem Schatten.
func _fly(delta: float, step: float) -> void:
	_bob += delta
	if data.has("fly"):
		var want: float = 0.0 if ai in [AI.DEAD, AI.STUNNED] else data.fly + sin(_bob * 2.4) * 0.25
		_lift = lerpf(_lift, want, 1.0 - exp(-5.0 * delta))
		look.position.y = _lift
	else:
		look.position.y = lerpf(minf(0.0, look.position.y - step), 0.0, 1.0 - exp(-12.0 * delta))


func _idle(delta: float) -> void:
	_think -= delta
	if _think <= 0.0:
		_think = randf_range(2.0, 5.0)
		_walk = home + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)) if randf() < 0.6 or global_position.distance_to(home) > 6.0 else global_position
		if hp < max_hp:
			hp = minf(max_hp, hp + max_hp * 0.3)
	var d := _walk - global_position
	d.y = 0.0
	if d.length() > 0.7 and not is_on_wall():
		velocity.x = d.normalized().x * 1.7
		velocity.z = d.normalized().z * 1.7
		rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), 1.0 - exp(-5.0 * delta))
	else:
		_brake(delta)
		if is_on_wall():
			_walk = global_position


func _chase(to: Vector3, dist: float, up: float, delta: float) -> void:
	_face(1.0 - exp(-8.0 * delta))
	var dir := to.normalized()
	var tangent := dir.cross(Vector3.UP) * _side
	_think -= delta
	if _think <= 0.0:
		_think = randf_range(1.2, 2.8)
		if randf() < 0.4:
			_side = -_side
	var go := Vector3.ZERO
	var pace: float = data.speed
	var shoots: bool = data.has("shot")
	var may := player.is_alive() and _cooldown <= 0.0 and _attackers() < EnemyData.MAX_ATTACKERS
	if may and dist < data.attack_range and (shoots or absf(up) < 2.0):
		if not shoots or _clear():
			_to(AI.WINDUP)
			return
	if may and not shoots:
		go = dir
	else:
		var gap: float = dist - data.circle_distance
		go = tangent + dir * clampf(gap, -1.0, 1.0) * 1.2
		if gap < 1.5:
			pace *= 0.5
	# Abstand zu den anderen halten
	for e: Enemy in get_tree().get_nodes_in_group("enemies"):
		if e != self and e.is_alive():
			var d := global_position - e.global_position
			d.y = 0.0
			var room := 1.3 + radius
			if d.length() < room and d.length() > 0.01:
				go += d.normalized() * (room - d.length()) * 1.4
	go = go.limit_length(1.0) * pace
	# Hängt an einer Kante oder Wand: erst springen, dann seitlich vorbei.
	if is_on_wall() and go.length() > 0.5:
		_stuck += delta
		if _stuck > 0.3 and _stuck < 0.3 + delta * 1.5 and is_on_floor():
			velocity.y = 10.5
		if _stuck > 0.7:
			go = (tangent * 1.4 + dir * 0.2).normalized() * pace
		if _stuck > 1.8:
			_side = -_side
			_stuck = 0.0
	else:
		_stuck = maxf(0.0, _stuck - delta)
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(go, 22.0 * delta)
	velocity.x = flat.x
	velocity.z = flat.z


func _attackers() -> int:
	var n := 0
	for e: Enemy in get_tree().get_nodes_in_group("enemies"):
		if e != self and e.is_attacking():
			n += 1
	return n


## Freie Schussbahn?
func _clear() -> bool:
	var ray := PhysicsRayQueryParameters3D.create(center(), player.center(), 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _shoot() -> void:
	var from := center() + facing() * 0.6
	var fast: float = data.shot
	var aim := player.center() + Vector3(player.velocity.x, 0, player.velocity.z) * from.distance_to(player.center()) / fast * 0.5
	Geschoss.fire(self, from, (aim - from).normalized() * fast, {"damage": data.damage, "color": data.accent, "size": 0.16 if type_key == "archer" else 0.26,
		"shape": "pfeil" if type_key == "archer" else "kugel", "push": data.knockback})
	Sfx.play("shot")


func _try_hit(to: Vector3, dist: float) -> void:
	var up := player.global_position.y - global_position.y
	if dist > data.hit_range or up > 1.7 * float(data.size) or up < -1.5 or (dist > 0.6 and facing().angle_to(to) > deg_to_rad(data.hit_angle)):
		return
	_hit_done = true
	if player.take_hit(data.damage, self, data.knockback):
		stun(PlayerData.GUARD.parry_stun)
		velocity = -facing() * 5.0


func stun(duration: float) -> void:
	if ai == AI.DEAD:
		return
	awake = true
	_stun = duration
	_to(AI.STUNNED)


## Schnittstelle wie im 2D-Spiel: Schaden, Stoß, kritisch.
func take_hit(damage: float, knockback: Vector3, crit := false) -> void:
	if ai == AI.DEAD:
		return
	wake()
	hp -= damage
	velocity += knockback / float(data.weight)
	look.hit_flash()
	look.jolt(knockback)
	Sfx.play("crit" if crit else "hit")
	GameFeel.number(center() + Vector3.UP * 0.8 * float(data.size), damage, crit)
	GameFeel.spark(center(), knockback, Color(1.0, 0.8, 0.45) if crit else Color(0.75, 0.9, 1.0), 1.3 if crit else 0.9)
	if hp <= 0.0:
		_die(knockback)
	elif _flinches():
		_cooldown = maxf(_cooldown, 0.35)
		_to(AI.HURT)


func _flinches() -> bool:
	if data.get("steady", false) and is_attacking():
		return false
	return ai != AI.STUNNED


func _die(knockback: Vector3) -> void:
	hp = 0.0
	remove_from_group("enemies")
	collision_layer = 0
	collision_mask = 1 | 8
	velocity = knockback.normalized() * 6.0 + Vector3.UP * 4.0
	_to(AI.DEAD)
	Sfx.play("enemy_die")
	died.emit(self)


func _brake(delta: float, rate := 26.0) -> void:
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(Vector3.ZERO, rate * delta)
	velocity.x = flat.x
	velocity.z = flat.z


func _face(k: float) -> void:
	var to := player.global_position - global_position
	if Vector2(to.x, to.z).length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), k)
