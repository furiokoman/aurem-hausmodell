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
	# Böden halten
	for i in 10:
		Bruch.hit(p.global_position, 6.0, 9.0)
	await frames(60)
	check(not b.free and range(1, b.n).all(func(i: int) -> bool: return b.gone[i] == 0 or not b.is_floor(i)), "Böden und Stiegen halten")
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
	# Die nächste Stage beginnt im heilen Haus
	await stage(2)
	await frames(30)
	check(not b.hurt() and not b.free, "Neue Stage: das Haus steht wieder")
	check(not space.intersect_ray(ray).is_empty() if is_instance_valid(space) else true, "Wand ist wieder fest")
