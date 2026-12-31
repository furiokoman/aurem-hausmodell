class_name Bruch
extends Node3D
## Das ganze Haus kann kaputtgehen. Es besteht aus rund 19 000 Bruchstücken
## (tools/haus/bruch.py). Jedes hat Schaden (0..1): erst Risse, dann fällt es.
## Was keinen Halt mehr am Boden hat, stürzt nach. Fallen und Liegenbleiben
## rechnet die Grafikkarte (haus.gdshaderinc), hier steht nur, wann und wohin.
##
##   Bruch.hit(ort, umkreis, wucht)   Schaden rundum (Spielmeter)
##   Bruch.line(von, nach, dicke, wucht)   Strahl
##   Bruch.heal()                     alles fliegt zurück an seinen Platz

const WIDE := 160          # Breite der Zustandsbilder
const GRID := 6.0
const G := 11.0            # halbe Fallbeschleunigung, wie im Shader
## Zähigkeit je Stoffklasse (Reihenfolge der KL-Liste in bruch.py)
const TOUGH := [1.9, 2.6, 2.4, 1.0, 1.1, 2.2, 0.8, 0.7, 0.7, 0.8, 1.2, 2.4, 2.0, 1.0, 1.3, 0.45, 1.2, 3.0, 0.25, 0.5, 1.8, 0.5]
const SLAB := 3.2      # Decken sind zäh: Ein Hieb auf dem Boden reißt noch kein Loch
const DUST := [Color(0.72, 0.69, 0.64), Color(0.6, 0.58, 0.55), Color(0.62, 0.45, 0.38), Color(0.6, 0.48, 0.34)]

static var me: Bruch

## Abriss: auch die Stiegen brechen.
var free := false
## Im Dorf und im Prolog tragen die Decken: Dort steht alles an festen Plätzen.
var firm := false
var list: Bruchliste
var n := 0
var damage := PackedFloat32Array()
var gone := PackedByteArray()        # 0 steht, 1 fällt oder liegt, 2 kehrt zurück
var broken := 0                      # so viele Stücke fehlen
var open_floor := {}                 # Geschosse mit Loch in Boden oder Decke
var haus: Node3D

var _t := 1.0
var _d1 := PackedFloat32Array()
var _d2 := PackedFloat32Array()
var _tex1: ImageTexture
var _tex2: ImageTexture
var _dirty := false
var _grid := {}
var _cells: Array[Dictionary] = []
var _cell_of := {}                   # Bruchstück -> Zellen (Stelle in _cells)
var _todo := {}                      # Zellen, deren Physik neu zu bauen ist
var _new: Array = []                 # gerade gebrochen: [Nummer, Tempo]
var _lying := {}                     # Bruchstück -> Landepunkt
var _dead_cells := {}
var _task := -1
var _again := false
var _loose := PackedInt32Array()
var _queue: Array = []               # Einstürze, nach und nach
var _back_t := 0.0
var _puffs: Array[GPUParticles3D] = []
var _puff_i := 0
var _chips: Array[GPUParticles3D] = []
var _chip_i := 0
var _snd_t := 0.0
var _down := false
var _stale := false
var _sweep: Array = []
var _sweep_at := 0
var _sweep_again := false
var _cuts: Array = []
var _shown: Array = []
var _free_back := false


func _init() -> void:
	me = self
	list = load("res://welt/bruch.res")
	n = list.mitte.size()
	damage.resize(n)
	gone.resize(n)
	var size := WIDE * (n / WIDE + 1)
	var d0 := PackedFloat32Array()
	d0.resize(size * 4)
	for i in n:
		d0[i * 4] = list.mitte[i].x
		d0[i * 4 + 1] = list.mitte[i].y
		d0[i * 4 + 2] = list.mitte[i].z
		d0[i * 4 + 3] = minf(list.halb[i].x, minf(list.halb[i].y, list.halb[i].z))
		if i > 0:
			var a := Vector3i(((list.mitte[i] - list.halb[i]) / GRID).floor())
			var b := Vector3i(((list.mitte[i] + list.halb[i]) / GRID).floor())
			for x in range(a.x, b.x + 1):
				for y in range(a.y, b.y + 1):
					for z in range(a.z, b.z + 1):
						var k := Vector3i(x, y, z)
						if not _grid.has(k):
							_grid[k] = PackedInt32Array()
						_grid[k].append(i)
	_d1.resize(size * 4)
	_d2.resize(size * 4)
	_tex1 = ImageTexture.create_from_image(_image(_d1))
	_tex2 = ImageTexture.create_from_image(_image(_d2))
	textures = [ImageTexture.create_from_image(_image(d0)), _tex1, _tex2]

