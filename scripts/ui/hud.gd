class_name Hud
extends CanvasLayer
## Alles auf dem Bildschirm: Leben, Skills, Aufgabe mit Wegweiser, Karten,
## Gespräche und alle Menüs. Entscheidungen trifft main.gd.

const INK := Color(0.05, 0.04, 0.09, 0.82)
const GOLD := Color(0.92, 0.74, 0.38)
const PALE := Color(0.93, 0.92, 1.0)

var main: Node
var player: Player
var paint: Control
var mini: Control
var _title: Label
var _sub: Label
var _place: Label
var _quest: Label
var _prompt: Label
var _keys: Label
var _toasts: VBoxContainer
var _dim: ColorRect
var _menu: Control            # offenes Menü
var _back := Callable()       # was Esc im Menü tut
var _map: Control
var _map_floor := ""
var _veil: ColorRect
var _wait_text: Label
var _talk: PanelContainer
var _talk_name: Label
var _talk_text: Label
var _talk_key: Label
var _lines: Array = []
var _after := Callable()
var _say: Label
var _say_t := 0.0
var _title_t := 0.0
var _place_t := 0.0
var _keys_t := 22.0
var _cool := 0.0
var _hp_shown := 1.0
var _boss_shown := 1.0
var _version: Label
var _update: Button
var _way := {}
var _way_t := 0.0
var _goal := []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	paint = _full(Control.new())
	paint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paint.draw.connect(_draw)
	add_child(paint)
	mini = Control.new()
	mini.clip_contents = true
	mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	mini.offset_left = -212
	mini.offset_right = -24
	mini.offset_top = 24
	mini.offset_bottom = 212
	mini.draw.connect(_draw_mini)
	add_child(mini)
	_quest = _label(17, PALE, Control.PRESET_TOP_RIGHT, 222)
	_quest.offset_left = -424
	_quest.offset_right = -24
	_quest.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_quest.autowrap_mode = TextServer.AUTOWRAP_WORD
	_title = _label(44, GOLD, Control.PRESET_CENTER_TOP, 104)
	_sub = _label(20, PALE, Control.PRESET_CENTER_TOP, 162)
	_place = _label(22, PALE, Control.PRESET_CENTER_TOP, 28)
	_say = _label(21, Color(1.0, 0.88, 0.75), Control.PRESET_CENTER_BOTTOM, -190)
	_prompt = _label(22, GOLD, Control.PRESET_CENTER_BOTTOM, -142)
	_keys = _label(16, Color(0.86, 0.86, 0.96), Control.PRESET_CENTER_BOTTOM, -40)
	_toasts = VBoxContainer.new()
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	_toasts.offset_left = 34
	_toasts.offset_top = -120
	add_child(_toasts)
	_build_talk()
	_dim = _full(ColorRect.new())
	_dim.color = Color(0.02, 0.02, 0.06, 0.72)
	_dim.hide()
	add_child(_dim)
	_map = _full(Control.new())
	_map.hide()
	_map.draw.connect(_draw_map)
	add_child(_map)
	_veil = _full(ColorRect.new())
	_veil.color = Color(0.03, 0.03, 0.07)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.modulate.a = 0.0
	add_child(_veil)
	_wait_text = _style(Label.new(), 24, GOLD)
	_wait_text.text = "Das Haus wird aufgebaut …"
	_full(_wait_text)
	_wait_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_veil.add_child(_wait_text)
	GameInput.device_changed.connect(_texts)
	_texts()


# --- Bausteine --------------------------------------------------------------

func _full(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


func _style(l: Label, size: int, color: Color) -> Label:
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.07))
	l.add_theme_constant_override("outline_size", maxi(6, size / 5))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _label(size: int, color: Color, where: Control.LayoutPreset, top: float) -> Label:
	var l := _style(Label.new(), size, color)
	add_child(l)
	l.set_anchors_and_offsets_preset(where)
	l.offset_top = top
	l.offset_bottom = top + size
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	return l


