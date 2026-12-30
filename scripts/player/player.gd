class_name Player
extends CharacterBody3D
## Was die Figur tut: laufen, springen, dashen, Schwertkombo, Block, Parade.
## Aussehen und Animation: hero_look.gd. Werte: data/player_data.gd.

signal died

signal used_potion

enum State { NORMAL, ATTACK, DASH, HURT, DEAD, CLIMB, GLIDE }

const M := PlayerData.MOVEMENT
const G := PlayerData.GUARD

var state := State.NORMAL
var hp: float = Game.max_hp()
var energy := 100.0
var stamina := 100.0
var is_clone := false
var talking := false        # Gespräch oder Menü: keine Eingaben
var rage := 0.0            # Wille der Wacht wirkt noch
var cooldowns := {}
var climb_normal := Vector3.BACK
var safe_spot := Vector3.ZERO
var posture: float = G.posture
var guarding := false
var broken := 0.0
var guard_flash := 0.0
var combo_index := 0
var attack_time := 0.0
var lock_target: Enemy
var look: HeroLook
## Quelle der Eingaben: Input oder im Test ein Bot mit denselben Funktionen.
var inp: Object = Input
var camera: FollowCamera

var _state_time := 0.0
var _coyote := 0.0
var _jump_buffer := 0.0
var _air_jumps := 0
var _jumping := false
var _dash_cd := 0.0
var _dash_dir := Vector3.FORWARD
var _ghost := 0.0
var _iframes := 0.0
var _combo_idle := 9.0
var _attack_buffer := 0.0
var _hit: Array[Enemy] = []
var _swung := false
var _since_guard := 9.0
var _guard_again := 0.0
var _posture_wait := 0.0
var _step := 0.0
var _was_air := false
var _push := 0.0
var _lift := 0.0           # Ausgleich nach einer Stufe
var _tired := false
var _sprint := false
var _safe_wait := 0.0
var _potion_cd := 0.0


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 4 | 8
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.35
	var shape := CollisionShape3D.new()
	# Ein Zylinder bleibt auf Kanten stehen, eine Kapsel rutscht ab.
	var caps := CylinderShape3D.new()
	caps.radius = 0.32
	caps.height = 1.7
	shape.shape = caps
	shape.position.y = 0.85
	add_child(shape)
	look = HeroLook.new()
	add_child(look)


func facing() -> Vector3:
	return -global_basis.z


func center() -> Vector3:
	return global_position + Vector3(0, 1.0, 0)


func look_velocity() -> Vector3:
	return global_basis.inverse() * Vector3(velocity.x, 0, velocity.z)


func is_alive() -> bool:
	return state != State.DEAD


## Laufrichtung aus Sicht der Kamera, Länge 0..1.
func wish() -> Vector3:
	if talking:
		return Vector3.ZERO
	var v: Vector2 = inp.get_vector("move_left", "move_right", "move_forward", "move_back")
	var yaw := camera.yaw if camera else 0.0
	return Vector3(v.x, 0, v.y).rotated(Vector3.UP, yaw)


func _physics_process(delta: float) -> void:
	_timers(delta)
	var on_floor := is_on_floor()
	if on_floor:
		_coyote = M.coyote_time
		_air_jumps = M.air_jumps
		_jumping = false
		if _was_air and state != State.DEAD:
			Sfx.play("step", 0.8)
	_was_air = not on_floor

	if state != State.DEAD and not talking:
		_read_buttons()
	_guard(delta)
	match state:
		State.NORMAL: _normal(delta)
		State.ATTACK: _attack(delta)
		State.DASH: _dash(delta)
		State.CLIMB: _climb(delta)
		State.GLIDE: _glide(delta)
		State.HURT, State.DEAD:
			_slow_down(delta, 0.5)
			if state == State.HURT and _state_time > PlayerData.STATS.hurt_stun:
				_to(State.NORMAL)
	_gravity(delta)
	if state in [State.NORMAL, State.DASH]:
		_lift = minf(0.8, _lift + Schritt.up(self, delta, 0.5))
	Schritt.slide(self)
	_lift = lerpf(_lift, 0.0, 1.0 - exp(-14.0 * delta))
	look.position.y = -_lift
	_remember_spot(delta)
	look.animate(delta, self)
	_blink()


