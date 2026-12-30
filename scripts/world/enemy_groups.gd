extends Node
## The groups of enemies of a stage (StageData `waves`). All of them stand in
## the house from the start, each at its place (data/orte.gd). A group wakes
## when the player comes close or attacks it, and then it follows him
## (scripts/enemies/enemy_roaming.gd). Regeln und Zahlen wie im 2D-Spiel.

const START_CLEAR := 700.0   # nobody stands closer to where one starts
const FIRST_CLEAR := 1000.0  # ... in stage 1, where one learns to walk first
const SIGHT := Vector2(560.0, 260.0)
const CALL := 520.0          # so far a woken one alarms the others
const FAR := 1800.0          # beyond that they cost nothing (Enemy.doze)
const MOST := 16             # so many fight at once at most, the rest waits
const IN_SIGHT := 10         # ... of which so many are to be seen, more or less
const PX := Flat.PX

var director: Node3D
var layout: Dictionary
## Group -> true once it has noticed somebody.
var met := {}
var net_left := -1
var places: Array[Vector3] = []

var _members: Array = []     # per group, the living
var _filled := false
var _n := 0
var _fight_t := 0.0
var _limit := MOST


## Living enemies of the stage, the boss and his helpers not counted.
func left() -> int:
	var n := 0
	for g: Array in _members:
		n += g.size()
	return n


func members(i: int) -> Array:
	return _members[i]


func tick(delta: float) -> void:
	if not _filled:
		fill()
	_n += 1
	var p: Player = director.player
	if not is_instance_valid(p) or not p.is_alive():
		return
	for i in _members.size():
		if (i + _n) % 6 == 0:
			_look(i, p)
	_fight_t -= delta
	if _fight_t <= 0.0:
		_fight_t = 0.25
		_share_out(p)


# ---------------------------------------------------------------------------
# Setting them down
# ---------------------------------------------------------------------------

func fill() -> void:
	_filled = true
	var most := 0
	for i in layout.waves.size():
		_members.append([])
		var keys: Array = layout.waves[i].enemies.duplicate()
		most = maxi(most, keys.size())
		_place(i, keys)
	_limit = clampi(most + 2, 5, MOST)


func _place(i: int, keys: Array) -> void:
	var a: Array = layout.arenas[i]
	var at := [a[0], a[1]]
	var mid := Platz.spot(at, a[2])
	places.append(mid)
	var ground := Platz.around(at, a[2], 14, 0.85 if a[2] != "A" else 1.25).filter(func(p: Vector3) -> bool: return not _too_near(p))
	if ground.is_empty():
		ground = [mid]
	var perches := Platz.around(at, a[2], 5, 0.9, 0.2, true).duplicate()
	keys.shuffle()
	for k in keys.size():
		var e: Enemy = director.make(keys[k])
		var ai: String = e.data.ai
		var pos: Vector3
		if ai in ["ranged", "bomber", "shaman", "turret"] and not perches.is_empty() and randf() < 0.5:
			pos = perches.pop_at(randi() % perches.size())
		else:
			pos = ground[k % ground.size()]
			if k >= ground.size():
				pos += Vector3(randf_range(-0.7, 0.7), 0, randf_range(-0.7, 0.7))
		_set_down(e, i, pos)
		# Swarm types (wisps) come as a small group.
		for j in int(e.data.get("swarm", 1)) - 1:
			var m: Enemy = director.make(String(keys[k]).trim_suffix("!"))
			_set_down(m, i, pos + Vector3(0.88 * (1.0 if j % 2 == 0 else -1.0) * (j / 2 + 1), 0.4 * (j + 1), 0.5 * (j % 3)))


func _set_down(e: Enemy, i: int, at: Vector3) -> void:
	e.awake = false
	e.home = at + Vector3.UP * (minf(float(e.data.get("hover", 120.0)), 170.0) / PX if e._is_flyer() else 0.03)
	e.home_axis = Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
	e.position = e.home
	e._spawn_t = e.SPAWN_TIME
	e._anim = randf() * 10.0
	if e._is_flyer():
		e.stroll = 30.0
	elif not e.rooted_type() and _level(at, e.home_axis):
		e.stroll = 38.0
	_add(e, i)
	e.turn(e.home_axis)
	e.doze(true)