func _box(color: Color, border: Color, pad := 14.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(9)
	s.set_content_margin_all(pad)
	return s


func _button(what: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = what
	b.add_theme_font_size_override("font_size", 21)
	b.add_theme_stylebox_override("normal", _box(Color(0.13, 0.11, 0.21, 0.95), Color(0.33, 0.29, 0.45), 9))
	b.add_theme_stylebox_override("hover", _box(Color(0.22, 0.18, 0.32, 1.0), GOLD, 9))
	b.add_theme_stylebox_override("pressed", _box(Color(0.32, 0.25, 0.2, 1.0), GOLD, 9))
	b.add_theme_stylebox_override("focus", _box(Color(1, 1, 1, 0.05), GOLD, 9))
	b.custom_minimum_size = Vector2(400, 46)
	b.pressed.connect(func() -> void:
		Sfx.play("talk", 1.0)
		action.call())
	return b


# --- Menüs ------------------------------------------------------------------

## rows: [Text, Callable] = Knopf, ["=", Text, Schlüssel] = Schalter,
## ["~", Text, Schlüssel, größter Wert] = Regler, ["-", Text] = Absatz
func menu(head: String, text: String, rows: Array, back := Callable(), left := false) -> void:
	_drop_menu()
	_back = back
	_dim.visible = not left
	get_tree().paused = true
	main.capture(false)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(Color(0.07, 0.06, 0.13, 0.94), Color(0.42, 0.35, 0.28), 26))
	add_child(panel)
	move_child(panel, _veil.get_index())
	_menu = panel
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var h := _style(Label.new(), 34, GOLD)
	h.text = head
	v.add_child(h)
	if text != "":
		v.add_child(_paragraph(text))
	var first: Control = null
	for r: Array in rows:
		var c: Control
		match r[0]:
			"-": c = _paragraph(r[1])
			"=": c = _switch(r[1], r[2])
			"~": c = _slider(r[1], r[2], r[3])
			_: c = _button(r[0], r[1] if r[1].is_valid() else close)
		v.add_child(c)
		if first == null and c.focus_mode == Control.FOCUS_ALL:
			first = c
	panel.reset_size()
	if left:
		panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE)
		panel.offset_left += 70
		panel.offset_right += 70
	else:
		panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
		panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	if first:
		first.grab_focus()


func _paragraph(text: String) -> Label:
	var l := _style(Label.new(), 18, PALE)
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size.x = 480
	return l


func _switch(text: String, key: String) -> Button:
	var b: Button
	b = _button("", func() -> void: pass)
	b.pressed.connect(func() -> void:
		Game.options[key] = not Game.options[key]
		b.text = "%s: %s" % [text, "an" if Game.options[key] else "aus"]
		main.apply_options())
	b.text = "%s: %s" % [text, "an" if Game.options[key] else "aus"]
	return b


func _slider(text: String, key: String, top: float) -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := _style(Label.new(), 18, PALE)
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.custom_minimum_size.x = 210
	row.add_child(l)
	var s := HSlider.new()
	s.max_value = top
	s.step = top / 20.0
	s.value = Game.options[key]
	s.custom_minimum_size = Vector2(250, 30)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(func(x: float) -> void:
		Game.options[key] = x
		main.apply_options())
	row.add_child(s)
	return row


func _drop_menu() -> void:
	if _menu:
		_menu.queue_free()
	_menu = null
	_version = null
	_update = null
	_back = Callable()


## Zurück ins Spiel
func close() -> void:
	_drop_menu()
	_map.hide()
	_dim.hide()
	_cool = 0.15
	get_tree().paused = false
	main.capture(true)


func busy() -> bool:
	return _menu != null or _map.visible or _talk.visible or _cool > 0.0


