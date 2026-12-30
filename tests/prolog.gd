extends Bot
## Der Bot lernt den ganzen Prolog, von der ersten Lektion bis zur Nacht.

func setup() -> void:
	GameState.show_title = false
	RenderingServer.render_loop_enabled = false


func run() -> void:
	GameState.skills = []
	main._start_prologue()
	await loaded()
	var pr: Node = main.prologue
	Engine.max_physics_steps_per_frame = 8
	var seen := ""
	var since := 0
	for i in 60 * 420:
		await get_tree().physics_frame
		if pr.night != null:
			break
		var now := "%d %s %s" % [pr._scene, pr._what, str(pr._arg).left(30)]
		if now != seen:
			seen = now
			since = i
			let_go()
			if pr._what == "goal":
				print("  %5.1f s  Lektion %s" % [i / 60.0, pr._arg])
		if String(pr._arg if pr._arg is String else "") == "spar" and i % 600 == 0:
			print("     Vael hp %.0f ai %s ist %.1f m weg, zone %s, Wacht %s, foes %d" % [pr.teacher.hp, pr.teacher.ai, pr.teacher.global_position.distance_to(p.global_position), pr.teacher.zone, p.global_position, foes().size()])
		if i - since > 60 * (150 if pr._what == "goal" and pr._arg == "spar" else 50):
			check(false, "hängt bei %s, Bahn %.0f, Höhe %.1f" % [now, pr.lane(p), p.global_position.y])
			for q: Node3D in pr._puppets.get(pr._scene, []):
				print("     Puppe %s bei %.0f / %s" % [q.kind, pr.lane(q), q.global_position])
			break
		_act(pr, i)
	check(pr.night != null, "die Nacht nach dem Prolog beginnt")
	check(GameState.learned_actives().size() == 5, "fünf Fähigkeiten gelernt: %s" % [GameState.skills])
	if pr.night:
		pr.finished.emit()
		await get_tree().process_frame
		await loaded()
		check(not StageData.prologue and GameState.stage == 1, "danach beginnt Stage 1")


func _act(pr: Node, i: int) -> void:
	var t: Node3D = pr.teacher
	match pr._what:
		"meet":
			step_to(t.global_position, 1.8)
			return
		"goal":
			pass
		_:
			let_go()
			return
	var puppets: Array = pr._puppets.get(pr._scene, []).filter(func(q: Node) -> bool: return is_instance_valid(q))
	match String(pr._arg):
		"move", "jump", "double":
			step_to(pr.at({"move": 600.0, "jump": 1000.0, "double": 1450.0}[pr._arg]), 0.6)
		"dash":
			press("dash", i % 30 < 3)
		"combo", "energy":
			fight_step(puppets[0], i)
		"style":
			press("switch_style", i % 30 < 3)
		"cut", "push", "bolt", "beam":
			var q: Node3D = puppets[0]
			if pr._arg == "beam":
				q = puppets.filter(func(x: Node) -> bool: return x.kind == "roof")[0]
			look(q.global_position)
			var far := 3.0 if pr._arg != "beam" else 14.0
			if (q.global_position - p.global_position).length() > far:
				step_to(q.global_position, far - 0.3)
				return
			press("move_forward", false)
			var key: String = {"cut": "skill_1", "push": "skill_3"}.get(pr._arg, "skill_2")
			press(key, i % 120 < (4 if pr._arg in ["bolt", "cut"] else 80))
		"clones":
			press("skill_4", i % 40 < 3)
		"students", "spar":
			var e: Node3D = nearest() if pr._arg == "students" else t
			if e:
				fight_step(e, i)
			press("skill_1", i % 160 < 3)
		"will":
			look(pr._puppets[pr._scene][-1].global_position)
			press("skill_5", i % 200 in range(150, 154))
