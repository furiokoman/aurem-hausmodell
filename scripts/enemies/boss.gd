class_name Boss
extends "res://scripts/enemies/boss_core.gd"
## Stage boss. Every stage has its own (data/boss_data.gd): name, body,
## size, how it plays ("brain") and its life bars. A boss is beaten bar by
## bar; each bar has its own move set, tempo and rules, and what changes
## from bar to bar is different for every boss.
##
## Moves (all telegraphed by a windup with a "!" over the head):
##   dash   : glows, then rushes across the arena (jump or dash through it)
##   volley : fires energy orbs at low/high height (dash through them)
##   slam   : leaps at the player and sends shockwaves along the ground (jump)
##   cero   : charges a big slow energy ball at ground level (jump over it)
##   blink  : vanishes, reappears behind the player and strikes (dash away)
##   anchor : throws an anchor on a chain that comes back (jump / dash)
##   cannon : marks spots on the ground, cannonballs rain down there
##   summon : calls two soldiers into the arena
##   barrage: rapid stream of light bolts aimed at you
##   rush   : flash step in front of you, three-hit combo
##   big_bang: huge slow energy ball that explodes on impact
##   skyfall: flies up and rains light bolts from above, then crashes down
##   shadow_clones: two fragile clones join the fight
##   fireball: giant fire ball along the ground, leaves burning ground
##   shuriken: giant boomerang shuriken (jump or dash through it)
##   pillars: void pillars erupt one after another toward you (keep moving)
##   beam   : charges a beam across the whole arena at knee height (jump);
##            at phase 3 a second, high beam follows (stay on the ground)
##   fan    : spread of kunai aimed at you (dash through or find a gap)
##   tide   : giant wave rolling along the ground (jump over it)
##   triple_dash: three dashes in a row, turning toward you each time
##   crescent: sword wave aimed at you (several at higher phases)
##   iaido  : a line across the arena, then a cut along it in one blink
##            (jump over the line or dash through)
##   toll   : three shockwaves in a rhythm, each faster (jump, jump, jump)
##   vortex : pulls you in, then bursts (run against it, jump the burst)
##   quake  : stomps: shockwaves plus rubble falling near you
##   rain   : marks the whole arena except one gap (stand in the gap)
##   smite  : pillars erupt under your feet, one after another (keep moving)
##   nova   : ring of orbs in all directions (find a gap or dash)
##   seekers: slow orbs that follow you (outrun them or dash through)
##   embers : lobs fire bombs that leave burning ground
##   counter: guard stance; hit it from the front and it cuts back at once
##   kame   : rises to your height and fires a long beam (get above / below)
##   dive   : swoops down through your gp (dash or jump aside)
##   afterimages: phantoms rush in from the arena edges (jump them)
##   drink  : channels to heal; enough damage interrupts and stuns it
##   snare  : marks the ground under you; standing there slows and hurts
##   pincer : waves from both arena edges at once (jump twice)
##   meteor : one big marked spot, a huge impact (get away from it)
##   cleave : lunge with a wide swing (jump back or over)
##   eruption: pillars at many random spots and under you at once
##
## What a boss is apart from its moves (life bars, rules, decisions) is in
## boss_core.gd. The bodies are in boss_art.gd.


# ---------------------------------------------------------------------------
# The moves: what starts when the windup ends, and what runs while it lasts
# ---------------------------------------------------------------------------

