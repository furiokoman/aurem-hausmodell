extends Node3D
## Runs the stage from StageData.layout: the groups of enemies that stand in the
## house from the start (enemy_groups.gd), and the boss at its end. Only his
## arena locks (ein Kreis), as soon as the player walks in. Groups one may leave
## behind; they follow. Wie im 2D-Spiel, nur im Raum.

## A group notices the player / is beaten (its number).
signal group_met(index: int)
signal group_beaten(index: int)
signal boss_warning
signal boss_spawned(boss: Enemy)
signal enemy_killed(enemy: Enemy)

const EnemyScript := preload("res://scripts/enemies/enemy.gd")
const BossScript := preload("res://scripts/enemies/boss.gd")
const Groups := preload("res://scripts/world/enemy_groups.gd")
const Crystal := preload("res://scripts/world/leerenkristall.gd")
const BOSS_WARNING_TIME := 2.2
const BOSS_NEAR := 6.6       # m
const PX := Flat.PX

var player: Player
var camera: FollowCamera
var groups: Groups
var layout: Dictionary
## Wo die Stage beginnt.
var start := Vector3.ZERO
## Die Spur der Wacht: Bodenpunkte, denen Gegner nachlaufen.
var trail: Array[Vector3] = []
var boss_place := Vector3.INF
var crystals: Array = []
var chests: Array = []

## The boss and his helpers.
var _alive: Array[Enemy] = []
var _in_arena := false
var _boss_started := false
var _boss_warning_t := -1.0
var _mid := Vector3.ZERO
var _half := 12.0
var _wall: MeshInstance3D
## A breather between the last group and the boss.
var _rest := 0.0
var _late := 0.0
var _fight := false
var _fight_t := 0.0
## Schäden am Haus, die hier schon berücksichtigt sind.
var _broken := 0
var _settle_t := 0.0
var _apart := 0.0
var _far_t := {}      # wacher Gegner -> so lange schon ein Geschoss entfernt
var _far_look := 0.0


## Von main.gd, sobald das Haus steht.
func setup() -> void:
	layout = StageData.layout(GameState.stage)
	MapGen.cleared = 0
	MapGen.won = {}
	MapGen.dark = false
	SealData.begin()
	groups = Groups.new()
	groups.director = self
	groups.layout = layout
	add_child(groups)
	if StageData.peaceful():
		return   # prologue.gd und village.gd stellen die Figuren selbst auf
	start = Platz.spot([layout.start[0], layout.start[1]], layout.start[2])
	var b: Array = layout.boss_at
	boss_place = Platz.spot([b[0], b[1]], b[2])
	_half = b[3]
	put_player(start, Platz.spot([layout.arenas[0][0], layout.arenas[0][1]], layout.arenas[0][2]))
	for s: Array in layout.shards:
		var c := Crystal.new()
		add_child(c)
		var top: bool = s.size() < 4 or s[3]
		c.put(Platz.spot([s[0], s[1]], s[2], top))
		crystals.append(c)
	for i in layout.chests.size():
		var s: Array = layout.chests[i]
		var c := Dinge.Chest.new()
		c.no = i
		add_child(c)
		c.global_position = Platz.spot([s[0], s[1]], s[2], s[3])
		c.rotation.y = i * 2.1
		chests.append(c)


## Stellt die Wacht hin, mit Blick auf einen Punkt.
func put_player(at: Vector3, look: Vector3) -> void:
	player.global_position = at + Vector3.UP * 0.05
	player.plane.o = Vector3(at.x, 0, at.z)
	var d := look - at
	d.y = 0.0
	if d.length() > 0.2:
		player._set_axis(d.normalized())
		player._facing = 1.0
		camera.yaw = atan2(-d.x, -d.z)
	player._turn_yaw = camera.yaw
	camera.snap()
	trail = [at]


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or groups == null or not is_instance_valid(player):
		return
	_watch_house(delta)
	_catch_up(delta)
	_leave_trail()
	_watch_fight(delta)
	if _in_arena:
		_hold_player(delta)
	if StageData.peaceful():
		return
	groups.tick(delta)
	_rest = maxf(0.0, _rest - delta)
	if not _boss_started and _rest <= 0.0 and player.is_alive() and near_boss():
		_start_boss()
	if _boss_warning_t >= 0.0:
		_boss_warning_t -= delta
		if _boss_warning_t < 0.0:
			_spawn_boss()


## Bricht etwas, fällt alles mit, was darauf stand.
func _watch_house(delta: float) -> void:
	_settle_t -= delta
	if _settle_t > 0.0 or Bruch.me == null or Bruch.me.broken == _broken or not Bruch.me.calm():
		return
	_settle_t = 0.4
	_broken = Bruch.me.broken
	await get_tree().physics_frame     # erst jetzt kennt die Physik das Loch
	if is_inside_tree():
		settle()


