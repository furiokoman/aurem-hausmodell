extends Bot
## Der Bot spielt ganze Stages: jede Gruppe, dann der Boss.
##   ... res://tests/lauf.tscn -- <erste> <letzte> [Meisterung]

const Test := preload("res://scripts/ui/test_screen.gd")

func setup() -> void:
	RenderingServer.render_loop_enabled = false


func run() -> void:
	var a := int(args[0])
	var b := int(args[1])
	for st in range(a, b + 1):
		await _stage(st)


func _stage(st: int) -> void:
	await stage(st)
	Test.put_all(int(args[2]) if args.size() > 2 else 30)
	Test.put_level(maxi(5, st * 3))
	p.refresh_stats()
	p.hp = p.stats.max_hp
	p.undying = true
	var evos := WeaveData.EVO_OF.values()
	if GameState.has_evolution(evos[st % 5]):
		GameState.set_evolution(evos[st % 5])
	var dir: Node = main.director
	var groups: int = dir.groups.places.size()
	print("Stage %d  %s, %d Gruppen, %d Gegner" % [st, dir.layout.place, groups, dir.groups.left()])
	for i in groups:
		var at: Vector3 = dir.groups.places[i]
		dir.put_player(_beside(at), at)
		var t := 0
		while not MapGen.won.has(i) and t < 60 * 60:
			await get_tree().physics_frame
			t += 1
			# Durch die Decke gebrochen: ein Spieler folgt jetzt dem Pfeil über die Stiege
			if t % 300 == 0 and nearest() == null:
				for m: Variant in dir.groups.members(i):
					if is_instance_valid(m) and not m.awake:
						at = m.home
						dir.put_player(_beside(at), at)
						break
			var e := nearest()
			if e:
				_fight(e, t)
			else:
				step_to(at)
		if Bruch.me.open_floor.size() > 0:
			print("       Decke offen: ", Bruch.me.open_floor.keys())
		check(MapGen.won.has(i), "Gruppe %d besiegt nach %.0f s%s" % [i, t / 60.0, "" if MapGen.won.has(i) else _who()])
		if dir._boss_started:
			break
	let_go()
	print("     noch %d Gegner, weiter: %s" % [dir.groups.left(), dir.way_text()])
	dir._rest = 0.0
	dir.put_player(_beside(dir.boss_place), dir.boss_place)
	var t := 0
	while main.mode != main.GameMode.VICTORY and t < 60 * 150:
		await get_tree().physics_frame
		t += 1
		var e := nearest()
		if e:
			_fight(e, t)
	check(main.mode == main.GameMode.VICTORY, "Boss %s nach %.0f s%s" % [StageData.boss_name(st), t / 60.0, "" if main.mode == main.GameMode.VICTORY else _who()])
	let_go()
	await frames(30)


func _fight(e: Node3D, t: int) -> void:
	fight_step(e, t)
	p.energy = maxf(p.energy, 60.0)
	if t % 200 == 0:
		p.overdrive = 100.0
	var k := t % 400
	press("ultimate", k in range(5, 8) and p.skills.mode == "")
	press("skill_1", k in range(20, 24))
	press("skill_2", k in range(60, 130))
	press("skill_3", k in range(150, 190))
	press("skill_4", k in range(210, 214))
	press("skill_5", k in range(260, 264))
	press("dash", k in range(300, 303))
	if t % 900 == 0:
		main.menu.main._mode_time += 0.0


func _beside(at: Vector3) -> Vector3:
	for m: float in [4.0, 3.0, 2.0]:
		for i in 12:
			var q := at + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 12.0) * m
			var g := Flat.ground(q + Vector3.UP * 0.7, 2.0)
			if is_finite(g) and absf(g - at.y) < 0.6 and Flat.clear(at + Vector3.UP, q + Vector3.UP):
				return Vector3(q.x, g, q.z)
	return at


func _who() -> String:
	var out := "  Wacht %s" % p.global_position
	for e: Node3D in foes().slice(0, 4):
		out += "\n        %s hp %.0f ai %s bei %s" % ["%s/%s wach %s wartet %s reach %s to %d" % [e.data.get("name", "?"), e.data.ai, e.awake, e.waiting, e._reach, e._to], e.hp, e.ai, e.global_position]
	return out
