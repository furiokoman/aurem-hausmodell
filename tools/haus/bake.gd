extends SceneTree
## Macht aus dem Export des Hausmodells (tools/haus/export.mjs) die Dateien
## unter res://welt:
##   godot --headless --script res://tools/haus/bake.gd -- <Ordner des Exports>
## Je Bereich ein ArrayMesh pro Zelle und Größe, dazu die Dreiecke für die
## Physik, Materialwerte, Räume und Muster. Einfarbige Materialien werden zu
## einer Fläche "farbe" mit Eckenfarben (Alpha = Rauheit): Das spart über
## tausend Zeichenbefehle.

var bin: PackedByteArray


func _init() -> void:
	var src: String = OS.get_cmdline_user_args()[0]
	bin = FileAccess.get_file_as_bytes(src + "/netze.bin")
	var dir: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(src + "/netze.json"))
	DirAccess.make_dir_recursive_absolute("res://welt/tex")
	var zones := {}
	var plain := {}
	for m: Dictionary in dir.meshes:
		var d: Dictionary = dir.mats[m.mat]
		if not d.tex and d.alpha >= 1.0 and not d.light and m.mat != "glas":
			var g: Dictionary = plain.get_or_add([m.zone, m.cell, m.size], {"p": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()})
			var at: int = g.p.size()
			g.p.append_array(_v3(m.pos))
			g.n.append_array(_v3(m.nor))
			var c := PackedColorArray()
			c.resize(g.p.size() - at)
			c.fill(Color(d.color[0], d.color[1], d.color[2], d.rough))
			g.c.append_array(c)
			for i in _part(m.idx).to_int32_array():
				g.i.append(i + at)
			continue
		var z: Dictionary = zones.get_or_add(m.zone, {"mesh": {}, "solid": {}})
		var mesh: ArrayMesh = z.mesh.get_or_add(m.cell + "|" + m.size, ArrayMesh.new())
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _v3(m.pos)
		a[Mesh.ARRAY_NORMAL] = _v3(m.nor)
		if m.uv:
			a[Mesh.ARRAY_TEX_UV] = _part(m.uv).to_vector2_array()
		a[Mesh.ARRAY_INDEX] = _part(m.idx).to_int32_array()
		var i := mesh.get_surface_count()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mesh.surface_set_name(i, m.mat)
	for k: Array in plain:
		var z: Dictionary = zones.get_or_add(k[0], {"mesh": {}, "solid": {}})
		var mesh: ArrayMesh = z.mesh.get_or_add(k[1] + "|" + k[2], ArrayMesh.new())
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = plain[k].p
		a[Mesh.ARRAY_NORMAL] = plain[k].n
		a[Mesh.ARRAY_COLOR] = plain[k].c
		a[Mesh.ARRAY_INDEX] = plain[k].i
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mesh.surface_set_name(mesh.get_surface_count() - 1, "farbe")
	for s: Dictionary in dir.solid:
		zones[s.zone].solid[s.cell] = _v3(s.tri)
	for z: String in zones:
		var r := Zone.new()
		r.meshes = zones[z].mesh
		r.solid = zones[z].solid
		var err := ResourceSaver.save(r, "res://welt/%s.res" % z, ResourceSaver.FLAG_COMPRESS)
		print(z, "  ", r.meshes.size(), " Netze  ", error_string(err))
	var info := FileAccess.open("res://welt/haus.json", FileAccess.WRITE)
	info.store_string(JSON.stringify({"mats": dir.mats, "rooms": dir.rooms, "hoehe": dir.hoehe}))
	for f in DirAccess.get_files_at(src):
		if f.ends_with(".webp"):
			DirAccess.copy_absolute(src + "/" + f, ProjectSettings.globalize_path("res://welt/tex/" + f))
	quit()


func _part(r: Array) -> PackedByteArray:
	return bin.slice(int(r[0]), int(r[0]) + int(r[1]))


func _v3(r: Array) -> PackedVector3Array:
	return _part(r).to_vector3_array()
