extends RefCounted
## Der Hausplan: Grundriss jedes Geschosses und der Garten, mit den Gegnern,
## die noch stehen, und dem nächsten Ziel. Knöpfe beginnen mit "pl_".

const FLOORS := [["D", "Dachboden"], ["O", "Obergeschoss"], ["E", "Erdgeschoss"], ["K", "Keller"], ["", "Grundstück"]]

var _menu: CanvasLayer
var _floor := "E"


func _init(menu: CanvasLayer) -> void:
	_menu = menu


func opened() -> void:
	_floor = Haus.floor_at(_menu.main.player.global_position)


func key_choice(event: InputEvent) -> String:
	if event.is_action_pressed("pause") or event.is_action_pressed("map"):
		return "pl_back"
	for step: Array in [["move_forward", -1], ["move_back", 1], ["move_left", -1], ["move_right", 1]]:
		if event.is_action_pressed(step[0]):
			return "pl_at_%d" % posmod(_index() + step[1], FLOORS.size())
	return ""


func press(id: String) -> void:
	if id == "pl_back":
		_menu.resume_pressed.emit()
	else:
		_floor = FLOORS[int(id.trim_prefix("pl_at_"))][0]


func _index() -> int:
	for i in FLOORS.size():
		if FLOORS[i][0] == _floor:
			return i
	return 2


func draw(canvas: Control, vp: Vector2) -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.03, 0.03, 0.07, 0.94))
	var out := _floor == ""
	# Die lange Seite (Straße bis Garten) liegt quer, so passt alles groß hin.
	var mid := Vector2(1.7, 14.9) if out else Vector2(4.5, 5.2)
	var room := Vector2(vp.x - 250.0, vp.y - 90.0)
	var zoom := minf(room.x / (41.5 if out else 14.0), room.y / (15.8 if out else 10.0))
	canvas.draw_set_transform(Vector2(115.0, 18.0))
	Karte.draw(canvas, _menu.main, _floor, mid, zoom, PI * 0.5, true)
	canvas.draw_set_transform(Vector2.ZERO)
	_menu._text(Vector2(vp.x * 0.5 + 110.0, 40), FLOORS[_index()][1].to_upper(), 30, Color(1, 0.85, 0.4), 8)
	var h := minf(62.0, (vp.y - 90.0) / 6.0)
	for i in FLOORS.size():
		_menu._button("pl_at_%d" % i, Rect2(16.0, 60.0 + (h + 8.0) * i, 190.0, h), FLOORS[i][1], Color(1.0, 0.85, 0.35) if FLOORS[i][0] == _floor else Color(0.6, 0.7, 0.9))
	_menu._button("pl_back", Rect2(16.0, vp.y - h - 14.0, 190.0, h), "Weiter", Color(0.4, 1.0, 0.6))
	_menu._text(Vector2(vp.x * 0.5 + 110.0, vp.y - 14.0), "✕ Gegner   ○ nächstes Ziel   ! Boss   ◆ Leerenkristall", 15, Color(0.9, 0.9, 1.0), 3)
