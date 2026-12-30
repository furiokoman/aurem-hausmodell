class_name Karte
## Zeichnet den Grundriss des Hauses, für die kleine und die große Karte.
## Wände und Türen kommen aus welt/haus.json.

const WALL := Color(0.80, 0.76, 0.90)
const FLOOR := Color(0.20, 0.17, 0.30, 0.92)
const FIRE := Color(1.0, 0.62, 0.25)
const FOE := Color(1.0, 0.32, 0.30)
const FOLK := Color(0.5, 0.8, 1.0)
const GOAL := Color(1.0, 0.85, 0.35)

static var _walls := {}


## Wandstücke eines Geschosses, Türöffnungen ausgespart: [von, bis, Dicke, Name]
static func walls(f: String) -> Array:
	if _walls.has(f):
		return _walls[f]
	var r: Dictionary = Haus.load_info().rooms[f]
	var out := []
	for w: Array in r.waende:
		var a := Vector2(w[1], w[2])
		var b := Vector2(w[3], w[4])
		var n := a.distance_to(b)
		var dir := (b - a) / n
		var gaps := []
		for t: Array in r.tueren:
			if t[0] == w[0]:
				gaps.append([float(t[1]), float(t[1]) + float(t[2])])
		gaps.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
		var at := 0.0
		for g: Array in gaps:
			if g[0] > at:
				out.append([a + dir * at, a + dir * float(g[0]), float(w[5]), w[0]])
			at = g[1]
		if at < n:
			out.append([a + dir * at, b, float(w[5]), w[0]])
	_walls[f] = out
	return out


## Zeichnet um den Mittelpunkt des Controls. mid = Hauspunkt in der Mitte,
## zoom = Pixel pro Meter, turn = Drehung.
static func draw(c: Control, main: Node, f: String, mid: Vector2, zoom: float, turn: float, big: bool) -> void:
	var half := c.size * 0.5
	var at := func(h: Vector2) -> Vector2:
		return half + (Vector2(h.x - mid.x, mid.y - h.y) * zoom).rotated(turn)
	var poly := func(points: Array, color: Color) -> void:
		var p := PackedVector2Array()
		for q: Vector2 in points:
			p.append(at.call(q))
		c.draw_colored_polygon(p, color)
	var rect := func(r: Rect2, color: Color) -> void:
		poly.call([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)], color)
	if f == "" or f == "E":
		rect.call(Rect2(-6, -5.6, 15.35, 41), Color(0.16, 0.24, 0.17, 0.92))
		rect.call(Rect2(-4.2, -5.6, 3.9, 16.0), Color(0.30, 0.28, 0.32, 0.95))
		rect.call(Rect2(4.4, 12.0, 4.8, 4.8), Color(0.34, 0.30, 0.32, 0.95))
		rect.call(Rect2(3.8, 26.4, 3.8, 7.0), Color(0.36, 0.25, 0.20, 1.0))
	if f == "":
		rect.call(Rect2(-0.2, 0, 9.45, 12.0), Color(0.42, 0.24, 0.22))
		rect.call(Rect2(4.75, -1.7, 4.5, 1.7), Color(0.46, 0.28, 0.25))
	else:
		if f == "O":
			rect.call(Rect2(-0.1, 0.2, 9.2, 7.6), FLOOR)
			rect.call(Rect2(0.3, 7.6, 4.1, 4.4), FLOOR)
		elif f == "D":
			rect.call(Rect2(0, 1.8, 9.1, 4.85), FLOOR)
		else:
			rect.call(Rect2(0, 0.1, 9.15, 11.8), FLOOR)
			if f == "E":
				rect.call(Rect2(4.8, -1.6, 4.4, 1.7), FLOOR)
		for w: Array in walls(f):
			c.draw_line(at.call(w[0]), at.call(w[1]), WALL, maxf(2.0, w[2] * zoom * 0.8))
	if big and f != "":
		for r: Array in Haus.load_info().rooms[f].raeume:
			text(c, at.call(Vector2(r[1], r[2])), r[0], 14, Color(0.85, 0.83, 0.95, 0.85))
	elif big:
		for r: Array in [["Haus", 4.5, 6.0], ["Carport", -2.3, 7.5], ["Terrasse", 6.8, 14.4], ["Garten", 0.0, 21.0], ["Gartenhütte", 5.7, 30.0], ["Einfahrt", -2.3, -3.0]]:
			text(c, at.call(Vector2(r[1], r[2])), r[0], 14, Color(0.95, 0.93, 0.9, 0.85))
	var k := 1.5 if big else 1.0
	var here := func(p: Vector3) -> bool: return Haus.floor_at(p) == f
	var flat := func(p: Vector3) -> Vector2:
		var h := Haus.to_house(p)
		return at.call(Vector2(h.x, h.y))
	var goals: Array = Kapitel.LIST[Game.chapter].camps if Game.chapter < Kapitel.LIST.size() and Game.talked else []
	for id: String in main.camps:
		var camp: Dictionary = main.camps[id]
		if here.call(camp.at) and not Game.cleared.has(id):
			var q: Vector2 = flat.call(camp.at)
			c.draw_line(q + Vector2(-4, -4) * k, q + Vector2(4, 4) * k, FOE, 2.5 * k)
			c.draw_line(q + Vector2(4, -4) * k, q + Vector2(-4, 4) * k, FOE, 2.5 * k)
			if id in goals:
				c.draw_arc(q, 9.0 * k, 0, TAU, 20, GOAL, 1.8 * k)
	for fire in main.fires:
		if here.call(fire.global_position) and (fire.lit or big):
			var q: Vector2 = flat.call(fire.global_position)
			var col := FIRE if fire.lit else Color(0.55, 0.5, 0.55)
			c.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -7) * k, q + Vector2(4.5, 1) * k, q + Vector2(2.5, 5) * k, q + Vector2(-2.5, 5) * k, q + Vector2(-4.5, 1) * k]), col)
			if big:
				text(c, q + Vector2(0, 26), fire.title if fire.lit else "?", 13, col)
	for n in main.people:
		if here.call(n.global_position):
			c.draw_circle(flat.call(n.global_position), 3.0 * k, FOLK)
	if main.stone and here.call(main.stone.global_position):
		var q: Vector2 = flat.call(main.stone.global_position)
		c.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -8) * k, q + Vector2(5, 0) * k, q + Vector2(0, 8) * k, q + Vector2(-5, 0) * k]), main.stone.color)
	if not big:
		for e: Enemy in main.get_tree().get_nodes_in_group("enemies"):
			c.draw_circle(flat.call(e.global_position), 3.2, FOE)
	if here.call(main.player.global_position):
		var q: Vector2 = flat.call(main.player.global_position)
		var a: float = turn - main.player.rotation.y
		c.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -9).rotated(a) * k, q + Vector2(6, 7).rotated(a) * k, q + Vector2(0, 3).rotated(a) * k, q + Vector2(-6, 7).rotated(a) * k]), Color.WHITE)


static func text(c: Control, at: Vector2, what: String, size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	c.draw_string_outline(font, at - Vector2(w * 0.5, 0), what, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0.03, 0.02, 0.07, 0.9))
	c.draw_string(font, at - Vector2(w * 0.5, 0), what, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
