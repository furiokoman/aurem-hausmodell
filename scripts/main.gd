extends Node3D
## Ablauf: Haus aufbauen, Dorf, Lager, Truhen und Feuer verteilen, Kapitel und
## Bosse, Tod und Wiederkehr. Geschichte: data/kapitel.gd, Orte: data/orte.gd.

const NEAR := 46.0        # ab hier erscheint ein Lager
const FAR := 85.0         # ab hier verschwindet es wieder

var player: Player
var camera: FollowCamera
var hud: Hud
var haus: Haus
var world: Node3D
var fx: Node3D
var stone: Dinge.Stone
var boss: Boss
var fires: Array[Dinge.Fire] = []
var chests: Array[Dinge.Chest] = []
var feathers: Array[Dinge.Feather] = []
var people: Array[Dorfbewohner] = []
## Lager: id -> {data, at, alive: Array, out: bool}
var camps := {}
var playing := false
var ready_done := false
var _music: AudioStreamPlayer
var _tune := ""
var _tick := 0.0
var _save_wait := 60.0
var _place := ""
var _dead := false
var _spots := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false
	hud = Hud.new()
	hud.main = self
	add_child(hud)
	hud.loading(true)
	apply_options()
	await get_tree().process_frame
	await get_tree().process_frame
	world = Node3D.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	haus = Haus.new()
	world.add_child(haus)
	fx = Node3D.new()
	world.add_child(fx)
	GameFeel.fx_root = fx
	player = Player.new()
	world.add_child(player)
	camera = FollowCamera.new()
	world.add_child(camera)
	camera.target = player
	player.camera = camera
	GameFeel.camera = camera
	GameFeel.player = player
	haus.player = player
	hud.player = player
	player.died.connect(_lost)
	Game.level_up.connect(_level_up)
	_music = AudioStreamPlayer.new()
	add_child(_music)
	player.global_position = Haus.p(2.75, 6.9, 0.4)
	# Die Physik kennt das Haus erst nach einem Schritt.
	await get_tree().physics_frame
	await get_tree().physics_frame
	_populate()
	_put_at_fire(Game.last_fire)
	for i in 4:
		await get_tree().physics_frame
	camera.snap()
	await get_tree().physics_frame
	ready_done = true
	hud.loading(false)
	apply_options()
	hud.show_title()
	get_tree().paused = true
	music("title")


# --- Aufbau -----------------------------------------------------------------

