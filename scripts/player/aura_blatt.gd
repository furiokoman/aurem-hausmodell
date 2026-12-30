extends Blatt
## Was die Kräfte an der Wacht zeigen: Auren, Sonnenringe, Glut, Wurzeln,
## Flut, Schatten und das Aufladen. Die Zeichnungen sind die des 2D-Spiels
## (dort scripts/player/player.gd), hier stehen sie auf einer Fläche hinter
## und um die Figur. Den Körper zeigt look/hero_look.gd.

const RasenganBall := preload("res://scripts/player/rasengan_ball.gd")

var p             # player.gd


func _process(_delta: float) -> void:
	var need: bool = p.skills != null and (p.is_clone or p.skills.mode != "" or p.skills.powering_up() or p.skills.charge_t >= 0.0 or p.shield > 0.0 or p.flying)
	visible = need or _aura().a > 0.0
	if visible:
		queue_redraw()


func _draw() -> void:
	if p.is_clone:
		var cw := 32.0 * clampf(p.hp / maxf(1.0, float(p.stats.get("max_hp", 100.0))), 0.0, 1.0)
		Ink.rect(self, Rect2(-16, -104, 32, 3), Color(0, 0, 0, 0.5))
		Ink.rect(self, Rect2(-16, -104, cw, 3), Color(0.85, 0.9, 1.0))
		var left := clampf(p.energy / maxf(1.0, float(p.stats.get("max_energy", 100.0))), 0.0, 1.0)
		Ink.rect(self, Rect2(-16, -100, 32, 3), Color(0, 0, 0, 0.5))
		Ink.rect(self, Rect2(-16, -100, 32.0 * left, 3), Color(0.3, 0.6, 1.0))
	var f: float = p._facing
	var path := GameState.dominant_path()
	var mode: String = p.skills.mode
	var modes: Array = p.skills.modes
	var powering: bool = p.skills.powering_up()
	var ssj: int = p.skills.ssj_stage if "super_saiyan" in modes else 0
	if powering and (Settings.reduce_flashes or int(p._anim * 14.0) % 2 == 0):
		ssj = p.skills.powerup_target
	var ssj_lvl := GameState.prof_level("super_saiyan")
	var aura := _aura()
	if ssj > 0 or powering:
		_draw_sun_aura(ssj, ssj_lvl, powering)
	elif aura.a > 0.0:
		var strength := 0.25 if mode != "" else clampf(GameState.path_level(path) * 0.01, 0.0, 0.18)
		for i in 3:
			var r: float = 46.0 + i * 12.0 + sin(p._anim * 9.0 + i * 1.7) * 5.0
			Ink.disc(self, Vector2(0, -44), r, Color(aura, 0.7 * strength / (i + 1)))
		if mode != "":
			for i in 7:
				var h: float = fmod(p._anim * 70.0 + i * 31.0, 110.0)
				var x: float = sin(p._anim * 2.0 + i * 2.3) * (30.0 - h * 0.12)
				var k := 1.0 - h / 110.0
				_diamond(Vector2(x, -h), 2.0 + 3.0 * k, Color(aura.lightened(0.25), 0.7 * k))
	if "dusk" in modes:
		_draw_shadows(p.skills.shadow_count(), f, _stage_of("dusk"))
	if ssj > 0:
		_draw_sun_halo(ssj, f)
		_draw_sun_motes(ssj, ssj_lvl)
	if "sage" in modes:
		_draw_root_circle(_stage_of("sage"))
	if "gear" in modes:
		_draw_tide_swirl(_stage_of("gear"))
	if p.shield > 0.0:
		draw_arc(Vector2(0, -44), 52.0, 0, TAU, 32, Color(0.5, 0.8, 1.0, 0.6), 3.0)
	if "bankai" in modes:
		_draw_embers(_stage_of("bankai"), f)
	if p.flying:
		for i in 3:
			var y: float = 6.0 + i * 14.0 + fmod(p._anim * 120.0, 14.0)
			Ink.disc(self, Vector2(sin(p._anim * 20.0 + i) * 4.0, y), 10.0 - i * 3.0, Color(0.7, 0.95, 1.0, 0.35 - i * 0.1))


