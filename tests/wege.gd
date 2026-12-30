extends Node
## Malt je Geschoss, wohin man zu Fuß kommt (ohne Klettern), und prüft, dass
## Feuer, Lager, Truhen am Boden, Siegelsteine und Dorf erreichbar sind.
##   godot --headless --fixed-fps 60 res://tests/wege.tscn -- [Ordner für Bilder]

const N := 0.06           # Raster in Haus-Metern
const STEP := 0.19        # so hoch springt die Wacht sicher (Haus-Meter)

var main: Node


func _ready() -> void:
	Game.persist = false
	Game.reset()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	while not main.ready_done:
		await get_tree().process_frame
	var out := OS.get_cmdline_user_args()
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
	var start: Vector3 = Haus.to_house(main.fires[0].global_position + Vector3(0, 0, 1.0))
	var s := Vector2i(roundi((start.x - x0) / N), roundi((start.y - y0) / N))
	var seen := {}
	var todo := []
	for z: float in cells[s]:
		if absf(z - start.z) < 0.1:
			todo.append([s, z])
			seen[[s, z]] = true
	while not todo.is_empty():
		var c: Array = todo.pop_back()
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
			for z: float in cells.get(c[0] + d, []):
				var key := [c[0] + d, z]
				if z - c[1] < STEP and z - c[1] > -3.0 and not seen.has(key) and _open(space, x0 + c[0].x * N, y0 + c[0].y * N, c[1], x0 + key[0].x * N, y0 + key[0].y * N, z):
					seen[key] = true
					todo.append(key)
	print("Raster fertig, %d Flächen erreichbar" % seen.size())
	var bad := 0
	var goals := []
	for f in main.fires:
		if f.id != "dachboden":
			goals.append(["Feuer " + f.id, f.global_position])
	for id: String in main.camps:
		if main.camps[id].data.f != "D":
			goals.append(["Lager " + id, main.camps[id].at])
	for i in main.chests.size():
		goals.append([("(oben) " if Orte.CHESTS[i].get("top", false) else "") + "Truhe " + Orte.CHESTS[i].id, main.chests[i].global_position])
	for n in main.people:
		goals.append([n.data.name, n.global_position])
	for k: Dictionary in Kapitel.LIST:
		if k.f != "D":
			goals.append(["Stein " + k.region, main.spot(k.at, k.f)])
	for g: Array in goals:
		var climb: bool = g[0].begins_with("(oben)") or g[0] in ["Truhe t17", "Lager v1"]
		var t := Haus.to_house(g[1])
		var ok := false
		for key: Array in seen:
			if absf(x0 + key[0].x * N - t.x) < 0.12 and absf(y0 + key[0].y * N - t.y) < 0.12 and absf(key[1] - t.z) < 0.03:
				ok = true
				break
		if not ok:
			print("  %s  %s %s" % ["nur kletternd" if climb else "UNERREICHBAR", g[0], t])
			bad += 0 if climb else 1
	if out.size() > 0:
		for f: Array in [["K", -2.4, -0.6], ["E", 0.1, 1.6], ["O", 2.7, 4.6], ["A", -3.0, 12.0]]:
			var img := Image.create(w, h, false, Image.FORMAT_RGB8)
			for c: Vector2i in cells:
				var col := Color(0.05, 0.05, 0.08)
				for z: float in cells[c]:
					if z > f[1] and z < f[2]:
						var base: float = clampf((z - f[1]) / (minf(f[2], 4.0) - f[1]), 0, 1)
						col = Color(0.1, 0.35 + base * 0.6, 0.2) if seen.has([c, z]) else Color(0.35 + base * 0.6, 0.15, 0.1)
				img.set_pixel(c.x, h - 1 - c.y, col)
			for g: Array in goals:
				var t := Haus.to_house(g[1])
				if t.z > f[1] and t.z < f[2]:
					img.fill_rect(Rect2i(int((t.x - x0) / N) - 1, h - 2 - int((t.y - y0) / N), 3, 3), Color.WHITE)
			if f[0] != "A":
				img = img.get_region(Rect2i(int(5.5 / N), h - int(18.0 / N), int(9.8 / N), int(14.2 / N)))
			img.resize(img.get_width() * 4, img.get_height() * 4, Image.INTERPOLATE_NEAREST)
			img.save_png("%s/wege_%s.png" % [out[0], f[0]])
	print("ALLE WEGE FREI" if bad == 0 else "%d Orte sind nicht erreichbar" % bad)
	get_tree().quit(1 if bad else 0)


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