## Fester, freier Boden nahe einem Ort. top = oben auf Möbeln.
func spot(at: Array, f: String, top := false) -> Vector3:
	var key := "%s%s%s" % [at, f, top]
	if _spots.has(key):
		return _spots[key]
	var out := Haus.p(at[0], at[1], Haus.ground(at[0], at[1]) if f == "A" else Haus.FLOOR_Z[f] + 0.05)
	for i in 90:
		var off := Vector2.from_angle(i * 2.4) * 0.045 * sqrt(i) * (1.6 if f == "A" else 1.0)
		var x: float = at[0] + off.x * 2.2
		var y: float = at[1] + off.y * 2.2
		var floor_z: float = Haus.ground(x, y) if f == "A" else Haus.FLOOR_Z[f]
		var from: float = floor_z + (2.0 if f != "K" else 1.75)
		if f == "D":
			from = floor_z + 1.6
		if not top:
			from = floor_z + 1.0
		var ray := PhysicsRayQueryParameters3D.create(Haus.p(x, y, from), Haus.p(x, y, floor_z - 0.5), 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit or hit.normal.y < 0.85:
			continue
		var z := Haus.to_house(hit.position).z
		if not top and absf(z - floor_z) > (0.3 if f == "A" else 0.14):
			continue
		if top and z - floor_z < 0.3:
			continue
		if _free(hit.position, 0.5) and (top or not _covered(hit.position)):
			out = hit.position
			break
	_spots[key] = out
	return out


## Steckt der Punkt in einem Möbel? Innen sind die Netze hohl.
func _covered(at: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.UP * 12.0, 1)
	return not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _free(at: Vector3, r: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := CapsuleShape3D.new()
	s.radius = r
	s.height = 1.9
	q.shape = s
	q.transform.origin = at + Vector3(0, 1.35, 0)
	q.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _populate() -> void:
	for d: Dictionary in Orte.FIRES:
		var f := Dinge.Fire.new()
		f.id = d.id
		f.title = d.name
		f.lit = Game.fires.has(d.id)
		world.add_child(f)
		f.global_position = spot(d.at, d.f)
		fires.append(f)
	for d: Dictionary in Orte.CHESTS:
		var c := Dinge.Chest.new()
		c.data = d
		c.open = Game.chests.has(d.id)
		world.add_child(c)
		c.global_position = spot(d.at, d.f, d.get("top", false))
		c.rotation.y = randf() * TAU
		chests.append(c)
	for i in Orte.FEATHERS.size():
		if Game.feathers.has(str(i)):
			continue
		var d: Array = Orte.FEATHERS[i]
		var f := Dinge.Feather.new()
		f.id = str(i)
		world.add_child(f)
		f.global_position = spot([d[0], d[1]], d[2], true)
		feathers.append(f)
	for d: Dictionary in Orte.PEOPLE:
		var n := Dorfbewohner.new()
		n.data = d
		world.add_child(n)
		n.global_position = spot(d.at, d.f)
		people.append(n)
		_block(n.global_position)
	for d: Dictionary in Orte.CAMPS:
		camps[d.id] = {"data": d, "at": spot(d.at, d.f), "alive": [], "out": false}
	_place_stone()


func _block(at: Vector3) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 8
	var c := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = 0.35
	s.height = 1.8
	c.shape = s
	b.add_child(c)
	world.add_child(b)
	b.global_position = at + Vector3.UP * 0.9


func _place_stone() -> void:
	if stone:
		stone.queue_free()
		stone = null
	if Game.chapter >= Kapitel.LIST.size():
		return
	var k: Dictionary = Kapitel.LIST[Game.chapter]
	stone = Dinge.Stone.new()
	stone.color = k.boss.accent
	world.add_child(stone)
	stone.global_position = spot(k.at, k.f)


func reset_all() -> void:
	Game.reset()
	for id: String in camps:
		_pack_camp(camps[id])
	for f in fires:
		f.light(Game.fires.has(f.id))
	for n in chests + feathers + people:
		n.queue_free()
	for f in fires:
		f.queue_free()
	chests.clear()
	feathers.clear()
	people.clear()
	fires.clear()
	_end_boss()
	_populate()
	_put_at_fire("kamin")


# --- Titel und Neustart -----------------------------------------------------

func start(new_game: bool) -> void:
	if new_game:
		reset_all()
	get_tree().paused = false
	playing = true
	hud.hide_title()
	_place = ""
	camera.snap()
	if new_game or Game.fresh:
		Game.fresh = false
		hud.talk("", Kapitel.INTRO)
	capture(true)


func capture(on: bool) -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE


func _put_at_fire(id: String) -> void:
	var f: Dinge.Fire = fires[0]
	for q in fires:
		if q.id == id:
			f = q
	var at := f.global_position + Vector3(0, 0.1, 1.7)
	for i in 12:
		var a := i * TAU / 12.0
		var q := f.global_position + Vector3(sin(a), 0, cos(a)) * 1.9
		if _free(q + Vector3.UP * 0.1, 0.4) and _has_floor(q):
			at = q + Vector3.UP * 0.1
			break
	player.global_position = at
	player.safe_spot = at
	player.velocity = Vector3.ZERO
	player.state = Player.State.NORMAL
	player.hp = Game.max_hp()
	player.energy = 100.0
	player.stamina = Game.max_stamina()
	player.posture = PlayerData.GUARD.posture
	player.broken = 0.0
	player.lock_target = null
	player.collision_mask = 1 | 4 | 8
	var d := f.global_position - at
	player.rotation.y = atan2(-d.x, -d.z)
	camera.yaw = player.rotation.y
	camera.pitch = -0.22
	camera.snap()


func _has_floor(at: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.8, at + Vector3.DOWN * 0.8, 1)
	return not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _lost() -> void:
	if _dead:
		return
	_dead = true
	hud.title("Gefallen", "Das Feuer ruft die Wacht zurück", 3.2)
	await get_tree().create_timer(3.0, false).timeout
	_end_boss()
	_reset_camps()
	_put_at_fire(Game.last_fire)
	_dead = false


func _level_up() -> void:
	if not playing:
		return
	player.hp = Game.max_hp()
	hud.title("Stufe %d" % Game.level, "Mehr Leben, mehr Schaden", 2.2)
	Sfx.play("level", 1.0)
	Warnkreis.wave(player.global_position, 6.0, 0.8, Color(1.0, 0.85, 0.4))


# --- Jede Weile -------------------------------------------------------------

func _process(delta: float) -> void:
	if not ready_done or get_tree().paused:
		return
	Game.playtime += delta
	_save_wait -= delta
	if _save_wait <= 0.0:
		_save_wait = 60.0
		Game.save()
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.2
	var at := player.global_position
	for id: String in camps:
		_camp(camps[id], at)
	for f in fires:
		if not f.lit and f.global_position.distance_to(at) < 4.5 and _fire_open(f.id):
			f.light(true)
			Game.fires[f.id] = true
			hud.title("Wachfeuer entzündet", f.title, 2.4)
			Sfx.play("bell")
			Game.save()
	for f in feathers.duplicate():
		if f.global_position.distance_to(at) < 1.9:
			feathers.erase(f)
			f.queue_free()
			Game.feathers[f.id] = true
			Sfx.play("pickup", 1.0)
			var n: int = Game.feathers.size()
			hud.toast("Miras Feder %d / %d" % [n, Orte.FEATHERS.size()] + ("   Mehr Ausdauer!" if n % 3 == 0 else ""))
			Game.changed.emit()
	if stone:
		stone.ready_now = _stone_ready() and boss == null
	if boss and is_instance_valid(boss) and boss.is_alive() and boss.global_position.distance_to(at) > 75.0:
		_end_boss()
		hud.toast("Der Siegelstein schließt sich wieder")
	var place := Haus.place(at)
	if place != _place:
		_place = place
		var f := Haus.floor_at(at)
		hud.place(place, Haus.FLOOR_NAMES.get(f, "Draußen"))
	_choose_music()
	hud.prompt(_near_text())


func _fire_open(id: String) -> bool:
	for d: Dictionary in Orte.FIRES:
		if d.id == id:
			return Game.chapter >= d.get("chapter", 0)
	return true


func music(tune: String) -> void:
	if tune == _tune:
		return
	_tune = tune
	_music.stream = load("res://assets/music/%s.ogg" % tune)
	_music.stream.loop = true
	_music.volume_db = -13.0 + linear_to_db(maxf(0.001, float(Game.options.music)))
	_music.play()


func _choose_music() -> void:
	var f := Haus.floor_at(player.global_position)
	var by_floor: String = {"K": "desert", "E": "village", "O": "harbor", "D": "rift"}.get(f, "forest")
	if boss and is_instance_valid(boss):
		by_floor = {"K": "desert_boss", "E": "village_boss" if Game.chapter == 0 else "harbor_boss", "D": "rift_boss"}.get(f, "forest_boss")
	music(by_floor)


# --- Lager ------------------------------------------------------------------

func _camp(c: Dictionary, at: Vector3) -> void:
	var d: Vector3 = c.at - at
	var near := Vector2(d.x, d.z).length() < NEAR and absf(d.y) < 16.0
	if not c.out and near and not Game.cleared.has(c.data.id) and boss == null and _camp_open(c.data):
		c.out = true
		var types: Array = c.data.types
		for i in types.size():
			var a := TAU * i / types.size() + 0.6
			var r: float = c.data.r
			var p := spot([c.data.at[0] + sin(a) * r, c.data.at[1] + cos(a) * r], c.data.f)
			if absf(p.y - c.at.y) > 6.0:
				p = c.at
			var e := spawn_enemy(types[i], c.data.level, p + Vector3.UP * 0.1)
			c.alive.append(e)
			e.died.connect(_camp_loss.bind(c))
			e.noticed.connect(func() -> void:
				for q in c.alive:
					if is_instance_valid(q) and q.is_alive():
						q.wake())
	elif c.out and (Vector2(d.x, d.z).length() > FAR or absf(d.y) > 24.0):
		_pack_camp(c)


## Lager am Dachboden erst, wenn die Geschichte dort ist.
func _camp_open(d: Dictionary) -> bool:
	return d.f != "D" or Game.chapter >= 4


func spawn_enemy(type: String, level: int, at: Vector3) -> Enemy:
	var e := Enemy.new()
	e.setup(type, player, level)
	e.position = at
	world.add_child(e)
	e.died.connect(_reward)
	return e


func _reward(e: Enemy) -> void:
	var k := 1.0 + 0.22 * (e.level - 1)
	Game.ember += roundi(e.data.ember * k * randf_range(0.8, 1.2))
	if randf() < 0.05 and not e is Boss:
		Game.steel += 1
		hud.toast("+1 Glutstahl")
	Game.add_xp(e.data.xp * k)


func _camp_loss(e: Enemy, c: Dictionary) -> void:
	c.alive.erase(e)
	if not c.alive.is_empty():
		return
	c.out = false
	var id: String = c.data.id
	Game.cleared[id] = true
	Game.ember += 10 + 6 * int(c.data.level)
	Sfx.play("victory", 1.0)
	hud.title("Lager besiegt", _camp_progress(id), 2.2)
	if id in TILO_CAMPS and Game.tilo == 1:
		Game.tilo_camps[id] = true
	if _stone_ready() and id in Kapitel.LIST[Game.chapter].camps:
		hud.toast("Der Siegelstein ist wach: %s" % Kapitel.LIST[Game.chapter].region)
	Game.changed.emit()
	Game.save()


func _camp_progress(id: String) -> String:
	if Game.chapter < Kapitel.LIST.size() and id in Kapitel.LIST[Game.chapter].camps:
		var n := _camps_done()
		return "%d von %d rund um den Siegelstein" % [n, Kapitel.LIST[Game.chapter].camps.size()]
	return "Hier ist es wieder ruhig"


func _pack_camp(c: Dictionary) -> void:
	for e in c.alive:
		if is_instance_valid(e):
			e.remove_from_group("enemies")
			e.queue_free()
	c.alive.clear()
	c.out = false


## Nach dem Ausruhen stehen die Masken wieder auf, außer denen des Kapitels.
func _reset_camps() -> void:
	var keep: Array = Kapitel.LIST[Game.chapter].camps if Game.chapter < Kapitel.LIST.size() else []
	for id: String in camps:
		_pack_camp(camps[id])
		if not id in keep and not (id in TILO_CAMPS and Game.tilo == 1):
			Game.cleared.erase(id)


# --- Kapitel und Bosse ------------------------------------------------------

func _camps_done() -> int:
	var n := 0
	if Game.chapter < Kapitel.LIST.size():
		for id: String in Kapitel.LIST[Game.chapter].camps:
			n += 1 if Game.cleared.has(id) else 0
	return n


func _stone_ready() -> bool:
	return Game.chapter < Kapitel.LIST.size() and Game.talked and _camps_done() == Kapitel.LIST[Game.chapter].camps.size()


func _touch_stone() -> void:
	var k: Dictionary = Kapitel.LIST[Game.chapter]
	boss = Boss.new()
	boss.setup_boss(k.boss, player)
	var at := stone.global_position
	var away := at - player.global_position
	for i in 14:       # am liebsten hinter dem Stein, gegenüber der Wacht
		var a := atan2(away.x, away.z) + ceili(i / 2.0) * (1 if i % 2 else -1) * TAU / 14.0
		var q := at + Vector3(sin(a), 0, cos(a)) * 6.5
		if q.distance_to(player.global_position) > 5.0 and _free(q + Vector3.UP * 0.3, 0.7) and _has_floor(q):
			at = q
			break
	boss.position = at + Vector3.UP * 0.2
	world.add_child(boss)
	player.lock_target = boss
	boss.calls.connect(_boss_calls)
	boss.died.connect(_boss_down)
	boss.died.connect(_reward)
	for id: String in camps:
		_pack_camp(camps[id])
	Sfx.play("bell", 0.7)
	GameFeel.shake(0.5)
	hud.title(k.boss.name, k.boss.title, 3.0)
	hud.say(k.boss.name, k.greet)


func _boss_calls(n: int) -> void:
	for i in n:
		var a := randf() * TAU
		var q := boss.global_position + Vector3(sin(a), 0, cos(a)) * 4.0
		if not _free(q + Vector3.UP * 0.3, 0.45) or not _has_floor(q):
			q = boss.global_position + boss.facing() * 2.0
		var e := spawn_enemy(["grunt", "runner", "flyer"].pick_random(), maxi(1, boss.level - 2), q + Vector3.UP * 0.2)
		e.awake = true


func _boss_down(_e: Enemy) -> void:
	var k: Dictionary = Kapitel.LIST[Game.chapter]
	boss = null
	for e: Enemy in get_tree().get_nodes_in_group("enemies"):
		e.take_hit(9999.0, Vector3.UP * 4.0)
	GameFeel.shake(0.8)
	Engine.time_scale = 1.0
	Sfx.play("victory", 0.8)
	hud.title(k.boss.name + " ist gefallen", "Der Siegelstein gehört wieder dem Orden", 3.5)
	Game.chapter += 1
	Game.bosses += 1
	Game.talked = false
	Game.steel += 2 + Game.bosses
	if k.skill != "" and not Game.has_skill(k.skill):
		Game.skills.append(k.skill)
	player.heal(1.0)
	Game.changed.emit()
	Game.save()
	await get_tree().create_timer(2.6, false).timeout
	var lines: Array = k.end.duplicate()
	if k.skill != "":
		var s: Dictionary = Kapitel.SKILLS[k.skill]
		lines.append("Neuer Skill: %s. %s. Taste %s." % [s.name, s.text, GameInput.key(s.key)])
	hud.talk("", lines)
	_place_stone()


func _end_boss() -> void:
	if boss and is_instance_valid(boss):
		boss.queue_free()
		for e: Enemy in get_tree().get_nodes_in_group("enemies"):
			e.remove_from_group("enemies")
			e.queue_free()
		for id: String in camps:
			camps[id].alive.clear()
			camps[id].out = false
	boss = null


## Was als Nächstes zu tun ist: [Text, Ort oder null]
func quest() -> Array:
	if Game.chapter >= Kapitel.LIST.size():
		return ["Das Haus gehört der Wacht. Truhen, Federn und Lager warten noch.", null]
	var k: Dictionary = Kapitel.LIST[Game.chapter]
	if not Game.talked:
		return ["Mit Oda am Kamin reden", people[0].global_position]
	if boss and is_instance_valid(boss):
		return ["%s besiegen" % k.boss.name, null]
	if _stone_ready():
		return ["Siegelstein berühren: %s" % k.region, stone.global_position]
	var best = null
	for id: String in k.camps:
		if not Game.cleared.has(id):
			var at: Vector3 = camps[id].at
			if best == null or at.distance_to(player.global_position) < best.distance_to(player.global_position):
				best = at
	return ["Lager der Masken besiegen (%d/%d)" % [_camps_done(), k.camps.size()], best]


## Wohin der Wegweiser zeigt: über Stiege oder Haustür, wenn nötig.
func waypoint(target: Vector3) -> Dictionary:
	var a := Haus.floor_at(player.global_position)
	var b := Haus.floor_at(target)
	if a == b:
		return {"at": target, "how": ""}
	var i := Haus.FLOORS.find(a)
	var j := Haus.FLOORS.find(b)
	if b == "D" or a == "D":
		var best: Dinge.Fire = null
		for f in fires:
			if f.lit and (best == null or f.global_position.distance_to(player.global_position) < best.global_position.distance_to(player.global_position)):
				best = f
		return {"at": best.global_position, "how": "Mira ruft man am Wachfeuer"}
	if a == "" or (b == "" and a == "E"):
		return {"at": Haus.p(4.75, -0.8, 0.35), "how": "Haustür"}
	if b == "":
		j = 1
	if a == "E":
		return {"at": Haus.p(6.75, 1.0, 0.5), "how": "Stiege hinauf"} if j > 1 else {"at": Haus.p(6.55, 2.04, 0.4), "how": "Kellertür"}
	if a == "O":
		return {"at": Haus.p(6.75, 2.0, 3.1), "how": "Stiege hinunter"}
	return {"at": Haus.p(6.5, 0.9, -1.8) if j > i else target, "how": "Stiege hinauf"}


# --- Reden, öffnen, ausruhen ------------------------------------------------

const TILO_CAMPS := ["o1", "o3", "o5"]


func _near() -> Array:
	var at := player.global_position
	var best := 3.0
	var out := []
	for n in people:
		if n.global_position.distance_to(at) < best:
			best = n.global_position.distance_to(at)
			out = ["reden", n]
	for c in chests:
		if not c.open and c.global_position.distance_to(at) < minf(best, 2.4):
			best = c.global_position.distance_to(at)
			out = ["truhe", c]
	if stone and stone.ready_now and stone.global_position.distance_to(at) < minf(best + 0.6, 3.0):
		best = 0.0
		out = ["stein", stone]
	for f in fires:
		if f.lit and f.global_position.distance_to(at) < minf(best, 2.6):
			best = f.global_position.distance_to(at)
			out = ["feuer", f]
	return out


func _near_text() -> String:
	if not player.is_alive() or player.talking:
		return ""
	var n := _near()
	if n.is_empty():
		return ""
	var what: String = {"reden": "Reden", "truhe": "Öffnen", "stein": "Siegelstein berühren", "feuer": "Ausruhen und reisen"}[n[0]]
	if n[0] == "reden":
		what = "Mit %s reden" % n[1].data.name
	return "%s   %s" % [GameInput.key("interact"), what]


func interact() -> void:
	var n := _near()
	if n.is_empty() or not player.is_alive() or not player.is_on_floor():
		return
	match n[0]:
		"reden": _talk(n[1].data)
		"truhe": _open(n[1])
		"stein": _touch_stone()
		"feuer": _rest(n[1])


func _open(c: Dinge.Chest) -> void:
	c.set_open()
	Game.chests[c.data.id] = true
	Game.ember += int(c.data.ember)
	Game.steel += int(c.data.steel)
	Game.add_xp(12.0 + c.data.ember * 0.3)
	Sfx.play("pickup", 0.8)
	hud.toast("+%d Glut" % c.data.ember + ("   +%d Glutstahl" % c.data.steel if c.data.steel > 0 else ""))
	Game.save()


func _rest(f: Dinge.Fire) -> void:
	for e: Enemy in get_tree().get_nodes_in_group("enemies"):
		if e.awake and e.is_alive() and e.global_position.distance_to(player.global_position) < 25.0:
			hud.toast("Nicht, solange Masken in der Nähe sind")
			Sfx.play("no")
			return
	Game.last_fire = f.id
	Game.potions = Game.belt
	_reset_camps()
	player.hp = Game.max_hp()
	player.energy = 100.0
	Game.save()
	Game.changed.emit()
	Sfx.play("potion", 0.7)
	hud.fire_menu(f)


func travel(id: String) -> void:
	_put_at_fire(id)
	Game.last_fire = id
	Game.save()
	haus.look_from(player.global_position)
	hud.fade()


func sleep_until(hour: float) -> void:
	haus.hour = hour
	hud.fade()


func _talk(d: Dictionary) -> void:
	Sfx.play("talk")
	match d.id:
		"oda":
			if Game.chapter >= Kapitel.LIST.size():
				hud.talk("Oda", Kapitel.AFTER)
			else:
				hud.talk("Oda", Kapitel.LIST[Game.chapter].oda, func() -> void:
					if not Game.talked:
						Game.talked = true
						Game.save()
						hud.title("Kapitel %d" % (Game.chapter + 1), Kapitel.LIST[Game.chapter].name, 3.0)
					Game.changed.emit())
		"ilka":
			_shop_ilka()
		"brann":
			_shop_brann()
		"jorun":
			var n: int = Game.feathers.size()
			var text := "Mira verliert Federn, wenn sie über das Haus fliegt. Sie landen immer ganz oben: auf Tischen, Kästen, Regalen."
			hud.talk("Jorun", [text, "Je drei Federn nähe ich in den Schal. Dann trägt er länger beim Klettern und Gleiten. Bis jetzt sind es %d von %d." % [n, Orte.FEATHERS.size()],
				"Klettern geht fast überall: an die Wand laufen und Springen halten. Und wer im Fallen Springen hält, der segelt."])
		"tilo":
			_talk_tilo()


func _shop_ilka() -> void:
	var price := 18 + 6 * Game.level
	var belt := 90 * (Game.belt - 2) * (Game.belt - 2)
	var o := []
	if Game.potions < Game.belt:
		o.append(["Trank kaufen (%d Glut)" % price, func() -> void:
			if _pay(price, 0):
				Game.potions += 1
			_shop_ilka()])
	if Game.belt < Game.BELT_MAX:
		o.append(["Platz am Gürtel (%d Glut)" % belt, func() -> void:
			if _pay(belt, 0):
				Game.belt += 1
				Game.potions += 1
			_shop_ilka()])
	o.append(["Gehen", Callable()])
	hud.ask("Ilka", "Der Trank schmeckt scheußlich. Daran merkt man, dass er wirkt.\n\nTränke: %d von %d.   Glut: %d" % [Game.potions, Game.belt, Game.ember], o)


func _shop_brann() -> void:
	var o := []
	var text := "Hm. Zeig die Klinge. Hm. "
	if Game.weapon + 1 < Game.WEAPONS.size():
		var p: Array = Game.weapon_price()
		text += "Daraus mache ich eine %s.\n\nJetzt: %s.   Glut: %d   Glutstahl: %d" % [Game.WEAPONS[Game.weapon + 1], Game.WEAPONS[Game.weapon], Game.ember, Game.steel]
		o.append(["Schmieden (%d Glut, %d Glutstahl)" % p, func() -> void:
			if _pay(p[0], p[1]):
				Game.weapon += 1
				hud.title(Game.WEAPONS[Game.weapon], "Mehr Schaden", 2.2)
			_shop_brann()])
	else:
		text += "Besser geht es nicht. Nicht in diesem Haus."
	o.append(["Gehen", Callable()])
	hud.ask("Brann", text, o)


func _pay(ember: int, steel: int) -> bool:
	if Game.ember < ember or Game.steel < steel:
		Sfx.play("no")
		hud.toast("Dafür reicht es noch nicht")
		return false
	Game.ember -= ember
	Game.steel -= steel
	Sfx.play("pickup", 1.0)
	Game.changed.emit()
	Game.save()
	return true


func _talk_tilo() -> void:
	if Game.tilo == 0:
		hud.ask("Tilo", "Die Wacht! Die echte Wacht! Pssst. Hier oben sind drei Lager voller Masken: am Gang bei der Stiege, im Zimmer mit dem Klavier und gleich hier.\n\nIch habe mich im Teddy versteckt.", [
			["Tilo helfen", func() -> void:
				Game.tilo = 1
				for id: String in TILO_CAMPS:
					Game.cleared.erase(id)
				Game.save()
				hud.toast("Neue Aufgabe: Drei Lager im Obergeschoss")],
			["Später", Callable()]])
	elif Game.tilo == 1 and Game.tilo_camps.size() < TILO_CAMPS.size():
		hud.talk("Tilo", ["%d von 3! Ich zähle mit. Ich bin gerade ein Schatten, darum sieht mich keiner." % Game.tilo_camps.size()])
	elif Game.tilo == 1:
		Game.tilo = 2
		Game.skills.append("schatten")
		Game.add_xp(150)
		Game.ember += 150
		Game.save()
		hud.talk("Tilo", ["Alle weg! Und schau: Unter dem Bett lag ein Schatten, der niemandem gehört. Er mag die Wacht.",
			"Neuer Skill: Schattenwacht. %s. Taste %s." % [Kapitel.SKILLS.schatten.text, GameInput.key("skill_5")]])
	else:
		hud.talk("Tilo", ["Meine Schwester sagt, sie sieht nur einen Tilo. Sie schaut nicht genau hin."])


# --- Eingaben und Optionen --------------------------------------------------

func apply_options() -> void:
	var o: Dictionary = Game.options
	if DisplayServer.get_name() != "headless" and OS.has_feature("template"):
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if o.full else DisplayServer.WINDOW_MODE_MAXIMIZED
		if DisplayServer.window_get_mode() != want:
			DisplayServer.window_set_mode(want)
	if _music:
		_music.volume_db = -13.0 + linear_to_db(maxf(0.001, float(o.music)))
	if haus:
		haus.sun.shadow_enabled = o.shadows
		haus.gras.visible = o.grass


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("fullscreen"):
		Game.options.full = not Game.options.full
		apply_options()
		return
	if not playing or hud.busy():
		return
	if event.is_action_pressed("pause"):
		hud.pause(true)
	elif event.is_action_pressed("map"):
		hud.map(true)
	elif event.is_action_pressed("interact"):
		interact()


func quit() -> void:
	if playing:
		Game.save()
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit()
	# Fenster verlassen: anhalten, statt im Kampf zu sterben.
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and playing and not hud.busy() and OS.has_feature("template"):
		hud.pause(true)