func _version_line() -> void:
	_version = _style(Label.new(), 15, Color(0.7, 0.7, 0.82))
	_update = _button("Update: jetzt neu starten", func() -> void:
		Game.save()
		Updater.apply())
	var v := _menu.get_child(0)
	v.add_child(_update)
	v.add_child(_version)


func show_title() -> void:
	paint.hide()
	mini.hide()
	_quest.hide()
	_prompt.hide()
	_keys.hide()
	_place.hide()
	var rows := []
	if not Game.fresh:
		rows.append(["Weiter", main.start.bind(false)])
		rows.append(["Neues Spiel", func() -> void:
			menu("Neues Spiel", "Der alte Spielstand geht dabei verloren.", [["Zurück", show_title], ["Von vorne beginnen", main.start.bind(true)]], show_title, true)])
	else:
		rows.append(["Neues Spiel", main.start.bind(true)])
	rows.append(["Optionen", options.bind(show_title)])
	rows.append(["Steuerung", help.bind(show_title)])
	rows.append(["Beenden", main.quit])
	var text := "im Hausmodell"
	if not Game.fresh:
		text += "\n\nStufe %d   ·   %d von 5 Siegelsteinen   ·   %d:%02d Stunden" % [Game.level, Game.bosses, int(Game.playtime / 3600), int(Game.playtime / 60) % 60]
	menu("AUREM", text, rows, Callable(), true)
	_version_line()


func hide_title() -> void:
	close()
	for c: CanvasItem in [paint, mini, _quest, _prompt, _keys, _place]:
		c.show()


func pause(_on: bool) -> void:
	menu("Pause", "", [["Weiter", close], ["Karte", map.bind(true)], ["Optionen", options.bind(pause.bind(true))], ["Steuerung", help.bind(pause.bind(true))], ["Speichern und beenden", main.quit]], close)
	_version_line()


func options(back: Callable) -> void:
	menu("Optionen", "", [["~", "Maus-Tempo", "mouse", 3.0], ["~", "Musik", "music", 1.0], ["~", "Geräusche", "sfx", 1.0],
		["=", "Vollbild (F11)", "full"], ["=", "Schatten", "shadows"], ["=", "Hohes Gras", "grass"], ["Zurück", back]], back)


const KEYS := [["WASD", "Laufen"], ["Maus", "Kamera"], ["Leertaste", "Springen, in der Luft noch einmal, halten zum Gleiten"], ["Leertaste an der Wand", "Klettern, fast überall"],
	["Shift", "Dash, halten zum Rennen"], ["Linksklick / J", "Schwertkombo"], ["Rechtsklick / E", "Blocken, im letzten Moment: Parade"], ["Q / Mittelklick", "Gegner anvisieren"],
	["1 bis 5", "Skills"], ["C", "Heiltrank"], ["F", "Reden, öffnen, ausruhen"], ["M / Tab", "Karte"], ["F11", "Vollbild"]]
const PAD := [["Linker Stick", "Laufen"], ["Rechter Stick", "Kamera"], ["A", "Springen, in der Luft noch einmal, halten zum Gleiten"], ["A an der Wand", "Klettern, fast überall"],
	["B", "Dash, halten zum Rennen"], ["X", "Schwertkombo"], ["LT", "Blocken, im letzten Moment: Parade"], ["R3", "Gegner anvisieren"],
	["RB, LB, RT, Kreuz", "Skills"], ["Kreuz unten", "Heiltrank"], ["Y", "Reden, öffnen, ausruhen"], ["View", "Karte"]]


func help(back: Callable) -> void:
	menu("Steuerung", "", [["Zurück", back]], back)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 30)
	for row: Array in (PAD if GameInput.pad else KEYS):
		for i in 2:
			var l := _style(Label.new(), 18, GOLD if i == 0 else PALE)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if i == 0 else HORIZONTAL_ALIGNMENT_LEFT
			l.text = row[i]
			g.add_child(l)
	var v := _menu.get_child(0)
	v.add_child(g)
	v.move_child(g, 1)


