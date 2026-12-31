extends Pruefung
## Bilder: godot ... res://tests/bilder.tscn -- <Ordner> <Szene> [<Szene> ...]
##   titel menue plan test baum karte prolog dorf stage:<n> boss:<n> skill:<Taste> touch

func run() -> void:
	var dir: String = args[0]
	RenderingServer.render_loop_enabled = false
	for a: String in args.slice(1):
		await _scene(a, dir + "/" + a.replace(":", "_") + ".jpg")


func _scene(a: String, file: String) -> void:
	var w := a.split(":")
	match w[0]:
		"titel":
			await frames(30)
		"plan", "test", "pause", "map", "controls", "options", "achievements", "challenges", "chronicle":
			if main.menu.screen != "title":
				main._set_paused(true)
			if w[0] != "pause":
				main.menu.open(w[0])
			await frames(20)
			await shot(file)
			main._set_paused(false)
			main.menu.close()
			get_tree().paused = false
			return
		"baum":
			main._open_tree()
			await frames(40)
			await shot(file)
			main._close_tree()
			return
		"prolog":
			GameState.show_title = false
			main._start_prologue()
			await loaded()
			await frames(int(w[1]) if w.size() > 1 else 120)
		"dorf":
			GameState.show_title = false
			GameState.prologue = PrologueData.SCENES.size()
			GameState.best_stage = 6
			GameState.learn_all()
			main._enter_village()
			await loaded()
			await frames(90)
		"stage":
			await stage(int(w[1]))
			await frames(60)
		"gruppe":
			await near(main.director.groups.places[int(w[1])], 6.5)
			await frames(25)
		"boss":
			p.undying = true
			await near(main.director.boss_place, 5.5)
			await frames(260)
		"skill":
			p.undying = true
			p.energy = 999.0
			# Teilchen und TIME laufen nur in gezeichneten Bildern weiter
			var hold := int(w[2]) if w.size() > 2 else 4
			var after := int(w[3]) if w.size() > 3 else 10
			Input.action_press(w[1])
			await frames(maxi(1, hold - 12))
			RenderingServer.render_loop_enabled = true
			await frames(mini(hold - 1, 12))
			if after >= 0:       # negativ: Bild noch beim Aufladen
				Input.action_release(w[1])
				await frames(after)
			await shot(file)
			Input.action_release(w[1])
			await frames(2)
			RenderingServer.render_loop_enabled = false
			return
		"form":
			for id: String in WeaveData.EVO_OF.values():
				GameState.prof[id] = MasteryData.prof_xp_total(100)
			for id: String in WeaveData.EVO_OF.keys():
				GameState.prof[id] = MasteryData.prof_xp_total(100)
			GameState.set_evolution(w[1])
			p.overdrive = 100.0
			await tap("ultimate")
			await frames(60)
		"warte":
			await frames(int(w[1]))
			return
		"frei":    # nur die Wacht und ein Gegner im Garten
			await stage(3)
			main.director.set_physics_process(false)
			for e: Node in main.find_children("*", "CharacterBody3D", true, false):
				if e is Enemy:
					e.queue_free()
			var at := Haus.p(float(w[1]) if w.size() > 1 else 3.6, 14.6, 0.0)
			at.y = Flat.ground(at + Vector3.UP * 5.0)
			main.director.put_player(at, at + Vector3(-5, 0, 0))
			p.undying = true
			for i in 3:
				var e: Enemy = main.director.make(["grunt", "brute", "grunt"][i] if EnemyData.TYPES.has("brute") else EnemyData.TYPES.keys()[i])
				e.position = at + Vector3(-4.0 - i * 1.5, 0.1, (i - 1) * 1.6)
				main.director.add_child(e)
				e.hp = 99999.0
				e.max_hp = 99999.0
				e.stunned = 99.0
			main.hud._story_t = 0.0
			main.hud._banner_t = 0.0
			main.hud._time = 99.0
			await frames(10)
			return
		"weg":     # Story und Banner weg, für ein freies Bild
			main.hud._story_t = 0.0
			main.hud._banner_t = 0.0
			main.hud._time = 99.0
			main.tutorial.visible = false
			return
		"oben":    # von oben auf den Bossplatz
			var c := Camera3D.new()
			c.fov = 70.0
			add_child(c)
			c.global_position = main.director.boss_place + Vector3(0, float(w[1]), 0.1)
			c.look_at(main.director.boss_place)
			c.make_current()
			main.hud.visible = false
		"hieb":    # hieb:Umkreis:Wucht:Bilder  Schaden vor der Wacht
			var from: Vector3 = p.center3()
			var way: Vector3 = -main.camera.cam.global_basis.z
			var h := Flat.space().intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * 60.0, 1))
			var t0 := Time.get_ticks_usec()
			Bruch.hit(h.position if h else from + way * 5.0, float(w[1]), float(w[2]))
			print("[Hieb] ", (Time.get_ticks_usec() - t0) / 1000.0, " ms, kaputt: ", Bruch.me.broken)
			await frames(int(w[3]) if w.size() > 3 else 60)
			print("[danach] kaputt: ", Bruch.me.broken)
		"schlag":  # schlag:x:y:z:Umkreis:Wucht:Bilder  (Haus-Meter, Umkreis in Spielmetern)
			Bruch.me.free = true
			var t1 := Time.get_ticks_usec()
			Bruch.hit(Haus.p(float(w[1]), float(w[2]), float(w[3])), float(w[4]), float(w[5]))
			print("[Schlag] ", (Time.get_ticks_usec() - t1) / 1000.0, " ms, kaputt: ", Bruch.me.broken)
			var worst := 0.0
			for i in int(w[6]):
				var t2 := Time.get_ticks_usec()
				await frames(1)
				worst = maxf(worst, (Time.get_ticks_usec() - t2) / 1000.0)
			print("[danach] kaputt: ", Bruch.me.broken, "  längstes Bild ", worst, " ms")
		"abriss":
			Bruch.demolish()
			await frames(int(w[1]))
		"stufe":
			Settings.quality = int(w[1])
			Haus.keep.apply_quality()
			return
		"heil":
			Bruch.heal()
			await frames(int(w[1]) if w.size() > 1 else 100)
		"ort":     # ort:x:y:Geschoss:Blickrichtung (Grad)
			var at := Platz.spot([float(w[1]), float(w[2])], w[3])
			main.director.put_player(at, at + Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(float(w[4]))))
			main.hud.visible = false
			await frames(15)
		"kamera":  # kamera:x:y:z:x:y:z  Ort und Ziel in Haus-Metern
			var c := Camera3D.new()
			c.fov = 60.0
			c.far = 900.0
			add_child(c)
			c.global_position = Haus.p(float(w[1]), float(w[2]), float(w[3]))
			c.look_at(Haus.p(float(w[4]), float(w[5]), float(w[6])))
			c.make_current()
			main.hud.visible = false
			await frames(5)
		"dreh":
			main.camera.yaw += deg_to_rad(float(w[1]))
			if w.size() > 2:
				main.camera.pitch = deg_to_rad(float(w[2]))
			await frames(12)
		"alle":
			preload("res://scripts/ui/test_screen.gd").put_all(int(w[1]))
			p.refresh_stats()
			return
	await shot(file)


## Stellt die Wacht vor einen Ort, mit Blick darauf.
func near(at: Vector3, m: float) -> void:
	var best := at
	for i in 16:
		var d := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 16.0) * m
		if Flat.clear(at + Vector3.UP, at + d + Vector3.UP) and is_finite(Flat.ground(at + d + Vector3.UP * 0.6, 3.0)):
			best = at + d
			best.y = Flat.ground(at + d + Vector3.UP * 0.6, 3.0)
			break
	main.director.put_player(best, at)
	await frames(2)