func _diamond(at: Vector2, r: float, c: Color) -> void:
	Ink.poly(self, PackedVector2Array([at + Vector2(0, -r * 1.5), at + Vector2(r, 0), at + Vector2(0, r * 1.5), at + Vector2(-r, 0)]), c)


## Stage (1-4) of one of the active evolutions: every stage shows more.
func _stage_of(m: String) -> int:
	return MasteryData.evo_stage(GameState.prof_level(m))


## Schwarzglut: sparks rising, from the third stage on flames on the back, at
## last a crown of embers over the head.
func _draw_embers(stage: int, f: float) -> void:
	for i in 4 * (stage - 1):
		var k: float = fmod(p._anim * 0.9 + i * 0.31, 1.0)
		var at: Vector2 = Vector2(sin(i * 2.4 + p._anim) * 30.0, -6.0 - k * 100.0)
		_diamond(at, 1.5 + 2.5 * (1.0 - k), Color(1.0, 0.55 + 0.3 * k, 0.2, 1.0 - k))
	if stage >= 3:
		for i in 5:
			var out := Vector2(-f * (0.55 + 0.12 * i), -1.05 + 0.32 * i).normalized()
			var from := Vector2(-6.0 * f, -58.0 + i * 5.0)
			var ln: float = (30.0 + 7.0 * (stage - 3)) * (0.8 + 0.25 * absf(sin(p._anim * 9.0 + i * 1.9)))
			Ink.poly(self, PackedVector2Array([from + out.orthogonal() * 7.0, from + out * ln, from - out.orthogonal() * 7.0]), Color(1.0, 0.4, 0.1, 0.75))
			Ink.poly(self, PackedVector2Array([from + out.orthogonal() * 3.5, from + out * ln * 0.6, from - out.orthogonal() * 3.5]), Color(1.0, 0.85, 0.4, 0.85))
	if stage >= 4:
		for i in 7:
			var a := PI + (i + 0.5) * PI / 7.0
			var q := Vector2(0, -88) + Vector2(cos(a) * 21.0, sin(a) * 13.0 - 6.0)
			_diamond(q, 3.4 + (1.8 if i == 3 else 0.0) + 0.5 * sin(p._anim * 6.0 + i), Color(1.0, 0.72, 0.3))


## Wurzelwacht: roots of light on the ground and leaves circling the body.
func _draw_root_circle(stage: int) -> void:
	if stage >= 4:
		_draw_world_tree()
	var roots := 4 + 2 * stage
	for i in roots:
		var x := (i - (roots - 1) * 0.5) * 17.0
		var bend: float = sin(p._anim * 2.0 + i) * 4.0
		draw_polyline(PackedVector2Array([Vector2(x * 0.3, 0), Vector2(x * 0.8, -4 + bend * 0.3), Vector2(x * 1.3, -1)]), Color(0.6, 0.9, 0.35, 0.7), 2.5)
	var leaves := 3 + 2 * stage
	for i in leaves:
		var a: float = p._anim * 1.6 + i * TAU / leaves
		var at := Vector2(cos(a) * (32.0 + 4.0 * stage), -46.0 + sin(a * 1.3) * 30.0)
		var d := Vector2.from_angle(a * 2.0) * 6.0
		Ink.poly(self, PackedVector2Array([at - d, at + d.orthogonal() * 0.45, at + d, at - d.orthogonal() * 0.45]), Color(1.0, 0.75, 0.85, 0.9) if stage >= 2 and i % 3 == 0 else Color(0.55, 0.85, 0.35, 0.9))


## Wurzelwacht, last stage: a tree of light behind the player.
func _draw_world_tree() -> void:
	var c := Color(0.6, 0.95, 0.4, 0.4)
	Ink.line(self, Vector2(0, 0), Vector2(0, -96), c, 12.0)
	for side: float in [-1.0, 1.0]:
		draw_polyline(PackedVector2Array([Vector2(0, -60), Vector2(side * 22, -86), Vector2(side * 40, -122)]), c, 6.0)
		draw_polyline(PackedVector2Array([Vector2(0, -84), Vector2(side * 10, -112), Vector2(side * 16, -140)]), c, 5.0)
	for i in 7:
		var at: Vector2 = Vector2((i - 3) * 17.0, -150.0 + absf(i - 3) * 9.0 + sin(p._anim * 1.5 + i) * 2.0)
		Ink.disc(self, at, 17.0, Color(0.55, 0.9, 0.4, 0.28))