## Frage mit Antworten: [[Text, Callable], ...]
func ask(who: String, text: String, answers: Array) -> void:
	var rows := []
	for a: Array in answers:
		var act: Callable = a[1]
		rows.append([a[0], func() -> void:
			close()
			if act.is_valid():
				act.call()])
	menu(who, text, rows, close)


func fire_menu(f: Dinge.Fire) -> void:
	menu(f.title, "Ausgeruht. Leben und Tränke sind voll, der Weg ist gespeichert.", [
		["Weiter", close],
		["Mit Mira fliegen", travel_menu.bind(f)],
		["Bis zum Morgen schlafen", func() -> void:
			close()
			main.sleep_until(8.5)],
		["Bis zum Abend schlafen", func() -> void:
			close()
			main.sleep_until(18.6)]], close)


func travel_menu(from: Dinge.Fire) -> void:
	var rows := []
	for f: Dinge.Fire in main.fires:
		if f != from and (f.lit or (f.id == "dachboden" and Game.chapter >= 4)):
			rows.append([f.title, func() -> void:
				close()
				main.travel(f.id)])
	var text := "Mira trägt die Wacht zu jedem Feuer, das schon brennt."
	if rows.is_empty():
		text += " Noch brennt nur dieses hier."
	rows.append(["Zurück", fire_menu.bind(from)])
	menu("Wohin?", text, rows, fire_menu.bind(from))


# --- Gespräche --------------------------------------------------------------

func _build_talk() -> void:
	_talk = PanelContainer.new()
	_talk.add_theme_stylebox_override("panel", _box(Color(0.07, 0.06, 0.13, 0.93), Color(0.55, 0.45, 0.3), 22))
	add_child(_talk)
	var v := VBoxContainer.new()
	_talk.add_child(v)
	_talk_name = _style(Label.new(), 24, GOLD)
	_talk_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(_talk_name)
	_talk_text = _style(Label.new(), 21, PALE)
	_talk_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_talk_text.autowrap_mode = TextServer.AUTOWRAP_WORD
	_talk_text.custom_minimum_size = Vector2(800, 88)
	v.add_child(_talk_text)
	_talk_key = _style(Label.new(), 16, Color(0.75, 0.73, 0.85))
	_talk_key.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(_talk_key)
	_talk.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 60)
	_talk.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_talk.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_talk.hide()


## Zeilen nacheinander, danach after.
func talk(who: String, lines: Array, after := Callable()) -> void:
	_lines = lines.duplicate()
	_after = after
	_talk_name.text = who
	_talk_name.visible = who != ""
	_talk.show()
	_next_line()


func _next_line() -> void:
	if _lines.is_empty():
		_talk.hide()
		_cool = 0.15
		var after := _after
		_after = Callable()
		if after.is_valid():
			after.call()
		return
	_talk_text.text = _lines.pop_front()
	_talk_text.visible_ratio = 0.0
	_talk_key.text = "%s   weiter" % GameInput.key("interact")
	Sfx.play("talk")


func _input(event: InputEvent) -> void:
	if _veil.modulate.a > 0.9:
		return
	if _menu:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
			get_viewport().set_input_as_handled()
			if _back.is_valid():
				_back.call()
	elif _map.visible:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("map") or event.is_action_pressed("pause"):
			get_viewport().set_input_as_handled()
			close()
		elif event.is_action_pressed("move_forward") or event.is_action_pressed("ui_up") or event.is_action_pressed("skill_1") or _click(event):
			_turn_floor(1)
		elif event.is_action_pressed("move_back") or event.is_action_pressed("ui_down") or event.is_action_pressed("skill_2"):
			_turn_floor(-1)
	elif _talk.visible:
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") or event.is_action_pressed("attack"):
			get_viewport().set_input_as_handled()
			if _talk_text.visible_ratio < 1.0:
				_talk_text.visible_ratio = 1.0
			else:
				_next_line()


