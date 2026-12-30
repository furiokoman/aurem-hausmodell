extends Node3D
## Plays the prologue (data/prologue_data.gd): one scene after the other, step
## by step, auf einer geraden Bahn durch den Garten (Orte.PROLOG); x ist dort
## dasselbe wie auf der Karte des 2D-Spiels (StageData.prologue).
## main.gd adds this node instead of telling the story of a stage; the stage
## director has no waves here and only lends its arena walls.
##
## Nobody can die, nothing is trained and nothing dropped. Finished scenes are
## saved, so an interrupted prologue goes on with the scene it stopped in.

signal finished

const Teacher := preload("res://scripts/enemies/teacher.gd")
const Puppet := preload("res://scripts/enemies/straw_puppet.gd")
const Gate := preload("res://scripts/world/tempeltor.gd")
const BeamFx := preload("res://scripts/fx/beam_fx.gd")
const RingFx := preload("res://scripts/fx/ring_fx.gd")
const Night := preload("res://scripts/ui/prologue_night.gd")

const MEET_DISTANCE := 340.0
const HEAL_PER_SEC := 10.0
const ENERGY_PER_SEC := 30.0
## A skill's hit counts for its goal this long after it was used.
const HIT_WINDOW := 1.4
const STUDENTS := 6
const ROLLERS := 6

var main: Node            # set by main.gd
var teacher: Teacher
var night: CanvasLayer

var _scene := 0
var _step := -1
var _what := ""
var _arg: Variant
var _t := 0.0             # seconds in this step
var _gates := {}          # scene -> gate
var _puppets := {}        # scene -> [puppets]
var _students: Array = []
var _bubble := ""
var _bubble_t := 0.0
var _bubble_len := 1.0
var _hits := 0
var _style := ""
var _used := {}           # skill -> seconds since it was last used
var _cooldowns := {}
var _cut := {}            # puppets hit by the running Leerenschnitt
var _goal_done := false
var _beaten := false
var _canvas: Control
var _o := Vector3.ZERO     # Anfang der Bahn
var _a := Vector3.RIGHT    # ihre Richtung
var _jumped := 0


func _ready() -> void:
	_scene = GameState.prologue_from()
	main.player.undying = true
	var scene: Dictionary = PrologueData.SCENES[_scene]
	var p0: Array = Orte.PROLOG.from
	var p1: Array = Orte.PROLOG.to
	_o = Haus.p(p0[0], p0[1], 0.0)
	_a = (Haus.p(p1[0], p1[1], 0.0) - _o).normalized()
	_course()
	main.director.put_player(at(scene.from), at(float(scene.from) + 300.0))
	for i in PrologueData.SCENES.size():
		if float(PrologueData.SCENES[i].gate) <= 0.0:
			continue
		var g := Gate.new()
		add_child(g)
		g.global_transform = Transform3D(Basis(_a, Vector3.UP, _a.cross(Vector3.UP)), at(PrologueData.SCENES[i].gate))
		_gates[i] = g
		if i < _scene:
			g.open(false, true)
	for p: Array in PrologueData.PUPPETS:
		_add_puppet(p[0], p[1], p[2])
	teacher = Teacher.new()
	teacher.setup("boss", 1.0)
	teacher.position = at(float(scene.from) + 160.0)
	teacher.lane_o = _o
	teacher.lane_a = _a
	teacher.beaten.connect(func() -> void: _beaten = true)
	add_child(teacher)
	_style = GameState.style
	var layer := CanvasLayer.new()
	layer.layer = 6   # above the HUD, below the touch buttons and menus
	add_child(layer)
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_draw_bubble)
	layer.add_child(_canvas)
	main.hud.story(PrologueData.TITLE, PrologueData.INTRO, 6.0)
	_next_step()


## Ein Punkt der Bahn auf dem Boden (oder auf einer Stufe des Übungsplatzes).
func at(x: float, side := 0.0) -> Vector3:
	var p := _o + _a * (x / Flat.PX) + _a.cross(Vector3.UP) * side
	var g := Flat.ground(p + Vector3.UP * 9.0, 40.0)
	p.y = g if is_finite(g) else _o.y
	return p


## x einer Figur auf der Bahn.
func lane(n: Node3D) -> float:
	return (n.global_position - _o).dot(_a) * Flat.PX