## Zwielicht: the shadows of the clones behind the player. They move along,
## a moment late, and swing when the player swings.
func _draw_shadows(n: int, f: float, stage: int) -> void:
	var ang := _sword_angle()
	if stage >= 3:
		# The night rises behind them: a half moon, at last a full one.
		var moon := Vector2(-10.0 * f, -84.0)
		Ink.disc(self, moon, 40.0, Color(0.6, 0.58, 1.0, 0.18))
		if stage == 3:
			var half := PackedVector2Array()
			for i in 13:
				half.append(moon + Vector2.from_angle(PI * 0.5 + i * PI / 12.0) * Vector2(30.0 * f, 30.0))
			for i in range(1, 12):
				half.append(moon + Vector2.from_angle(PI * 1.5 - i * PI / 12.0) * Vector2(10.0 * f, 30.0))
			Ink.poly(self, half, Color(0.86, 0.86, 1.0, 0.9))
		else:
			Ink.disc(self, moon, 30.0, Color(0.86, 0.86, 1.0, 0.9))
	for i in n:
		var side := -1.0 if i % 2 == 0 else 0.55
		var at: Vector2 = Vector2(side * f * (20.0 + 13.0 * (i / 2)) + sin(p._anim * 2.0 + i * 1.7) * 3.0 - p._vel.x * 0.012 * (i + 1), -2.0 * i)
		var a := 0.6 - 0.05 * i
		var c := Color(0.13, 0.1, 0.28, a)
		Ink.poly(self, PackedVector2Array([at + Vector2(-11, -62), at + Vector2(11, -62), at + Vector2(14, -10), at + Vector2(3, 0), at + Vector2(-14, -8)]), c)
		Ink.disc(self, at + Vector2(0, -74), 10.0, c)
		Ink.disc(self, at + Vector2(4 * f, -75), 1.5 + 0.4 * stage, Color(0.75, 0.73, 1.0, a + 0.2))
		if stage >= 2:   # a rim of moonlight
			draw_polyline(PackedVector2Array([at + Vector2(-14 * f, -8), at + Vector2(-11 * f, -62), at + Vector2(-7 * f, -82)]), Color(0.7, 0.68, 1.0, 0.25 + 0.15 * stage), 2.0)
		var dir := Vector2(cos(ang) * f, sin(ang))
		var hand := at + Vector2(8 * f, -50)
		Ink.line(self, hand, hand + dir * (46.0 if p.is_fist() else 58.0), Color(0.6, 0.58, 1.0, a * (0.9 if p.state == p.State.ATTACK else 0.4)), 2.4 + 0.6 * stage)


## Flutform: two rings of water turning around the legs.
func _draw_tide_swirl(stage: int) -> void:
	for i in 1 + stage:
		draw_set_transform(Vector2(0, -10.0 - i * 16.0), 0.0, Vector2(1.0, 0.28))
		var a: float = p._anim * (5.0 if i % 2 == 0 else -4.0)
		for k in 3:
			draw_arc(Vector2.ZERO, 28.0 + 4.0 * stage - i * 5.0, a + k * TAU / 3.0, a + k * TAU / 3.0 + 1.5, 10, Color(0.45, 0.8, 1.0, 0.75).lerp(Color(0.85, 0.97, 1.0, 0.8), 0.15 * i), 6.0)
	draw_set_transform(Vector2.ZERO)
	if stage >= 3:
		# Waves rearing up on both sides
		for side: float in [-1.0, 1.0]:
			var h: float = (34.0 if stage == 3 else 62.0) + sin(p._anim * 4.0 + side) * 4.0
			var x := side * 38.0
			var crest := PackedVector2Array([Vector2(x + side * 16.0, 0), Vector2(x + side * 15.0, -h * 0.55), Vector2(x + side * 4.0, -h * 0.95), Vector2(x - side * 12.0, -h), Vector2(x - side * 2.0, -h * 0.72), Vector2(x, -h * 0.35), Vector2(x - side * 6.0, 0)])
			Ink.poly(self, crest, Color(0.2, 0.6, 1.0, 0.55))
			draw_polyline(crest.slice(1, 5), Color(0.9, 0.98, 1.0, 0.95), 2.5)


