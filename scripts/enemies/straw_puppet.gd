extends Enemy
## Straw puppet of the prologue: every skill works on it like on any enemy,
## but it never breaks. It falls over when its lesson is done (topple()).
##   heavy : only the Mahlstrom moves it
##   roof  : too far away for anything but the charged Sonnenlanze
##   rolls : on wheels, comes at the player (Wille der Wacht)

signal struck(puppet: Enemy)

const HOME_AFTER := 2.0
const ROLL_SPEED := 150.0

var kind := ""
var rolls := false
var toppled := false

var _home := Vector3.ZERO
var _away_t := 0.0
var _bump_cd := 0.0
var _wobble := 0.0
var _wobble_v := 0.0
var _fall := 0.0


func _ready() -> void:
	setup("puppet", 1.0)
	if kind == "heavy":
		data = data.duplicate()
		data.size = Vector2(76, 128)
		data.weight = 2.4
	super._ready()
	_home = global_position


func level() -> int:
	return 1


func take_hit(amount: int, knockback: Vector2, crit: bool) -> void:
	if toppled:
		return
	if kind == "roof" and not player.skills.beam_on:
		if _type_popup <= 0.0:
			_type_popup = 0.6
			GameFeel.text_popup(gp + Vector2(0, -data.size.y - 24), "ZU SCHWACH", Color(0.8, 0.85, 1.0))
		return
	_flash = 0.1
	wobble(signf(knockback.x) * (14.0 if crit else 8.0))
	# (Wille der Wacht "knocks out" with an absurd number: not worth showing.)
	if amount < 9000:
		GameFeel.damage_number(gp + Vector2(randf_range(-12, 12), -data.size.y - 20), amount, crit)
	struck.emit(self)


func _die(_knockback: Vector2) -> void:
	hp = max_hp   # fire and bleeding don't count


func wobble(v: float) -> void:
	_wobble_v += v


func topple() -> void:
	if toppled:
		return
	toppled = true
	rolls = false
	_wobble = 0.0
	remove_from_group("enemies")
	collision_layer = 0
	vel = Vector2.ZERO
	Sfx.play("hit", 0.6)


func _far_home() -> float:
	return Vector2(global_position.x - _home.x, global_position.z - _home.z).length() * PX


func _think(delta: float) -> void:
	vel.x = move_toward(vel.x, 0.0, FRICTION * delta)
	if rolls:
		var dx: float = player.gp.x - gp.x
		if absf(dx) > 30.0:
			facing = signf(dx)
			vel.x = facing * ROLL_SPEED * (0.55 if slowed > 0.0 else 1.0)
		elif _bump_cd <= 0.0 and hurtbox_rect().intersects(player.hurtbox()):
			_bump_cd = 1.4
			wobble(facing * 8.0)
			player.take_hit(4, Vector2(facing * 180.0, -120.0))
		return
	# Pushed away: somebody has put it back when nobody pushes any more.
	_away_t = _away_t + delta if _far_home() > 12.0 else 0.0
	if _away_t > HOME_AFTER:
		var way := _home - global_position
		way.y = 0.0
		global_position += way.limit_length(5.0 * delta)


func _physics_process(delta: float) -> void:
	if toppled:
		_fall = minf(1.0, _fall + delta * 2.5)
		see()
		if not is_on_floor():
			vel.y += GRAVITY * delta
			glide(delta)
		sheet.queue_redraw()
		return
	super._physics_process(delta)
	_spawn_t = SPAWN_TIME   # stands here, doesn't step out of a rift
	_bump_cd -= delta
	_wobble_v += (-_wobble * 120.0 - _wobble_v * 10.0) * delta
	_wobble += _wobble_v * delta


func _draw() -> void:
	var white := _flash > 0.0 and not Settings.reduce_flashes
	var wood := Color.WHITE if white else Color(0.5, 0.33, 0.2)
	var straw := Color.WHITE if white else Color(0.88, 0.75, 0.4)
	var rope := Color.WHITE if white else Color(0.5, 0.3, 0.2)
	var paint := Color.WHITE if white else Color(0.75, 0.17, 0.15)
	var k: float = data.size.y / 96.0
	var fat: float = data.size.x / 44.0 / k
	body.begin()
	body.draw_set_transform(Vector2(0, -20.0 * k * fat * _fall), deg_to_rad(clampf(_wobble, -35.0, 35.0)) + facing * -1.45 * _fall * _fall, Vector2(k * fat, k))
	body.draw_line(Vector2(0, 0), Vector2(0, -34), wood, 8.0)
	body.draw_colored_polygon(PackedVector2Array([Vector2(-19, -28), Vector2(19, -28), Vector2(21, -72), Vector2(-21, -72)]), straw)
	for i in 5:   # loose ends
		body.draw_line(Vector2(-16 + i * 8, -28), Vector2(-18 + i * 9, -19), straw.darkened(0.12), 3.0)
	body.draw_line(Vector2(-20, -42), Vector2(20, -42), rope, 3.0)
	body.draw_line(Vector2(-21, -61), Vector2(21, -61), rope, 3.0)
	body.draw_line(Vector2(-33, -65), Vector2(33, -65), wood, 6.0)
	body.draw_circle(Vector2(0, -84), 13.0, straw)
	body.draw_arc(Vector2(0, -84), 8.0, 0, TAU, 16, paint, 2.5)
	body.draw_circle(Vector2(0, -84), 2.5, paint)
	if kind == "heavy":   # filled with stones, bound in iron
		body.draw_line(Vector2(-22, -51), Vector2(22, -51), Color(0.35, 0.36, 0.4), 6.0)
		body.draw_line(Vector2(-20, -32), Vector2(20, -32), Color(0.35, 0.36, 0.4), 6.0)
	body.draw_set_transform(Vector2.ZERO)
	if rolls or (toppled and _wheels()):
		for x in [-14.0, 14.0]:
			body.draw_circle(Vector2(x, -7), 8.0, wood.darkened(0.3))
			body.draw_line(Vector2(x, -7) - Vector2.from_angle(gp.x * 0.12) * 7.0, Vector2(x, -7) + Vector2.from_angle(gp.x * 0.12) * 7.0, straw, 2.0)
	body.finish()
	if stunned > 0.0 and not toppled:
		for i in 3:
			var ang := _anim * 6.0 + i * TAU / 3.0
			pen.draw_circle(Vector2(cos(ang) * 18.0, -data.size.y - 10 + sin(ang) * 5.0), 4.0, Color(1.0, 0.9, 0.3))


func _wheels() -> bool:
	return kind == "wheels"
