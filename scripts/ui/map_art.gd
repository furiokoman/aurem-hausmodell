extends RefCounted
## Das gemalte Bild hinter der Weltkarte: das Haus im Schnitt, von der Straße
## (links) bis zum Garten (rechts). Jede Region von Aurem ist ein Teil davon.
## All positions are in a box of SIZE.

const CLOUD := preload("res://assets/map/cloud.webp")
const SIZE := Vector2(1000, 640)
## Where the marker of each region stands (index = region, as in
## StageData.THEMES): Erdgeschoss, Keller, Einfahrt, Garten, Obergeschoss.
const SPOTS := [Vector2(500, 345), Vector2(500, 500), Vector2(150, 345), Vector2(845, 345), Vector2(500, 185)]
## Light of each act: noon, dusk, gold, the void, night.
const LIGHT := [Color.WHITE, Color(0.86, 0.8, 0.9), Color(1.0, 0.92, 0.78), Color(0.8, 0.62, 0.95), Color(0.46, 0.56, 0.84)]
const GROUND := 420.0

var _brush: MeshBrush
var _puffs := []            # clouds over the unknown: [place, width, phase, light]
var _key := ""


## `known`: how many regions of this act are uncovered (1..5), `act`: 1..5. `t`: seconds,
## for everything that moves; 0 = the map keeps still.
func draw(canvas: Control, r: Rect2, act: int, known: int, t := 0.0) -> void:
	var key := "%s %d %d" % [r, act, known]
	var light: Color = LIGHT[act - 1]
	if key != _key:
		_key = key
		_brush = MeshBrush.new()
		_brush.draw_set_transform(r.position, 0.0, r.size / SIZE)
		_paint(_brush, act, known)
		_brush.tone(func(c: Color) -> Color: return Color(c.r * light.r, c.g * light.g, c.b * light.b, c.a))
		_puffs.clear()
		var rng := RandomNumberGenerator.new()
		rng.seed = 11 + act
		for i in range(known, SPOTS.size()):
			for n in 5:
				_puffs.append([SPOTS[i] + Vector2(rng.randf_range(-85, 85), rng.randf_range(-45, 60)), rng.randf_range(150, 230), rng.randf() * TAU, rng.randf_range(0.82, 1.0)])
	_brush.commit(canvas)
	# Rauch aus dem Kamin
	for i in 5:
		var k := fposmod(t * 0.12 + i / 5.0, 1.0)
		_cloud(canvas, r, Vector2(596 + k * 60.0 + sin(k * 5.0) * 8.0, 34 - k * 40.0), 26.0 + 50.0 * k, Color(light * 0.95, 0.4 * (1.0 - k)))
	for puff: Array in _puffs:
		var sway := Vector2(sin(t * 0.22 + puff[2]) * 9.0, cos(t * 0.17 + puff[2] * 1.7) * 4.0)
		_cloud(canvas, r, puff[0] + sway, puff[1], Color(light.lerp(Color.WHITE, 0.25) * puff[3], 0.96))


static func at(r: Rect2, p: Vector2) -> Vector2:
	return r.position + p * r.size / SIZE


func _cloud(canvas: Control, r: Rect2, p: Vector2, width: float, c: Color) -> void:
	var size := Vector2(width, width * CLOUD.get_height() / float(CLOUD.get_width())) * r.size.x / SIZE.x
	canvas.draw_texture_rect(CLOUD, Rect2(at(r, p) - size * 0.5, size), false, c)