## Die Stufen vom Anfang des Prologs: große Holzblöcke auf der Wiese.
func _course() -> void:
	var wood := Kit.toon(Color(0.62, 0.45, 0.28))
	var edge := Kit.toon(Color(0.45, 0.31, 0.2))
	var blocks := [[860.0, 1300.0, 115.0], [1300.0, 1720.0, 325.0], [1720.0, 2040.0, 120.0], [6050.0, 6250.0, 46.0]]
	for b: Array in blocks:
		var low: float = minf(at(b[0]).y, at(b[1]).y)
		var top: float = maxf(at(b[0]).y, at(b[1]).y) + b[2] / Flat.PX
		var size: Vector3 = Vector3((b[1] - b[0]) / Flat.PX - 0.06, top - low + 0.6, 7.0 if b[2] > 60.0 else 3.0)
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = size
		c.shape = s
		body.add_child(c)
		b.append(Transform3D(Basis(_a, Vector3.UP, _a.cross(Vector3.UP)), at((b[0] + b[1]) * 0.5) * Vector3(1, 0, 1) + Vector3.UP * (top - size.y * 0.5)))
		b.append(body)
		Kit.part(body, Kit.box(size), wood)
		Kit.part(body, Kit.box(Vector3(size.x + 0.05, 0.22, size.z + 0.05)), edge, Vector3(0, size.y * 0.5 - 0.1, 0))
	for b: Array in blocks:   # erst messen, dann aufstellen
		add_child(b[4])
		b[4].global_transform = b[3]


func _add_puppet(scene: int, x: float, kind: String) -> Puppet:
	var p := Puppet.new()
	p.kind = kind
	p.position = at(x) + Vector3.UP * 0.05
	p.struck.connect(_on_struck)
	add_child(p)
	p.plane.a = _a
	p.plane.o = Vector3(_o.x, 0, _o.z)
	if scene < _scene:
		p.topple()
	if not _puppets.has(scene):
		_puppets[scene] = []
	_puppets[scene].append(p)
	return p


# ---------------------------------------------------------------------------
# Steps
# ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if delta <= 0.0 or night != null:
		return
	_t += delta
	_bubble_t = maxf(0.0, _bubble_t - delta)
	_canvas.queue_redraw()
	_help_player(delta)
	_watch_skills(delta)
	if _step_done():
		_next_step()


func _next_step() -> void:
	_step += 1
	if _step >= PrologueData.SCENES[_scene].steps.size():
		for p: Puppet in _puppets.get(_scene, []):
			p.topple()
		_scene += 1
		_step = 0
		GameState.prologue_scene_done(_scene)
	var s: Array = PrologueData.SCENES[_scene].steps[_step]
	_what = s[0]
	_arg = s[1] if s.size() > 1 else null
	_t = 0.0
	_start_step()


func _start_step() -> void:
	match _what:
		"walk":
			teacher.walk_to(_arg)
		"say":
			_bubble = Lang.t(_arg)
			# Long enough to read, and shown a bit longer than it holds up.
			_bubble_len = (1.4 + 0.045 * String(_arg).length()) * (1.8 if Settings.long_texts else 1.0)
			_bubble_t = _bubble_len + 1.5
		"demo":
			_demo(_arg)
		"learn":
			GameState.learn_skill(_arg)
		"goal":
			_start_goal(_arg)
		"lock":
			var a: Vector2 = PrologueData.ARENAS[_scene]
			main.director._lock_arena(at(a.x), a.y / Flat.PX)
		"open":
			main.director._unlock_arena()
			_gates[_scene].open()
		"topple":
			for p: Puppet in _puppets.get(_scene, []):
				p.topple()
		"fight":
			var a: Vector2 = PrologueData.ARENAS[_scene]
			teacher.start_fight(at(a.x), a.y / Flat.PX)
			main.hud.boss = teacher
			Music.play_boss(GameState.stage)
		"bow":
			main.hud.boss = null
			main.director._unlock_arena()
			Music.play_stage(GameState.stage)
			teacher.bowing = true
		"night":
			_start_night()


func _step_done() -> bool:
	match _what:
		"meet":
			return absf(lane(main.player) - lane(teacher)) < MEET_DISTANCE and not teacher.walking()
		"say":
			return _t >= _bubble_len
		"demo":
			return _t >= 1.1
		"goal":
			if not _goal_done and _reached(_arg):
				_goal_done = true
				_t = 0.0
				Sfx.play("orb", 1.6)
				main.tutorial.finish_lesson()
			return _goal_done and _t >= 0.9
		"topple":
			return _t >= 0.5
		"bow":
			return _t >= 1.0
		"night":
			return false
	return true