## Wer durch die Decke gefallen ist und keine Spur nach oben findet, kommt nach
## einer Weile hinter der Wacht wieder dazu. Sonst müsste man ihn suchen.
func _catch_up(delta: float) -> void:
	_far_look -= delta
	if _far_look > 0.0 or _broken == 0 or not player.is_alive() or not player.is_on_floor():
		return
	_far_look = 0.5
	var now := {}
	for i in groups.places.size():
		for e: Variant in groups.members(i):
			if not is_instance_valid(e) or not e.awake or e.ai == e.AI.DEAD or e.is_travelling() or absf(e.global_position.y - player.global_position.y) < 7.0 \
					or Flat.clear(e.center3(), player.center3()):
				continue
			var t: float = _far_t.get(e, 0.0) + 0.5
			if t < 5.0:
				now[e] = t
				continue
			var at := _inside(player.global_position - player.ahead() * 5.0)
			if Platz.is_free(at + Vector3.UP * 0.1, 0.5) and absf(at.y - player.global_position.y) < 4.0:
				e.global_position = at + Vector3.UP * 0.1
				e.vel = Vector2.ZERO
			else:
				now[e] = 4.0     # kein Platz: gleich noch einmal
	_far_t = now


func settle() -> void:
	for i in groups.places.size():
		groups.places[i] = _down(groups.places[i], 0.0)
		for e: Variant in groups.members(i):
			if not is_instance_valid(e) or e.awake or e.ai == e.AI.DEAD:
				continue
			var air: float = maxf(0.0, minf(float(e.data.get("hover", 120.0)), 170.0) / PX) if e._is_flyer() else 0.03
			var to := _down(e.home, air)
			if to.y > e.home.y - 0.5:
				continue
			e.home = to
			e.stroll = 0.0
			if e.dozing:
				e.global_position = to
			else:
				e.wake()      # fällt von selbst
	for c: Variant in crystals:
		if is_instance_valid(c):
			_drop(c, 0.9)
	for c: Variant in chests:
		if is_instance_valid(c):
			_drop(c, 0.0)
	if boss_place.is_finite() and not _boss_started:
		var low := _down(boss_place, 0.0)
		if low != boss_place:
			boss_place = _open_ground(low)


## Der Boden unter einem Punkt, wenn der alte weg ist.
func _down(at: Vector3, air: float) -> Vector3:
	var g := Flat.ground(at + Vector3.UP * 0.3, 140.0)
	return Vector3(at.x, g + air, at.z) if is_finite(g) and g + air < at.y - 0.5 else at


## Freier Boden in der Nähe, auf der Höhe, die dort am häufigsten ist: also
## nicht oben auf einem Kasten, der ein Geschoss tiefer steht.
func _open_ground(at: Vector3) -> Vector3:
	var levels := {}
	for i in 90:
		var off := Vector2.from_angle(i * 2.4) * 22.0 * sqrt(i / 90.0)
		var q := at + Vector3(off.x, 0.0, off.y)
		q.y = Flat.ground(at + Vector3(off.x, 14.0, off.y), 160.0)
		if not is_finite(q.y) or not Platz.is_free(q, 0.5) or Platz.covered(q):
			continue
		var k := roundi(q.y / 2.0)
		if not levels.has(k):
			levels[k] = []
		levels[k].append(q)
	var best := []
	for k: int in levels:
		if levels[k].size() > best.size():
			best = levels[k]
	return best[0] if not best.is_empty() else at


func _drop(n: Node3D, air: float) -> void:
	var to := _down(n.global_position, air)
	if to != n.global_position:
		var t := n.create_tween()
		t.tween_property(n, "global_position", to, clampf(sqrt((n.global_position.y - to.y) / 20.0), 0.1, 1.2)).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


func near_boss() -> bool:
	var d := player.global_position - boss_place
	return absf(d.y) < 3.0 and Vector2(d.x, d.z).length() < BOSS_NEAR and Flat.clear(player.center3(), boss_place + Vector3.UP * 1.2)


func _leave_trail() -> void:
	if not player.is_on_floor():
		return
	var at := player.global_position
	if trail.is_empty() or trail[-1].distance_to(at) > 1.2:
		trail.append(at)
		if trail.size() > 200:
			trail.pop_front()


func _start_boss() -> void:
	_boss_started = true
	_lock_arena(boss_place, _half)
	_boss_warning_t = BOSS_WARNING_TIME
	boss_warning.emit()