func _click(event: InputEvent) -> bool:
	return event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT


# --- Karte ------------------------------------------------------------------

const PAGES := ["K", "E", "O", "D", ""]


func map(_on: bool) -> void:
	_drop_menu()
	_dim.show()
	_map.show()
	_map_floor = Haus.floor_at(player.global_position)
	get_tree().paused = true
	main.capture(false)
	_map.queue_redraw()


func _turn_floor(d: int) -> void:
	_map_floor = PAGES[posmod(PAGES.find(_map_floor) + d, PAGES.size())]
	Sfx.play("talk")
	_map.queue_redraw()


func _draw_map() -> void:
	var c := _map.size * 0.5
	var out := _map_floor == ""
	Karte.draw(_map, main, _map_floor, Vector2(1.7, 15.0) if out else Vector2(4.6, 5.2), minf(_map.size.y / (43.0 if out else 15.5), 60.0), 0.0, true)
	Karte.text(_map, Vector2(c.x, 44), Haus.FLOOR_NAMES.get(_map_floor, "Draußen"), 34, GOLD)
	Karte.text(_map, Vector2(c.x, _map.size.y - 24), "%s   Stockwerk wechseln      %s   schließen" % (["RB / LB", "View"] if GameInput.pad else ["W / S", "M"]), 18, PALE)
	var lines := ["Lager besiegt: %d von %d" % [Game.cleared.size(), Orte.CAMPS.size()], "Truhen: %d von %d" % [Game.chests.size(), Orte.CHESTS.size()], "Federn: %d von %d" % [Game.feathers.size(), Orte.FEATHERS.size()],
		"Siegelsteine: %d von 5" % Game.bosses, "Klinge: %s" % Game.WEAPONS[Game.weapon]]
	for i in lines.size():
		Karte.text(_map, Vector2(150, 120 + i * 30), lines[i], 18, PALE)
	var legend := [["Lager", Karte.FOE], ["Lager der Aufgabe", Karte.GOAL], ["Wachfeuer", Karte.FIRE], ["Dorf", Karte.FOLK], ["Siegelstein", Color(0.8, 0.5, 1.0)]]
	for i in legend.size():
		_map.draw_circle(Vector2(_map.size.x - 235, 114 + i * 30), 6.0, legend[i][1])
		Karte.text(_map, Vector2(_map.size.x - 140, 120 + i * 30), legend[i][0], 18, PALE)


func _draw_mini() -> void:
	if player == null or not main.ready_done:
		return
	var h := Haus.to_house(player.global_position)
	var f := Haus.floor_at(player.global_position)
	mini.draw_rect(Rect2(Vector2.ZERO, mini.size), Color(0.07, 0.06, 0.12, 0.8))
	Karte.draw(mini, main, f, Vector2(h.x, h.y), 24.0 if f != "" else 15.0, main.camera.yaw, false)
	if _way:
		var w := Haus.to_house(_way.at)
		var d := (Vector2(w.x - h.x, h.y - w.y) * (24.0 if f != "" else 15.0)).rotated(main.camera.yaw)
		var edge := mini.size.x * 0.5 - 10.0
		d *= minf(1.0, edge / maxf(1.0, maxf(absf(d.x), absf(d.y))))
		mini.draw_circle(mini.size * 0.5 + d, 6.0, Color(0, 0, 0, 0.7))
		mini.draw_circle(mini.size * 0.5 + d, 4.5, Karte.GOAL)
	mini.draw_rect(Rect2(Vector2.ONE, mini.size - Vector2.ONE * 2), Color(0.42, 0.35, 0.28), false, 2.0)


# --- Meldungen --------------------------------------------------------------

func title(big: String, small := "", time := 2.8) -> void:
	_title.text = big
	_sub.text = small
	_title_t = time