var textures := []


func _image(d: PackedFloat32Array) -> Image:
	return Image.create_from_data(WIDE, d.size() / 4 / WIDE, false, Image.FORMAT_RGBAF, d.to_byte_array())


func dress(m: ShaderMaterial) -> void:
	for i in 3:
		m.set_shader_parameter("bruch%d" % i, textures[i])


## Schnittflächen: unsichtbar, bis in ihrer Nähe etwas bricht.
func add_cut(mi: MeshInstance3D) -> void:
	_cuts.append([mi, mi.mesh.get_aabb().grow(0.3)])


func _show_cuts(i: int) -> void:
	var box := AABB(list.mitte[i] - list.halb[i], list.halb[i] * 2.0)
	for k in range(_cuts.size() - 1, -1, -1):
		if box.intersects(_cuts[k][1]):
			_cuts[k][0].visible = true
			_shown.append(_cuts[k])
			_cuts.remove_at(k)


## Physik einer Zone, je Zelle ein Körper.
func add_solid(z: Zone) -> void:
	for k: String in z.solid:
		var parts: PackedInt32Array = z.parts[k]
		var tri: PackedVector3Array = z.solid[k]
		var main := 0
		for i in range(0, parts.size(), 3):
			if parts[i + 1] == 0:
				main += parts[i + 2] * 3
		var s := ConcavePolygonShape3D.new()
		s.backface_collision = true
		if main > 0:
			s.set_faces(tri if main == tri.size() else tri.slice(0, main))
		var b := StaticBody3D.new()
		b.collision_layer = 1
		b.collision_mask = 0
		var c := CollisionShape3D.new()
		c.shape = s
		c.disabled = main == 0
		b.add_child(c)
		add_child(b)
		var at := _cells.size()
		_cells.append({"tri": tri, "parts": parts, "node": c, "shape": s, "main": main})
		for i in range(0, parts.size(), 3):
			for f: int in [parts[i], parts[i + 1]]:
				if f > 0:
					if not _cell_of.has(f):
						_cell_of[f] = PackedInt32Array()
					if not _cell_of[f].has(at):
						_cell_of[f].append(at)


func _ready() -> void:
	name = "Bruch"
	_make_puffs()


# --- Schaden ----------------------------------------------------------------

func is_floor(i: int) -> bool:
	return list.art[i * 4 + 2] != 0


## Eine Decke zwischen zwei Geschossen (nicht Stiege, Absatz oder Terrasse).
func is_slab(i: int) -> bool:
	return list.art[i * 4 + 2] == 1


## Bleibt: der Kellerboden immer, die Stiegen samt Absatz außer beim Abriss.
## So kommt man aus jedem Loch wieder nach oben. Was auf einer Decke stand,
## fällt mit (Director.settle).
func holds(i: int) -> bool:
	return is_floor(i) and (list.mitte[i].y < -17.0 or not free and (firm or not is_slab(i)))


## Alles gebrochen und gelandet, was gerade fällig war?
func calm() -> bool:
	return _todo.is_empty() and _new.is_empty()