func _spawn_boss() -> void:
	var boss: Enemy = BossScript.new()
	boss.setup("boss", GameState.enemy_mult())
	boss.def = StageData.boss_def(GameState.stage)
	boss.display_name = boss.def.name
	boss.title = boss.def.title
	var away := _mid - player.global_position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.5 else -player.ahead()
	boss.position = _inside(_mid + away * _half * 0.5) + Vector3.UP * 8.0
	boss.zone = _mid
	boss.zone_r = _half
	boss.died.connect(_on_enemy_died)
	add_child(boss)
	_alive.append(boss)
	boss_spawned.emit(boss)


## An enemy of the stage, not in the house yet. "key!" in a list = always an
## elite (story casts, StoryData.CASTS).
func make(key: String) -> Enemy:
	var forced := key.ends_with("!")
	key = key.trim_suffix("!")
	var e: Enemy = EnemyScript.new()
	e.setup(key, GameState.enemy_mult())
	e.theme_tint = EnemyData.enemy_tint(GameState.stage)
	if forced or randf() < EnemyData.elite_chance(GameState.power_stage()) + StageData.mod("elite_add", 0.0) + _elite_extra():
		e.make_elite(EnemyData.elite_affixes(GameState.stage).pick_random())
	e.died.connect(_on_enemy_died)
	return e


## Difficulty: more or fewer elites, but never any in stage 1.
func _elite_extra() -> float:
	return DifficultyData.val("elite_add") if GameState.power_stage() > 1 else 0.0


## Ein Punkt im Kampfplatz, vor der nächsten Wand und auf seinem Boden.
func _inside(at: Vector3) -> Vector3:
	var mid := _mid if _in_arena else player.global_position
	var r := (_half if _in_arena else 9.0) - 0.8
	var d := at - mid
	d.y = 0.0
	d = d.limit_length(r)
	var from := mid + Vector3.UP * 1.4
	var hit := Flat.space().intersect_ray(PhysicsRayQueryParameters3D.create(from, from + d, 1))
	if hit:
		d = d.normalized() * maxf(0.0, from.distance_to(hit.position) - 0.9)
	var p := mid + d
	var g := Flat.ground(p + Vector3.UP * 1.4, 4.0)
	p.y = g if is_finite(g) else mid.y
	return p


## A boss's double: same look and moves, little HP (boss_core.gd "split").
## x in px, im Blick dessen, der ihn ruft.
func spawn_decoy(src: Enemy, x: float) -> Enemy:
	var e: Enemy = BossScript.new()
	e.setup("decoy", GameState.enemy_mult())
	e.def = src.def
	e.decoy = true
	e.bar_i = src.bar_i
	e.display_name = src.display_name
	e.position = _inside(Flat.at(Vector2(x, -src.global_position.y * PX))) + Vector3.UP * 0.1
	e.zone = src.zone
	e.zone_r = src.zone_r
	e.died.connect(_on_enemy_died)
	add_child(e)
	_alive.append(e)
	return e


## Boss helpers (summons, shadow clones) drop in at x. `from`: what crawls out
## of an enemy when it dies.
func spawn_minion(key: String, x: float, hp_mult := 1.0, from: Enemy = null) -> Enemy:
	var e: Enemy = EnemyScript.new()
	e.setup(key, GameState.enemy_mult() * hp_mult)
	e.theme_tint = EnemyData.enemy_tint(GameState.stage)
	e.died.connect(_on_enemy_died)
	var at := Flat.at(Vector2(x, -(from.global_position.y if from else player.global_position.y) * PX))
	if from and from.grp >= 0:
		e.position = at + Vector3.UP * 0.4
		groups.join(e, from.grp)
		return e
	e.position = _inside(at) + Vector3.UP * 5.0
	add_child(e)
	_alive.append(e)
	return e


func _on_enemy_died(e: Enemy) -> void:
	_alive.erase(e)
	enemy_killed.emit(e)
	groups.lost(e)
	# Boss down: its summons vanish with it.
	if e.type_key == "boss":
		for other in _alive.duplicate():
			if is_instance_valid(other) and other.ai != other.AI.DEAD:
				other.take_hit(int(other.hp) + 1, Vector2(0, -200), false)
		groups.scatter()
		_unlock_arena()


# ---------------------------------------------------------------------------
# Arena lock
# ---------------------------------------------------------------------------