func _begin_attack(dx: float) -> void:
	facing = signf(dx) if dx != 0.0 else facing
	_set_ai(AI.ATTACK)
	match _attack:
		"dash":
			Sfx.play("dash", 0.6)
			vel = Vector2(facing * 950.0 * _speed_mult(), 0.0)
		"volley":
			_shots_left = 5 if phase >= 2 else 3
			_shot_timer = 0.0
		"slam":
			# Jump so that we land roughly on the player.
			var air_time := 0.9
			vel = Vector2(clampf(dx / air_time, -700.0, 700.0), -900.0)
			_airborne = true
		"cero":
			Sfx.play("beam", 0.6)
			GameFeel.shake(6.0)
			var p := EnemyProjectile.new()
			p.style = "cero"
			p.vel = Vector2(facing * 420.0 * _speed_mult(), 0.0)
			p.damage = int(round(damage() * 1.6))
			p.knockback = Vector2(facing * 420.0, -380.0)
			p.lifetime = 3.2
			p.gp = Vector2(gp.x + facing * 70.0, _gy - 44.0)
			get_parent().add_child(p)
		"blink":
			# Reappear behind the player (inside the arena) and lunge.
			GameFeel.hit_spark(gp + Vector2(0, -80), facing, Color(0.6, 0.2, 0.8), 2.0)
			var behind: float = player.gp.x - player.facing * 110.0
			var margin: float = data.size.x * 0.5 + 10.0
			if behind < arena.x + margin or behind > arena.y - margin:
				behind = player.gp.x + player.facing * 110.0
			gp.x = clampf(behind, arena.x + margin, arena.y - margin)
			facing = signf(player.gp.x - gp.x)
			vel = Vector2.ZERO
			_flash = 0.15
			Sfx.play("dash", 0.5)
		"anchor":
			var p = _shoot(Vector2(facing, 0), 680.0 * _speed_mult(), -70.0, "anchor")
			p.boomerang = 0.65
			p.lifetime = 3.0
			p.scale_k = 1.3
			p.damage = int(round(damage() * 1.3))
			Sfx.play("swing", 0.5)
		"cannon":
			Sfx.play("warning", 1.4)
			var n := 8 if phase >= 2 else 5
			for i in n:
				var x: float = player.gp.x + randf_range(-260.0, 260.0)
				if i == 0:
					x = player.gp.x
				x = clampf(x, arena.x + 40.0, arena.y - 40.0)
				_mark(x, 0.9 + i * 0.12)
		"summon":
			Sfx.play("warning", 0.8)
			var keys := ["grunt", "shield"] if phase == 1 else ["shield", "bomber"]
			for i in 2:
				var x: float = arena.x + 80.0 if i == 0 else arena.y - 80.0
				var e = get_parent().spawn_minion(keys[i], x, 0.8)
				if phase >= 2:
					e.make_elite("gepanzert")
		"barrage":
			_shots_left = 14 if phase >= 2 else 9
			_shot_timer = 0.0
		"rush":
			# Flash step right in front of the player
			GameFeel.hit_spark(gp + Vector2(0, -70), facing, Color(1.0, 0.85, 0.3), 1.8)
			var front: float = player.gp.x + signf(gp.x - player.gp.x) * 70.0
			var margin2: float = data.size.x * 0.5 + 10.0
			gp.x = clampf(front, arena.x + margin2, arena.y - margin2)
			facing = signf(player.gp.x - gp.x)
			vel = Vector2.ZERO
			_rush_hits = 0
			Sfx.play("dash", 0.7)
		"big_bang":
			Sfx.play("beam", 0.5)
			GameFeel.shake(8.0)
			var target: Vector2 = player.gp + Vector2(0, -40)
			var p = _shoot((target - (gp + Vector2(facing * 30.0, -90.0))).normalized(), 330.0 * _speed_mult(), -90.0, "big_bang")
			p.scale_k = 1.5
			p.blast_radius = 150.0
			p.lifetime = 3.0
			p.damage = int(round(damage() * 1.8))
			p.knockback = Vector2(500, -420)
		"skyfall":
			hovering = true
			vel = Vector2(0, -900.0)
			_sky_shots = 8 if phase >= 2 else 6
			_shot_timer = 0.45
		"shadow_clones":
			_shadow_clones(3 if phase >= 2 else 2)
		"fireball":
			Sfx.play("explosion", 0.5)
			var p = _shoot(Vector2(facing, 0), 380.0 * _speed_mult(), -46.0, "fireball")
			p.lifetime = 1.9
			p.leaves_fire = true
			p.damage = int(round(damage() * 1.4))
			p.knockback = Vector2(400, -360)
		"shuriken":
			var p = _shoot(Vector2(facing, 0), 760.0 * _speed_mult(), -60.0, "shuriken")
			p.boomerang = 0.55
			p.lifetime = 3.0
			p.scale_k = 1.7
			Sfx.play("swing", 0.4)
		"pillars":
			Sfx.play("warning", 1.1)
			var n: int = [4, 4, 6, 8][phase]
			var step := 140.0
			for i in n:
				var x: float = gp.x + facing * (110.0 + i * step)
				if x < arena.x + 30.0 or x > arena.y - 30.0:
					break
				_pillar(x, 0.6 / _speed_mult() + i * 0.11)
			if phase >= 2:
				# One more right where the target stands.
				_pillar(clampf(player.gp.x, arena.x + 30.0, arena.y - 30.0), 0.75 / _speed_mult())
		"beam":
			Sfx.play("beam", 0.4)
			GameFeel.shake(5.0)
			_beam(-30.0, 0.75 / _speed_mult())
			if phase == 3:
				_beam(-150.0, 1.45 / _speed_mult())
		"fan":
			_shots_left = 1 if phase == 1 else 2
			_shot_timer = 0.0
		"tide":
			Sfx.play("explosion", 0.4)
			GameFeel.shake(6.0)
			_tide(gp.x + facing * 50.0, facing)
			if phase >= 2:
				var far: float = arena.y - 20.0 if facing < 0.0 else arena.x + 20.0
				_tide(far, facing)   # second wave from behind: jump twice
		"triple_dash":
			_dashes = 0
			_attack_hit = false
			vel = Vector2.ZERO
		"crescent":
			Sfx.play("swing", 0.7)
			var origin: Vector2 = gp + Vector2(facing * 30.0, -70.0)
			var aim: Vector2 = (_aim_point() - origin).normalized()
			var n: int = [1, 1, 2, 3][phase]
			for i in n:
				var p = _shoot(aim.rotated((float(i) - float(n - 1) * 0.5) * 0.28), 720.0 * minf(_speed_mult(), 1.3), -70.0, "crescent")
				p.scale_k = 1.3
				p.lifetime = 2.2
				p.damage = int(round(damage() * 1.2))
		"iaido":
			# One blink along the marked line; everything on it is cut.
			var margin: float = data.size.x * 0.5 + 10.0
			var x0 := gp.x
			var x1: float = clampf(x0 + facing * 900.0, arena.x + margin, arena.y - margin)
			var band := Rect2(minf(x0, x1), gp.y - 105.0, absf(x1 - x0), 105.0)
			for pl in get_tree().get_nodes_in_group("targets"):
				if pl.is_alive() and band.intersects(pl.hurtbox()):
					pl.take_hit(int(round(damage() * 1.5)), Vector2(facing * 420.0, -320.0))
			var steps := 6
			for i in steps:
				GameFeel.hit_spark(Vector2(lerpf(x0, x1, float(i) / float(steps - 1)), gp.y - 60.0), facing, Color(0.9, 0.95, 1.0), 1.4)
			gp.x = x1
			vel = Vector2.ZERO
			Sfx.play("dash", 1.5)
			GameFeel.shake(6.0)
		"toll":
			_shots_left = 3
			_shot_timer = 0.0
		"vortex":
			Sfx.play("warning", 0.5)
		"quake":
			vel = Vector2(0.0, -620.0)
			hovering = false
			_airborne = true
		"rain":
			Sfx.play("warning", 1.3)
			var step := 150.0
			var gap: float = clampf(player.gp.x + randf_range(-320.0, 320.0), arena.x + 120.0, arena.y - 120.0)
			var x: float = arena.x + 60.0
			var i := 0
			while x < arena.y - 40.0:
				if absf(x - gap) > step * (0.95 if phase >= 3 else 1.2):
					_mark(x, 1.1 + 0.04 * float(i % 5))
				x += step
				i += 1
		"smite":
			_shots_left = 2 + phase
			_shot_timer = 0.0
		"nova":
			Sfx.play("explosion", 0.9)
			GameFeel.shake(5.0)
			_nova(8 + 2 * phase, randf() * TAU)
			_shots_left = 1 if phase >= 3 else 0
			_shot_timer = 0.45
		"seekers":
			Sfx.play("shot", 0.5)
			var n: int = 2 + (1 if phase >= 2 else 0) + (1 if phase >= 3 else 0)
			for i in n:
				var ang := -PI * 0.5 + (float(i) - float(n - 1) * 0.5) * 0.7
				var p = _shoot(Vector2(cos(ang), sin(ang)), 300.0, -data.size.y * 0.8, "spirit")
				p.homing = 2.4
				p.lifetime = 3.6
				p.damage = maxi(1, int(round(damage() * 0.7)))
		"embers":
			Sfx.play("swing", 0.8)
			var n: int = 2 + phase
			for i in n:
				var tx: float = _aim_point().x + (float(i) - float(n - 1) * 0.5) * 170.0
				var p := EnemyProjectile.new()
				p.style = "bomb"
				p.gravity = 1500.0
				p.blast_radius = 70.0
				p.leaves_fire = true
				p.lifetime = 3.0
				p.damage = maxi(1, int(round(damage() * 0.8)))
				p.knockback = Vector2(260, -320)
				p.gp = gp + Vector2(facing * 30.0, -data.size.y * 0.8)
				var air := 0.85
				p.vel = Vector2((tx - p.gp.x) / air, (_gy - p.gp.y) / air - 0.5 * p.gravity * air)
				get_parent().add_child(p)
		"counter":
			_counter_t = 1.2 / minf(_speed_mult(), 1.3)
		"kame":
			Sfx.play("beam", 0.5)
			GameFeel.shake(6.0)
			vel = Vector2.ZERO
			_beam(-50.0, 0.4 / _speed_mult(), 1.0)
			if phase >= 3:
				_beam(-50.0 - 150.0 * (1.0 if gp.y > _gy - 120.0 else -1.0), 1.1 / _speed_mult(), 0.5)
		"dive":
			hovering = true
			_dive_v = Vector2.ZERO
			_attack_hit = false
		"afterimages":
			Sfx.play("dash", 0.8)
			var n: int = 1 + phase
			for i in n:
				var from_left := (i % 2 == 0) == (facing > 0.0)
				var p := EnemyProjectile.new()
				p.style = "phantom"
				p.arm = 0.35 + 0.4 * float(i)
				p.vel = Vector2((1.0 if from_left else -1.0) * 820.0 * minf(_speed_mult(), 1.3), 0.0)
				p.lifetime = p.arm + (arena.y - arena.x) / absf(p.vel.x)
				p.damage = damage()
				p.knockback = Vector2(signf(p.vel.x) * 380.0, -300.0)
				p.gp = Vector2(arena.x + 30.0 if from_left else arena.y - 30.0, _gy)
				get_parent().add_child(p)
		"drink":
			_drink_dmg = 0.0
			_drink_cd = 14.0
			Sfx.play("levelup", 0.6)
		"snare":
			Sfx.play("warning", 1.5)
			var n: int = 1 if phase == 1 else 2
			for i in n:
				var p := EnemyProjectile.new()
				p.style = "snare"
				p.arm = 0.7
				p.lifetime = p.arm + 2.6
				p.persistent = true
				p.hit_every = 0.7
				p.damage = maxi(1, int(round(damage() * 0.45)))
				p.knockback = Vector2(0, -60)
				var x: float = player.gp.x + (0.0 if i == 0 else signf(player.vel.x if player.vel.x != 0.0 else player.facing) * 200.0)
				x = clampf(x, arena.x + 80.0, arena.y - 80.0)
				p.gp = Vector2(x, MapGen.floor_at(x))
				get_parent().add_child(p)
		"pincer":
			Sfx.play("explosion", 0.4)
			GameFeel.shake(6.0)
			_tide(arena.x + 20.0, 1.0)
			_tide(arena.y - 20.0, -1.0)
		"meteor":
			Sfx.play("warning", 0.9)
			_mark(player.gp.x, 1.3, 2.0)
			if phase >= 2:
				_mark(player.gp.x + signf(player.vel.x if player.vel.x != 0.0 else player.facing) * 330.0, 1.9, 2.0)
		"cleave":
			Sfx.play("swing", 0.6)
			vel.x = facing * 520.0 * minf(_speed_mult(), 1.3)
			_rush_hits = 0
		"eruption":
			Sfx.play("warning", 1.1)
			var n: int = 3 + phase
			for i in n:
				_pillar(randf_range(arena.x + 60.0, arena.y - 60.0), 0.85 / _speed_mult() + 0.05 * float(i))
			_pillar(clampf(player.gp.x, arena.x + 30.0, arena.y - 30.0), 0.95 / _speed_mult())