func _timers(delta: float) -> void:
	_state_time += delta
	_coyote -= delta
	_jump_buffer -= delta
	_dash_cd -= delta
	_iframes -= delta
	_combo_idle += delta
	_attack_buffer -= delta
	_since_guard += delta
	_guard_again -= delta
	rage = maxf(0.0, rage - delta)
	_potion_cd -= delta
	for k: String in cooldowns:
		cooldowns[k] = maxf(0.0, cooldowns[k] - delta)
	energy = minf(100.0, energy + 5.0 * delta)
	if is_on_floor() and not _sprint:
		stamina = minf(Game.max_stamina(), stamina + 45.0 * delta)
		if stamina > 25.0:
			_tired = false
	guard_flash = maxf(0.0, guard_flash - delta * 5.0)
	_posture_wait -= delta
	if broken > 0.0:
		broken -= delta
		if broken <= 0.0:
			posture = G.posture * 0.5
	elif _posture_wait <= 0.0:
		posture = minf(G.posture, posture + G.posture_regen * delta)
	if lock_target and (not is_instance_valid(lock_target) or not lock_target.is_alive() \
			or lock_target.global_position.distance_to(global_position) > PlayerData.LOCK.lose_range):
		var had := is_instance_valid(lock_target) and not lock_target.is_alive()
		lock_target = _find_lock() if had else null


func _read_buttons() -> void:
	if inp.is_action_just_pressed("jump"):
		_jump_buffer = M.jump_buffer
	if inp.is_action_just_pressed("attack"):
		_attack_buffer = PlayerData.COMBAT.attack_buffer
	if inp.is_action_just_pressed("lock"):
		lock_target = null if lock_target else _find_lock()
	if inp.is_action_just_pressed("guard") and _guard_again <= 0.0:
		_since_guard = 0.0
		_guard_again = G.parry_again
	if inp.is_action_just_pressed("potion"):
		drink()
	if not is_clone:
		for id: String in Kapitel.SKILL_ORDER:
			if inp.is_action_just_pressed(Kapitel.SKILLS[id].key):
				Skills.use(self, id)
	if inp.is_action_just_pressed("dash") and _dash_cd <= 0.0 and broken <= 0.0 and state in [State.NORMAL, State.ATTACK, State.GLIDE]:
		_start_dash()


## Letzter fester Boden, falls die Wacht einmal aus der Welt fällt.
func _remember_spot(delta: float) -> void:
	_safe_wait -= delta
	if is_on_floor() and _safe_wait <= 0.0 and state == State.NORMAL:
		_safe_wait = 1.0
		safe_spot = global_position
	if global_position.y < Haus.p(0, 0, -3.2).y:
		global_position = safe_spot + Vector3.UP
		velocity = Vector3.ZERO


func _to(next: State) -> void:
	state = next
	_state_time = 0.0


# --- Bewegung ---------------------------------------------------------------

func _normal(delta: float) -> void:
	if broken > 0.0:
		_slow_down(delta)
		return
	var w := wish()
	# Shift gedrückt halten: nach dem Dash weiter rennen
	_sprint = inp.is_action_pressed("dash") and w.length() > 0.5 and not guarding and not _tired and not talking
	if _sprint and is_on_floor():
		stamina -= 7.0 * delta
		_tired = stamina <= 0.0
	var speed: float = M.run_speed * (G.speed if guarding else (1.75 if _sprint else 1.0))
	var flat := Vector3(velocity.x, 0, velocity.z)
	if w.length() > 0.05:
		var accel: float = M.ground_accel if is_on_floor() else M.air_accel
		flat = flat.move_toward(w * speed, accel * delta)
	elif is_on_floor():
		flat = flat.move_toward(Vector3.ZERO, M.ground_friction * delta)
	velocity.x = flat.x
	velocity.z = flat.z

	var face := w
	if lock_target:
		face = lock_target.global_position - global_position
	elif guarding:
		var near := _nearest_enemy(5.0, 180.0, facing())
		if near:
			face = near.global_position - global_position
	_turn(face, M.turn_speed, delta)

	if _jump_buffer > 0.0 and not guarding:
		if _coyote > 0.0:
			_jump()
		elif _air_jumps > 0:
			_air_jumps -= 1
			_jump()
			GameFeel.spark(global_position, Vector3.DOWN, Color(0.5, 0.8, 1.0), 0.6)
	if _attack_buffer > 0.0:
		_start_attack()

	_try_climb(w, delta)
	if state == State.NORMAL and not is_on_floor() and velocity.y < -3.0 and _state_time > 0.15 and inp.is_action_pressed("jump") \
			and _jump_buffer <= 0.0 and _air_jumps < M.air_jumps and not _tired and not talking and not is_clone:
		_to(State.GLIDE)

	if is_on_floor() and flat.length() > 1.5:
		_step += flat.length() * delta
		if _step > 2.1:
			_step = 0.0
			Sfx.play("step")