## Sonnenform aura: a quiet disc of light that grows with the stage and
## the mastery; while transforming a sunbeam falls on the player.
func _draw_sun_aura(stage: int, lvl: int, powering: bool) -> void:
	var gold := Color(1.0, 0.82, 0.35) if stage < 4 else Color(0.85, 0.85, 1.0)
	var aura := MasteryData.ssj_aura_scale(lvl) * float(MasteryData.SSJ_STAGES[maxi(stage, 1) - 1].aura)
	if powering:
		aura *= 1.15 + (0.0 if Settings.reduce_flashes else 0.1 * sin(p._anim * 30.0))
		# Sunbeam: wide at the top, narrow at the feet
		var w := 26.0 * aura
		for k: float in [1.0, 0.45]:
			Ink.poly(self, PackedVector2Array([Vector2(-w * 2.0 * k, -420), Vector2(w * 2.0 * k, -420), Vector2(w * k, 4), Vector2(-w * k, 4)]), Color(1.0, 0.93, 0.65, 0.17))
	# Bigger aura = thinner, so the fight stays readable.
	var strength := 0.2 / sqrt(aura)
	for i in 3:
		Ink.disc(self, Vector2(0, -44), (40.0 + i * 13.0 + sin(p._anim * 3.0) * 2.0) * aura, Color(gold, strength / (i + 1)))


## Sonnenform sign: rings of light behind the back, one more per stage.
## The last stage (Finsternis) is a black sun with a white rim.
func _draw_sun_halo(stage: int, f: float) -> void:
	var c := Vector2(-3.0 * f, -66)
	var gold := Color(1.0, 0.86, 0.42)
	if stage >= 4:
		for i in 16:
			var d := Vector2.from_angle(p._anim * 0.4 + i * TAU / 16.0)
			var ln: float = 47.0 + (12.0 if i % 2 == 0 else 5.0) + sin(p._anim * 4.0 + i * 1.7) * 3.0
			Ink.poly(self, PackedVector2Array([c + d * 32.0 + d.orthogonal() * 4.0, c + d * ln, c + d * 32.0 - d.orthogonal() * 4.0]), Color(0.95, 0.95, 1.0, 0.85))
		Ink.disc(self, c, 35.0, Color(1, 1, 1, 0.95))
		Ink.disc(self, c, 32.0, Color(0.03, 0.02, 0.08))
		return
	for i in stage:
		var r := 24.0 + i * 9.0
		draw_arc(c, r, 0, TAU, 40, Color(gold, 0.25), 6.0)
		draw_arc(c, r, 0, TAU, 40, Color(gold.lightened(0.3), 0.95), 2.0)
		# Small rays that turn, every ring the other way
		var n := 8 + i * 4
		for k in n:
			var d := Vector2.from_angle(p._anim * (0.6 if i % 2 == 0 else -0.5) + k * TAU / n)
			Ink.line(self, c + d * (r + 1.0), c + d * (r + 5.0), Color(gold.lightened(0.3), 0.9), 2.0)


