class_name PlayerData
## Alle Werte der Spielfigur. Ausgangspunkt ist data/player_data.gd aus dem
## 2D-Spiel, umgerechnet mit 50 px = 1 m. Schaden und Leben sind gleich
## geblieben, die Hiebe sind etwas langsamer, damit man sie in 3D lesen kann.

const STATS := {
	"max_hp": 100.0,
	"hurt_stun": 0.28,
	"hurt_iframes": 0.9,
	"heal_between_waves": 0.35,   # Anteil des vollen Lebens
}

const MOVEMENT := {
	"run_speed": 6.8,
	"ground_accel": 64.0,
	"ground_friction": 56.0,
	"air_accel": 34.0,
	"gravity": 34.0,
	"max_fall_speed": 22.0,
	"jump_velocity": 12.0,
	"jump_cut": 0.45,        # so viel Tempo bleibt, wenn man früh loslässt
	"coyote_time": 0.10,
	"jump_buffer": 0.12,
	"air_jumps": 1,
	"turn_speed": 14.0,
}

const DASH := {
	"speed": 20.0,
	"duration": 0.18,
	"cooldown": 0.45,
}

const COMBAT := {
	"crit_chance": 0.10,
	"crit_multiplier": 1.75,
	"combo_reset": 0.45,
	"attack_buffer": 0.28,
	"air_gravity_scale": 0.35,
	"assist_range": 4.2,       # so weit dreht sich ein Hieb von selbst zum Gegner
	"assist_angle": 80.0,
}

const GUARD := {
	"damage_part": 0.3,        # so viel Schaden kommt durch den Block
	"posture": 100.0,          # Haltung
	"posture_per_life": 260.0, # Haltung pro Anteil geblocktem Leben
	"posture_regen": 28.0,
	"posture_wait": 0.9,
	"broken": 1.2,             # so lange offen, wenn die Haltung bricht
	"parry": 0.2,
	"parry_again": 0.45,
	"parry_stun": 1.3,
	"speed": 0.35,
	"angle": 80.0,             # Treffer aus diesem Winkel nach vorn zählen
}

const LOCK := {
	"range": 16.0,
	"lose_range": 21.0,
}

## Schwertkombo.
##   startup/active/recovery : Sekunden pro Phase
##   reach / angle           : Trefferbereich, Radius und halber Winkel in Grad
##   lunge                   : Schub nach vorn (m/s)
##   knockback               : x = weg vom Spieler, y = nach oben (m/s)
const COMBO := [
	{
		"damage": 10, "startup": 0.07, "active": 0.11, "recovery": 0.17,
		"reach": 2.5, "angle": 75.0, "lunge": 5.0,
		"knockback": Vector2(4.0, 0.0), "hitstop": 0.04, "shake": 0.10,
	},
	{
		"damage": 12, "startup": 0.07, "active": 0.11, "recovery": 0.19,
		"reach": 2.6, "angle": 80.0, "lunge": 5.5,
		"knockback": Vector2(4.5, 0.0), "hitstop": 0.045, "shake": 0.13,
	},
	{
		"damage": 24, "startup": 0.15, "active": 0.11, "recovery": 0.36,
		"reach": 3.0, "angle": 55.0, "lunge": 9.0,
		"knockback": Vector2(12.0, 5.5), "hitstop": 0.08, "shake": 0.34,
	},
]
