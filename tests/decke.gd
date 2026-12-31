extends Pruefung
## Alle Decken brechen: Gegner, Boss, Kristalle und Truhen müssen mitfallen und
## erreichbar bleiben, auch mitten im Bosskampf.

func run() -> void:
	await stage(5)
	await frames(30)
	p.undying = true
	var b := Bruch.me
	var dir: Node = main.director
	var before: float = dir.boss_place.y
	check(not b.firm, "Decken können brechen")
	_break_all(b, 40.0)
	await _calm(b)
	check(dir.boss_place.y < before - 20.0, "Kampfplatz des Bosses fällt mit: %.1f statt %.1f" % [dir.boss_place.y, before])
	check(absf(dir.boss_place.y - Haus.FLOOR_Z.O * 10.0) < 3.0, "und steht dort am Boden")
	_stands(dir, "ohne Dachboden")
	_break_all(b, -10.0)
	await _calm(b)
	_stands(dir, "ohne alle Decken")
	check(p.global_position.y > -24.0 and p.is_alive(), "die Wacht steht, Höhe %.1f" % p.global_position.y)
	# Bosskampf auf dem Dachboden, dann bricht der Boden weg
	await stage(5)
	await frames(30)
	p.undying = true
	b = Bruch.me
	dir = main.director
	for i in dir.groups.places.size():
		for e: Variant in dir.groups.members(i):
			if is_instance_valid(e):
				e.queue_free()
		dir.groups._members[i] = []
	dir._rest = 0.0
	dir.put_player(dir.boss_place, dir.boss_place + Vector3.FORWARD)
	await frames(260)
	var boss: Array = dir._alive.filter(func(e: Variant) -> bool: return is_instance_valid(e) and e.type_key == "boss")
	check(boss.size() == 1, "der Boss ist da")
	_break_all(b, 40.0)
	await _calm(b)
	await frames(300)
	check(p.global_position.y < 45.0, "die Wacht ist durchgebrochen, Höhe %.1f" % p.global_position.y)
	check(is_instance_valid(boss[0]) and absf(boss[0].global_position.y - p.global_position.y) < 16.0, "der Boss kommt nach, Höhe %.1f" % boss[0].global_position.y)
	check(absf(dir._mid.y - p.global_position.y) < 17.0, "der Kampfplatz auch, Höhe %.1f" % dir._mid.y)


func _break_all(b: Bruch, above: float) -> void:
	for i in range(1, b.n):
		if b.is_slab(i) and not b.holds(i) and b.list.mitte[i].y > above:
			b._fall(i, Vector3.ZERO)


func _calm(b: Bruch) -> void:
	for i in 900:
		await frames(1)
		if i > 90 and b.calm() and b._queue.is_empty():
			break
	await frames(120)


func _stands(dir: Node, when: String) -> void:
	var bad := []
	for i in dir.groups.places.size():
		for e: Variant in dir.groups.members(i):
			if is_instance_valid(e) and not e._is_flyer() and not (e.awake and (e.is_travelling() or e.global_position.distance_to(p.global_position) < 16.0)) and not _ground(e.global_position if e.awake else e.home, 1.5):
				bad.append("%s %s wach %s" % [e.type_key, Haus.to_house(e.global_position), e.awake])
	for c: Variant in dir.crystals + dir.chests:
		if is_instance_valid(c) and not _ground(c.global_position, 1.6):
			bad.append("Ding %s" % Haus.to_house(c.global_position))
	if not _ground(dir.boss_place, 1.0):
		bad.append("Boss")
	check(bad.is_empty(), "%s: nichts hängt in der Luft %s" % [when, bad])


func _ground(at: Vector3, d: float) -> bool:
	return is_finite(Flat.ground(at + Vector3.UP * 0.3, d + 0.3))
