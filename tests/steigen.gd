extends Bot
## Kommt die Wacht wirklich durch die Engstellen? Dachboden-Leiter und der
## Weg aus der Einfahrt zur Terrasse.

func setup() -> void:
	RenderingServer.render_loop_enabled = false


func run() -> void:
	await _way(5, [5.6, 1.9, "O"], [[5.6, 3.6, "D"], [6.4, 4.6, "D"]])
	await _way(3, [6.5, -3.6, "A"], [[3.2, -3.4, "A"], [-0.6, -3.2, "A"], [-2.6, -1.2, "A"], [-2.6, 4.0, "A"], [-2.6, 10.0, "A"], [-0.6, 13.0, "A"], [2.8, 13.6, "A"], [4.0, 14.5, "A"], [6.4, 14.4, "A"]])


func _way(st: int, from: Array, to: Array) -> void:
	await stage(st)
	p.undying = true
	for e in foes():
		e.queue_free()
	var a := Platz.spot([from[0], from[1]], from[2])
	main.director.put_player(a, a + Vector3.FORWARD)
	await frames(20)
	for w: Array in to:
		var at := Platz.spot([w[0], w[1]], w[2])
		var t := 0
		var push := 0
		while t < 60 * 25:
			var d := at - p.global_position
			if (d * Vector3(1, 0, 1)).length() < 1.2 and absf(d.y) < 1.5:
				break
			look(at)
			press("move_forward", true)
			push = push + 1 if p.is_on_wall() else maxi(0, push - 1)
			press("jump", push > 6 and t % 90 < 80)
			await get_tree().physics_frame
			t += 1
		check(t < 60 * 25, "Stage %d  %s nach %.1f s, Wacht bei %s" % [st, w, t / 60.0, Haus.to_house(p.global_position)])
	let_go()
