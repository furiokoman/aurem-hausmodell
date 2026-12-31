extends RefCounted
## Testmenü: Stufe der Wacht und jeder einzelnen Fähigkeit selbst einstellen,
## dazu Stage, voller Overdrive und Unsterblichkeit. Was freigeschaltet ist,
## folgt daraus nach denselben Regeln wie im Spiel (MasteryData.PERKS,
## WeaveData.EVO_LEVEL). Der Stand von vorher wird aufgehoben und lässt sich
## zurückholen. Knöpfe beginnen mit "te_".

const PINK := Color(1.0, 0.6, 0.85)
const MOST := 150           # so weit geht es mit den Knöpfen, im Spiel ohne Ende
const BASE := ["sword", "fist", "flight", "energy_mastery"]

var _menu: CanvasLayer      # menu_layer.gd
var _stage := 1
var _note := ""


func _init(menu: CanvasLayer) -> void:
	_menu = menu


func opened() -> void:
	_stage = GameState.stage
	_note = ""


static func ids() -> Array:
	return BASE + SkillData.SKILL_BUTTONS.map(func(b: Array) -> String: return b[1]) + WeaveData.EVO_OF.values()


## Der Stand vor dem ersten Verstellen, einer je Spielstand.
static func backup_path() -> String:
	return "user://save_%d_vor_test.cfg" % SaveSlots.current()


static func has_backup() -> bool:
	return FileAccess.file_exists(backup_path())


static func keep_backup() -> void:
	if not has_backup():
		GameState.to_config().save(backup_path())


## Setzt eine Fähigkeit auf eine Stufe. Eine Evolution hängt an ihrer
## Grundfähigkeit: Die wird mitgezogen, wenn sie noch nicht weit genug ist.
static func put(id: String, lvl: int) -> void:
	keep_backup()
	lvl = clampi(lvl, 0, 999)
	if SkillData.MODES.has(id):
		var skill := WeaveData.skill_of_evo(id)
		if GameState.prof_level(skill) < WeaveData.EVO_LEVEL:
			GameState.prof[skill] = MasteryData.prof_xp_total(WeaveData.EVO_LEVEL)
	GameState.prof[id] = MasteryData.prof_xp_total(lvl)
	if not (id in BASE):
		GameState.learn_all()
	_settle()


static func put_all(lvl: int) -> void:
	keep_backup()
	for id: String in ids():
		GameState.prof[id] = MasteryData.prof_xp_total(lvl)
	GameState.learn_all()
	_settle()


static func put_level(lvl: int) -> void:
	keep_backup()
	GameState.level = clampi(lvl, 1, 999)
	GameState.xp = 0
	_settle()


## Was es nicht mehr gibt, liegt auch nicht mehr auf U.
static func _settle() -> void:
	if not SkillData.evo_parts(GameState.evolution).all(GameState.has_evolution):
		GameState.evolution = ""
	GameState._wake_evolution()
	GameState.build_changed.emit()


## Welche Stufe schaltet als Nächstes etwas frei? -1 = alles da.
static func next_unlock(id: String) -> int:
	var lvl := GameState.prof_level(id)
	for p: Dictionary in MasteryData.PERKS.get(id, []):
		if int(p.lvl) > lvl:
			return int(p.lvl)
	return -1


func key_choice(event: InputEvent) -> String:
	if event.is_action_pressed("pause") or event.is_action_pressed("testmenu"):
		return "te_back"
	return ""


func press(id: String) -> void:
	var what := id.trim_prefix("te_")
	var player: Player = _menu.main.player
	match what:
		"back":
			_menu.open(_menu._test_from)
			return
		"full":
			player.hp = player.stats.max_hp
			player.energy = player.stats.max_energy
			player.overdrive = 100.0
			player.skills.cooldowns.clear()
			_note = "Leben, Energie und Overdrive sind voll."
			return
		"undying":
			player.undying = not player.undying
			_note = "Die Wacht kann nicht fallen." if player.undying else "Die Wacht ist wieder sterblich."
			return
		"wreck":
			Bruch.me.free = not Bruch.me.free
			_note = "Abriss: Auch Decken, Böden und Stiegen brechen durch." if Bruch.me.free else "Decken, Böden und Stiegen halten wieder stand."
			return
		"down":
			_menu.house_pressed.emit("down")
			return
		"heal":
			_menu.house_pressed.emit("heal")
			return
		"stage_go":
			keep_backup()
			GameState.prologue = PrologueData.SCENES.size()
			GameState.learn_all()
			GameState.best_stage = maxi(GameState.best_stage, _stage)
			_menu.stage_pressed.emit(_stage)
			return
		"undo":
			var cfg := ConfigFile.new()
			if cfg.load(backup_path()) == OK:
				GameState._apply(cfg)
				GameState.build_changed.emit()
				GameState.save_progress()
				DirAccess.remove_absolute(backup_path())
				_menu.test_undone.emit()
			return
	var parts := what.split(":")
	var by := int(parts[2]) if parts.size() > 2 else 0
	match parts[0]:
		"all":
			put_all(int(parts[1]))
			_note = "Alle Fähigkeiten stehen auf %d." % int(parts[1])
		"add":
			if parts[1] == "level":
				put_level(GameState.level + by)
			elif parts[1] == "stage":
				_stage = clampi(_stage + by, 1, 999)
				return
			else:
				put(parts[1], clampi(GameState.prof_level(parts[1]) + by, 0, maxi(MOST, GameState.prof_level(parts[1]))))
		"set":
			put(parts[1], by)
	_menu.test_changed.emit()


