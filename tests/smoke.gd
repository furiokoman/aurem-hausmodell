extends Node
## Regeltest: Ein Bot probiert alles einmal aus, was man im Spiel tun kann.
##   godot --headless --audio-driver Dummy --fixed-fps 60 res://tests/smoke.tscn

var main: Node
var p: Player
var bot := Bot.new()
var bad := 0
var _nan := false
var _t0 := Time.get_ticks_msec()


## Zahlen, die keine mehr sind, findet man sonst nie wieder.
func _physics_process(_d: float) -> void:
	if _nan or main == null or Engine.get_physics_frames() % 5:
		return
	for n: Node3D in main.find_children("*", "CharacterBody3D", true, false) + main.fx.get_children() if main.fx else []:
		if not n.global_transform.is_finite() or (n.get("look") and not n.look.global_transform.is_finite()):
			_nan = true
			check(false, "%s hat gültige Koordinaten: %s %s ai %s" % [n.get_script().get_global_name(), n.global_transform, n.get("_move"), n.get("ai")])
			for c: Node3D in n.find_children("*", "Node3D", true, false):
				if not c.transform.is_finite():
					print(c.get_path(), c.transform)
					return


func check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["ok  " if ok else "FEHLT", what])
	if not ok:
		bad += 1


func part(what: String) -> void:
	print("%5.1f s  %s" % [(Time.get_ticks_msec() - _t0) / 1000.0, what])


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func tap(a: String, hold := 2) -> void:
	bot.press(a)
	await frames(hold)
	bot.release(a)


func put(x: float, y: float, z: float) -> void:
	p.global_position = Haus.p(x, y, z)
	p.velocity = Vector3.ZERO
	p.state = Player.State.NORMAL
	main.camera.yaw = 0.0
	await frames(20)


func skip_talk() -> void:
	for i in 30:
		if not main.hud._talk.visible:
			break
		main.hud._next_line()
	await frames(15)


func until(what: Callable, n: int) -> bool:
	for i in n:
		if what.call():
			return true
		await get_tree().physics_frame
	return what.call()


func _ready() -> void:
	Game.persist = false
	Game.reset()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	while not main.ready_done:
		await get_tree().process_frame
	p = main.player
	p.inp = bot
	part("Orte")
	_places()
	main.start(true)
	await frames(5)
	check(main.hud._talk.visible, "Einleitung wird erzählt")
	await skip_talk()
	part("Bewegung")
	await _movement()
	part("Kampf")
	await _fight()
	part("Dorf, Truhen, Feuer")
	await _village()
	part("Geschichte")
	await _story()
	part("Speichern")
	_saving()
	part("Fertig")
	print("ALLES GUT" if bad == 0 else "%d Prüfungen sind fehlgeschlagen" % bad)
	get_tree().quit(1 if bad else 0)


## Alles, was verteilt wird, steht frei auf festem Boden im richtigen Geschoss.
func _places() -> void:
	var check_spot := func(at: Vector3, f: String, what: String) -> void:
		if not main._free(at, 0.38) or not main._has_floor(at) or Haus.floor_at(at + Vector3.UP * 0.3) != ("" if f == "A" else f):
			check(false, "%s steht gut (Haus %s, frei %s, Boden %s, Geschoss '%s')" % [what, Haus.to_house(at), main._free(at, 0.38), main._has_floor(at), Haus.floor_at(at)])
	for i in main.fires.size():
		check_spot.call(main.fires[i].global_position, Orte.FIRES[i].f, "Feuer " + main.fires[i].id)
	for i in main.chests.size():
		check_spot.call(main.chests[i].global_position, Orte.CHESTS[i].f, "Truhe " + Orte.CHESTS[i].id)
	for i in main.feathers.size():
		check_spot.call(main.feathers[i].global_position, Orte.FEATHERS[i][2], "Feder %d" % i)
	for i in main.people.size():
		check_spot.call(main.people[i].global_position, Orte.PEOPLE[i].f, Orte.PEOPLE[i].name)
	for id: String in main.camps:
		check_spot.call(main.camps[id].at, main.camps[id].data.f, "Lager " + id)
	for k: Dictionary in Kapitel.LIST:
		check_spot.call(main.spot(k.at, k.f), k.f, "Siegelstein " + k.region)
		for id: String in k.camps:
			check(main.camps.has(id), "Lager %s gibt es" % id) if not main.camps.has(id) else null