func toast(text: String) -> void:
	var l := _style(Label.new(), 19, Color(1.0, 0.9, 0.62))
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_toasts.add_child(l)
	if _toasts.get_child_count() > 5:
		_toasts.get_child(0).queue_free()
	var t := l.create_tween()
	t.tween_interval(3.0)
	t.tween_property(l, "modulate:a", 0.0, 0.6)
	t.tween_callback(l.queue_free)


func say(who: String, text: String) -> void:
	_say.text = "%s: „%s“" % [who, text]
	_say_t = 5.0


func place(what: String, floor_name: String) -> void:
	_place.text = what if what == floor_name else "%s   ·   %s" % [what, floor_name]
	_place_t = 3.5


func prompt(text: String) -> void:
	_prompt.text = "" if busy() else text


func loading(on: bool) -> void:
	_wait_text.visible = on
	if on:
		_veil.modulate.a = 1.0
	else:
		fade()


func fade() -> void:
	_veil.modulate.a = 1.0
	_veil.create_tween().tween_property(_veil, "modulate:a", 0.0, 0.7)


func _texts() -> void:
	if GameInput.pad:
		_keys.text = "Linker Stick laufen   ·   A springen, klettern, gleiten   ·   B Dash   ·   X Kombo   ·   LT blocken   ·   View Karte"
	else:
		_keys.text = "WASD laufen   ·   Leertaste springen, klettern, gleiten   ·   Shift Dash   ·   Linksklick Kombo   ·   Rechtsklick blocken   ·   M Karte"


func _process(delta: float) -> void:
	if _version:
		_version.text = Updater.text()
		_update.visible = Updater.ready_to_apply()
		if Updater.pc and Updater.pc.state == SelfUpdate.State.MANUAL:
			_update.text = "Update herunterladen"
	if player == null:
		return
	_cool -= delta
	player.talking = busy()
	if _talk.visible:
		_talk_text.visible_ratio = minf(1.0, _talk_text.visible_ratio + delta * 55.0 / maxf(1.0, _talk_text.text.length()))
	if not get_tree().paused:
		_title_t -= delta
		_place_t -= delta
		_say_t -= delta
		_keys_t -= delta
	_title.modulate.a = clampf(_title_t / 0.6, 0.0, 1.0)
	_sub.modulate.a = _title.modulate.a
	_place.modulate.a = 0.0 if main.boss else clampf(_place_t, 0.0, 1.0)
	for c: CanvasItem in [paint, mini, _quest, _prompt]:
		c.modulate.a = 0.0 if _map.visible else 1.0
	_say.modulate.a = clampf(_say_t, 0.0, 1.0)
	_keys.modulate.a = clampf(_keys_t, 0.0, 1.0)
	_hp_shown = move_toward(_hp_shown, player.hp / Game.max_hp(), delta * 0.45)
	_way_t -= delta
	if _way_t <= 0.0 and main.ready_done and paint.visible:
		_way_t = 0.4
		_goal = main.quest()
		_way = main.waypoint(_goal[1]) if _goal[1] != null else {}
		_quest.text = _goal[0]
	if paint.visible:
		paint.queue_redraw()
		mini.queue_redraw()


# --- Zeichnen ---------------------------------------------------------------

func _bar(at: Vector2, size: Vector2, k: float, color: Color, ghost := -1.0) -> void:
	k = clampf(k, 0.0, 1.0)
	var slant := size.y * 0.55
	paint.draw_colored_polygon(_para(at - Vector2(4, 4), size + Vector2(8, 8), slant), INK)
	if ghost > k:
		paint.draw_colored_polygon(_para(at, Vector2(size.x * ghost, size.y), slant), Color(1, 0.9, 0.8, 0.75))
	if k > 0.004:
		paint.draw_colored_polygon(_para(at, Vector2(size.x * k, size.y), slant), color)
		if size.y > 6.0:
			paint.draw_colored_polygon(_para(at + Vector2(slant * 0.65, 0), Vector2(size.x * k, size.y * 0.32), slant * 0.32), color.lightened(0.35))