func draw(canvas: Control, vp: Vector2) -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.03, 0.02, 0.06, 0.95))
	var tight := vp.y < 620.0
	var head := 40.0 if tight else 62.0
	_menu._text(Vector2(vp.x * 0.5, head * 0.66), "TESTMENÜ", 26 if tight else 36, PINK, 8)
	_menu._text(Vector2(vp.x * 0.5, head + 4.0), _note if _note != "" else "Balken antippen oder mit − und + einstellen. Es schaltet sich dasselbe frei wie im Spiel.", 13 if tight else 15, Color(0.88, 0.88, 1.0), 3)
	var list := ids()
	var rows := 7
	var top := head + 14.0
	var foot := 122.0 if tight else 172.0
	var h := (vp.y - top - foot) / rows
	var w := minf((vp.x - 36.0) * 0.5, 620.0)
	var x0 := vp.x * 0.5 - w - 6.0
	for i in list.size():
		_row(canvas, Rect2(x0 + (w + 12.0) * (i / rows), top + h * (i % rows), w, h - 5.0), list[i], tight)
	# Unten: Stufe der Wacht, alle auf einmal, Stage, Hilfen
	var bh := 34.0 if tight else 44.0
	var y1 := vp.y - foot + 6.0
	var y2 := y1 + bh + 6.0
	var full := w * 2.0 + 12.0
	var u := full / 12.0
	_stepper(canvas, Rect2(x0, y1, u * 4.0 - 6.0, bh), "level", "Wacht: Level %d" % GameState.level, Color(0.6, 1.0, 0.75), 10)
	var n := 0
	for lvl: int in [0, 25, 50, 100]:
		_menu._button("te_all:%d" % lvl, Rect2(x0 + u * (4.0 + n), y1, u - 6.0, bh), "Alle %d" % lvl, PINK)
		n += 1
	_menu._button("te_full", Rect2(x0 + u * 8.0, y1, u * 2.0 - 6.0, bh), "Alles auffüllen", Color(1.0, 0.8, 0.3))
	var undying: bool = _menu.main.player.undying
	_menu._button("te_undying", Rect2(x0 + u * 10.0, y1, u * 2.0, bh), "Unsterblich: an" if undying else "Unsterblich: aus", Color(0.5, 1.0, 0.6) if undying else Color(0.7, 0.7, 0.8))
	_stepper(canvas, Rect2(x0, y2, u * 4.0 - 6.0, bh), "stage", "Stage %d" % _stage, Color(1.0, 0.85, 0.35), 5)
	_menu._button("te_stage_go", Rect2(x0 + u * 4.0, y2, u * 2.0 - 6.0, bh), "Stage starten", Color(1.0, 0.85, 0.35))
	if has_backup():
		_menu._button("te_undo", Rect2(x0 + u * 6.0, y2, u * 3.0 - 6.0, bh), "Stand vor dem Testen zurück", Color(1.0, 0.5, 0.4))
	_menu._button("te_back", Rect2(x0 + u * 9.0, y2, u * 3.0, bh), "Fertig" + ("" if GameInput.touch_ui() or Gamepad.active else "  (Esc)"), Color(0.4, 1.0, 0.6))
	var y3 := y2 + bh + 6.0
	var orange := Color(1.0, 0.65, 0.35)
	var free: bool = Bruch.me != null and Bruch.me.free
	_menu._button("te_wreck", Rect2(x0, y3, u * 4.0 - 6.0, bh), "Abriss: auch Böden brechen" if free else "Abriss: Böden halten", orange if free else Color(0.7, 0.7, 0.8))
	_menu._button("te_down", Rect2(x0 + u * 4.0, y3, u * 4.0 - 6.0, bh), "Ganzes Haus einreißen", Color(1.0, 0.45, 0.35))
	_menu._button("te_heal", Rect2(x0 + u * 8.0, y3, u * 4.0, bh), "Haus wieder aufbauen", Color(0.5, 1.0, 0.6))