func _paint(b: MeshBrush, act: int, known: int) -> void:
	var night := act >= 4
	b.grad(Rect2(0, 0, 1000, GROUND), Color(0.36, 0.56, 0.82), Color(0.86, 0.88, 0.84))
	b.glow(Vector2(830, 90), 120, 120, Color(1.0, 0.95, 0.75, 0.6))
	# Erde und Wiese
	b.grad(Rect2(0, GROUND, 1000, 220), Color(0.42, 0.32, 0.24), Color(0.22, 0.17, 0.15))
	b.draw_rect(Rect2(0, GROUND, 318, 12), Color(0.55, 0.54, 0.55))
	b.draw_rect(Rect2(682, GROUND, 318, 14), Color(0.42, 0.6, 0.3))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 34:
		b.draw_circle(Vector2(rng.randf_range(0, 1000), rng.randf_range(450, 635)), rng.randf_range(2, 6), Color(0.16, 0.12, 0.11, 0.5))
	# Bäume und Hecke im Garten, die Gartenhütte
	for tree: Array in [[735, 74], [925, 96], [972, 60]]:
		var x: float = tree[0]
		var h: float = tree[1]
		b.draw_rect(Rect2(x - 5, GROUND - h, 10, h), Color(0.4, 0.28, 0.2))
		for q: Vector2 in [Vector2(-22, -4), Vector2(20, -8), Vector2(0, -30), Vector2(0, 2)]:
			b.draw_circle(Vector2(x, GROUND - h) + q, 32, Color(0.32, 0.52, 0.26).darkened(rng.randf() * 0.2))
	b.draw_rect(Rect2(800, GROUND - 86, 96, 86), Color(0.56, 0.4, 0.27))
	b.draw_colored_polygon(PackedVector2Array([Vector2(788, GROUND - 82), Vector2(848, GROUND - 124), Vector2(908, GROUND - 82)]), Color(0.36, 0.25, 0.2))
	# Carport an der Einfahrt
	for x: float in [60.0, 250.0]:
		b.draw_rect(Rect2(x, GROUND - 120, 10, 120), Color(0.5, 0.36, 0.25))
	b.draw_rect(Rect2(40, GROUND - 132, 240, 14), Color(0.38, 0.28, 0.22))
	b.draw_rect(Rect2(98, GROUND - 46, 118, 30), Color(0.55, 0.62, 0.7))
	b.draw_colored_polygon(PackedVector2Array([Vector2(118, GROUND - 46), Vector2(134, GROUND - 70), Vector2(182, GROUND - 70), Vector2(200, GROUND - 46)]), Color(0.62, 0.72, 0.8))
	for x: float in [122.0, 192.0]:
		b.draw_circle(Vector2(x, GROUND - 14), 14, Color(0.15, 0.15, 0.18))
	# Das Haus: Dach, zwei Geschosse, Keller
	b.draw_rect(Rect2(582, 34, 28, 60), Color(0.6, 0.35, 0.3))
	b.draw_colored_polygon(PackedVector2Array([Vector2(296, 116), Vector2(500, 14), Vector2(704, 116)]), Color(0.55, 0.27, 0.22))
	b.draw_colored_polygon(PackedVector2Array([Vector2(336, 112), Vector2(500, 30), Vector2(664, 112)]), Color(0.5, 0.38, 0.3))
	b.draw_rect(Rect2(318, 108, 364, 484), Color(0.9, 0.87, 0.8))
	var rooms := [[4, 118.0, Color(0.72, 0.62, 0.66)], [0, 272.0, Color(0.8, 0.66, 0.48)], [1, 428.0, Color(0.46, 0.47, 0.54)]]
	for d: Array in rooms:
		var y: float = d[1]
		var c: Color = d[2]
		b.grad(Rect2(330, y, 340, 144), c.lightened(0.12), c.darkened(0.12))
		b.draw_rect(Rect2(330, y + 134, 340, 10), c.darkened(0.45))
		for x: float in [330.0 + 100.0, 670.0 - 108.0]:   # Innenwände mit Türen
			b.draw_rect(Rect2(x, y, 8, 62), Color(0.93, 0.9, 0.84))
		if d[0] != 1:
			for x: float in [352.0, 604.0]:
				b.draw_rect(Rect2(x, y + 26, 46, 48), Color(1.0, 0.88, 0.55) if night else Color(0.75, 0.88, 0.95))
				b.draw_rect(Rect2(x + 21, y + 26, 4, 48), Color(0.95, 0.93, 0.88))
	# Möbel: Bett, Tisch und Kamin, Regal im Keller
	b.draw_rect(Rect2(346, 226, 70, 24), Color(0.4, 0.5, 0.7))
	b.draw_rect(Rect2(346, 212, 14, 38), Color(0.4, 0.28, 0.2))
	b.draw_rect(Rect2(350, 372, 64, 7), Color(0.4, 0.27, 0.18))
	b.draw_rect(Rect2(356, 379, 6, 27), Color(0.4, 0.27, 0.18))
	b.draw_rect(Rect2(402, 379, 6, 27), Color(0.4, 0.27, 0.18))
	b.draw_rect(Rect2(610, 356, 46, 50), Color(0.35, 0.3, 0.32))
	b.draw_colored_polygon(PackedVector2Array([Vector2(620, 404), Vector2(633, 374), Vector2(646, 404)]), Color(1.0, 0.6, 0.2))
	for y: float in [470.0, 500.0, 530.0]:
		b.draw_rect(Rect2(344, y, 70, 5), Color(0.42, 0.33, 0.26))
		for x in 4:
			b.draw_rect(Rect2(348 + x * 16, y - 14, 11, 14), [Color(0.6, 0.3, 0.3), Color(0.3, 0.5, 0.4), Color(0.7, 0.6, 0.3), Color(0.4, 0.4, 0.6)][x])
	# Der Weg, den die Wacht gekommen ist
	for i in known - 1:
		var from: Vector2 = SPOTS[i]
		var to: Vector2 = SPOTS[i + 1]
		var n := int(from.distance_to(to) / 22.0)
		for k in range(2, n - 1):
			b.draw_circle(from.lerp(to, k / float(n)) + Vector2(0, 26), 4.5, Color(1.0, 0.93, 0.7, 0.95))