# --- Klettern und Gleiten ---------------------------------------------------

func _try_climb(w: Vector3, delta: float) -> void:
	if is_clone or talking or not is_on_wall() or _tired or guarding:
		_push = 0.0
		return
	var n := get_wall_normal()
	n.y = 0.0
	if n.length() < 0.4 or w.dot(-n.normalized()) < 0.55:
		_push = 0.0
		return
	_push += delta
	# In der Luft greift sie sofort zu, am Boden erst nach kurzem Drücken.
	if (not is_on_floor() and velocity.y < 6.0) or (_push > 0.28 and inp.is_action_pressed("jump")):
		climb_normal = n.normalized()
		if test_move(global_transform.translated(Vector3.UP * 0.9), -climb_normal * 0.4):
			_to(State.CLIMB)
			_push = 0.0


func _climb(delta: float) -> void:
	var w := wish()
	var into := w.dot(-climb_normal)
	var side := climb_normal.cross(Vector3.UP)
	stamina -= (17.0 if w.length() > 0.2 else 5.0) * delta
	if stamina <= 0.0:
		_tired = true
		_leave_wall(climb_normal * 2.0)
		return
	if _jump_buffer > 0.0 and _state_time > 0.15:
		_jump_buffer = 0.0
		if into > 0.3:          # Satz nach oben
			stamina -= 12.0
			velocity = Vector3.UP * 9.0 - climb_normal
			_state_time = -0.22
			Sfx.play("jump")
		else:
			_leave_wall(climb_normal * 7.0 + Vector3.UP * 8.0)
			Sfx.play("jump")
			return
	if _state_time >= 0.0:
		velocity = Vector3.UP * into * 4.4 + side * w.dot(side) * 3.6 - climb_normal * 2.5
	_turn(-climb_normal, 18.0, delta)
	var here := global_transform
	var hit := KinematicCollision3D.new()
	if test_move(here.translated(Vector3.UP * 0.1), -climb_normal * 0.45, hit) or test_move(here.translated(Vector3.UP * 0.9), -climb_normal * 0.45, hit):
		var n := hit.get_normal()
		n.y = 0.0
		if n.length() > 0.5:
			climb_normal = climb_normal.slerp(n.normalized(), 0.4).normalized() if climb_normal.dot(n.normalized()) > -0.9 else climb_normal
	else:
		if into > 0.1:          # Oberkante: hinaufschwingen
			_leave_wall(Vector3.UP * 6.5 - climb_normal * 4.5)
		else:
			_leave_wall(Vector3.ZERO)
		return
	if is_on_floor() and into < 0.0:
		_leave_wall(climb_normal)


func _leave_wall(push: Vector3) -> void:
	velocity = push
	_air_jumps = 0
	_push = -0.3
	_to(State.NORMAL)


func _glide(delta: float) -> void:
	var w := wish()
	stamina -= 5.0 * delta
	_tired = stamina <= 0.0
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(w * 9.5, 16.0 * delta)
	velocity = Vector3(flat.x, move_toward(velocity.y, -2.2, 40.0 * delta), flat.z)
	_turn(w, 6.0, delta)
	if is_on_floor() or _tired or talking or not inp.is_action_pressed("jump"):
		_to(State.NORMAL)
		return
	if _attack_buffer > 0.0:
		_start_attack()
		return
	_try_climb(w, delta)


func drink() -> void:
	if is_clone or _potion_cd > 0.0:
		return
	if Game.potions <= 0 or hp >= Game.max_hp():
		Sfx.play("no")
		return
	Game.potions -= 1
	_potion_cd = 1.0
	heal(0.5)
	GameFeel.text(center() + Vector3.UP, "+%d" % roundi(Game.max_hp() * 0.5), Color(0.5, 1.0, 0.55), 1.2)
	Sfx.play("potion", 1.0)
	used_potion.emit()


func _jump() -> void:
	velocity.y = M.jump_velocity
	_jump_buffer = 0.0
	_coyote = 0.0
	_jumping = true
	Sfx.play("jump")


func _gravity(delta: float) -> void:
	if state == State.DASH:
		velocity.y = 0.0
		return
	if state in [State.CLIMB, State.GLIDE]:
		return
	var g: float = M.gravity
	if state == State.ATTACK and velocity.y < 1.0:
		g *= PlayerData.COMBAT.air_gravity_scale
	if _jumping and velocity.y > 0.0 and not inp.is_action_pressed("jump") and state == State.NORMAL:
		velocity.y *= M.jump_cut
		_jumping = false
	velocity.y = maxf(velocity.y - g * delta, -M.max_fall_speed)


