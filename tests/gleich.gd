extends Node
## Vergleich mit dem 2D-Spiel: Dieselbe Datei läuft in beiden Projekten und
## druckt, wie viel Schaden jede Fähigkeit auf jeder Stufe macht, was sie
## kostet und wie lange sie abklingt. Die Ausgaben sollen gleich sein.

var main: Node
var p: Node
var is3d := ResourceLoader.exists("res://scripts/world/haus.gd")
var from := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if get_tree().current_scene == self:
		_go.call_deferred()


func _go() -> void:
	get_tree().current_scene = null
	GameState.reset()
	GameState.difficulty = DifficultyData.NORMAL
	GameState.show_title = false
	GameState.prologue = PrologueData.SCENES.size()
	GameState.tutorial = TutorialData.ids()
	GameState.learn_all()
	get_tree().change_scene_to_file("res://scenes/main.tscn")
	await _loaded()
	await _run()
	get_tree().quit()


func _loaded() -> void:
	for i in 3:
		await get_tree().process_frame
	while get_tree().current_scene == null or not get_tree().current_scene.is_processing() or get_tree().current_scene.director.groups == null:
		await get_tree().process_frame
	main = get_tree().current_scene
	p = main.player
	await _frames(20)
	main.director.set_physics_process(false)
	_clear()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _clear() -> void:
	for e: Node in main.find_children("*", "CharacterBody%dD" % (3 if is3d else 2), true, false):
		if e.has_method("setup"):
			e.queue_free()


func _run() -> void:
	var levels := [0, 20, 50, 100]
	var a := OS.get_cmdline_user_args()
	if not a.is_empty():
		levels = Array(a[0].split(",")).map(func(s: String) -> int: return int(s))
	for lvl: int in levels:
		for id: String in ["sword", "fist", "flight", "energy_mastery"] + SkillData.SKILLS.keys() + WeaveData.EVO_OF.values():
			GameState.prof[id] = MasteryData.prof_xp_total(lvl)
		GameState.evolution = ""
		GameState._wake_evolution()
		p.refresh_stats()
		print("== %d  Leben %.0f  Energie %.0f  Evolutionen %s" % [lvl, p.stats.max_hp, p.stats.max_energy, GameState.learned_evolutions()])
		for style: String in ["sword", "fist"]:
			GameState.style = style
			await _case("%d %s" % [lvl, style], "attack", 0)
		GameState.style = "sword"
		for b: Array in SkillData.SKILL_BUTTONS:
			for hold: int in ([4, 100] if b[1] in SkillData.CHARGED_SHOTS else [4]):
				await _case("%d %s %s" % [lvl, b[1], "tippen" if hold == 4 else "laden"], b[0], hold)
		for evo: String in GameState.learned_evolutions():
			GameState.set_evolution(evo)
			await _case("%d %s" % [lvl, evo], "attack", 0, evo)


func _case(name: String, key: String, hold: int, evo := "") -> void:
	var skill := name.get_slice(" ", 1)
	if OS.get_environment("NUR") != "" and OS.get_environment("NUR") not in name:
		return
	p.undying = true
	p.skills.cooldowns.clear()
	p.stats.crit_chance = 0.0
	p.energy = p.stats.max_energy
	p.overdrive = 0.0
	p.hp = p.stats.max_hp
	if is3d:
		main.director.put_player(Platz.spot([0.0, 21.0], "A"), Platz.spot([0.0, 26.0], "A"))
		main.camera.yaw = atan2(-p.plane.a.x, -p.plane.a.z)
	else:
		p.global_position = Vector2(700, MapGen.floor_at(700) - 2.0)
		p.facing = 1.0
	p.vel = Vector2.ZERO
	await _frames(20)
	if evo != "":
		p.overdrive = 100.0
		Input.action_press("ultimate")
		await _frames(3)
		Input.action_release("ultimate")
		await _frames(50)
		p.skills.cooldowns.clear()
	if is3d:
		Flat.enter(p.plane)
	var e: Node = Enemy.new()
	e.setup("grunt" if EnemyData.TYPES.has("grunt") else EnemyData.TYPES.keys()[0], 1.0)
	var at: Vector2 = p.gp + Vector2(60 if key == "attack" else 150, 0)
	main.director.add_child(e)
	e.gp = at
	var pin: Variant = e.global_position
	e.max_hp = 1000000.0
	e.hp = e.max_hp
	e._spawn_t = 99.0
	e.set("awake", true)
	var e0: float = p.energy
	var spent := 0.0
	var cd := 0.0
	var t := 0
	var last: float = p.energy
	while t < 200 + hold and is_instance_valid(e):
		if key == "attack":
			if t % 6 == 0:
				Input.action_press("attack")
			elif t % 6 == 3:
				Input.action_release("attack")
		elif t == 0:
			Input.action_press(key)
		elif t == hold:
			Input.action_release(key)
		await get_tree().physics_frame
		if not is_instance_valid(e):
			break
		if is3d:
			Flat.enter(p.plane)
		p.facing = 1.0
		e.global_position = pin
		e.vel = Vector2.ZERO
		e.stunned = maxf(e.stunned, 1.0)
		if p.energy < last - 0.5:
			spent += last - p.energy
		last = p.energy
		cd = maxf(cd, float(p.skills.cooldowns.get(skill, 0.0)))
		if OS.get_environment("SPUR") in name and OS.get_environment("SPUR") != "" and t % 8 == 0:
			var txt := "   t%d p %s e %s hp-%.0f st %s" % [t, p.gp.round(), e.gp.round(), 1000000.0 - e.hp, p.state]
			for b: Node in main.find_children("*", "", true, false):
				if "explode_radius" in b:
					txt += "  Ball %s r %.0f" % [b.get("gp") if is3d else b.global_position, b.radius]
			print(txt)
		t += 1
	Input.action_release("attack")
	if not is_instance_valid(e):
		print("%-26s Schaden   K.O.  Abklingen %5.1f" % [name, float(p.skills.cooldowns.get(skill, 0.0))])
		await _frames(30)
		return
	print("%-26s Schaden %6.0f  Energie %5.1f  Abklingen %5.1f  Klone %d  Form %s" % [name, 1000000.0 - e.hp, spent, cd, p.skills._live_clones(), p.skills.mode])
	e.queue_free()
	p.skills.mode_time = 0.0
	for c: Node in p.clones.duplicate():
		c.queue_free()
	p.clones.clear()
	await _frames(30)