func _stepper(canvas: Control, r: Rect2, id: String, text: String, c: Color, big: int) -> void:
	var b := minf(r.size.y * 1.15, r.size.x * 0.17)
	canvas.draw_rect(r, Color(c, 0.1))
	_menu._button("te_add:%s:-%d" % [id, big], Rect2(r.position, Vector2(b, r.size.y)), "−%d" % big, c)
	_menu._button("te_add:%s:-1" % id, Rect2(r.position + Vector2(b + 3.0, 0), Vector2(b, r.size.y)), "−", c)
	_menu._button("te_add:%s:1" % id, Rect2(Vector2(r.end.x - b * 2.0 - 3.0, r.position.y), Vector2(b, r.size.y)), "+", c)
	_menu._button("te_add:%s:%d" % [id, big], Rect2(Vector2(r.end.x - b, r.position.y), Vector2(b, r.size.y)), "+%d" % big, c)
	_menu._fit_text_centered(Vector2(r.get_center().x, r.get_center().y + 6.0), text, 18, r.size.x - b * 4.0 - 16.0, Color.WHITE)


static func color_of(id: String) -> Color:
	if SkillData.MODES.has(id):
		return SkillData.MODES[id].color
	if SkillData.STYLES.has(id):
		return SkillData.STYLES[id].color
	for b: Array in SkillData.SKILL_BUTTONS:
		if b[1] == id:
			return SkillData.PATHS[b[2]].color
	return MasteryData.EXTRA_DISCIPLINES[id].color


func _row(canvas: Control, r: Rect2, id: String, tight: bool) -> void:
	var c := color_of(id)
	var lvl := GameState.prof_level(id)
	var evo := SkillData.MODES.has(id)
	var asleep := evo and not GameState.has_evolution(id)
	canvas.draw_rect(r, Color(c, 0.1))
	canvas.draw_rect(Rect2(r.position, Vector2(4, r.size.y)), c)
	var b := minf(r.size.y, 46.0)
	var step := b + 3.0
	# −10 −1 [Balken] +1 +10
	var left := r.position.x + 12.0 + r.size.x * 0.33
	_menu._button("te_add:%s:-10" % id, Rect2(left, r.position.y, b, r.size.y), "−10", c)
	_menu._button("te_add:%s:-1" % id, Rect2(left + step, r.position.y, b, r.size.y), "−", c)
	_menu._button("te_add:%s:1" % id, Rect2(r.end.x - step * 2.0 + 3.0, r.position.y, b, r.size.y), "+", c)
	_menu._button("te_add:%s:10" % id, Rect2(r.end.x - b, r.position.y, b, r.size.y), "+10", c)
	var bar := Rect2(left + step * 2.0 + 2.0, r.get_center().y - 2.0, r.end.x - step * 2.0 - left - step * 2.0 - 4.0, 8.0)
	canvas.draw_rect(bar.grow(2), Color(0, 0, 0, 0.6))
	canvas.draw_rect(Rect2(bar.position, Vector2(bar.size.x * minf(1.0, lvl / 100.0), bar.size.y)), Color(c, 0.4 if asleep else 1.0))
	for p: Dictionary in MasteryData.PERKS.get(id, []):   # hier schaltet sich etwas frei
		var x := bar.position.x + bar.size.x * minf(1.0, int(p.lvl) / 100.0)
		canvas.draw_rect(Rect2(x - 1.0, bar.position.y - 4.0, 2.0, 16.0), Color(1, 1, 1, 0.9 if lvl >= int(p.lvl) else 0.35))
	for i in 21:   # der Balken selbst: in Fünferschritten
		_menu._buttons["te_set:%s:%d" % [id, i * 5]] = Rect2(bar.position.x + bar.size.x * (i - 0.5) / 20.0, r.position.y, bar.size.x / 20.0, r.size.y)
	_menu._text(Vector2(bar.get_center().x, bar.position.y - 6.0), str(lvl), 15 if tight else 19, Color.WHITE if not asleep else Color(0.7, 0.7, 0.8), 3)
	var tw := r.size.x * 0.33 - 6.0
	var cy := r.get_center().y
	_menu._fit_text(Vector2(r.position.x + 12.0, cy + (-1.0 if r.size.y > 34.0 else 6.0)), MasteryData.discipline_name(id, lvl), 15 if tight else 18, tw, Color(1, 1, 1, 0.6 if asleep else 1.0))
	if r.size.y > 34.0:
		var next := next_unlock(id)
		var sub := "ab %s %d" % [MasteryData.discipline_name(WeaveData.skill_of_evo(id), 1), WeaveData.EVO_LEVEL] if asleep else "Nächstes ab %d" % next if next >= 0 else "Alles frei"
		_menu._fit_text(Vector2(r.position.x + 12.0, cy + 15.0), sub, 12, tw, Color(0.8, 0.85, 0.95, 0.8))