func _movement() -> void:
	for id: String in main.camps:
		Game.cleared[id] = true      # niemand stört
	await put(3.4, 9.0, 0.3)
	var from := p.global_position
	bot.move = Vector2(1, 0)
	await frames(40)
	bot.move = Vector2.ZERO
	check(p.global_position.distance_to(from) > 2.5, "Laufen")
	await frames(10)
	var y := p.global_position.y
	await tap("jump", 14)
	check(p.global_position.y - y > 1.2, "Springen")
	await tap("jump", 10)
	check(p.global_position.y - y > 1.8, "Doppelsprung")
	await frames(80)
	from = p.global_position
	await tap("dash")
	await frames(14)
	check(p.global_position.distance_to(from) > 2.0, "Dash")
	# Durch die Tür vom Küchenzimmer ins Bücherzimmer, dann Stiege hinauf und hinunter
	await _walk("Kamin zum Flur", [[2.75, 7.6, 0.3], [2.6, 8.9], [2.6, 7.6], [6.2, 7.6], [6.2, 8.9]], "E")
	await _walk("Stiege hinauf", [[6.0, 0.9, 0.25], [6.6, 0.85], [7.6, 0.85], [8.3, 0.75], [8.4, 1.5], [8.1, 2.2], [7.5, 2.1], [6.3, 2.05]], "O")
	await _walk("Stiege hinunter", [[6.3, 2.05, 3.15], [7.5, 2.1], [8.1, 2.2], [8.4, 1.5], [8.3, 0.75], [7.6, 0.85], [6.0, 0.9]], "E")
	await _walk("Kellerstiege hinunter", [[6.2, 2.04, 0.25], [7.4, 2.0], [8.2, 2.05], [8.35, 1.2], [8.0, 0.8], [7.2, 0.8], [6.0, 0.9]], "K")
	await _walk("Kellerstiege hinauf", [[6.0, 0.9, -1.9], [7.2, 0.8], [8.0, 0.8], [8.35, 1.2], [8.2, 2.05], [7.4, 2.0], [6.2, 2.04]], "E")
	# Klettern an einer Wand
	await put(5.6, 9.6, 0.3)
	await _climb()
	# Gleiten von oben
	await put(5.0, 9.6, 2.0)
	p.velocity.y = -4.0
	p._air_jumps = 0
	bot.press("jump")
	await frames(25)
	check(p.state == Player.State.GLIDE, "Gleiten")
	check(p.velocity.y > -3.0, "Gleiten bremst den Fall")
	bot.release("jump")
	await frames(90)
	p.global_position = Haus.p(0, 0, -9)
	await frames(5)
	check(p.global_position.y > Haus.p(0, 0, -3.2).y, "Aus der Welt gefallen: zurück")


## Läuft Punkte ab. Erster Punkt [x, y, z] = Start.
func _walk(what: String, path: Array, f: String) -> void:
	await put(path[0][0], path[0][1], path[0][2])
	for i in range(1, path.size()):
		var goal := Haus.p(path[i][0], path[i][1], 0)
		var ok := await until(func() -> bool:
			var d := goal - p.global_position
			d.y = 0
			bot.move = Vector2(d.x, d.z).normalized()
			if p.is_on_wall() and p.is_on_floor() and not bot.held.has("jump"):
				tap("jump", 12)
			return d.length() < 0.8, 900)
		bot.move = Vector2.ZERO
		if not ok:
			check(false, "%s: Punkt %d erreicht (steht bei %s)" % [what, i, Haus.to_house(p.global_position)])
			return
	check(Haus.floor_at(p.global_position + Vector3.UP * 0.2) == f, what)


func _climb() -> void:
	bot.move = Vector2(-1, 0)
	bot.press("jump")
	var got := await until(func() -> bool: return p.state == Player.State.CLIMB, 240)
	check(got, "Klettern beginnt")
	bot.release("jump")
	var y := p.global_position.y
	await frames(60)
	check(p.global_position.y > y + 2.0, "Klettern geht hinauf (%.1f)" % (p.global_position.y - y))
	bot.move = Vector2.ZERO
	p._leave_wall(Vector3.ZERO)
	await frames(80)


