extends Bot
## Handy: Stick, Blick, Knöpfe und Menüs nur mit Fingern. Braucht AUREM_TOUCH=1.

func setup() -> void:
	RenderingServer.render_loop_enabled = false


func finger(i: int, at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = _screen(at)
	e.pressed = down
	Input.parse_input_event(e)


func drag(i: int, at: Vector2, by: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = _screen(at)
	e.relative = by * get_tree().root.get_stretch_transform().get_scale()
	Input.parse_input_event(e)


func _screen(at: Vector2) -> Vector2:
	return get_tree().root.get_stretch_transform() * at


func poke(at: Vector2) -> void:
	finger(5, at, true)
	await get_tree().process_frame
	await get_tree().process_frame
	finger(5, at, false)
	for i in 20:
		await get_tree().process_frame


func run() -> void:
	var vp := get_viewport().get_visible_rect().size
	check(vp.x < 900.0, "Handy-Anordnung: %s" % vp)
	check(main.touch.visible, "Knöpfe sind an")
	await stage(3)
	var t: CanvasLayer = main.touch
	await frames(20)
	# Laufen
	var at0 := p.global_position
	var home: Vector2 = t._stick_home()
	finger(0, home, true)
	await frames(2)
	drag(0, home + Vector2(0, -60), Vector2(0, -60))
	await frames(40)
	var way := p.global_position - at0
	check(way.length() > 1.5, "Stick: %.1f m gelaufen" % way.length())
	# Zweiter Finger dreht den Blick, während der erste läuft
	var yaw: float = main.camera.yaw
	finger(1, vp * Vector2(0.55, 0.4), true)
	for i in 10:
		drag(1, vp * Vector2(0.55, 0.4) + Vector2(-10.0 * i, 0), Vector2(-10, 0))
		await frames(1)
	finger(1, vp * 0.5, false)
	await frames(3)
	check(absf(main.camera.yaw - yaw) > 0.3, "Wischen dreht die Kamera um %.2f" % (main.camera.yaw - yaw))
	finger(0, home, false)
	await frames(30)
	check(not Input.is_action_pressed("move_forward"), "losgelassen: steht")
	# Knöpfe
	for a: String in ["attack", "jump", "dash", "skill_1", "guard"]:
		var b: Control = t.button(a)
		var c: Vector2 = b.get_global_rect().get_center()
		finger(2, c, true)
		await frames(3)
		check(Input.is_action_pressed(a), "Knopf %s" % a)
		finger(2, c, false)
		await frames(25)
	# Pause, Testmenü, eine Stufe setzen, zurück
	await poke(main.menu._pause_btn.get_center())
	check(main.menu.screen == "pause", "Pause geht auf: %s" % main.menu.screen)
	main.menu._canvas.queue_redraw()
	RenderingServer.render_loop_enabled = true
	await frames(12)
	await poke(main.menu._buttons["test"].get_center())
	await frames(12)
	check(main.menu.screen == "test", "Testmenü geht auf: %s" % main.menu.screen)
	await poke(main.menu._buttons["te_set:getsuga:50"].get_center())
	check(GameState.prof_level("getsuga") == 50, "Leerenschnitt steht auf %d" % GameState.prof_level("getsuga"))
	check(GameState.has_evolution("bankai"), "damit ist die Schwarzglut erwacht")
	await frames(12)
	await poke(main.menu._buttons["te_add:bankai:10"].get_center())
	check(GameState.prof_level("bankai") == 10, "Schwarzglut steht auf %d" % GameState.prof_level("bankai"))
	await frames(12)
	await poke(main.menu._buttons["te_undo"].get_center())
	await loaded()
	check(GameState.prof_level("getsuga") == 0, "der Stand von vorher ist zurück")
	await frames(20)
	main.touch.button("map")
	await poke(main.touch.button("map").get_global_rect().get_center())
	check(main.menu.screen == "plan", "Hausplan geht auf: %s" % main.menu.screen)