## Vael does it first (drawn only, like a partner's skill in co-op).
func _demo(id: String) -> void:
	teacher.swing()
	teacher.see()
	var from := teacher.gp + Vector2(40, -52)
	match id:
		"sword":
			Sfx.play("swing", 1.0)
			GameFeel.hit_spark(from + Vector2(30, 0), 1.0, Color.WHITE, 1.2)
			return
		"getsuga":
			Sfx.play("wave", 1.0)
			_show_shot(from, MasteryData.GETSUGA_SPEED, 0.8, Color(0.55, 0.75, 1.0))
		"rasengan":
			Sfx.play("wave", 0.8)
			_show_shot(from, 420.0, 0.8, Color(0.5, 0.95, 0.7), true)
		"kamehameha":
			var cols: Array = MasteryData.kame_colors(0)
			var b := BeamFx.new()
			b.length = 900.0
			b.color = cols[0]
			b.core = cols[1]
			b.life = 0.7
			b.flat_mode = "achse"
			b.gp = from
			main.fx.add_child(b)
			Sfx.play("beam", 1.0)
			return   # doesn't shake the puppet that waits for the player
		"clones":
			teacher.show_clones()
			Sfx.play("dash", 1.4)
		"haoshoku":
			var ring := RingFx.new()
			ring.radius = 170.0
			ring.thick = true
			ring.color = Color(0.55, 0.9, 0.95)
			ring.gp = teacher.gp + Vector2(0, -52)
			main.fx.add_child(ring)
			Sfx.play("aura", 0.6)
	for p: Puppet in _puppets.get(_scene, []):
		p.wobble(8.0)


## Vaels Vorführung: nur ein Bild, das fliegt.
func _show_shot(from: Vector2, speed: float, life: float, color: Color, ball := false) -> void:
	var b := ShowShot.new()
	b.color = color
	b.ball = ball
	b.flat_mode = "bild" if ball else "achse"
	b.gp = from
	main.fx.add_child(b)
	var t := b.create_tween()
	t.tween_property(b, "global_position", b.global_position + _a * speed * life / Flat.PX, life)
	t.tween_callback(b.queue_free)


class ShowShot extends Blatt:
	var color := Color.WHITE
	var ball := false
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		if ball:
			draw_circle(Vector2.ZERO, 26.0, Color(color, 0.35))
			draw_circle(Vector2.ZERO, 14.0, Color.WHITE)
			for i in 3:
				draw_arc(Vector2.ZERO, 22.0, _t * 14.0 + i * TAU / 3.0, _t * 14.0 + i * TAU / 3.0 + 1.4, 8, color, 3.0)
			return
		draw_arc(Vector2(-30, 0), 48.0, -1.1, 1.1, 14, Color(color, 0.8), 12.0)
		draw_arc(Vector2(-30, 0), 48.0, -1.0, 1.0, 14, Color.WHITE, 4.0)


# ---------------------------------------------------------------------------
# Goals
# ---------------------------------------------------------------------------

func _start_goal(id: String) -> void:
	_goal_done = false
	_hits = 0
	_cut.clear()
	_style = GameState.style
	match id:
		"energy":
			main.player.energy = minf(main.player.energy, main.player.stats.max_energy * 0.1)
		"students":
			for i in STUDENTS:
				_add_student(1.0 if i % 2 == 0 else -1.0, i / 2)
		"will":
			var a: Vector2 = PrologueData.ARENAS[_scene]
			for i in ROLLERS:
				var side := 1.0 if i % 2 == 0 else -1.0
				var p := _add_puppet(_scene, a.x + side * (a.y - 40.0 - 60.0 * (i / 2)), "wheels")
				p.global_position = at(a.x + side * (a.y - 60.0) * 0.8, (i / 2 - 1) * 3.6) + Vector3.UP * 0.05
				p.see()
				p.turn(main.player.global_position - p.global_position)
				p.rolls = true
	_jumped = 0
	main.tutorial.show_lesson(PrologueData.GOALS[id])


func _reached(id: String) -> bool:
	var p: Player = main.player
	match id:
		"move":
			return lane(p) > 540.0
		"jump":
			return p.is_on_floor() and lane(p) > 860.0
		"double":
			return p.is_on_floor() and lane(p) > 1300.0
		"dash":
			return p.state == p.State.DASH
		"combo":
			main.tutorial.lesson_progress("%d / %d" % [mini(_hits, PrologueData.COMBO_HITS), PrologueData.COMBO_HITS])
			return _hits >= PrologueData.COMBO_HITS
		"style":
			return GameState.style != _style
		"energy":
			return p.energy >= p.stats.max_energy * 0.8
		"cut":
			return _cut.size() >= PrologueData.CUT_PUPPETS
		"push":
			var gate: Node3D = _gates[_scene]
			if lane(_puppets[_scene][0]) + 38.0 < lane(gate) - 26.0:
				return false
			gate.open(true)
			_puppets[_scene][0].topple()
			return true
		"bolt", "beam":
			return _hits > 0
		"clones":
			return p.skills._live_clones() > 0
		"students":
			_students = _students.filter(func(e: Variant) -> bool: return is_instance_valid(e) and e.ai != e.AI.DEAD)
			main.tutorial.lesson_progress("%d / %d" % [STUDENTS - _students.size(), STUDENTS])
			return _students.is_empty()
		"will":
			var held: int = _puppets[_scene].filter(func(q: Puppet) -> bool: return q.stunned > 0.0).size()
			return held >= PrologueData.WILL_PUPPETS and _fresh("haoshoku")
		"spar":
			return _beaten
	return true