func _para(at: Vector2, size: Vector2, slant: float) -> PackedVector2Array:
	return PackedVector2Array([at + Vector2(slant, 0), at + Vector2(size.x + slant, 0), at + Vector2(size.x, size.y), at + Vector2(0, size.y)])


func _text(at: Vector2, what: String, size: int, color := Color.WHITE) -> void:
	paint.draw_string_outline(ThemeDB.fallback_font, at, what, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0.03, 0.02, 0.07, 0.85))
	paint.draw_string(ThemeDB.fallback_font, at, what, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _draw() -> void:
	if player == null or not main.ready_done:
		return
	_bar(Vector2(34, 30), Vector2(330, 22), player.hp / Game.max_hp(), Color(0.86, 0.22, 0.25), _hp_shown)
	_text(Vector2(52, 47), "%d / %d" % [ceili(player.hp), roundi(Game.max_hp())], 16)
	_bar(Vector2(29, 63), Vector2(250, 10), player.energy / 100.0, Color(0.42, 0.55, 1.0))
	_bar(Vector2(25, 84), Vector2(190, 6), player.posture / PlayerData.GUARD.posture, Color(0.95, 0.35, 0.3) if player.broken > 0.0 else Color(0.62, 0.85, 1.0))
	_bar(Vector2(25, 101), Vector2(190, 4), Game.xp / Game.xp_need(), GOLD)
	_text(Vector2(28, 128), "Stufe %d" % Game.level, 17, GOLD)
	_text(Vector2(106, 128), "Glut %d     Stahl %d" % [Game.ember, Game.steel], 17, Color(1.0, 0.72, 0.42))
	_skills()
	var cam := paint.get_viewport().get_camera_3d()
	if cam == null:
		return
	_stamina(cam)
	_goal_mark(cam)
	_foes(cam)
	var foe := player.lock_target
	if foe and is_instance_valid(foe) and not cam.is_position_behind(foe.center()):
		var c := cam.unproject_position(foe.center() + Vector3(0, 0.15, 0))
		var r := 13.0 + sin(Time.get_ticks_msec() * 0.006) * 1.5
		for i in 4:
			var d := Vector2.from_angle(i * PI * 0.5 + PI * 0.25)
			var t := d.orthogonal()
			paint.draw_colored_polygon(PackedVector2Array([c + d * r, c + d * (r + 10) + t * 5, c + d * (r + 10) - t * 5]), GOLD)


## Skills und Trank unten rechts
func _skills() -> void:
	var y := paint.size.y - 62.0
	var x := paint.size.x - 58.0
	var ids: Array = Kapitel.SKILL_ORDER.filter(func(id: String) -> bool: return Game.has_skill(id))
	ids.reverse()
	for id: String in ids:
		var d: Dictionary = Kapitel.SKILLS[id]
		var left: float = player.cooldowns.get(id, 0.0) / d.cd
		var ok: bool = player.energy >= d.cost and left <= 0.0
		_slot(Vector2(x, y), d.color if ok else d.color.darkened(0.6), left, GameInput.key(d.key), d.name.left(2), "")
		x -= 66.0
	_slot(Vector2(x - 8, y), Color(0.4, 0.85, 0.5) if Game.potions > 0 else Color(0.25, 0.3, 0.27), 0.0, GameInput.key("potion"), "+", str(Game.potions))


func _slot(c: Vector2, color: Color, left: float, key: String, sign: String, count: String) -> void:
	paint.draw_circle(c, 27.0, INK)
	paint.draw_circle(c, 23.0, color.darkened(0.45))
	paint.draw_arc(c, 24.0, 0, TAU, 32, color, 3.0, true)
	Karte.text(paint, c + Vector2(0, 7 if sign.length() > 1 else 10), sign, 20 if sign.length() > 1 else 28, Color.WHITE)
	if left > 0.0:
		var p := PackedVector2Array([c])
		for i in 25:
			p.append(c + Vector2.from_angle(-PI * 0.5 - TAU * left * i / 24.0) * 23.0)
		paint.draw_colored_polygon(p, Color(0, 0, 0, 0.6))
	Karte.text(paint, c + Vector2(0, 44), key, 15, PALE)
	if count != "":
		Karte.text(paint, c + Vector2(18, -13), count, 17, Color.WHITE)


## Ausdauer als Ring neben der Figur, nur wenn sie gebraucht wird
func _stamina(cam: Camera3D) -> void:
	var k := player.stamina / Game.max_stamina()
	if k >= 0.995 or cam.is_position_behind(player.center()):
		return
	var c := cam.unproject_position(player.center() + cam.global_basis.x * 0.8 + Vector3.UP * 0.5)
	paint.draw_arc(c, 15.0, 0, TAU, 28, INK, 8.0, true)
	paint.draw_arc(c, 15.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(k, 0.0, 1.0), 28, Color(1.0, 0.35, 0.3) if player._tired else Color(0.65, 0.95, 0.45), 5.0, true)


func _goal_mark(cam: Camera3D) -> void:
	if _way.is_empty() or busy():
		return
	var at: Vector3 = _way.at + Vector3.UP * 3.0
	var dist := player.global_position.distance_to(_way.at)
	if dist < 5.0:
		return
	var s := paint.size
	var p := cam.unproject_position(at)
	var back := cam.is_position_behind(at)
	if back:
		p = s - p
		p.y = s.y - 110.0
	p = p.clamp(Vector2(70, 150), s - Vector2(70, 110))
	paint.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -11), p + Vector2(8, 0), p + Vector2(0, 11), p + Vector2(-8, 0)]), INK)
	paint.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -8), p + Vector2(5.5, 0), p + Vector2(0, 8), p + Vector2(-5.5, 0)]), GOLD)
	var text := "%.1f m" % (dist / Haus.SCALE)
	Karte.text(paint, p + Vector2(0, 28), text.replace(".", ",") + ("   " + _way.how if _way.how != "" else ""), 15, PALE)


