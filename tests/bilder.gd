extends "res://tests/smoke.gd"
## Bilder aus dem laufenden Spiel, mit Anzeige:
##   xvfb-run godot --rendering-driver opengl3 --fixed-fps 60 res://tests/bilder.tscn -- <Ordner> [Name ...]

var _args := OS.get_cmdline_user_args()


func want(n: String) -> bool:
	return _args.size() < 2 or n in _args.slice(1)


func snap(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_window().get_texture().get_image().save_jpg("%s/%s.jpg" % [_args[0], n], 0.9)
	RenderingServer.render_loop_enabled = false
	print(n, "  Zeichenbefehle ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "  Dreiecke ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))


func at(pos: Vector3, yaw: float, pitch := -0.2, hour := 16.5) -> void:
	p.global_position = pos
	p.velocity = Vector3.ZERO
	p.state = Player.State.NORMAL
	p.safe_spot = pos
	p.rotation.y = yaw
	p._iframes = 0.0
	p.hp = Game.max_hp()
	main.haus.hour = hour
	main.haus.look_from(pos)
	main.camera.yaw = yaw
	main.camera.pitch = pitch
	main.camera.snap()
	await frames(30)
	main.camera.yaw = yaw
	main.camera.pitch = pitch
	main.camera.snap()
	await frames(4)


func boss(i: int) -> void:
	main._end_boss()
	Game.chapter = i
	Game.talked = true
	for id: String in Kapitel.LIST[i].camps:
		Game.cleared[id] = true
	main._place_stone()
	await at(main.stone.global_position + Vector3(0, 0.3, 1.7), 0.0)
	main.interact()


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	Game.persist = false
	Game.reset()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	while not main.ready_done:
		await get_tree().process_frame
	p = main.player
	p.inp = bot
	for i in 60:
		await get_tree().process_frame
	if want("titel"):
		await snap("titel")
	main.start(true)
	await frames(60)
	if want("intro"):
		await snap("intro")
	await skip_talk()
	main.hud._keys_t = 0.0
	Game.skills = Kapitel.SKILL_ORDER.duplicate()
	var fire: Vector3 = main.fires[0].global_position
	if want("dorf"):
		await at(fire + Vector3(0.5, 0.1, 5.0), 0.1)
		await snap("dorf")
	if want("reden"):
		await at(main.people[0].global_position + Vector3(0.3, 0.1, 1.6), 0.2)
		main.interact()
		await frames(70)
		await snap("reden")
		await skip_talk()
	if want("kampf"):
		await at(main.camps.e3.at + Vector3(0, 0.2, 5), 0.0)
		for e in main.camps.e3.alive:
			e.wake()
		await frames(90)
		await tap("attack")
		await frames(8)
		await snap("kampf")
	if want("vael"):
		await boss(0)
		await frames(80)
		await snap("vael")
	if want("korrag"):
		await boss(1)
		await frames(120)
		await snap("korrag")
	if want("sarukh"):
		await boss(2)
		await frames(140)
		await snap("sarukh")
	if want("ren"):
		await boss(3)
		await frames(100)
		await snap("ren")
	if want("nihil"):
		await boss(4)
		await frames(120)
		await snap("nihil")
	main._end_boss()
	for id: String in main.camps:
		Game.cleared[id] = true
		main._pack_camp(main.camps[id])
	Game.chapter = 1
	Game.talked = true
	Game.cleared.erase("k1")
	main._place_stone()
	if want("gras"):
		await at(Haus.p(1.0, 20.0, Haus.ground(1.0, 20.0) + 0.05), 0.4, -0.12, 10.0)
		await frames(60)
		await snap("gras")
	if want("gleiten"):
		await at(Haus.p(2.0, 13.5, 2.4), PI, -0.3, 17.6)
		p.global_position = Haus.p(2.0, 14.0, 3.0)
		p.velocity.y = -5.0
		p._air_jumps = 0
		bot.press("jump")
		await frames(45)
		main.camera.snap()
		await frames(3)
		await snap("gleiten")
		bot.release("jump")
	if want("klettern"):
		await at(Haus.p(3.4, 9.6, 0.35), PI / 2, 0.1)
		await at(main.chests[1].global_position + Vector3(0, -8.0, 5.0), 0.0, 0.1)
		bot.move = Vector2(0, -1)
		bot.press("jump")
		await until(func() -> bool: return p.state == Player.State.CLIMB, 120)
		bot.release("jump")
		await frames(50)
		await snap("klettern")
		bot.move = Vector2.ZERO
	if want("stiege"):
		await at(Haus.p(6.3, 1.0, 0.25), -PI / 2 + 0.3, 0.05)
		await snap("stiege")
	if want("keller"):
		await at(Haus.p(5.6, 5.2, -1.9), 0.6, -0.05)
		await snap("keller")
	if want("einfahrt"):
		await at(Haus.p(-2.6, -2.6, 0.1), -0.7, 0.12, 15.0)
		await snap("einfahrt")
	if want("nacht"):
		await at(main.fires[8].global_position + Vector3(0, 0.1, 4.0), 0.1, -0.1, 22.0)
		await snap("nacht")
	if want("abend"):
		await at(Haus.p(1.0, 24.5, Haus.ground(1.0, 24.5) + 0.05), PI - 0.3, 0.02, 18.3)
		await frames(60)
		await snap("abend")
	if want("karte"):
		main.hud.map(true)
		await snap("karte")
		main.hud._map_floor = ""
		main.hud._map.queue_redraw()
		await snap("karte_garten")
		main.hud.close()
	if want("feuer"):
		await at(fire + Vector3(0.5, 0.1, 2.0), 0.1)
		main._rest(main.fires[0])
		await snap("feuer")
		main.hud.close()
	if want("pause"):
		main.hud.pause(true)
		await snap("pause")
		main.hud.help(main.hud.close)
		await snap("hilfe")
		main.hud.options(main.hud.close)
		await snap("optionen")
	get_tree().quit()
