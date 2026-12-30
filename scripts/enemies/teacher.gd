extends Boss
## Vael in the prologue. As the teacher he only walks ahead, talks and shows
## things, and nothing can hurt him. For the last lesson he becomes a normal
## boss with a practice sword (start_fight); once he has taken enough he
## lowers it (`beaten`), he never dies.
##
## Solange er lehrt, liegt seine Ebene fest auf der Bahn des Prologs: gp.x ist
## dann genau das x des 2D-Spiels.

signal beaten

const WALK_SPEED := 300.0
## One hit takes at most / at least this share of his bar, so the lesson has
## the same length for a beginner and for a save that plays it again.
const HIT_MAX := 0.05
const HIT_MIN := 0.022

var fighting := false
var goal_x := NAN
var bowing := false
var lane_o := Vector3.ZERO
var lane_a := Vector3.RIGHT

var _swing_t := 0.0
var _ghost_t := 0.0
var _bow := 0.0


func _ready() -> void:
	def = PrologueData.VAEL
	display_name = def.name
	super._ready()
	remove_from_group("enemies")
	collision_layer = 0
	on_lane()
	_facing = 1.0


func on_lane() -> void:
	plane.a = lane_a
	plane.o = Vector3(lane_o.x, 0, lane_o.z)


func level() -> int:
	return GameState.level + 1


func walk_to(x: float) -> void:
	goal_x = x


func walking() -> bool:
	return not is_nan(goal_x)


## Pose for showing a skill.
func swing() -> void:
	_swing_t = 0.45


func show_clones() -> void:
	_ghost_t = 1.8


func start_fight(mid: Vector3, half: float) -> void:
	goal_x = NAN
	fighting = true
	zone = mid
	zone_r = half
	see()
	_find_arena()
	_gy = MapGen.floor_at(gp.x)
	hp = max_hp
	add_to_group("enemies")
	collision_layer = 1 << 2
	_set_ai(AI.IDLE)


func take_hit(amount: int, knockback: Vector2, crit: bool) -> void:
	if fighting:
		super.take_hit(clampi(amount, ceili(max_hp * HIT_MIN), ceili(max_hp * HIT_MAX)), knockback, crit)


func _die(_knockback: Vector2) -> void:
	if not fighting:
		return
	fighting = false
	remove_from_group("enemies")
	collision_layer = 0
	vel = Vector2.ZERO
	stunned = 0.0
	slowed = 0.0
	rooted = 0.0
	_push_t = 0.0
	_bleed_t = 0.0
	_burn_t = 0.0
	_markers.clear()
	hp = 1.0
	_set_ai(AI.IDLE)
	on_lane()
	beaten.emit()


func _physics_process(delta: float) -> void:
	if fighting:
		super._physics_process(delta)
		return
	see()
	_anim += delta
	_flash = maxf(0.0, _flash - delta)
	_ghost_t = maxf(0.0, _ghost_t - delta)
	_bow = move_toward(_bow, 1.0 if bowing else 0.0, delta * 2.0)
	if _swing_t > 0.0:
		_swing_t -= delta
		ai = AI.ATTACK if _swing_t > 0.0 else AI.IDLE
	vel = Vector2.ZERO
	if walking():
		var way := goal_x - gp.x
		facing = signf(way) if absf(way) > 1.0 else facing
		vel.x = facing * WALK_SPEED
		gp.x = move_toward(gp.x, goal_x, WALK_SPEED * delta)
		if absf(way) < 2.0:
			goal_x = NAN
	elif _swing_t > 0.0:
		facing = 1.0   # shows it to the puppets, not to the player
	elif is_instance_valid(player):
		facing = signf((player.global_position - global_position).dot(plane.a) + 0.01)
	# Up a step before he reaches it, down after it; over a pit in one bound.
	var x := gp.x
	var goal_y: float = minf(MapGen.floor_at(x), MapGen.floor_at(x + facing * 45.0)) if walking() else MapGen.floor_at(x)
	gp.y = move_toward(gp.y, goal_y, 900.0 * delta)
	queue_redraw()


func _draw() -> void:
	body.begin()
	if _ghost_t > 0.0:
		for side: float in [-1.0, 1.0]:
			body.draw_set_transform(Vector2(side * minf(1.0, (1.8 - _ghost_t) * 4.0) * 70.0, 0))
			BossArt.draw(self, _facing, 0.0, false, 0.45 * minf(1.0, _ghost_t * 3.0))
		body.draw_set_transform(Vector2.ZERO)
	if _bow > 0.0:
		# Leans forward from the feet, they stay where they are.
		body.draw_set_transform_matrix(Transform2D(Vector2.RIGHT, Vector2(-0.34 * _facing * _bow, 1.0 - 0.1 * _bow), Vector2.ZERO))
	_draw_all()
	body.finish()
