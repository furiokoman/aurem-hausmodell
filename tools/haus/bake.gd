extends SceneTree
## Macht aus dem zerlegten Hausmodell (export.mjs, dann bruch.py) die Dateien
## unter res://welt:
##   godot --headless --script res://tools/haus/bake.gd -- <Ordner des Exports>
## Je Bereich ein ArrayMesh pro Zelle und Größe, dazu die Dreiecke für die
## Physik, Materialwerte, Räume, Muster und die Liste der Bruchstücke.
## UV2 = (Bruchstück, Nachbar). Einfarbiges wird zu einer Fläche "farbe" mit
## Eckenfarben; ihr Alpha trägt Stoffklasse und Rauheit.

var bin: PackedByteArray


func _init() -> void:
	var src: String = OS.get_cmdline_user_args()[0]
	bin = FileAccess.get_file_as_bytes(src + "/bruch.bin")
	var dir: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(src + "/bruch.json"))
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(src + "/netze.json"))
	DirAccess.make_dir_recursive_absolute("res://welt/tex")
	var zones := {}
	for z: String in dir.zonen:
		zones[z] = Zone.new()
	for m: Dictionary in dir.meshes:
		var z: Zone = zones[m.zone]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _part(m.pos).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = _part(m.nor).to_vector3_array()
		a[Mesh.ARRAY_TEX_UV2] = _part(m.uv2).to_vector2_array()
		if m.get("uv"):
			a[Mesh.ARRAY_TEX_UV] = _part(m.uv).to_vector2_array()
		if m.get("col"):
			var c := PackedColorArray()
			var b := _part(m.col)
			c.resize(b.size() / 4)
			for i in c.size():
				c[i] = Color8(b[i * 4], b[i * 4 + 1], b[i * 4 + 2], b[i * 4 + 3])
			a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_INDEX] = _part(m.idx).to_int32_array()
		# Schnittflächen ("|s") liegen für sich: Gezeichnet werden sie erst,
		# wenn dort etwas bricht (haus.gd).
		for cut: bool in [false, true]:
			var part := _only(a, cut)
			if part.is_empty():
				continue
			var mesh: ArrayMesh = z.meshes.get_or_add(m.cell + "|" + m.size + ("|s" if cut else ""), ArrayMesh.new())
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
			mesh.surface_set_name(mesh.get_surface_count() - 1, m.mat)
	for s: Dictionary in dir.solid:
		zones[s.zone].solid[s.cell] = _part(s.tri).to_vector3_array()
		zones[s.zone].parts[s.cell] = _part(s.part).to_int32_array()
	for z: String in zones:
		var err := ResourceSaver.save(zones[z], "res://welt/%s.res" % z, ResourceSaver.FLAG_COMPRESS)
		print(z, "  ", zones[z].meshes.size(), " Netze  ", error_string(err))
	var l := Bruchliste.new()
	l.mitte = _part(dir.mitte).to_vector3_array()
	l.halb = _part(dir.halb).to_vector3_array()
	l.art = _part(dir.art)
	l.farbe = _part(dir.farbe)
	l.nachbarn = _part(dir.nachbarn).to_int32_array()
	l.kosten = _part(dir.kosten).to_float32_array()
	l.nstart = _part(dir.nstart).to_int32_array()
	l.halt = _part(dir.halt).to_float32_array()
	l.zonen = PackedStringArray(dir.zonen)
	l.klassen = PackedStringArray(dir.klassen)
	print("Bruchstücke: ", l.mitte.size(), "  ", error_string(ResourceSaver.save(l, "res://welt/bruch.res", ResourceSaver.FLAG_COMPRESS)))
	for k: String in raw.mats:
		raw.mats[k].kl = dir.matkl[k]
	var info := FileAccess.open("res://welt/haus.json", FileAccess.WRITE)
	info.store_string(JSON.stringify({"mats": raw.mats, "rooms": raw.rooms, "hoehe": raw.hoehe}))
	for f in DirAccess.get_files_at(src):
		if f.ends_with(".webp"):
			DirAccess.copy_absolute(src + "/" + f, ProjectSettings.globalize_path("res://welt/tex/" + f))
	quit()


## Nur die Schnittflächen oder nur alles andere.
func _only(a: Array, cut: bool) -> Array:
	var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var to := PackedInt32Array()
	to.resize(uv2.size())
	to.fill(-1)
	var from := PackedInt32Array()
	var out := PackedInt32Array()
	for i in range(0, idx.size(), 3):
		if (uv2[idx[i]].y > 0.5) != cut:
			continue
		for k in 3:
			var v := idx[i + k]
			if to[v] < 0:
				to[v] = from.size()
				from.append(v)
			out.append(to[v])
	if out.is_empty():
		return []
	var b := []
	b.resize(Mesh.ARRAY_MAX)
	for ch in Mesh.ARRAY_MAX:
		if a[ch] == null or ch == Mesh.ARRAY_INDEX:
			continue
		var n: Variant = a[ch].duplicate()
		n.resize(from.size())
		for i in from.size():
			n[i] = a[ch][from[i]]
		b[ch] = n
	b[Mesh.ARRAY_INDEX] = out
	return b


func _part(r: Array) -> PackedByteArray:
	return bin.slice(int(r[0]), int(r[0]) + int(r[1]))
