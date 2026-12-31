class_name Player
extends "res://scripts/player/player_body.gd"
## Die Wacht (und jeder Schattenklon) im Raum: Laufrichtung, Zielen, Klettern,
## Aussehen. Was sie kann und wie stark, steht in player_body.gd und
## skills*.gd, das sind die Regeln des 2D-Spiels.

const AuraBlatt := preload("res://scripts/player/aura_blatt.gd")

var camera: FollowCamera
var look: HeroLook
var lock_target: Node3D
var talking := false         # Gespräch oder Menü: keine Eingaben
var aura_sheet: Blatt
var charge_sheet: Blatt
var _push := 0.0
var _turn_yaw := 0.0


func _ready() -> void:
	if not is_clone:
		inp = Griffe.new()
		inp.who = self
	super()
	collision_layer = 0 if is_clone else 2
	collision_mask = 1 | 8 if is_clone else 1 | 4 | 8
	look = HeroLook.new()
	look.is_clone = is_clone
	add_child(look)
	aura_sheet = AuraBlatt.new()
	aura_sheet.p = self
	aura_sheet.follow = self
	add_child(aura_sheet)
	var kraft := Kraft.new()
	kraft.p = self
	add_child(kraft)
	charge_sheet = preload("res://scripts/player/lade_blatt.gd").new()
	charge_sheet.p = self
	charge_sheet.follow = self
	charge_sheet.flat_mode = "achse"
	charge_sheet.position.y = 48.0 / PX
	add_child(charge_sheet)
	if guard:
		guard.follow = self
	_turn_yaw = atan2(-ahead().x, -ahead().z)


func _physics_process(delta: float) -> void:
	if delta > 0.0 and not is_clone:
		inp.tick(delta)
		if lock_target and (not is_instance_valid(lock_target) or not foe_alive(lock_target) or lock_target.global_position.distance_to(global_position) > 32.0):
			lock_target = null
		if inp.is_action_just_pressed("lock"):
			lock_target = null if lock_target else pick(26.0, 75.0, true)
	super(delta)


func _process(delta: float) -> void:
	if look == null:
		return
	var a := ahead()
	var goal := atan2(-a.x, -a.z)
	_turn_yaw = lerp_angle(_turn_yaw, goal, 1.0 - exp(-22.0 * delta))
	look.rotation.y = _turn_yaw
	look.position.y = lerpf(minf(0.0, look.position.y - stepped), 0.0, 1.0 - exp(-14.0 * delta))
	stepped = 0.0
	if delta > 0.0:
		look.animate(delta, self)
	var blinking: bool = _iframes > 0.0 and state != State.HURT and not (guard and guard.steady())
	look.visible = not (blinking and not Settings.reduce_flashes and int(_iframes * 20.0) % 2 == 0)


# --- Richtung ---------------------------------------------------------------

## Der Laufwunsch auf der eigenen Achse. Die Achse dreht sich mit.
func along_wish(w: Vector3) -> float:
	if talking or w.length() < 0.2:
		return 0.0
	if charging and aim_target() != null:
		return 0.0   # beim Aufladen schaut sie zum Ziel
	turn(w)
	return clampf(w.length(), 0.0, 1.0) * (1.0 if w.dot(plane.a) >= 0.0 else -1.0)


static func foe_alive(e: Node) -> bool:
	return is_instance_valid(e) and "ai" in e and e.ai != e.AI.DEAD


## Wohin sie zielt, wenn nichts anvisiert ist: Laufrichtung, sonst Kamera.
func aim_forward() -> Vector3:
	if not is_clone and inp.wish.length() > 0.3:
		return inp.wish.normalized()
	if not is_clone and camera and not inp.bot:
		return Vector3(-sin(camera.yaw), 0, -cos(camera.yaw))
	return ahead()


## Der beste Gegner in Reichweite (m) und Kegel (Grad um die Zielrichtung).
func pick(reach: float, cone: float, by_camera := false) -> Node3D:
	var fwd := aim_forward()
	if by_camera and camera and not inp.bot:
		fwd = Vector3(-sin(camera.yaw), 0, -cos(camera.yaw))
	var best: Node3D = null
	var best_v := INF
	for e in foes():
		if not foe_alive(e) or ("sleeping_far" in e and e.sleeping_far):
			continue
		var to: Vector3 = e.global_position - global_position
		var flat := Vector3(to.x, 0, to.z)
		var d := to.length()
		if d > reach:
			continue
		var ang := rad_to_deg(fwd.angle_to(flat)) if flat.length() > 0.7 else 0.0
		if ang > cone:
			continue
		if not Flat.clear(center3(), e.center3()):
			continue
		var v := d * (1.0 + ang / 45.0)
		if v < best_v:
			best_v = v
			best = e
	return best