func _add(e: Enemy, i: int) -> void:
	e.grp = i
	e.woke.connect(_on_woke)
	_members[i].append(e)
	director.add_child(e)


## Somebody new in a group that is fighting already.
func join(e: Enemy, i: int) -> void:
	_add(e, i)


## Ein paar Schritte in beide Richtungen frei und eben?
func _level(at: Vector3, axis: Vector3) -> bool:
	for s: float in [-1.0, 1.0]:
		var q := at + axis * s * 1.1
		if not Flat.clear(at + Vector3.UP * 0.6, q + Vector3.UP * 0.6) or absf(Flat.ground(q + Vector3.UP * 0.6, 2.0) - at.y) > 0.1:
			return false
	return true


func _too_near(at: Vector3) -> bool:
	return at.distance_to(director.start) * PX < (FIRST_CLEAR if GameState.stage == 1 else START_CLEAR)


# ---------------------------------------------------------------------------
# Waking them
# ---------------------------------------------------------------------------

## Who of group i sees the player?
func _look(i: int, p: Player) -> void:
	for e: Enemy in _members[i].duplicate():
		if e.awake:
			continue
		var to := p.global_position - e.home
		var near := Vector2(Vector2(to.x, to.z).length(), absf(to.y)) * PX
		if near.x > FAR or near.y > 700.0:
			e.doze(true)
			continue
		e.doze(false)
		if near.x < SIGHT.x and near.y < SIGHT.y and (near.x < 90.0 or Flat.clear(e.center3(), p.center3())):
			e.wake(true)


func _on_woke(e: Enemy) -> void:
	if e.is_queued_for_deletion():
		return
	_note(e.grp)
	for o: Enemy in _members[e.grp]:
		if o != e and not o.awake and o.alarm <= 0.0 and o.home.distance_to(e.global_position) * PX < CALL:
			o.alarm = randf_range(0.2, 0.7)


func _note(i: int) -> void:
	if not met.has(i):
		met[i] = true
		director.group_met.emit(i)


# ---------------------------------------------------------------------------
# Awake
# ---------------------------------------------------------------------------

## The closest ones fight, the others hold back until it is their turn.
func _share_out(p: Player) -> void:
	var boss: bool = director.in_arena()
	var all := []
	for g: Array in _members:
		for e: Enemy in g:
			if not e.awake:
				continue
			var d: float = p.global_position.distance_to(e.global_position) * PX
			if e.rooted_type() and d > FAR:
				e.calm()
				continue
			all.append([d - (0.0 if e.waiting else 160.0), e])
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var limit := _limit / 2 if boss else _limit
	for k in all.size():
		all[k][1].waiting = k >= limit
		all[k][1].behind = k >= limit + IN_SIGHT


# ---------------------------------------------------------------------------
# Losing them
# ---------------------------------------------------------------------------

func lost(e: Enemy) -> void:
	var i := e.grp
	if i < 0 or i >= _members.size() or not _members[i].has(e):
		return
	_members[i].erase(e)
	_note(i)
	if _members[i].is_empty() and not MapGen.won.has(i):
		MapGen.won[i] = true
		MapGen.cleared = MapGen.won.size()
		director._rest = 1.6
		director.group_beaten.emit(i)


## The boss is down: whoever is left runs away (no kill, no XP).
func scatter() -> void:
	for g: Array in _members:
		for e: Enemy in g:
			if is_instance_valid(e):
				if e.awake and e.is_inside_tree():
					GameFeel.hit_spark(Flat.see(e.global_position) + Vector2(0, -40), 0.0, Color(0.5, 0.4, 0.6), 1.4)
				e.queue_free()
		g.clear()