func _slow_down(delta: float, k := 1.0) -> void:
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(Vector3.ZERO, M.ground_friction * k * delta)
	velocity.x = flat.x
	velocity.z = flat.z


func _turn(dir: Vector3, speed: float, delta: float) -> void:
	dir.y = 0.0
	if dir.length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-speed * delta))


# --- Dash -------------------------------------------------------------------

func _start_dash() -> void:
	var w := wish()
	_dash_dir = w.normalized() if w.length() > 0.2 else facing()
	rotation.y = atan2(-_dash_dir.x, -_dash_dir.z)
	_to(State.DASH)
	_dash_cd = PlayerData.DASH.duration + PlayerData.DASH.cooldown
	_iframes = maxf(_iframes, PlayerData.DASH.duration + 0.06)
	_attack_buffer = 0.0
	_ghost = 0.0
	# Durch Gegner hindurch
	collision_mask = 1 | 8
	Sfx.play("dash")


func _dash(delta: float) -> void:
	velocity = _dash_dir * PlayerData.DASH.speed
	_ghost -= delta
	if _ghost <= 0.0:
		_ghost = 0.045
		Afterimage.of(look, GameFeel.fx_root, Color(0.35, 0.65, 1.0, 0.3))
	if _state_time >= PlayerData.DASH.duration:
		collision_mask = 1 | 4 | 8
		velocity = _dash_dir * M.run_speed
		_to(State.NORMAL)


# --- Angriff ----------------------------------------------------------------

func _start_attack() -> void:
	_attack_buffer = 0.0
	combo_index = (combo_index + 1) % PlayerData.COMBO.size() if _combo_idle < PlayerData.COMBAT.combo_reset else 0
	_to(State.ATTACK)
	attack_time = 0.0
	guarding = false
	_hit.clear()
	_swung = false
	# Zum Ziel drehen: anvisierter Gegner, sonst der passendste in der Nähe.
	var dir := wish()
	if dir.length() < 0.2:
		dir = facing()
	var foe := lock_target
	if foe == null or foe.global_position.distance_to(global_position) > PlayerData.COMBAT.assist_range * 1.5:
		foe = _nearest_enemy(PlayerData.COMBAT.assist_range, PlayerData.COMBAT.assist_angle, dir)
	if foe:
		dir = foe.global_position - global_position
	dir.y = 0.0
	if dir.length() > 0.05:
		rotation.y = atan2(-dir.x, -dir.z)
	var lunge: float = PlayerData.COMBO[combo_index].lunge
	if foe and dir.length() < 1.3:
		lunge *= 0.25   # nicht in den Gegner hineinschieben
	velocity.x = facing().x * lunge
	velocity.z = facing().z * lunge


func _attack(delta: float) -> void:
	var move: Dictionary = PlayerData.COMBO[combo_index]
	attack_time += delta
	_slow_down(delta, 0.35)
	if attack_time >= move.startup and not _swung:
		_swung = true
		Sfx.play("swing", 0.75 if combo_index == 2 else -1.0)
	if attack_time >= move.startup and attack_time <= move.startup + move.active + 0.02:
		_strike(move)
	var end: float = move.startup + move.active + move.recovery
	# Der nächste Hieb darf den Ausklang abkürzen.
	if attack_time > end * 0.8 and _attack_buffer > 0.0 and combo_index < 2:
		_combo_idle = 0.0
		_start_attack()
	elif attack_time >= end:
		_combo_idle = 0.0 if combo_index < 2 else 9.0
		_to(State.NORMAL)


## Schaden durch Stufe, Waffe und Wille der Wacht
func power() -> float:
	return Game.damage_mult() * (1.3 if rage > 0.0 else 1.0) * (0.35 if is_clone else 1.0)


func _strike(move: Dictionary) -> void:
	for e: Enemy in get_tree().get_nodes_in_group("enemies"):
		if e in _hit or not e.is_alive():
			continue
		var d := e.global_position - global_position
		if d.y > 2.4 + e.radius or d.y < -e.radius * 3.0 - 1.2:
			continue
		d.y = 0.0
		if d.length() > move.reach + e.radius or (d.length() > 0.7 and facing().angle_to(d) > deg_to_rad(move.angle)):
			continue
		_hit.append(e)
		var crit := randf() < PlayerData.COMBAT.crit_chance
		var dmg: float = move.damage * power() * randf_range(0.92, 1.08) * (PlayerData.COMBAT.crit_multiplier if crit else 1.0)
		var away := d.normalized() if d.length() > 0.1 else facing()
		e.take_hit(dmg, away * move.knockback.x + Vector3.UP * move.knockback.y, crit)
		if is_clone:
			continue
		energy = minf(100.0, energy + 5.0)
		GameFeel.hitstop(move.hitstop * (1.5 if crit else 1.0))
		GameFeel.shake(move.shake)
		GameInput.vibrate(0.35 if combo_index < 2 else 0.8)