func _run_attack(delta: float) -> void:
	match _attack:
		"anchor", "summon", "big_bang", "fireball", "shuriken", "shadow_clones", "pillars", "tide":
			vel.x = move_toward(vel.x, 0.0, FRICTION * delta)
			if _t > (1.1 if _attack == "anchor" else 0.6):
				_set_ai(AI.RECOVER)
		"beam":
			vel.x = 0.0
			if _t > (2.0 if phase == 3 else 1.3) / _speed_mult():
				_set_ai(AI.RECOVER)
		"fan":
			vel.x = move_toward(vel.x, 0.0, FRICTION * delta)
			_shot_timer -= delta
			if _shots_left > 0 and _shot_timer <= 0.0:
				var origin: Vector2 = gp + Vector2(facing * 30.0, -80.0)
				var aim: Vector2 = (player.gp + Vector2(0, -40) - origin).normalized()
				var n: int = [5, 5, 7, 9][phase]
				var spread := 0.9
				# Alternate salvos are offset so the gaps move.
				var off := 0.0 if _shots_left % 2 == 1 else spread / float(n - 1) * 0.5
				for i in n:
					var ang := -spread * 0.5 + spread * float(i) / float(n - 1) + off
					var p = _shoot(aim.rotated(ang), 560.0 * _speed_mult(), -80.0, "kunai")
					p.damage = maxi(1, int(round(damage() * 0.6)))
				Sfx.play("swing", 1.3)
				_shots_left -= 1
				_shot_timer = 0.45 / _speed_mult()
			if _shots_left == 0 and _shot_timer <= 0.0:
				_set_ai(AI.RECOVER)
		"triple_dash":
			# 3 segments: short aim pause (telegraph), then a fast dash.
			var seg := 0.62 / _speed_mult()
			var i := int(_t / seg)
			var tt := fmod(_t, seg)
			if i >= 3:
				_set_ai(AI.RECOVER)
			elif tt < 0.2 / _speed_mult():
				vel.x = move_toward(vel.x, 0.0, FRICTION * 3.0 * delta)
				facing = signf(player.gp.x - gp.x) if player.gp.x != gp.x else facing
			else:
				if _dashes <= i:
					_dashes = i + 1
					_attack_hit = false
					vel.x = facing * 1050.0 * _speed_mult()
					Sfx.play("dash", 0.6 + 0.1 * i)
				_contact_damage()
		"cannon":
			vel.x = move_toward(vel.x, 0.0, FRICTION * delta)
			if _t > 1.2:
				_set_ai(AI.RECOVER)
		"barrage":
			vel.x = move_toward(vel.x, 0.0, FRICTION * delta)
			_shot_timer -= delta
			if _shots_left > 0 and _shot_timer <= 0.0:
				var origin: Vector2 = gp + Vector2(facing * 30.0, -90.0)
				var aim: Vector2 = (player.gp + Vector2(0, -40) - origin).normalized().rotated(randf_range(-0.18, 0.18))
				var p = _shoot(aim, 620.0, -90.0, "ki")
				p.damage = maxi(1, int(round(damage() * 0.5)))
				Sfx.play("shot", 1.4)
				_shots_left -= 1
				_shot_timer = 0.09 / _speed_mult()
			if _shots_left == 0 and _shot_timer <= 0.0:
				_set_ai(AI.RECOVER)
		"rush":
			var hit_at := [0.25, 0.42, 0.62]
			if _rush_hits < 3 and _t >= hit_at[_rush_hits] / _speed_mult():
				_rush_hits += 1
				vel.x = facing * 260.0
				var box := Rect2(gp + Vector2(-100.0 if facing < 0 else 0.0, -data.size.y), Vector2(100, data.size.y))
				if box.intersects(player.hurtbox()):
					player.take_hit(int(round(damage() * (1.5 if _rush_hits == 3 else 0.7))), Vector2(facing * (650.0 if _rush_hits == 3 else 150.0), -300.0 if _rush_hits == 3 else -60.0))
				Sfx.play("hit", 0.7)
				GameFeel.shake(3.0 * _rush_hits)
			vel.x = move_toward(vel.x, 0.0, FRICTION * delta)
			if _t > 0.9:
				_set_ai(AI.RECOVER)
		"skyfall":
			var top := _gy - 330.0
			if gp.y <= top:
				vel.y = 0.0
				gp.y = top
			if hovering:
				facing = signf(player.gp.x - gp.x)
				vel.x = move_toward(vel.x, (player.gp.x - gp.x) * 1.5, 1200.0 * delta)
				_shot_timer -= delta
				if _sky_shots > 0 and _shot_timer <= 0.0 and gp.y <= top + 20.0:
					var origin: Vector2 = gp + Vector2(0, -60.0)
					var aim: Vector2 = (player.gp + Vector2(0, -30) - origin).normalized()
					var p = _shoot(aim, 560.0, -60.0, "ki")
					p.damage = maxi(1, int(round(damage() * 0.6)))
					Sfx.play("shot", 1.2)
					_sky_shots -= 1
					_shot_timer = 0.28 / _speed_mult()
				if _sky_shots == 0 and _shot_timer <= 0.0:
					hovering = false   # crash down
					vel = Vector2(0, 600.0)
					_airborne = true
			elif _airborne and is_on_floor():
				_airborne = false
				GameFeel.shake(9.0)
				Sfx.play("explosion", 0.8)
				_waves(gp.x, 480.0)
				_set_ai(AI.RECOVER)
			if _t > 6.0:
				hovering = false
				_set_ai(AI.RECOVER)
		"dash":
			_contact_damage()
			if _t > 0.45:
				vel.x = move_toward(vel.x, 0.0, FRICTION * 2.0 * delta)
			if _t > 0.6:
				_set_ai(AI.RECOVER)
		"cero":
			vel.x = move_toward(vel.x, 0.0, FRICTION * delta)
			if _t > 0.5:
				_set_ai(AI.RECOVER)
		"blink":
			# Short pause after appearing (time to react), then a lunge.
			if _t < 0.32 / _speed_mult():
				vel.x = 0.0
			else:
				if absf(vel.x) < 1.0 and _t < 0.4:
					vel.x = facing * 700.0
				vel.x = move_toward(vel.x, 0.0, FRICTION * delta)
				_contact_damage()
			if _t > 0.75:
				_set_ai(AI.RECOVER)
		"volley":
			vel.x = move_toward(vel.x, 0.0, FRICTION * delta)
			_shot_timer -= delta
			if _shots_left > 0 and _shot_timer <= 0.0:
				# Alternate low and high shots.
				var high := _shots_left % 2 == 0
				_shoot(Vector2(facing, 0.0), data.projectile_speed, -130.0 if high else -40.0, "orb")
				Sfx.play("shot", 0.6)
				_shots_left -= 1
				_shot_timer = 0.22 / _speed_mult()
			if _shots_left == 0 and _shot_timer <= 0.0:
				_set_ai(AI.RECOVER)
		"slam":
			if _airborne and _t > 0.1 and is_on_floor():
				_airborne = false
				vel.x = 0.0
				GameFeel.shake(10.0)
				Sfx.play("explosion", 0.7)
				_waves(gp.x, 520.0)
				_contact_damage()
				_set_ai(AI.RECOVER)
		"crescent", "seekers", "embers", "snare", "pincer", "meteor", "eruption", "afterimages", "rain":
			vel.x = move_toward(vel.x, 0.0, FRICTION * delta)
			if _t > 0.55:
				_set_ai(AI.RECOVER)
		"iaido":
			vel.x = 0.0
			if _t > 0.4:
				_set_ai(AI.RECOVER)
		"toll":
			vel.x = move_toward(vel.x, 0.0, FRICTION * delta)
			_shot_timer -= delta
			if _shots_left > 0 and _shot_timer <= 0.0:
				var nth := 3 - _shots_left
				_waves(gp.x, 400.0 + 110.0 * float(nth))
				_ring(150.0 + 60.0 * float(nth), Color(0.8, 0.75, 0.4))
				Sfx.play("levelup", 0.45 + 0.05 * float(nth))
				GameFeel.shake(5.0)
				_shots_left -= 1
				_shot_timer = (0.62 if phase < 3 else 0.48) / minf(_speed_mult(), 1.3)
			if _shots_left == 0 and _shot_timer <= 0.0:
				_set_ai(AI.RECOVER)
		"vortex":
			# Pulls everyone in, then bursts.
			vel.x = 0.0
			var pull_time := 1.4
			if _t < pull_time:
				for pl in get_tree().get_nodes_in_group("player"):
					var d: float = gp.x - pl.gp.x
					if absf(d) > 60.0:
						pl.env_push = signf(d) * (300.0 + 60.0 * float(phase))
						pl.env_push_t = 0.1
			elif not _attack_hit:
				_attack_hit = true
				GameFeel.shake(10.0)
				Sfx.play("explosion", 0.7)
				_ring(200.0, Color(0.6, 0.3, 0.9))
				_waves(gp.x, 500.0)
				var c := gp + Vector2(0, -data.size.y * 0.5)
				for pl in get_tree().get_nodes_in_group("targets"):
					if pl.is_alive() and pl.hurtbox().get_center().distance_to(c) < 190.0:
						pl.take_hit(int(round(damage() * 1.4)), Vector2(signf(pl.gp.x - c.x) * 520.0, -420.0))
			if _t > pull_time + 0.4:
				_set_ai(AI.RECOVER)
		"quake":
			if _airborne and _t > 0.1 and (is_on_floor() or gp.y >= _gy - 2.0):
				_airborne = false
				vel.x = 0.0
				GameFeel.shake(11.0)
				Sfx.play("explosion", 0.6)
				_waves(gp.x, 520.0)
				for i in 2 + phase:
					_mark(player.gp.x + randf_range(-260.0, 260.0) * (0.0 if i == 0 else 1.0), 0.8 + 0.15 * float(i))
				_set_ai(AI.RECOVER)
			elif _t > 2.0:
				_airborne = false
				_set_ai(AI.RECOVER)
		"smite":
			vel.x = move_toward(vel.x, 0.0, FRICTION * delta)
			_shot_timer -= delta
			if _shots_left > 0 and _shot_timer <= 0.0:
				var lead_x: float = player.gp.x + float(player.vel.x) * 0.25 * float(_brain.lead) * 2.0
				_pillar(clampf(lead_x, arena.x + 30.0, arena.y - 30.0), 0.58 / minf(_speed_mult(), 1.3))
				Sfx.play("warning", 1.5)
				_shots_left -= 1
				_shot_timer = 0.4 / minf(_speed_mult(), 1.3)
			if _shots_left == 0 and _shot_timer <= 0.0:
				_set_ai(AI.RECOVER)
		"nova":
			vel.x = move_toward(vel.x, 0.0, FRICTION * delta)
			_shot_timer -= delta
			if _shots_left > 0 and _shot_timer <= 0.0:
				_shots_left = 0
				_nova(8 + 2 * phase, randf() * TAU)
				Sfx.play("explosion", 1.0)
			if _shots_left == 0 and _t > 0.6:
				_set_ai(AI.RECOVER)
		"counter":
			vel.x = 0.0
			facing = signf(player.gp.x - gp.x) if player.gp.x != gp.x else facing
			if _counter_t > 0.0:
				_counter_t -= delta
				if _counter_t <= 0.0:
					_set_ai(AI.RECOVER)
			elif _t > 0.1:
				_set_ai(AI.RECOVER)
		"kame":
			vel = Vector2.ZERO
			if _t > (1.9 if phase >= 3 else 1.5) / _speed_mult():
				hovering = _fly
				_set_ai(AI.RECOVER)
		"dive":
			# Climb a little, then swoop through where the target stands.
			if _t < 0.4:
				vel = Vector2(0.0, -420.0)
			else:
				if _dive_v == Vector2.ZERO:
					var target: Vector2 = player.gp + Vector2(0, -10)
					_dive_v = (target - gp).normalized() * 980.0 * minf(_speed_mult(), 1.3)
					facing = signf(_dive_v.x) if _dive_v.x != 0.0 else facing
					Sfx.play("dash", 0.8)
				vel = _dive_v
				if gp.y >= _gy - 6.0 and _dive_v.y > 0.0:
					_dive_v = Vector2(_dive_v.x, 0.0).normalized() * _dive_v.length()
				_contact_damage()
			if _t > 1.1:
				vel *= 0.3
				_set_ai(AI.RECOVER)
		"drink":
			# Heals while it channels. Enough damage breaks it off.
			vel.x = 0.0
			var limit: float = max_hp * (0.05 if _fill else 0.07)
			if _drink_dmg >= limit:
				_fill = false
				_stun_self(2.2)
				GameFeel.text_popup(gp + Vector2(0, -data.size.y - 40), "UNTERBROCHEN!", Color(1.0, 0.9, 0.4))
				Sfx.play("hit", 0.6)
				_set_ai(AI.RECOVER)
				return
			hp = minf(max_hp, hp + max_hp * (0.2 if _fill else 0.075) * delta)
			_hp_bar = 1.0
			if hp >= max_hp or _t > (4.0 if _fill else 2.6):
				_fill = false
				_set_ai(AI.RECOVER)
		"cleave":
			var hit_at := [0.16, 0.6]
			var swings := 2 if phase >= 2 else 1
			if _rush_hits < swings and _t >= hit_at[_rush_hits] / minf(_speed_mult(), 1.3):
				_rush_hits += 1
				if _rush_hits == 2:
					facing = signf(player.gp.x - gp.x) if player.gp.x != gp.x else facing
					vel.x = facing * 380.0
				var reach: float = 150.0 + data.size.x * 0.5
				var box := Rect2(gp + Vector2(-reach if facing < 0 else 0.0, -data.size.y), Vector2(reach, data.size.y))
				for pl in get_tree().get_nodes_in_group("targets"):
					if pl.is_alive() and box.intersects(pl.hurtbox()):
						pl.take_hit(int(round(damage() * 1.3)), Vector2(facing * 520.0, -300.0))
				Sfx.play("swing", 0.5)
				GameFeel.shake(4.0)
			vel.x = move_toward(vel.x, 0.0, FRICTION * delta)
			if _t > (0.95 if swings == 2 else 0.5):
				_set_ai(AI.RECOVER)
		_:
			_set_ai(AI.RECOVER)