## Das ganze Haus auf einmal, von oben nach unten.
static func demolish() -> void:
	if me == null:
		return
	me._free_back = me.free
	me._down = true
	me.free = true
	var l: Array = []
	for i in range(1, me.n):
		if me.gone[i] == 0 and not me.holds(i):
			l.append(i)
	l.sort_custom(func(a: int, b: int) -> bool: return me.list.mitte[a].y + sin(a) * 9.0 > me.list.mitte[b].y + sin(b) * 9.0)
	me._queue = l
	GameFeel.shake(16.0)
	Sfx.play("collapse", 0.6)


func near(at: Vector3, r: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var a := Vector3i(((at - Vector3.ONE * r) / GRID).floor())
	var b := Vector3i(((at + Vector3.ONE * r) / GRID).floor())
	var seen := {}
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for z in range(a.z, b.z + 1):
				for i: int in _grid.get(Vector3i(x, y, z), PackedInt32Array()):
					if gone[i] == 0 and not seen.has(i):
						seen[i] = true
						out.append(i)
	return out


## Schaden im Umkreis r. push = Richtung, in die es fliegt (sonst weg von at).
static func hit(at: Vector3, r: float, power: float, push := Vector3.ZERO) -> void:
	if me and me.haus.visible:
		me._hit(at, r, power, push)


static func line(from: Vector3, to: Vector3, r: float, power: float) -> void:
	if me == null:
		return
	var l := from.distance_to(to)
	var steps := maxi(1, int(l / maxf(r * 1.5, 1.5)))
	for i in steps + 1:
		me._hit(from.lerp(to, i / float(steps)), r, power, (to - from).normalized() * 0.6)


func _hit(at: Vector3, r: float, power: float, push: Vector3) -> void:
	if not at.is_finite() or power <= 0.0:
		return
	var fell := 0
	for i in near(at, r):
		var q := (at - list.mitte[i]).abs() - list.halb[i] * 0.85
		var d := Vector3(maxf(q.x, 0.0), maxf(q.y, 0.0), maxf(q.z, 0.0)).length()
		if d > r:
			continue
		var h := list.halb[i]
		var bulk := clampf(pow(h.x * h.y * h.z, 0.333) * 0.55 + 0.35, 0.4, 1.6)
		var was := damage[i]
		var now := was + power * (1.0 - 0.7 * d / r) / (float(TOUGH[list.art[i * 4]]) * bulk * (SLAB if is_slab(i) else 1.0))
		if holds(i):
			now = minf(now, 0.92)
		damage[i] = now
		if now >= 1.0:
			fell += 1
			var way := push if push != Vector3.ZERO else (list.mitte[i] - at).normalized()
			var v := way * (3.0 + 4.0 * minf(power, 2.5)) * (1.0 - 0.5 * d / r)
			v += Vector3(sin(i * 12.9), 0.0, cos(i * 7.3)) * 1.6
			v.y = absf(v.y) * 0.6 + 2.0 + 1.5 * minf(power, 2.0)
			_fall(i, v)
		elif now - was > 0.004:
			_d2[i * 4 + 2] = minf(now, 1.0)
			if now >= 0.3 and was < 0.3:
				_show_cuts(i)
			_dirty = true
	if fell > 0:
		_noise(at, fell)
		_check()


func _fall(i: int, v: Vector3) -> void:
	if gone[i] != 0:
		return
	gone[i] = 1
	broken += 1
	damage[i] = 1.0
	_new.append([i, v])
	_show_cuts(i)
	if is_floor(i):
		open_floor[_floor_of(i)] = true
	if haus.has_method("open_view"):
		haus.open_view(list.mitte[i])
	for c: int in _cell_of.get(i, PackedInt32Array()):
		_todo[c] = true


func _floor_of(i: int) -> int:
	return int(list.mitte[i].y / 28.0 + 1.0)


func _physics_process(delta: float) -> void:
	_t += delta
	RenderingServer.global_shader_parameter_set("haus_zeit", _t)
	if _back_t > 0.0:
		_back_t -= delta
		if _back_t <= 0.0:
			_settle_back()
	# Erst die Physik ohne die Stücke, danach finden sie ihren Landeplatz
	var ready_now := _new
	if not _todo.is_empty():
		var t0 := Time.get_ticks_usec()
		for c: int in _todo.keys():
			_todo.erase(c)
			_rebuild(c)
			if Time.get_ticks_usec() - t0 > 5000:
				break
		if not _todo.is_empty() and _new.size() < 400:
			ready_now = []
		_wake()
	if not ready_now.is_empty():
		_new = []
		_land(ready_now)
	if not _sweep.is_empty():
		_sweep_step()
	if not _queue.is_empty():
		_crumble()
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		if not _stale:      # Vom Haus vor dem Wiederaufbau gilt die Rechnung nicht mehr
			_drop_loose()
		_stale = false
	if _again and _task < 0:
		_again = false
		_start_check()
	if _dirty:
		_dirty = false
		_tex1.update(_image(_d1))
		_tex2.update(_image(_d2))
	_snd_t -= delta


func _rebuild(c: int) -> void:
	var z: Dictionary = _cells[c]
	var parts: PackedInt32Array = z.parts
	var tri: PackedVector3Array = z.tri
	var out := PackedVector3Array()
	var from := 0       # Anfang des laufenden Stücks, das bleibt
	var at := 0
	for i in range(0, parts.size(), 3):
		var len3 := parts[i + 2] * 3
		var keep := gone[parts[i]] == 0 and (parts[i + 1] == 0 or gone[parts[i + 1]] != 0)
		if not keep:
			if at > from:
				out.append_array(tri.slice(from, at))
			from = at + len3
		at += len3
	if at > from:
		out.append_array(tri.slice(from, at))
	z.node.disabled = out.is_empty()
	if not out.is_empty():
		z.shape.set_faces(out)


## Wohin fällt es? Eine Wand hält es auf, der Boden fängt es.
func _land(l: Array) -> void:
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 1
	var puffs := 0
	var chips := 0
	for e: Array in l:
		var i: int = e[0]
		if gone[i] != 1:
			continue
		var v: Vector3 = e[1]
		var c := list.mitte[i]
		var h := list.halb[i]
		var small := minf(h.x, minf(h.y, h.z))
		var flat := Vector3(v.x, 0.0, v.z)
		var dur := _time_down(v.y, 12.0)
		ray.from = c
		ray.to = c + flat * dur
		var wall := space.intersect_ray(ray)
		if wall:
			var k := maxf(0.0, c.distance_to(wall.position) - small - 0.3) / maxf(flat.length() * dur, 0.01)
			flat *= clampf(k, 0.0, 1.0)
		var y := -30.0
		for turn in 2:
			var over := c + flat * dur
			ray.from = over + Vector3.UP * 0.2
			ray.to = over + Vector3.DOWN * 130.0
			var down := space.intersect_ray(ray)
			y = down.position.y if down else c.y - 40.0
			dur = _time_down(v.y, maxf(0.05, c.y - y - small * 0.45))
		# Große Brocken zerbröseln beim Aufschlag, damit man noch kämpfen kann;
		# fällt das halbe Haus, bleiben Berge liegen.
		var size := clampf((2.6 if l.size() > 40 else 1.35) * (0.7 + 0.5 * absf(sin(i * 3.1))) / h.length(), 0.14, 0.85)
		v = Vector3(flat.x, v.y, flat.z)
		_set1(i, v, _t)
		_d2[i * 4] = dur
		_d2[i * 4 + 1] = size
		_d2[i * 4 + 2] = 1.0
		_lying[i] = Vector3(c.x + flat.x * dur, y, c.z + flat.z * dur)
		if chips < 4 and h.length() > 1.4 and Wucht.level() > 0:
			chips += 1
			_chip(c, h.length(), i, v)
		if puffs < 3 and (h.length() > 1.8 or l.size() < 4) and i % 2 == 0:
			puffs += 1
			_puff(c, h.length(), i)
	_dirty = true
	_wake()


## Zeit, bis es mit vy nach oben startend um `deep` gefallen ist.
func _time_down(vy: float, deep: float) -> float:
	return (vy + sqrt(vy * vy + 4.0 * G * deep)) / (2.0 * G)


func _set1(i: int, v: Vector3, t: float) -> void:
	_d1[i * 4] = v.x
	_d1[i * 4 + 1] = v.y
	_d1[i * 4 + 2] = v.z
	_d1[i * 4 + 3] = t


## Schutt, dem jetzt der Boden fehlt, fällt weiter: Nach jedem Bruch geht
## die Liste einmal durch, ein paar hundert Stücke je Schritt.
func _wake() -> void:
	if _sweep.is_empty():
		_sweep = _lying.keys()
		_sweep_at = 0
	else:
		_sweep_again = true


func _sweep_step() -> void:
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 1
	var end := mini(_sweep_at + 350, _sweep.size())
	for k in range(_sweep_at, end):
		var i: int = _sweep[k]
		if gone[i] != 1 or not _lying.has(i):
			continue
		var p: Vector3 = _lying[i]
		ray.from = p + Vector3.UP * 0.4
		ray.to = p + Vector3.DOWN * 130.0
		var down := space.intersect_ray(ray)
		var y: float = down.position.y if down else p.y - 40.0
		if y > p.y - 0.4:
			continue
		var was := _d2[i * 4]
		_d2[i * 4] = _time_down(_d1[i * 4 + 1], list.mitte[i].y - y - 0.2)
		if _t - _d1[i * 4 + 3] > was:      # lag schon: fällt ab hier weiter
			_d1[i * 4 + 3] = _t - was
		_lying[i] = Vector3(p.x, y, p.z)
		_dirty = true
	_sweep_at = end
	if end >= _sweep.size():
		_sweep = []
		if _sweep_again:
			_sweep_again = false
			_wake()


# --- Halt -------------------------------------------------------------------

func _check() -> void:
	if _task >= 0:
		_again = true
	else:
		_start_check()


func _start_check() -> void:
	_task = WorkerThreadPool.add_task(_find_loose.bind(gone.duplicate()), true)


## Läuft nebenher: Wie weit ist es von jedem Stück bis zum festen Grund?
func _find_loose(g: PackedByteArray) -> void:
	const STEP := 0.25
	var way := PackedFloat32Array()
	way.resize(n)
	way.fill(INF)
	var buckets: Array[PackedInt32Array] = [PackedInt32Array()]
	for i in range(1, n):
		if list.art[i * 4 + 3] != 0 and g[i] == 0:
			way[i] = 0.0
			buckets[0].append(i)
	var nb := list.nachbarn
	var cost := list.kosten
	var start := list.nstart
	var b := 0
	while b < buckets.size():
		var q := 0
		while q < buckets[b].size():
			var i := buckets[b][q]
			q += 1
			var w := way[i]
			if int(w / STEP) != b:
				continue
			for k in range(start[i], start[i + 1]):
				var j := nb[k]
				if g[j] != 0:
					continue
				var nw := w + cost[k]
				if nw < way[j] - 0.001:
					way[j] = nw
					var at := int(nw / STEP)
					while buckets.size() <= at:
						buckets.append(PackedInt32Array())
					buckets[at].append(j)
		buckets[b] = PackedInt32Array()
		b += 1
	var out := PackedInt32Array()
	for i in range(1, n):
		var h := list.halt[i]
		if g[i] == 0 and h >= 0.0 and way[i] > h * 1.3 + 1.6:
			out.append(i)
	_loose = out


func _drop_loose() -> void:
	var l: Array = Array(_loose).filter(func(i: int) -> bool: return gone[i] == 0 and not holds(i))
	if l.is_empty():
		return
	# Von unten nach oben, damit man den Einsturz kommen sieht
	l.sort_custom(func(a: int, b: int) -> bool: return list.mitte[a].y < list.mitte[b].y)
	_queue = l
	if l.size() > 60:
		GameFeel.shake(minf(4.0 + l.size() * 0.02, 16.0))
		Sfx.play("collapse", clampf(1.2 - l.size() * 0.0006, 0.6, 1.1))


func _crumble() -> void:
	var many := clampi(_queue.size() / 25, 6, 90)
	var mid := Vector3.ZERO
	var c := 0
	for i: int in _queue.slice(0, many):
		if gone[i] == 0:
			_fall(i, Vector3(sin(i * 5.1) * 1.3, 0.2, cos(i * 3.7) * 1.3))
			mid = list.mitte[i]
			c += 1
	_queue = _queue.slice(many)
	if c > 3:
		_noise(mid, c)
	if _queue.is_empty():
		_check()


# --- Wiederaufbau -----------------------------------------------------------

## Alles fliegt an seinen Platz zurück.
static func heal(at_once := false) -> void:
	if me:
		me._heal(at_once)


func _heal(at_once: bool) -> void:
	if _down:
		_down = false
		free = _free_back
	_queue = []
	_new = []
	_again = false
	_stale = _task >= 0
	for i in range(1, n):
		if damage[i] > 0.0:
			damage[i] = 0.0
			if gone[i] == 0:
				_d2[i * 4 + 2] = 0.0
		if gone[i] != 0:
			var age := minf(_t - _d1[i * 4 + 3], _d2[i * 4])
			if at_once or _d1[i * 4 + 3] <= 0.0:
				_clear(i)
			else:
				gone[i] = 2
				_d2[i * 4 + 3] = age
				_d1[i * 4 + 3] = -_t
				_d2[i * 4 + 1] = 1.0
			for c: int in _cell_of.get(i, PackedInt32Array()):
				_dead_cells[c] = true
	_lying = {}
	_sweep = []
	_sweep_again = false
	_dirty = true
	if at_once:
		_settle_back()
		for c: int in _todo.keys():      # die Physik gleich mit, es geht sofort weiter
			_rebuild(c)
		_todo.clear()
	elif broken > 0:
		_back_t = 1.45
		Sfx.play("aura", 0.7)


func _clear(i: int) -> void:
	gone[i] = 0
	_set1(i, Vector3.ZERO, 0.0)
	for k in 4:
		_d2[i * 4 + k] = 0.0


func _settle_back() -> void:
	_back_t = 0.0
	for i in range(1, n):
		if gone[i] == 2:
			_clear(i)
	for i in range(1, n):
		if gone[i] == 0 and damage[i] <= 0.0:
			_d2[i * 4 + 2] = 0.0
	_dirty = true
	broken = 0
	open_floor = {}
	for c: Array in _shown:
		c[0].visible = false
		_cuts.append(c)
	_shown = []
	for c: int in _dead_cells:
		_todo[c] = true
	_dead_cells = {}
	if haus.has_method("close_view"):
		haus.close_view()


## Hat das Haus etwas abbekommen?
func hurt() -> bool:
	return broken > 0 or not _queue.is_empty() or damage.count(0.0) < n


## Anteil des Hauses, der noch steht (0..1).
func left() -> float:
	return 1.0 - broken / float(maxi(1, n - 1))


# --- Staub und Lärm ---------------------------------------------------------

func _make_puffs() -> void:
	for i in 12:
		var p := GPUParticles3D.new()
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.spread = 75.0
		pm.initial_velocity_min = 2.0
		pm.initial_velocity_max = 9.0
		pm.gravity = Vector3(0, -22, 0)
		pm.particle_flag_rotate_y = true
		pm.angle_max = 360.0
		pm.angular_velocity_min = -500.0
		pm.angular_velocity_max = 500.0
		pm.scale_curve = Wucht._fade([Vector2(0, 1), Vector2(0.8, 1), Vector2(1, 0)])
		p.process_material = pm
		var m := PrismMesh.new()
		m.size = Vector3(0.3, 0.2, 0.24)
		m.left_to_right = 0.3 + 0.05 * (i % 6)
		var mat := StandardMaterial3D.new()
		mat.roughness = 0.95
		m.material = mat
		p.draw_pass_1 = m
		p.amount = 22
		p.lifetime = 1.5
		p.one_shot = true
		p.explosiveness = 1.0
		p.emitting = false
		p.visibility_aabb = AABB(Vector3.ONE * -20, Vector3.ONE * 40)
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		_chips.append(p)
	var tex := GradientTexture2D.new()
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.offsets = [0.0, 0.5, 1.0]
	g.colors = [Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0)]
	tex.gradient = g
	for i in 10:
		var p := GPUParticles3D.new()
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = 1.2
		pm.direction = Vector3.UP
		pm.spread = 180.0
		pm.initial_velocity_min = 0.6
		pm.initial_velocity_max = 3.2
		pm.damping_min = 1.6
		pm.damping_max = 2.6
		pm.gravity = Vector3(0, 0.25, 0)
		pm.scale_min = 1.2
		pm.scale_max = 3.4
		pm.angle_max = 360.0
		var grow := Curve.new()
		grow.add_point(Vector2(0, 0.35))
		grow.add_point(Vector2(1, 1.0))
		var ct := CurveTexture.new()
		ct.curve = grow
		pm.scale_curve = ct
		var fade := Gradient.new()
		fade.offsets = [0.0, 0.12, 1.0]
		fade.colors = [Color(1, 1, 1, 0), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)]
		var ft := GradientTexture1D.new()
		ft.gradient = fade
		pm.color_ramp = ft
		p.process_material = pm
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		var m := StandardMaterial3D.new()
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = tex
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.proximity_fade_enabled = true
		m.proximity_fade_distance = 0.8
		m.roughness = 1.0
		q.material = m
		p.draw_pass_1 = q
		p.amount = 14
		p.lifetime = 2.2
		p.one_shot = true
		p.explosiveness = 0.9
		p.emitting = false
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visibility_aabb = AABB(Vector3.ONE * -12, Vector3.ONE * 24)
		add_child(p)
		_puffs.append(p)