func _foes(cam: Camera3D) -> void:
	for e: Enemy in get_tree().get_nodes_in_group("enemies"):
		if e is Boss:
			_boss_bar(e)
		var head := e.global_position + Vector3(0, 2.0 * float(e.data.size) + e._lift, 0)
		if cam.is_position_behind(head) or e.global_position.distance_to(player.global_position) > 38.0:
			continue
		var at := cam.unproject_position(head)
		if not e is Boss and (e.hp < e.max_hp or e == player.lock_target or e.awake):
			paint.draw_rect(Rect2(at + Vector2(-29, -4), Vector2(58, 8)), INK)
			paint.draw_rect(Rect2(at + Vector2(-27, -2), Vector2(54.0 * clampf(e.hp / e.max_hp, 0.0, 1.0), 4)), Color(1.0, 0.36, 0.3))
			if e == player.lock_target:
				Karte.text(paint, at + Vector2(0, -10), "Stufe %d" % e.level, 14, PALE)
		if e.ai == Enemy.AI.WINDUP:
			var k: float = e.time / e.data.windup
			Karte.text(paint, at + Vector2(0, -14), "!", int(26 + 12 * k), Color(1.0, 0.85 - 0.5 * k, 0.25))


func _boss_bar(b: Boss) -> void:
	var w := minf(620.0, paint.size.x * 0.5)
	var x := (paint.size.x - w) * 0.5
	_boss_shown = maxf(move_toward(_boss_shown, b.hp / b.max_hp, 0.004), b.hp / b.max_hp)
	_bar(Vector2(x, 78), Vector2(w, 16), b.hp / b.max_hp, b.data.accent, _boss_shown)
	Karte.text(paint, Vector2(paint.size.x * 0.5, 70), "%s   ·   %s" % [b.info.name, b.info.title], 19, PALE)
