extends "res://scripts/enemies/enemy_body.gd"
## Die Gegner eines Kapitels stehen von Anfang an im Haus, in Gruppen
## (scripts/world/enemy_groups.gd). Schlafend gehen sie ein wenig auf und ab,
## bis sie jemanden bemerken. Wach kämpfen sie, und ist die Wacht nicht direkt
## erreichbar (Wand, Stiege, anderes Geschoss), laufen sie ihre Spur nach
## (Director.trail). Unterwegs rechnet die Physik nicht, also bleibt niemand
## an einem Sessel hängen.

const RUN := [150.0, 260.0]
const RUN_FAR := 420.0
## So hoch über einem Läufer erreicht er niemanden mehr mit Springen (px).
const TOO_HIGH := 440.0
const TOO_FAR := 950.0

var dozing := false
var waiting := false
var behind := false
var home := Vector3.ZERO
var home_axis := Vector3.RIGHT
var stroll := 0.0
## > 0: seconds until it wakes, because its neighbour did.
var alarm := 0.0

var _reach := true
var _look_t := randf() * 0.3
var _to := -1                # Punkt der Spur, zu dem es läuft
var _pace := randf_range(0.88, 1.12)
var _gap := randf_range(560.0, 860.0)
var _stuck_t := 0.0
var _stuck_at := Vector3.ZERO
var _force := 0.0


func wake(hit := false) -> void:
	if awake or ai == AI.DEAD:
		return
	awake = true
	alarm = 0.0
	doze(false)
	if ai == AI.IDLE:
		_set_ai(AI.CHASE)
	if hit:
		woke.emit(self)


## Back to sleep where it is (types that can't follow anybody).
func calm() -> void:
	awake = false
	home = global_position
	stroll = 0.0
	vel = Vector2.ZERO
	_set_ai(AI.IDLE)


## Far from every player it costs nothing.
func doze(on: bool) -> void:
	if on == dozing:
		return
	dozing = on
	visible = not on
	set_physics_process(not on)
	collision_layer = 0 if on else 1 << 2
	if on:
		remove_from_group("enemies")
	else:
		add_to_group("enemies")


## Types that stay where they are.
func rooted_type() -> bool:
	return data.ai in ["turret", "grabber"]


func is_travelling() -> bool:
	return _to >= 0


func is_buried() -> bool:
	return super.is_buried() and awake and _to < 0


func _sleep(delta: float) -> bool:
	if awake:
		return false
	see()
	_anim += delta
	_spawn_t += delta
	_hp_bar = maxf(0.0, _hp_bar - delta)
	slowed = maxf(0.0, slowed - delta)
	if stunned > 0.0 or rooted > 0.0 or _burn_t > 0.0 or _bleed_t > 0.0:
		wake(true)
		return false
	if alarm > 0.0:
		alarm -= delta
		if alarm <= 0.0:
			wake()
			return false
	if _is_flyer():
		global_position = home + home_axis * sin(_anim * 0.7) * stroll / PX + Vector3.UP * sin(_anim * 2.0) * 0.2
	elif stroll > 0.0:
		# A few steps, a pause, back again.
		var t := fmod(_anim * 0.16 * _pace + _pace * 7.0, 1.0)
		var k := clampf(t * 4.0, 0.0, 1.0) if t < 0.5 else 1.0 - clampf((t - 0.5) * 4.0, 0.0, 1.0)
		var x := lerpf(-stroll, stroll, k) / PX
		var was := (global_position - home).dot(home_axis)
		if absf(x - was) > 0.001:
			facing = signf(x - was)
			vel.x = facing * 40.0
		else:
			vel.x = 0.0
		var at := home + home_axis * x
		global_position = Vector3(at.x, global_position.y, at.z)
		plane.o += _off()
	queue_redraw()
	return true


# ---------------------------------------------------------------------------
# Awake
# ---------------------------------------------------------------------------

func _roam(delta: float) -> bool:
	if MapGen.fallen(gp):
		hp = maxf(1.0, hp - max_hp * FALL_DAMAGE)
		global_position = home + Vector3.UP * 0.1
		vel = Vector2.ZERO
		_to = -1
	_force = maxf(0.0, _force - delta)
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.3
		_survey()
	if stunned > 0.0 or _push_t > 0.0 or _lunge > 0.0 or _grab != null or not ai in [AI.IDLE, AI.CHASE] \
			or not is_instance_valid(player) or not player.is_alive():
		_to = -1
		return false
	if waiting and (is_on_floor() or _is_flyer()) and _holds():
		_to = -1
		vel = Vector2.ZERO
		facing = signf(player.gp.x - gp.x) if player.gp.x != gp.x else facing
		queue_redraw()
		return true
	if _reach:
		_to = -1
		return false
	if rooted_type() or rooted > 0.0 or (_to < 0 and not is_on_floor() and not _is_flyer()):
		return false
	return _travel(delta)


func _holds() -> bool:
	var gap := _gap + (500.0 if behind else 0.0)
	return absf(player.gp.x - gp.x) < gap and absf(player.gp.y - gp.y) < 500.0


func _survey() -> void:
	if not is_instance_valid(player):
		return
	_reach = _force <= 0.0 and _can_reach()
	# Hängt es fest, geht es außen herum.
	if global_position.distance_to(_stuck_at) > 0.3 or not _reach or ai != AI.CHASE or absf(player.gp.x - gp.x) < 260.0 or data.speed <= 0.0 or waiting:
		_stuck_at = global_position
		_stuck_t = 0.0
	else:
		_stuck_t += 0.3
		if _stuck_t > 1.4 and not data.has("keep_distance"):
			_stuck_t = 0.0
			_force = 2.0
			_reach = false


func _can_reach() -> bool:
	var a := center3()
	var b: Vector3 = player.center3()
	var d := b - a
	if d.length() * PX > (720.0 if _is_flyer() else TOO_FAR):
		return false
	if not _is_flyer() and absf(d.y) * PX > TOO_HIGH:
		return false
	return Flat.clear(a, b)


## Der Spur nach. false = keine Spur in der Nähe.
func _travel(delta: float) -> bool:
	var trail: Array = get_parent().trail if "trail" in get_parent() else []
	if trail.is_empty():
		return false
	if _to < 0 or _to >= trail.size():
		var best := INF
		for i in trail.size():
			var d: float = trail[i].distance_to(global_position)
			# Lieber ein Punkt, der schon näher am Ziel ist.
			d -= i * 0.06
			if d < best:
				best = d
				_to = i
		if trail[_to].distance_to(global_position) > 45.0:
			_to = -1
			return false
	var air := Vector3.UP * (2.0 if _is_flyer() else 0.0)
	var goal: Vector3 = trail[_to] + air
	var v := RUN_FAR
	if _in_picture():
		v = clampf(float(data.speed) * 1.25, RUN[0], RUN[1]) * _pace
		if slowed > 0.0:
			v *= 0.55
	var d := goal - global_position
	turn(d, delta, 12.0)
	facing = signf(d.dot(plane.a)) if absf(d.dot(plane.a)) > 0.02 else facing
	global_position += d.limit_length(v / PX * delta)
	plane.o += _off()
	vel = Vector2(facing * v, 0.0)
	if d.length() < 0.25:
		_to += 1
		if _to >= trail.size():
			_to = -1
			_reach = true
	queue_redraw()
	return true