## Splitter: kleine Brocken in der Farbe des Stücks, die wirklich fliegen.
func _chip(at: Vector3, size: float, i: int, v: Vector3) -> void:
	var c := Color8(list.farbe[i * 3], list.farbe[i * 3 + 1], list.farbe[i * 3 + 2])
	if list.art[i * 4] in [0, 1, 10] and i % 3 == 0:
		c = Color(0.55, 0.3, 0.22)
	var p := _chips[_chip_i]
	_chip_i = (_chip_i + 1) % _chips.size()
	(p.draw_pass_1.surface_get_material(0) as StandardMaterial3D).albedo_color = c
	var pm: ParticleProcessMaterial = p.process_material
	pm.emission_sphere_radius = size * 0.6
	pm.direction = (v + Vector3.UP * 2.0).normalized()
	pm.scale_min = 0.35 * clampf(size * 0.4, 0.5, 1.4)
	pm.scale_max = 1.5 * clampf(size * 0.4, 0.5, 1.4)
	p.global_position = at
	p.restart()


func _puff(at: Vector3, size: float, i: int) -> void:
	var p := _puffs[_puff_i]
	_puff_i = (_puff_i + 1) % _puffs.size()
	var c := Color8(list.farbe[i * 3], list.farbe[i * 3 + 1], list.farbe[i * 3 + 2]).lerp(DUST[i % DUST.size()], 0.6)
	(p.draw_pass_1.surface_get_material(0) as StandardMaterial3D).albedo_color = Color(c, 0.8)
	p.global_position = at
	p.scale = Vector3.ONE * clampf(size * 0.4, 0.5, 1.6)
	p.restart()


func _noise(_at: Vector3, count: int) -> void:
	if _snd_t > 0.0:
		return
	_snd_t = 0.09
	Sfx.play("collapse" if count > 14 else "break", clampf(1.3 - count * 0.03, 0.55, 1.3) + randf_range(-0.1, 0.1))
	if count > 5:
		GameFeel.shake(minf(1.5 + count * 0.25, 9.0))


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