# ---------------------------------------------------------------------------
# Visuals
# ---------------------------------------------------------------------------

const OLD_BODIES := ["vael", "korrag", "sarukh", "ren", "nihil", "namenlos"]
const AURAS := {"vael": Color(0.5, 0.2, 0.9), "korrag": Color(0.4, 0.7, 1.0),
	"sarukh": Color(0.95, 0.6, 0.25), "ren": Color(0.3, 0.65, 0.35), "nihil": Color(0.35, 0.1, 0.7),
	"namenlos": Color(0.35, 0.1, 0.7)}


func _draw() -> void:
	body.begin()
	_draw_all()
	body.finish()


func _draw_all() -> void:
	var white := _flash > 0.0 and not Settings.reduce_flashes
	var a := 1.0
	if ai == AI.DEAD:
		a = clampf(1.0 - _death_t / 0.6, 0.0, 1.0)
	if decoy and not white:
		a *= 0.92
	var f := facing
	var breathe := sin(_anim * 3.0) * 3.0
	var sz: Vector2 = data.size

	# Korrag's Siegelstein, once he has put it down.
	if not is_nan(_stone_x):
		BossArt.stone(self, Vector2(_stone_x - gp.x, _gy - gp.y), a)

	if "submerge" in mods and ai in [AI.IDLE, AI.CHASE] and stunned <= 0.0 and _shift_t <= 0.0:
		BossArt.puddle(self, a)
		return

	# Aura: stronger with every bar and while winding up.
	if kind in OLD_BODIES:
		var aura_col: Color = AURAS.get(kind, Color(0.5, 0.2, 0.9))
		var last := bar_i == bars.size() - 1 and bars.size() > 1
		if last and form != "lihin":
			aura_col = Color(0.08, 0.0, 0.12)
		elif bar_i >= 1:
			aura_col = Color(1.0, 0.85, 0.2) if kind == "sarukh" else Color(0.9, 0.1, 0.3)
		var aura_strength := 0.15 + 0.1 * float(mini(bar_i, 3)) + (0.25 if ai == AI.WINDUP else 0.0)
		for i in 3:
			var r: float = sz.y * 0.5 + i * 14.0 + sin(_anim * 8.0 + i) * 6.0
			pen.draw_circle(Vector2(0, -sz.y * 0.55), r, Color(aura_col, aura_strength * a / (i + 1)))
		if form == "lihin" and bar_i >= 1:
			# The Erste Wächterin fights back from inside: warm light breaks out.
			var core := Vector2(0, -sz.y * 0.62)
			for i in 8:
				var ang := _anim * 0.7 + i * TAU / 8.0
				var ln: float = (90.0 if bar_i == 1 else 150.0) + sin(_anim * 5.0 + i * 2.0) * 20.0
				pen.draw_line(core, core + Vector2(cos(ang), sin(ang)) * ln, Color(1.0, 0.92, 0.6, (0.16 if bar_i == 1 else 0.3) * a), 5.0)
		if last and form != "lihin" and kind != "namenlos":
			# The void takes over: flames lick upward around the body.
			for i in 7:
				var x: float = (i - 3) * sz.x * 0.22
				var h: float = sz.y * (0.55 + 0.25 * sin(_anim * 9.0 + i * 1.3))
				pen.draw_colored_polygon(PackedVector2Array([Vector2(x - 12, 0), Vector2(x + 12, 0), Vector2(x + sin(_anim * 6.0 + i) * 10.0, -h)]),
					Color(0.45, 0.1, 0.8, 0.35 * a))
	if _falter_t > 0.0:
		# Lihin holds the mask still: a cage of light.
		for i in 6:
			var x: float = (i - 2.5) * sz.x * 0.3
			pen.draw_line(Vector2(x, 0), Vector2(x * 0.6, -sz.y - 30.0), Color(1.0, 0.92, 0.6, 0.55 * a), 4.0)
	if "ward" in mods and _floor_minions > 0:
		pen.draw_arc(Vector2(0, -sz.y * 0.5), sz.y * 0.72, 0, TAU, 32, Color(0.7, 0.8, 1.0, (0.5 + 0.2 * sin(_anim * 6.0)) * a), 4.0)
	if "armor" in mods:
		pen.draw_arc(Vector2(0, -sz.y * 0.5), sz.y * 0.62, -PI * 0.5 - 1.0, -PI * 0.5 + 1.0, 16, Color(0.9, 0.85, 0.7, 0.45 * a), 5.0)

	if a > 0.02:
		BossArt.draw(self, f, breathe, white, 1.0)
		body.scale_all(maxf(0.05, a))
	if ai != AI.DEAD and _shift_t <= 0.0:
		_draw_ward_flash()

	# Telegraphs
	if ai == AI.WINDUP:
		var k := clampf(_t / maxf(_windup_time(), 0.01), 0.0, 1.0)
		var top := Vector2(0, -sz.y - 50)
		pen.draw_circle(top, 12.0 + 6.0 * k, Color(1.0, 0.3, 0.2, 0.3 + 0.5 * k))
		pen.draw_string(ThemeDB.fallback_font, top + Vector2(-5, 8), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
		match _attack:
			"iaido":
				# The line the cut will follow.
				var reach: float = (arena.y if f > 0.0 else arena.x) - gp.x
				reach = clampf(reach, -900.0, 900.0) if is_finite(reach) else f * 900.0
				pen.draw_line(Vector2(0, -60), Vector2(reach, -60), Color(0.9, 0.95, 1.0, 0.25 + 0.6 * k), 3.0)
				pen.draw_rect(Rect2(minf(0.0, reach), -105, absf(reach), 105), Color(0.9, 0.95, 1.0, 0.05 + 0.09 * k))
			"vortex", "drink":
				var col := Color(0.6, 0.3, 0.9) if _attack == "vortex" else Color(1.0, 0.9, 0.5)
				pen.draw_arc(Vector2(0, -sz.y * 0.5), 200.0 * (1.0 - k) + 40.0, 0, TAU, 28, Color(col, 0.6 * a), 3.0)
			"kame":
				pen.draw_circle(Vector2(f * (sz.x * 0.5 + 20.0), -50), 10.0 + 26.0 * k, Color(1.0, 0.82, 0.35, 0.4 + 0.4 * k))
	elif ai == AI.ATTACK:
		match _attack:
			"counter":
				# Guard stance: a bright edge in front.
				pen.draw_arc(Vector2(f * 20.0, -sz.y * 0.55), sz.y * 0.45, -1.1 if f > 0.0 else PI - 1.1, 1.1 if f > 0.0 else PI + 1.1, 12, Color(0.85, 0.95, 1.0, 0.9 * a), 5.0)
			"vortex":
				for i in 3:
					var r := fmod(260.0 - (_anim * 300.0 + i * 90.0), 260.0)
					pen.draw_arc(Vector2(0, -sz.y * 0.5), absf(r) + 30.0, 0, TAU, 28, Color(0.6, 0.3, 0.9, 0.45 * a), 3.0)
			"drink":
				for i in 6:
					var ang := _anim * 2.0 + i * TAU / 6.0
					var r := 150.0 - fmod(_anim * 160.0 + i * 25.0, 130.0)
					pen.draw_circle(Vector2(cos(ang) * r, -sz.y * 0.5 + sin(ang) * r), 5.0, Color(1.0, 0.9, 0.5, 0.8 * a))
			"cleave":
				var arc_r: float = 150.0 + sz.x * 0.5
				pen.draw_arc(Vector2(0, -sz.y * 0.5), arc_r, (-1.2 if f > 0.0 else PI - 1.2), (1.2 if f > 0.0 else PI + 1.2), 14, Color(1, 1, 1, 0.5 * clampf(1.0 - _t * 2.0, 0.0, 1.0)), 8.0)
	if _shift_t > 0.0:
		var k2 := 1.0 - _shift_t / 1.25
		pen.draw_arc(Vector2(0, -sz.y * 0.5), 40.0 + 260.0 * k2, 0, TAU, 36, Color(1.0, 0.95, 1.0, 0.8 * (1.0 - k2)), 5.0)
	if "heartbeat" in mods and is_nan(_stone_x):
		var hb := fmod(float(_mt.get("heart", 3.4)), 3.4) / 3.4
		pen.draw_arc(Vector2(0, -sz.y * 0.5), 30.0 + 60.0 * hb, 0, TAU, 20, Color(1.0, 0.4, 0.4, 0.5 * (1.0 - hb)), 3.0)