## Glints of light around the body: more and bigger with stage and mastery.
func _draw_sun_motes(stage: int, lvl: int) -> void:
	var n := mini(3 + int(MasteryData.ssj_spark_rate(lvl) * (1.0 + 0.8 * (stage - 1)) * 0.4), 11)
	var size := minf(MasteryData.ssj_spark_size(lvl) * (0.7 + 0.1 * (stage - 1)), 1.6)
	var spread := 34.0 * MasteryData.ssj_aura_scale(lvl)
	for i in n:
		var k: float = fmod(p._anim * 0.8 + i * 0.37, 1.0)
		var at := Vector2(sin(i * 2.4) * spread, -10.0 - fmod(i * 41.0, 80.0) - k * 34.0)
		var a := sin(k * PI)
		var r := (2.0 + 2.5 * a) * size
		Ink.line(self, at - Vector2(r * 1.6, 0), at + Vector2(r * 1.6, 0), Color(1.0, 0.95, 0.75, a), 1.5)
		Ink.line(self, at - Vector2(0, r * 2.2), at + Vector2(0, r * 2.2), Color(1.0, 0.95, 0.75, a), 1.5)


## Small sun in front of the hands while charging a beam; grows with the
## charge (no limit on power, the drawing stops growing at some point).
func _draw_charge(f: float) -> void:
	if p.skills.charge_t < 0.0:
		return
	if p.skills.charge_skill in SkillData.CHARGED_SHOTS:
		_draw_charged_shot(f)
		return
	var pw: float = p.skills.charge_power()
	var r := MasteryData.kame_ball_radius(pw)
	var elev: float = 0.0
	var dirv: Vector2 = p.skills.aim_dir(f, elev)
	# The ball touches the hands and grows away from the player.
	var pos := Vector2(0, -48.0) + dirv * (14.0 + r)
	# Aim guide: where the beam will go.
	if p.skills.charge_t >= 0.15:
		for i in 6:
			var p0 := pos + dirv * (r + 30.0 + i * 46.0)
			Ink.line(self, p0, p0 + dirv * 22.0, Color(1.0, 0.88, 0.5, 0.5 - i * 0.07), 3.0)
	# Super / Zenitlanze: own colors and a bigger halo.
	var tier: int = p.skills.kame_tier()
	var cols: Array = MasteryData.kame_colors(tier)
	var col: Color = cols[0]
	var flick := 1.0 + 0.08 * sin(p._anim * 40.0)
	Ink.disc(self, pos, r * (1.5 + 0.3 * tier) * flick, Color(col, 0.18))
	# Rays turning around the disc, more of them per tier
	var n := 8 + 4 * tier
	for i in n:
		var d := Vector2.from_angle(p._anim * 1.5 + i * TAU / n)
		var ln := r * (1.45 if i % 2 == 0 else 1.25) * flick
		Ink.poly(self, PackedVector2Array([pos + d * r * 0.8 + d.orthogonal() * r * 0.16, pos + d * ln, pos + d * r * 0.8 - d.orthogonal() * r * 0.16]), Color(col, 0.85))
	Ink.disc(self, pos, r * 0.95, Color(col, 0.85))
	Ink.disc(self, pos, r * 0.6, Color(cols[1], 0.95))
	# The tip of the lance already shows
	var tip := pos + dirv * r * (1.9 + 0.2 * tier)
	Ink.poly(self, PackedVector2Array([pos + dirv.orthogonal() * r * 0.3, tip, pos - dirv.orthogonal() * r * 0.3]), Color(cols[1], 0.9))
	# Light being pulled in
	for i in 4:
		var a: float = p._anim * 2.0 + i * TAU / 4.0
		var d := r * 2.4 - fmod(p._anim * 120.0 + i * 13.0, r * 1.2 + 6.0)
		Ink.line(self, pos + Vector2.from_angle(a) * d, pos + Vector2.from_angle(a) * (d - 8.0), Color(col.lightened(0.4), 0.8), 2.0)


