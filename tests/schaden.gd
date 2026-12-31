extends Pruefung
## Schadensmodell: Risse, Loch in der Wand, Halt, Wiederaufbau und Abriss.
## Dabei darf nie ein Weg der Geschichte verloren gehen oder jemand ins Leere fallen.

func run() -> void:
	await stage(1)
	await frames(30)
	p.undying = true
	var b := Bruch.me
	check(b.n > 15000 and not b.hurt(), "Haus steht, %d Bruchstücke" % b.n)
	# Ein leichter Hieb macht nur Risse
	var at := Haus.p(0.0, 3.0, 1.4)
	Bruch.hit(at, 1.2, 0.12)
	await frames(20)
	check(b.broken == 0 and b.hurt(), "leichter Treffer: nur Risse")
	# Ein Loch in der Außenwand, durch das man fliegen kann
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(Haus.p(-0.6, 6.4, 1.6), Haus.p(1.0, 6.4, 1.6), 1)
	ray.hit_from_inside = true
	var before := space.intersect_ray(ray)
	for i in 4:
		Bruch.hit(Haus.p(0.1, 6.4, 1.6), 6.0, 6.0)
		await frames(30)
	var after := space.intersect_ray(ray)
	check(not before.is_empty() and after.is_empty(), "Loch in der Außenwand, %d Stücke fehlen" % b.broken)
	# Eine Decke reißt erst und bricht dann durch, Stiegen und Keller halten
	var deck := Haus.p(2.4, 6.3, 2.95)
	var down := PhysicsRayQueryParameters3D.create(deck, deck + Vector3.DOWN * 6.0, 1)
	Bruch.hit(deck, 1.2, 0.5)
	await frames(20)
	check(not space.intersect_ray(down).is_empty(), "ein leichter Hieb bricht die Decke nicht")
	for i in 8:
		Bruch.hit(deck, 5.0, 4.0)
		await frames(10)
	await frames(30)
	check(space.intersect_ray(down).is_empty(), "Loch in der Decke")
	for i in 10:
		Bruch.hit(Haus.p(7.4, 1.2, 1.5), 14.0, 9.0)
		Bruch.hit(Haus.p(4.0, 8.0, -2.0), 9.0, 9.0)
	await frames(60)
	check(not b.free and range(1, b.n).all(func(i: int) -> bool: return b.gone[i] == 0 or not b.holds(i)), "Stiegen und Kellerboden halten")
	Bruch.heal()
	await frames(130)
	check(not b.hurt() and not space.intersect_ray(ray).is_empty(), "Haus ist wieder ganz")
	# Alles einreißen
	var t := Time.get_ticks_msec()
	Bruch.demolish()
	var worst := 0
	for i in 1200:
		var t1 := Time.get_ticks_msec()
		await frames(1)
		worst = maxi(worst, Time.get_ticks_msec() - t1)
		if b._queue.is_empty() and b._new.is_empty() and b._todo.is_empty():
			break
	check(b.left() < 0.12, "Abriss: noch %d %% stehen, %d ms gerechnet, längster Schritt %d ms" % [int(b.left() * 100.0), Time.get_ticks_msec() - t, worst])
	await frames(120)
	check(Haus.to_house(p.global_position).z > -2.6 and p.is_alive(), "die Wacht steht auf festem Grund, Höhe %.2f" % Haus.to_house(p.global_position).z)
	await frames(240)
	var holes := 0
	for x in range(1, 90, 3):
		for y in range(1, 124, 3):
			var top := Haus.p(x / 10.0, y / 10.0, 14.0)
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 400.0, 1)).is_empty():
				holes += 1
	check(holes == 0, "unter dem Haus ist überall Grund (%d Löcher)" % holes)
	var gaps := 0
	for x in range(-54, 91, 2):
		for y in range(-45, 338, 2):
			var top := Haus.p(x / 10.0 + 0.03, y / 10.0 + 0.03, 14.0)
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 400.0, 1)).is_empty():
				gaps += 1
				if gaps < 12:
					print("       Loch bei %.1f, %.1f" % [x / 10.0, y / 10.0])
	check(gaps == 0, "auch das Grundstück hat keine Löcher (%d)" % gaps)
	# Fest bleiben nur Gelände, Keller und das Nachbarhaus
	var high := 0
	for z: Dictionary in b._cells:
		if z.node.disabled:
			continue
		var f: PackedVector3Array = z.shape.get_faces()
		for k in range(0, f.size(), 3):
			var m := (f[k] + f[k + 1] + f[k + 2]) / 3.0
			if m.x < 90.0 and m.y > 10.0:
				high += 1
	check(high < 20, "nichts ist stehen geblieben (%d Flächen)" % high)
	var hang := 0
	for i: int in b._lying:
		if b._lying[i].y < -60.0:      # am Rand der Welt hinausgefallen, unsichtbar
			continue
		var q := PhysicsRayQueryParameters3D.create(b._lying[i] + Vector3.UP * 0.4, b._lying[i] + Vector3.DOWN * 1.0, 1)
		if space.intersect_ray(q).is_empty():
			hang += 1
	check(hang < 30, "kein Schutt hängt in der Luft (%d)" % hang)
	# Die nächste Stage beginnt im heilen Haus
	await stage(2)
	await frames(30)
	check(not b.hurt() and not b.free, "Neue Stage: das Haus steht wieder")
	check(not space.intersect_ray(ray).is_empty() if is_instance_valid(space) else true, "Wand ist wieder fest")