func _foe(type: String, level := 1, d := 1.6) -> Enemy:
	var e: Enemy = main.spawn_enemy(type, level, p.global_position + p.facing() * d + Vector3.UP * 0.1)
	return e


func _clear() -> void:
	for e: Enemy in get_tree().get_nodes_in_group("enemies"):
		e.remove_from_group("enemies")
		e.queue_free()
	p.hp = Game.max_hp()
	p.energy = 100.0
	p.posture = 100.0
	p.cooldowns.clear()
	await frames(3)


func _fight() -> void:
	await put(3.5, 8.95, 0.3)
	var e := _foe("grunt")
	for i in 14:
		await tap("attack")
		await frames(14)
		if not is_instance_valid(e) or not e.is_alive():
			break
	check(not is_instance_valid(e) or not e.is_alive(), "Kombo besiegt einen Maskenkrieger")
	check(Game.xp > 0 and Game.ember > 0, "Erfahrung und Glut")
	await _clear()
	for type: String in EnemyData.TYPES:
		await put(3.5, 8.95, 0.3)
		p.hp = Game.max_hp()
		e = _foe(type, 1, 6.0)
		e.wake()
		var hurt := await until(func() -> bool: return p.hp < Game.max_hp(), 900)
		check(hurt, "%s trifft die Wacht" % type)
		await _clear()
	await put(3.5, 8.95, 0.3)
	e = _foe("grunt")
	p.rotation.y = 0
	e.global_position = p.global_position + Vector3(0, 0, -1.5)
	p._iframes = 0.0
	p.state = Player.State.NORMAL
	p._since_guard = 0.0
	check(p.take_hit(10, e, 5), "Parade")
	p._iframes = 0
	p._since_guard = 9
	bot.press("guard")
	await frames(3)
	var hp := p.hp
	p._iframes = 0
	p._since_guard = 9
	p.take_hit(10, e, 5)
	check(hp - p.hp < 6.0 and p.posture < 100.0, "Block")
	bot.release("guard")
	await _clear()
	Game.skills = Kapitel.SKILL_ORDER.duplicate()
	for id: String in Kapitel.SKILL_ORDER:
		await put(3.5, 8.95, 0.3)
		p.rotation.y = -PI / 2
		main.camera.yaw = -PI / 2
		e = _foe("brute", 1, 3.5)
		await frames(8)
		var was: float = e.hp
		await tap(Kapitel.SKILLS[id].key)
		check(p.cooldowns.get(id, 0.0) > 0.0 and p.energy < 99.0, "Skill %s kostet Energie" % id)
		var hit := await until(func() -> bool: return not is_instance_valid(e) or e.hp < was, 260)
		check(hit, "Skill %s trifft" % id)
		await _clear()
	Game.skills = []
	p.hp = 20.0
	Game.potions = 2
	await tap("potion")
	check(p.hp > 60.0 and Game.potions == 1, "Heiltrank")
	await frames(400)     # Schatten verblassen
	Game.add_xp(Game.xp_need())
	check(Game.level == 2, "Stufe steigt")


func _village() -> void:
	p.global_position = main.people[1].global_position + Vector3(0, 0.1, 0.9)
	await frames(10)
	Game.ember = 5000
	Game.steel = 50
	Game.potions = 0
	main.interact()
	check(main.hud._menu != null and get_tree().paused, "Händler öffnet ein Menü")
	main.hud.close()
	main._pay(10, 0)
	check(Game.ember == 4990, "Bezahlen")
	await frames(15)
	p.global_position = main.chests[2].global_position + Vector3(0, 0.1, 1.2)
	await frames(10)
	var n: int = Game.ember
	main.interact()
	check(Game.ember > n and Game.chests.size() == 1, "Truhe")
	var fire: Dinge.Fire = main.fires[2]
	p.global_position = fire.global_position + Vector3(0, 0.1, 1.8)
	check(await until(func() -> bool: return fire.lit, 60), "Wachfeuer geht an")
	await frames(10)
	main.interact()
	check(Game.last_fire == fire.id and Game.potions == Game.belt, "Ausruhen")
	main.hud.travel_menu(fire)
	main.hud.close()
	await frames(12)
	main.travel("kamin")
	await frames(10)
	check(p.global_position.distance_to(main.fires[0].global_position) < 4.0, "Mit Mira fliegen")
	p.global_position = main.feathers[0].global_position + Vector3(0, 0.1, 0)
	await frames(30)
	check(Game.feathers.size() == 1, "Feder")
	p.hp = 1.0
	p._iframes = 0.0
	var e := _foe("grunt")
	p.take_hit(50, e, 1)
	check(not p.is_alive(), "Die Wacht kann fallen")
	check(await until(func() -> bool: return p.is_alive(), 400), "und steht am Feuer wieder auf")
	await _clear()
	main.hud.map(true)
	await get_tree().process_frame
	for i in 5:
		main.hud._turn_floor(1)
		await get_tree().process_frame
	main.hud.close()
	main.hud.pause(true)
	main.hud.options(main.hud.pause.bind(true))
	main.hud.help(main.hud.pause.bind(true))
	main.hud.close()
	await frames(15)
	check(not main.hud.busy(), "Menüs schließen wieder")


