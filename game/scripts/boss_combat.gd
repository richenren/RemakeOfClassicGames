extends RefCounted
## Shared encounter tuning and geometry: AI, warnings, collision and previews
## all use these values. Phase arrays are indexed by phase - 1.
const ARENA_MIN := Vector2(30, 30)
const ARENA_MAX := Vector2(2370, 1570)
const CHARGE_DISTANCE := [320.0, 400.0]
const CHARGE_SPEED := [460.0, 510.0]
const SLAM_RADIUS := 148.0
const ZONE_RADIUS := 104.0
const CLAW_RADIUS := 13.0
const CLAW_RANGE := [420.0, 480.0]
const CLAW_SPEED := [280.0, 310.0]
const CLAW_ANGLE := 24.0
const BLOCKADE_RADIUS := 58.0
const BLOCKADE_SPACING := 170.0
const BLOCKADE_DURATION := 2.4
const BLOCKADE_TICK := 0.9
const MAX_HAZARDS := 16
const PHASE_SHIFT_DURATION := 0.9
const PHASE_SHIFT_COOLDOWN := 0.8
const GLOBAL_COOLDOWN_MIN := [1.55, 0.95]
const GLOBAL_COOLDOWN_MAX := [2.10, 1.45]
const ATTACKS := {
	"charge": {"windup": [0.85, 0.70], "recovery": [0.72, 0.62], "cooldown": 3.5, "min": 145.0, "max": 650.0, "weight": 1.4},
	"slam": {"windup": [0.85, 0.72], "recovery": [0.58, 0.48], "cooldown": 3.3, "min": 0.0, "max": 180.0, "weight": 1.6},
	"zone": {"windup": [0.85, 0.72], "recovery": [0.58, 0.48], "cooldown": 3.7, "min": 0.0, "max": 500.0, "weight": 1.0},
	"claw": {"windup": [0.78, 0.68], "recovery": [0.60, 0.50], "cooldown": 4.1, "min": 150.0, "max": 520.0, "weight": 1.25},
	"blockade": {"windup": [0.95, 0.95], "recovery": [0.65, 0.65], "cooldown": 5.8, "min": 0.0, "max": 480.0, "weight": 1.3}
}
const DAMAGE := {"charge": [1.30, 1.50], "slam": [1.25, 1.25], "zone": [1.40, 1.40], "claw": [1.0, 1.10], "blockade": [0.65, 0.65]}
const PUSH := {"charge": 68.0, "slam": 58.0, "zone": 34.0, "claw": 0.0, "blockade": 0.0}

static func phase_index(phase: int) -> int:
	return clampi(phase - 1, 0, 1)

static func windup(kind: String, phase: int) -> float:
	return float(ATTACKS[kind]["windup"][phase_index(phase)])

static func recovery(kind: String, phase: int) -> float:
	return float(ATTACKS[kind]["recovery"][phase_index(phase)])

static func legal_attacks(distance: float, phase: int, cooldowns: Dictionary, last: String) -> Array[String]:
	var result: Array[String] = []
	for kind in ATTACKS:
		var profile: Dictionary = ATTACKS[kind]
		if (kind == "blockade" and phase < 2) or float(cooldowns.get(kind, 0.0)) > 0.0:
			continue
		if distance >= float(profile["min"]) and distance <= float(profile["max"]):
			result.append(kind)
	if result.size() > 1:
		result.erase(last)
	return result

static func choose_attack(choices: Array[String], distance: float) -> String:
	var total := 0.0
	var weights: Array[float] = []
	for kind in choices:
		var w := float(ATTACKS[kind]["weight"])
		if kind == "charge" and distance > 300.0:
			w *= 1.6
		if kind == "slam" and distance < 120.0:
			w *= 1.7
		total += w
		weights.append(w)
	var roll := randf() * total
	for i in range(choices.size()):
		roll -= weights[i]
		if roll <= 0.0:
			return choices[i]
	return choices[-1] if not choices.is_empty() else ""

# Ray clipping preserves direction even when a charge meets the arena boundary.
static func ray_end(origin: Vector2, direction: Vector2, distance: float) -> Vector2:
	var limit := maxf(0.0, distance)
	var safe := origin.clamp(ARENA_MIN, ARENA_MAX)
	var dir := direction.normalized()
	for axis in range(2):
		if dir[axis] > 0.0001:
			limit = minf(limit, (ARENA_MAX[axis] - safe[axis]) / dir[axis])
		elif dir[axis] < -0.0001:
			limit = minf(limit, (ARENA_MIN[axis] - safe[axis]) / dir[axis])
	return (safe + dir * maxf(0.0, limit)).clamp(ARENA_MIN, ARENA_MAX)

static func closest_segment_point(point: Vector2, a: Vector2, b: Vector2) -> Vector2:
	var ab := b - a
	if ab.length_squared() <= 0.00001:
		return a
	var t := clampf((point - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return a + ab * t

static func segment_distance_sq(point: Vector2, a: Vector2, b: Vector2) -> float:
	return point.distance_squared_to(closest_segment_point(point, a, b))

static func claw_directions(direction: Vector2, phase: int) -> PackedVector2Array:
	var result := PackedVector2Array()
	var half := 2 if phase >= 2 else 1
	for i in range(-half, half + 1):
		result.append(direction.normalized().rotated(deg_to_rad(CLAW_ANGLE * i)))
	return result

static func blockade_centers(target: Vector2, direction: Vector2) -> PackedVector2Array:
	var side := direction.normalized().orthogonal()
	if side.length_squared() < 0.01:
		side = Vector2.UP
	# Translate the entire row away from walls instead of clamping each patch
	# (which could stack patches and remove the designed gaps).
	var margin := Vector2.ONE * BLOCKADE_RADIUS + side.abs() * BLOCKADE_SPACING
	var center := target.clamp(ARENA_MIN + margin, ARENA_MAX - margin)
	return PackedVector2Array([center - side * BLOCKADE_SPACING, center, center + side * BLOCKADE_SPACING])

static func capsule_points(a: Vector2, b: Vector2, radius: float) -> PackedVector2Array:
	var angle := (b - a).angle()
	var points := PackedVector2Array()
	for i in range(13):
		points.append(b + Vector2.from_angle(angle - PI * 0.5 + PI * float(i) / 12.0) * radius)
	for i in range(13):
		points.append(a + Vector2.from_angle(angle + PI * 0.5 + PI * float(i) / 12.0) * radius)
	return points