## Leerenschnitt / Mahlstrom being charged: the rift or the whirl opens in front
## of the hands, as big as it will fly off.
func _draw_charged_shot(f: float) -> void:
	if p.skills.charge_t < 0.1:
		return   # a tap
	var size: float = p.skills.shot_preview()
	var dirv: Vector2 = p.skills.aim_dir(f, 0.0)
	var full: bool = p.skills.charge_power() >= 1.0
	var flick := 1.0 + 0.05 * sin(p._anim * 40.0)
	var col: Color
	var reach := 26.0
	var from := Vector2(0, -48.0)
	if p.skills.charge_skill == "getsuga":
		var cols: Array = MasteryData.getsuga_colors(MasteryData.getsuga_tier(GameState.prof_level("getsuga")), p.skills.has_mode("bankai"))
		col = cols[0]
		var half := MasteryData.GETSUGA_BASE_HALF_HEIGHT * size * flick
		var w := 9.0 * size
		var side := dirv.orthogonal()
		var at := from + dirv * (30.0 + w)
		for layer: Array in [[1.08, 2.0, Color(col, 0.2)], [1.0, 1.1, Color(col, 0.75 if full else 0.5)], [0.86, 0.55, Color(cols[1], 0.85)]]:
			var h: float = half * float(layer[0])
			var b: float = w * float(layer[1])
			Ink.poly(self, PackedVector2Array([at - side * h - dirv * b, at - side * h * 0.4 + dirv * b * 0.8, at + side * h * 0.4 + dirv * b * 0.8,
				at + side * h - dirv * b, at + side * h * 0.35 - dirv * b * 0.7, at - side * h * 0.35 - dirv * b * 0.7]), layer[2])
		reach += w * 2.0
		# Air torn into the rift
		for i in 5:
			var k: float = fmod(p._anim * 1.8 + i * 0.23, 1.0)
			var q := at + side * (i - 2.0) * half * 0.42 + dirv * (1.0 - k) * (26.0 + 14.0 * size)
			Ink.line(self, q, q + dirv * 9.0, Color(col.lightened(0.3), k * 0.8), 2.0)
	else:
		var r := MasteryData.RAS_RADIUS * size * flick
		var elements: Array = GameState.ras_elements()
		col = SkillData.ras_color(elements)
		var at := from + dirv * (16.0 + r)
		Ink.disc(self, at, r * 1.15, Color(col, 0.18))
		Ink.disc(self, at, r * 0.92, Color(col.darkened(0.55), 0.7))
		for i in 5:
			var pts := PackedVector2Array()
			for k in 7:
				var q := k / 6.0
				pts.append(at + Vector2.from_angle(p._anim * 15.0 + i * TAU / 5.0 - q * 2.3) * r * lerpf(0.28, 1.15, q))
			# (as in rasengan_ball.gd: with several elements every arm shows one)
			var arm: Color = SkillData.RAS_ELEMENTS[elements[i % elements.size()]].color if elements.size() >= 2 else col.lightened(0.15 if i % 2 == 0 else 0.5)
			draw_polyline(pts, Color(arm, 0.9 if full else 0.6), maxf(2.0, r * 0.13))
		Ink.disc(self, at, r * 0.28, Color(0.02, 0.07, 0.1))
		for e: String in elements:
			RasenganBall.draw_element(self, at, e, GameState.ras_element_rank(e), r, dirv, p._anim * 30.0, p._anim, 0.9 if full else 0.5)
		reach += r * 2.0
	if p.skills.charge_t >= SkillData.TAP_TIME:   # where it will fly
		for i in 6:
			var p0 := from + dirv * (reach + 24.0 + i * 46.0)
			Ink.line(self, p0, p0 + dirv * 22.0, Color(col.lightened(0.3), 0.5 - i * 0.07), 3.0)


## Current sword angle in radians (0 = pointing forward).
func _sword_angle() -> float:
	if p.state != p.State.ATTACK:
		return deg_to_rad(-120.0) if p._floor() else deg_to_rad(-60.0)
	var move: Dictionary = p._move()
	var arc: Vector2 = move.arc
	var t: float = p._attack_time
	var k: float
	if t < move.startup:
		k = 0.0
	else:
		k = clampf((t - move.startup) / float(move.active), 0.0, 1.0)
		k = 1.0 - pow(1.0 - k, 3.0)  # ease out = snappy
	return deg_to_rad(lerpf(arc.x, arc.y, k))


## Aura color: evolution mode first, then the most-used path.
func _aura() -> Color:
	if p.skills.mode != "":
		return SkillData.MODES[p.skills.mode].color
	var path := GameState.dominant_path()
	if path == "":
		return Color(0, 0, 0, 0)
	return SkillData.PATHS[path].color