func _story() -> void:
	Game.cleared.clear()
	Game.level = 14
	Game.weapon = 5
	for i in Kapitel.LIST.size():
		var k: Dictionary = Kapitel.LIST[i]
		p.global_position = main.people[0].global_position + Vector3(0, 0.1, 1.0)
		await frames(20)
		main.interact()
		await skip_talk()
		check(Game.talked, "Kapitel %d: Oda erzählt" % (i + 1))
		for id: String in k.camps:
			var c: Dictionary = main.camps[id]
			p.hp = Game.max_hp()
			p.global_position = c.at + Vector3.UP * 0.2
			p.velocity = Vector3.ZERO
			if not await until(func() -> bool: return c.out, 60):
				check(false, "Lager %s erscheint" % id)
				continue
			await frames(20)
			var n: int = c.alive.size()
			for e in c.alive.duplicate():
				if absf(e.global_position.y - c.at.y) > 6.0:
					check(false, "Lager %s: %s steht beim Lager (%s)" % [id, e.type_key, Haus.to_house(e.global_position)])
				e.take_hit(99999, Vector3.UP)
			await frames(20)
			if n != c.data.types.size() or not Game.cleared.has(id):
				check(false, "Lager %s ist besiegt (%d Gegner)" % [id, n])
		check(main._stone_ready(), "Kapitel %d: Siegelstein wach" % (i + 1))
		p.global_position = main.stone.global_position + Vector3(0, 0.3, 1.7)
		await frames(20)
		main.interact()
		check(main.boss != null, "%s erscheint" % k.boss.name)
		if main.boss == null:
			return
		var b: Boss = main.boss
		var seen := {}
		var hurt := false
		for f in 1500:
			await get_tree().physics_frame
			seen[b._move] = true
			hurt = hurt or p.hp < Game.max_hp()
			p.hp = Game.max_hp()
			if p.state == Player.State.DEAD:
				p.state = Player.State.NORMAL
			if f % 120 == 0 and not p.state == Player.State.HURT:
				p.global_position = main.stone.global_position + Vector3(0, 0.3, 1.7) if randf() < 0.5 or b.global_position.distance_to(main.stone.global_position) > 14.0 else p.global_position
			if f == 700:
				b.take_hit(b.max_hp * 0.55, Vector3.UP)
		check(b.angry, "%s wird wütend" % k.boss.name)
		check(hurt, "%s trifft" % k.boss.name)
		check(seen.size() >= 3, "%s kann %s" % [k.boss.name, ", ".join(seen.keys())])
		check(absf(b.global_position.y - main.stone.global_position.y) < 8.0, "%s bleibt in der Arena" % k.boss.name)
		b.take_hit(99999, Vector3.UP)
		check(Game.chapter == i + 1, "Kapitel %d geschafft" % (i + 1))
		check(k.skill == "" or Game.has_skill(k.skill), "Skill %s" % k.skill)
		await until(func() -> bool: return main.hud._talk.visible, 300)
		await skip_talk()
	check(main.quest()[1] == null and main.stone == null, "Ende der Geschichte")


func _saving() -> void:
	Game.persist = true
	Game.ember = 1234
	Game.save()
	Game.reset()
	check(Game.ember == 0 and Game.chapter == 0, "Neues Spiel ist leer")
	Game.load_file()
	check(Game.ember == 1234 and Game.chapter == 5 and Game.cleared.has("e1"), "Speichern und Laden")
	DirAccess.remove_absolute(Game.PATH)