var _aim_cache: Node3D
var _aim_frame := -9

## Wen Fähigkeiten treffen sollen.
func aim_target() -> Node3D:
	if is_clone:
		return null
	if lock_target:
		return lock_target
	var now := Engine.get_physics_frames()
	if now - _aim_frame > 5:
		_aim_frame = now
		_aim_cache = pick(22.0, 34.0)
	return _aim_cache if foe_alive(_aim_cache) else null


## Vor einem Schlag: dem Gegner zu, sonst in die Laufrichtung.
func face_foe(reach: float, cone: float) -> void:
	if is_clone:
		return
	var t := lock_target
	if t == null or t.global_position.distance_to(global_position) > maxf(8.0, reach / PX):
		t = pick(reach / PX, cone)
	if t:
		_look_to(t.global_position - global_position)
	elif inp.wish.length() > 0.3:
		_look_to(inp.wish)


## Vor und während einer Fähigkeit.
func face_aim() -> void:
	if is_clone:
		return
	var t := aim_target()
	_look_to(t.global_position - global_position if t else aim_forward())


func _look_to(dir: Vector3) -> void:
	dir.y = 0.0
	if dir.length() < 0.25:
		return
	turn(dir)
	_facing = 1.0 if dir.dot(plane.a) >= 0.0 else -1.0


## Höhe des Schusses (Bogenmaß, + = hinauf): zum Ziel, sonst wie die Kamera.
func elevation() -> float:
	var t := aim_target()
	if t:
		var to: Vector3 = t.center3() - (global_position + Vector3.UP * 48.0 / PX)
		var e := atan2(to.y, Vector2(to.x, to.z).length())
		return 0.0 if absf(e) < 0.05 else clampf(e, -1.35, 1.35)
	if camera == null or inp.bot:
		return 0.0
	var v := camera.pitch + 0.24
	return 0.0 if absf(v) < 0.2 else clampf((v - 0.2 * signf(v)) * 1.35, -1.2, 1.35)


## Springen halten: erst klettern, dann fliegen.
func may_rise() -> bool:
	return not climbing and not _wall_ahead() and not is_on_floor() and not talking


# --- Klettern (gehört zur Karte) ---------------------------------------------

func _wall_ahead() -> bool:
	if not is_on_wall():
		return false
	var n := get_wall_normal()
	n.y = 0.0
	return n.length() > 0.4 and inp.wish.length() > 0.3 and inp.wish.normalized().dot(-n.normalized()) > 0.5


func _handle_climb() -> void:
	if is_clone or charging or talking or not inp.is_action_pressed("jump") or flying:
		climbing = false
		return
	var up := Vector3.UP * CLIMB_SPEED / PX
	if _wall_ahead():
		_push += get_physics_process_delta_time()
		if climbing or (_push > 0.12 and _vel.y > -CLIMB_SPEED * 3.0 and _vel.y > -900.0 and (_vel.y >= -260.0 or not is_on_floor())):
			climbing = true
			_vel.y = -CLIMB_SPEED
			_air_dashes = 0
	else:
		if climbing:
			# Oberkante: hinaufschwingen
			_vel.y = -330.0
			_vel.x = clampf(_vel.x, -10.0, 10.0) + 230.0 * _facing
		climbing = false
		_push = 0.0
	if climbing and up.length() > 0.0:
		_jump_buffer = 0.0


# --- Aussehen ----------------------------------------------------------------

func ghost(color: Color, seconds := 0.25) -> void:
	if look and GameFeel.fx_root:
		Afterimage.of(look, GameFeel.fx_root, color, seconds)


func look_velocity() -> Vector3:
	var v := (plane.a * _vel.x + side_vel) / PX
	return look.global_basis.inverse() * v


func center() -> Vector3:
	return global_position + Vector3.UP * 0.9