func _on_struck(p: Puppet) -> void:
	if _what != "goal" or _goal_done:
		return
	match _arg:
		"combo":
			_hits += 1
		"cut":
			if _fresh("getsuga"):
				_cut[p] = true
		"bolt":
			if _fresh("kamehameha"):
				_hits += 1
		"beam":
			if p.kind == "roof":
				_hits += 1


func _fresh(skill: String) -> bool:
	return float(_used.get(skill, 99.0)) < HIT_WINDOW


## Notices every use of a skill by its cooldown going up.
func _watch_skills(delta: float) -> void:
	for id: String in SkillData.SKILLS:
		var cd := float(main.player.skills.cooldowns.get(id, 0.0))
		_used[id] = float(_used.get(id, 99.0)) + delta
		if cd > float(_cooldowns.get(id, 0.0)):
			_used[id] = 0.0
			_cut.clear()
		_cooldowns[id] = cd


## Practice hurts nobody for long, and there is always enough to try again.
func _help_player(delta: float) -> void:
	main.player.heal(HEAL_PER_SEC * delta)
	if _scene >= 2:
		main.player.add_energy(ENERGY_PER_SEC * delta)


## One of Ren's students. They only have practice weapons, and leave in a
## puff of mist.
func _add_student(side: float, row: int) -> void:
	var a: Vector2 = PrologueData.ARENAS[_scene]
	var e := Enemy.new()
	e.setup("student", 1.0)
	var d: Dictionary = e.data.duplicate()
	d.substitute = false
	d.damage = 4
	d.hp = 34
	e.data = d
	e.position = at(a.x + side * (a.y - 100.0 - 70.0 * row), (row - 1) * 3.0) + Vector3.UP * (5.2 + 2.4 * row)
	e._spawn_t = Enemy.SPAWN_TIME   # they jump down, they don't come out of a rift
	add_child(e)
	_students.append(e)


# ---------------------------------------------------------------------------
# The night after it
# ---------------------------------------------------------------------------

func _start_night() -> void:
	main.hide_for_scene()
	night = Night.new()
	night.finished.connect(func() -> void: finished.emit())
	add_child(night)


# ---------------------------------------------------------------------------
# Speech bubble
# ---------------------------------------------------------------------------

func _draw_bubble() -> void:
	if _bubble_t <= 0.0 or not is_instance_valid(teacher) or main.menu.screen != "" or main.tree.is_open:
		return
	var vp := _canvas.get_viewport_rect().size
	if vp.y > vp.x:
		return
	var font := ThemeDB.fallback_font
	var fs := 19
	var room := minf(430.0, vp.x * 0.42)
	var box := font.get_multiline_string_size(_bubble, HORIZONTAL_ALIGNMENT_LEFT, room, fs)
	var size := Vector2(minf(box.x, room) + 32.0, box.y + 44.0)
	var cam: Camera3D = main.camera.cam
	var up: Vector3 = teacher.global_position + Vector3.UP * (float(teacher.data.size.y) + 26.0) / Flat.PX
	var head := cam.unproject_position(up) if not cam.is_position_behind(up) else Vector2(vp.x * 0.5, 0.0)
	# Stays on the screen, also when he is further ahead, and below the goal card.
	var at2 := Vector2(clampf(head.x - size.x * 0.5, 16.0, vp.x - size.x - 16.0), maxf(head.y - size.y - 12.0, main.hud.info_bottom() + 84.0))
	var a := clampf(_bubble_t * 3.0, 0.0, 1.0)
	var r := Rect2(at2, size)
	_canvas.draw_rect(r, Color(0.05, 0.06, 0.1, 0.88 * a))
	_canvas.draw_rect(Rect2(at2, Vector2(size.x, 3)), Color(0.86, 0.8, 0.66, a))
	var tip := clampf(head.x, r.position.x + 20.0, r.end.x - 20.0)
	if head.y > r.end.y:
		_canvas.draw_colored_polygon(PackedVector2Array([Vector2(tip - 9, r.end.y), Vector2(tip + 9, r.end.y), Vector2(tip, r.end.y + 11)]), Color(0.05, 0.06, 0.1, 0.88 * a))
	_canvas.draw_string(font, at2 + Vector2(16, 22), PrologueData.VAEL.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.95, 0.85, 0.6, a))
	_canvas.draw_multiline_string(font, at2 + Vector2(16, 30 + font.get_ascent(fs)), _bubble, HORIZONTAL_ALIGNMENT_LEFT, room, fs, -1, Color(0.96, 0.96, 1.0, a))