func _lock_arena(mid: Vector3, half: float) -> void:
	_unlock_arena()
	_in_arena = true
	_mid = mid
	_half = half
	_late = 0.0
	# Ein niedriger Schein am Rand, wie die Wände im 2D-Spiel.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Color(1.0, 0.75, 0.3) if StageData.prologue else Color(0.6, 0.3, 1.0)
	for i in 72:
		var a := TAU * i / 72.0
		var b := TAU * (i + 1) / 72.0
		var p := Vector3(cos(a), 0, sin(a)) * half
		var q := Vector3(cos(b), 0, sin(b)) * half
		for row: Array in [[0.0, 0.12, 0.9, 0.9], [0.12, 5.0, 0.4, 0.0]]:
			var pts := [p + Vector3.UP * row[0], q + Vector3.UP * row[0], q + Vector3.UP * row[1], p + Vector3.UP * row[1]]
			for k: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(Color(c, row[2] if k < 2 else row[3]))
				st.add_vertex(pts[k])
	_wall = MeshInstance3D.new()
	_wall.mesh = st.commit()
	_wall.material_override = Kit.light(Color.WHITE)
	_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_wall)
	_wall.global_position = mid + Vector3.UP * 0.05


func _unlock_arena() -> void:
	_in_arena = false
	if _wall:
		_wall.queue_free()
		_wall = null


## Niemand läuft aus dem Kampf. Wer auf anderem Weg verschwindet (Flug, Stoß
## die Stiege hinunter), wird zurückgeholt.
func _hold_player(delta: float) -> void:
	var d := player.global_position - _mid
	var flat := Vector3(d.x, 0, d.z)
	var most := _half - 0.35
	if flat.length() > most and flat.length() < _half + 2.5:
		var to := _mid + flat.normalized() * most
		player.global_position.x = to.x
		player.global_position.z = to.z
	if flat.length() < _half + 0.5 and player.is_on_floor() and player.is_alive():
		_same_floor(delta)
		d.y = player.global_position.y - _mid.y
	if not player.is_alive() or (flat.length() < _half + 0.5 and d.y > -30.0 and d.y < 17.0):
		_late = 0.0
		return
	_late += delta
	if _late > 2.0:
		_late = 0.0
		player.global_position = _mid + Vector3.UP * 0.1
		player.vel = Vector2.ZERO
		camera.snap()


## Bricht im Kampf die Decke durch, geht er dort weiter, wo die Wacht steht.
func _same_floor(delta: float) -> void:
	var y := player.global_position.y
	if absf(y - _mid.y) > 3.0:
		_mid.y = y
		if _wall:
			_wall.global_position.y = y + 0.05
	var far := _alive.filter(func(e: Variant) -> bool: return is_instance_valid(e) and e.zone_r > 0.0 and e.ai != e.AI.DEAD and absf(e.global_position.y - y) > 9.0)
	_apart = _apart + delta if not far.is_empty() else 0.0
	if _apart < 2.0:
		return
	_apart = 0.0
	for e: Enemy in far:
		e.global_position = _inside(player.global_position + player.ahead() * 4.0) + Vector3.UP * 6.0
		e.vel = Vector2.ZERO
		e.zone.y = y


# ---------------------------------------------------------------------------
# The way on
# ---------------------------------------------------------------------------

## Wo es weitergeht: die nächste Gruppe, die noch steht, sonst der Boss.
func goal() -> Vector3:
	if groups == null or StageData.peaceful():
		return Vector3.INF
	for i in groups.places.size():
		if not MapGen.won.has(i):
			# Wer davon wach ist, kommt von selbst: gezeigt wird, wer noch steht.
			var sleeping := groups.members(i).filter(func(e: Variant) -> bool: return is_instance_valid(e) and not e.awake)
			if not sleeping.is_empty():
				return sleeping[0].home
	return boss_place if not _boss_started else Vector3.INF


## "Weiter ins Esszimmer" and so on, for the banner after a group.
func way_text() -> String:
	var to := goal()
	if not to.is_finite():
		return "Hier wartet noch jemand"
	var name := Haus.place(to)
	if to == boss_place:
		return "Weiter zum Boss: %s" % name
	return "Gleich hier geht es weiter" if name == Haus.place(player.global_position) else "Weiter: %s" % name


## First line of what to do, on the chapter card.
func start_text() -> String:
	return "%s: der Pfeil oben zeigt den Weg, M öffnet den Hausplan" % layout.place if not GameInput.touch_ui() else "%s: der Pfeil oben zeigt den Weg" % layout.place


## Is the boss arena locked (or the one of the prologue)?
func in_arena() -> bool:
	return _in_arena


## Is an awake enemy close to our player, or the boss here?
func fighting() -> bool:
	return _in_arena or _fight


func _watch_fight(delta: float) -> void:
	_fight_t -= delta
	if _fight_t > 0.0:
		return
	_fight_t = 0.2
	var at := player.global_position
	_fight = get_tree().get_nodes_in_group("enemies").any(func(e: Node) -> bool:
		return e is Enemy and e.awake and e.ai != e.AI.DEAD and e.global_position.distance_to(at) * PX < 760.0)