func _nearest_enemy(reach: float, angle: float, dir: Vector3) -> Enemy:
	var best: Enemy
	var best_score := INF
	for e: Enemy in get_tree().get_nodes_in_group("enemies"):
		if not e.is_alive():
			continue
		var d := e.global_position - global_position
		d.y = 0.0
		var off := rad_to_deg(dir.angle_to(d)) if d.length() > 0.05 else 0.0
		if d.length() > reach + e.radius or off > angle or absf(e.global_position.y - global_position.y) > 9.0:
			continue
		var score := d.length() + off * 0.03
		if score < best_score:
			best_score = score
			best = e
	return best


func _find_lock() -> Enemy:
	var dir := Vector3.FORWARD.rotated(Vector3.UP, camera.yaw) if camera else facing()
	var e := _nearest_enemy(PlayerData.LOCK.range, 60.0, dir)
	return e if e else _nearest_enemy(PlayerData.LOCK.range, 180.0, dir)


# --- Block und Treffer ------------------------------------------------------

func _guard(_delta: float) -> void:
	guarding = state == State.NORMAL and broken <= 0.0 and is_on_floor() and inp.is_action_pressed("guard") and not talking


## Rückgabe: true, wenn der Treffer pariert wurde.
func take_hit(damage: float, from: Node3D, push: float) -> bool:
	if state == State.DEAD or _iframes > 0.0 or is_clone or talking:
		return false
	var d := from.global_position - global_position
	d.y = 0.0
	var front := d.length() < 0.2 or facing().angle_to(d) < deg_to_rad(G.angle)
	var spot := center() + d.normalized() * 0.6
	if front and broken <= 0.0 and state == State.NORMAL and _since_guard <= G.parry:
		_iframes = 0.3
		guard_flash = 1.0
		Sfx.play("parry", 1.0)
		GameFeel.text(spot + Vector3.UP * 0.8, "PARIERT", Color(1.0, 0.85, 0.4), 1.2)
		GameFeel.spark(spot, d, Color(1.0, 0.85, 0.4), 1.4)
		GameFeel.hitstop(0.11)
		GameFeel.shake(0.12)
		GameInput.vibrate(0.6)
		return true
	var away := -d.normalized() if d.length() > 0.05 else -facing()
	if front and guarding:
		hp -= damage * G.damage_part
		posture -= damage / Game.max_hp() * G.posture_per_life
		_posture_wait = G.posture_wait
		_iframes = 0.2
		guard_flash = 1.0
		velocity.x = away.x * push * 0.6
		velocity.z = away.z * push * 0.6
		Sfx.play("block")
		GameFeel.spark(spot, d, Color(0.6, 0.85, 1.0), 0.8)
		GameFeel.shake(0.08)
		if posture <= 0.0:
			posture = 0.0
			broken = G.broken
			Sfx.play("crit", 0.6)
			GameFeel.text(center() + Vector3.UP, "HALTUNG GEBROCHEN", Color(1.0, 0.4, 0.35), 1.1)
			GameFeel.shake(0.3)
	else:
		hp -= damage
		_iframes = PlayerData.STATS.hurt_iframes
		collision_mask = 1 | 4 | 8
		_to(State.HURT)
		velocity = away * push + Vector3.UP * 2.5
		look.hit_flash(Color(1.0, 0.25, 0.2))
		Sfx.play("hurt")
		GameFeel.number(center() + Vector3.UP * 0.7, damage)
		GameFeel.spark(spot, away, Color(1.0, 0.35, 0.3))
		GameFeel.hitstop(0.06)
		GameFeel.shake(0.25)
		GameInput.vibrate(0.9)
	if hp <= 0.0:
		hp = 0.0
		guarding = false
		lock_target = null
		_to(State.DEAD)
		Sfx.play("gameover", 1.0)
		died.emit()
	return false


func heal(share: float) -> void:
	hp = minf(Game.max_hp(), hp + Game.max_hp() * share)


func _blink() -> void:
	look.visible = not (_iframes > 0.0 and state == State.NORMAL and _iframes < 0.65 and guard_flash <= 0.0 \
			and _dash_cd < 0.0 and int(_iframes * 18.0) % 2 == 0)
