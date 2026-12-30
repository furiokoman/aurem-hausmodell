class_name EnemyData
## Gegnerwerte auf Stufe 1, Ausgangspunkt ist das 2D-Spiel (50 px = 1 m).

const TYPES := {
	"grunt": {"name": "Maskenkrieger", "hp": 45.0, "damage": 8.0, "speed": 3.8, "attack_range": 1.9, "hit_range": 2.3, "hit_angle": 50.0,
		"windup": 0.55, "active": 0.14, "recover": 0.65, "lunge": 6.5, "knockback": 6.0, "weight": 1.0, "circle_distance": 4.2,
		"size": 1.0, "radius": 0.4, "xp": 9, "ember": 5, "body": Color(0.36, 0.16, 0.24), "accent": Color(1.0, 0.25, 0.2)},
	"archer": {"name": "Schattenschütze", "hp": 30.0, "damage": 9.0, "speed": 3.6, "attack_range": 17.0, "shot": 17.0,
		"windup": 0.8, "active": 0.1, "recover": 0.9, "lunge": 0.0, "knockback": 4.0, "weight": 0.9, "circle_distance": 11.0,
		"size": 0.95, "radius": 0.38, "xp": 11, "ember": 6, "body": Color(0.18, 0.24, 0.36), "accent": Color(0.45, 0.75, 1.0)},
	"runner": {"name": "Schattenklinge", "hp": 28.0, "damage": 7.0, "speed": 6.4, "attack_range": 2.6, "hit_range": 2.2, "hit_angle": 60.0,
		"windup": 0.36, "active": 0.16, "recover": 0.5, "lunge": 11.0, "knockback": 4.0, "weight": 0.8, "circle_distance": 5.5,
		"size": 0.85, "radius": 0.34, "xp": 11, "ember": 6, "body": Color(0.14, 0.30, 0.22), "accent": Color(0.5, 1.0, 0.45)},
	"brute": {"name": "Panzerhüne", "hp": 130.0, "damage": 17.0, "speed": 2.7, "attack_range": 2.7, "hit_range": 3.4, "hit_angle": 65.0,
		"windup": 0.85, "active": 0.16, "recover": 1.0, "lunge": 5.0, "knockback": 11.0, "weight": 2.6, "circle_distance": 4.6, "steady": true,
		"size": 1.5, "radius": 0.62, "xp": 26, "ember": 14, "body": Color(0.34, 0.26, 0.20), "accent": Color(1.0, 0.6, 0.15)},
	"flyer": {"name": "Leerenflatterer", "hp": 26.0, "damage": 7.0, "speed": 4.6, "attack_range": 13.0, "shot": 11.0, "fly": 2.1,
		"windup": 0.7, "active": 0.1, "recover": 0.8, "lunge": 0.0, "knockback": 3.0, "weight": 0.7, "circle_distance": 7.0,
		"size": 0.8, "radius": 0.4, "xp": 12, "ember": 7, "body": Color(0.30, 0.16, 0.42), "accent": Color(0.85, 0.45, 1.0)},
}

## So viele Gegner greifen höchstens gleichzeitig an, die anderen umkreisen.
const MAX_ATTACKERS := 2


static func hp_mult(level: int) -> float:
	return 1.0 + 0.24 * (level - 1)


static func damage_mult(level: int) -> float:
	return 1.0 + 0.13 * (level - 1)
