extends Pruefung
## Prüft für jede Region, dass man vom Start zu Fuß und mit Springen zu allen
## Gegnergruppen, zum Boss, zu den Kristallen und Truhen kommt.
##   godot --headless --fixed-fps 60 res://tests/wege.tscn -- [Ordner für Bilder]

const N := 0.06           # Raster in Haus-Metern
const STEP := 0.32        # so hoch kommt die Wacht mit Springen und Anklettern (Haus-Meter)


func run() -> void:
	var out := args
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.33
	cyl.height = 1.4
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cyl
	q.collision_mask = 1 | 8
	# Standflächen je Rasterpunkt, alle Höhen
	var x0 := -6.0
	var y0 := -5.6
	var w := int(15.4 / N)
	var h := int(41.0 / N)
	var cells := {}       # Vector2i -> Array[float]
	for i in w:
		for j in h:
			var x := x0 + i * N
			var y := y0 + j * N
			var list := []
			var from := Haus.p(x, y, 9.5)
			var low := Haus.p(x, y, -2.6)
			for k in 40:
				var ray := PhysicsRayQueryParameters3D.create(from, low, 1)
				ray.hit_back_faces = false
				var hit := space.intersect_ray(ray)
				if not hit:
					break
				from = hit.position + Vector3.DOWN * 0.05
				if hit.normal.y > 0.6:
					q.transform.origin = hit.position + Vector3.UP * 1.02
					if space.intersect_shape(q, 1).is_empty():
						list.append(hit.position.y / Haus.SCALE)
			cells[Vector2i(i, j)] = list
	for r: Dictionary in Orte.REGIONS:
		var at0 := Platz.spot([r.start[0], r.start[1]], r.start[2])
		var start := Haus.to_house(at0)
		var s := Vector2i(roundi((start.x - x0) / N), roundi((start.y - y0) / N))
		var seen := {}
		var todo := []
		for dx in range(-2, 3):
			for z: float in cells[s + Vector2i(dx, 0)]:
				if absf(z - start.z) < 0.1:
					todo.append([s + Vector2i(dx, 0), z])
					seen[[s + Vector2i(dx, 0), z]] = true
		# Leiter und Gartenmauer erklettert man, das prüft tests/steigen.gd.
		var past: Array = {"Obergeschoss und Dachboden": [5.6, 3.8, 5.9], "Einfahrt und Terrasse": [-2.6, 4.0, 0.0]}.get(r.place, [])
		if not past.is_empty():
			var top := Vector2i(roundi((past[0] - x0) / N), roundi((past[1] - y0) / N))
			for z: float in cells[top]:
				if absf(z - past[2]) < 0.1:
					todo.append([top, z])
					seen[[top, z]] = true
					break
		while not todo.is_empty():
			var c: Array = todo.pop_back()
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
				for z: float in cells.get(c[0] + d, []):
					var key := [c[0] + d, z]
					if z - c[1] < STEP and z - c[1] > -3.0 and not seen.has(key) and _open(space, x0 + c[0].x * N, y0 + c[0].y * N, c[1], x0 + key[0].x * N, y0 + key[0].y * N, z):
						seen[key] = true
						todo.append(key)
		print("%s: %d Flächen erreichbar" % [r.place, seen.size()])
		var goals := [["Boss", Platz.spot([r.boss[0], r.boss[1]], r.boss[2])]]
		for g0: Array in r.way:
			goals.append(["Gruppe", Platz.spot([g0[0], g0[1]], g0[2])])
		for g0: Array in r.shards:
			goals.append(["(oben) Kristall" if g0.size() < 4 or g0[3] else "Kristall", Platz.spot([g0[0], g0[1]], g0[2], g0.size() < 4 or g0[3])])
		for g0: Array in r.chests:
			goals.append(["(oben) Truhe" if g0[3] else "Truhe", Platz.spot([g0[0], g0[1]], g0[2], g0[3])])
		for g: Array in goals:
			var t := Haus.to_house(g[1])
			var ok := false
			for key: Array in seen:
				if absf(x0 + key[0].x * N - t.x) < 0.13 and absf(y0 + key[0].y * N - t.y) < 0.13 and absf(key[1] - t.z) < 0.04:
					ok = true
					break
			if not ok:
				var climb: bool = g[0].begins_with("(oben)")
				if climb:
					print("       nur kletternd: %s %s" % [g[0], t])
				else:
					check(false, "%s %s zu Fuß erreichbar" % [g[0], t])


## Kommt man von einer Zelle in die nächste, ohne durch etwas hindurch zu gehen?
func _open(space: PhysicsDirectSpaceState3D, ax: float, ay: float, az: float, bx: float, by: float, bz: float) -> bool:
	var top := maxf(az, bz)
	for up: float in [0.035, 0.1, 0.16]:
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(Haus.p(ax, ay, top + up), Haus.p(bx, by, top + up), 1 | 8)):
			return false
	for q: Array in [[ax, ay, az], [bx, by, bz]]:
		if top - q[2] > 0.02 and space.intersect_ray(PhysicsRayQueryParameters3D.create(Haus.p(q[0], q[1], top + 0.1), Haus.p(q[0], q[1], q[2] + 0.01), 1)):
			return false
	return true
