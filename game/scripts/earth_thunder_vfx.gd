extends Node2D

const EARTH_WARNING: Texture2D = preload("res://assets/sprites/earth_warning_frames.png")
const EARTH_SPIKE: Texture2D = preload("res://assets/sprites/earth_spike_frames.png")
const EARTH_SEAL: Texture2D = preload("res://assets/sprites/earth_seal_frames.png")
const EARTH_HIT: Texture2D = preload("res://assets/sprites/earth_hit_frames.png")
const THUNDER_HIT: Texture2D = preload("res://assets/sprites/thunder_hit_frames.png")
const THUNDER_GROUND: Texture2D = preload("res://assets/sprites/thunder_ground_contact_frames.png")
const FRAME_SIZE := Vector2(192.0, 192.0)
const EARTH_WARNING_DURATION := 0.18
const EARTH_HIT_DURATION := 0.32
const CHAIN_STAGGER := 0.025
const CHAIN_START := 0.085
const EVOLVED_STAGGER := 0.065
const STRIKE_CONTACT_TIME := 0.022
const STRIKE_DURATION := 0.15
const MAX_EARTH_HIT_SPRITES := 20

var main_ref
var ground_layer := false

static func frame_index(progress: float, count: int) -> int:
	return clampi(int(clampf(progress, 0.0, 1.0) * count), 0, count - 1)

static func frame_region(index: int, columns: int) -> Rect2:
	return Rect2(Vector2(index % columns, floori(float(index) / columns)) * FRAME_SIZE, FRAME_SIZE)

static func bolt_points(start: Vector2, end: Vector2, age: float) -> PackedVector2Array:
	var axis := end - start
	var length := axis.length()
	if length < 1.0:
		return PackedVector2Array([start, end])
	var normal := Vector2(-axis.y, axis.x).normalized()
	var segments := clampi(ceili(length / 17.0), 4, 28)
	var jitter_limit := minf(12.0, length * 0.095)
	var phase := floorf(age * 30.0)
	var seed := start.x * 0.051 + start.y * 0.089 + end.x * 0.027 + end.y * 0.037
	var result := PackedVector2Array([start])
	for i in range(1, segments):
		var t := float(i) / float(segments)
		var wave := sin(float(i) * 12.989 + phase * 2.73 + seed) * 0.72 + cos(float(i) * 5.173 - phase * 1.27 + seed) * 0.28
		result.append(start + axis * t + normal * jitter_limit * sin(t * PI) * wave)
	result.append(end)
	return result

# Exact end point, irregular sky trunk and several tapered offshoots.
# Geometry is deterministic and never consumes combat RNG.
static func sky_bolt_paths(end: Vector2, height: float, age: float) -> Array[PackedVector2Array]:
	var phase := floorf(age * 36.0)
	var start := end + Vector2(sin(end.x * 0.043 + end.y * 0.061 + phase * 1.7) * height * 0.07, -height)
	# Irregular sharp bends rather than a smooth vertical laser; the center
	# line stays close to the target, while the branches flare away from it.
	var segments := clampi(ceili(height / 15.0), 12, 24)
	var trunk := PackedVector2Array([start])
	var seed := end.x * 0.071 + end.y * 0.039 + phase * 2.17
	for i in range(1, segments):
		var noise := fposmod(sin(float(i) * 127.1 + seed * 311.7) * 43758.5453, 1.0) * 2.0 - 1.0
		var t := (float(i) + noise * 0.28) / float(segments)
		var bend := (noise * 0.64 + sin(t * 8.8 + seed) * 0.36) * minf(23.0, height * 0.085) * sin(t * PI)
		trunk.append(start.lerp(end, t) + Vector2(bend, 0.0))
	trunk.append(end)
	var paths: Array[PackedVector2Array] = [trunk]
	for i in range(3):
		var index := clampi(roundi(float(trunk.size() - 1) * (0.24 + float(i) * 0.22)), 1, trunk.size() - 2)
		var origin := trunk[index]
		var side := -1.0 if (i + int(phase)) % 2 == 0 else 1.0
		var branch_end := origin + Vector2(side * height * (0.13 + 0.04 * sin(float(i) + phase)), height * (0.19 + 0.04 * cos(float(i) * 3.2)))
		paths.append(bolt_points(origin, branch_end, age + float(i) * 0.027))
	for i in range(1, 3):
		var parent := paths[i]
		var fork := parent[parent.size() / 2]
		var side := signf(parent[-1].x - parent[0].x)
		paths.append(bolt_points(fork, fork + Vector2(side * height * 0.075, height * 0.09), age + float(i) * 0.05))
	# Add fine uneven kinks to the broad silhouette, retaining the exact
	# original joins and anchors. This reads as electricity rather than wire.
	for p in range(paths.size()):
		var old := paths[p]
		var refined := PackedVector2Array([old[0]])
		for i in range(1, old.size()):
			var segment := old[i] - old[i - 1]
			var perpendicular := Vector2(-segment.y, segment.x).normalized()
			var ripple := sin(seed * 7.1 + float(i) * 12.7 + float(p) * 4.3)
			refined.append(old[i - 1].lerp(old[i], 0.45) + perpendicular * minf(3.0, segment.length() * 0.17) * ripple)
			refined.append(old[i])
		paths[p] = refined
	return paths

static func contact_position(reference: Variant, fallback: Vector2, ground: bool = false) -> Vector2:
	if reference is WeakRef:
		var enemy = reference.get_ref()
		if is_instance_valid(enemy) and enemy.is_inside_tree() and enemy.hp > 0.0:
			if ground:
				var size: Vector2 = enemy._sprite_draw_size_for_kind(enemy.kind)
				return enemy.position + Vector2(0.0, size.y * 0.4)
			return enemy.position - Vector2(0.0, enemy.hop_height if enemy.kind == "jumper" else 0.0)
	return fallback

func _draw_sky_bolt(end: Vector2, height: float, age: float, evolved: bool) -> void:
	if age < 0.0 or age >= STRIKE_DURATION:
		return
	var paths := sky_bolt_paths(end, height, age)
	var alpha := (1.0 - smoothstep(0.048, STRIKE_DURATION, age)) * (0.88 + 0.12 * cos(floorf(age * 36.0) * 2.8))
	var reveal := clampf(age / STRIKE_CONTACT_TIME, 0.16, 1.0)
	for i in range(paths.size()):
		if i > 0 and reveal < 1.0:
			continue
		var path := paths[i]
		if i == 0 and reveal < 1.0:
			var count := clampi(ceili(float(path.size()) * reveal), 2, path.size())
			path = path.slice(0, count)
		var width := (3.1 if evolved else 2.5) if i == 0 else (0.92 if i <= 3 else 0.55)
		var strength := alpha if i == 0 else alpha * 0.82
		draw_polyline(path, Color("#b9d8ef", strength * 0.15), width * 3.6, true)
		draw_polyline(path, Color("#e3f0ff", strength * 0.76), width * 1.65, true)
		draw_polyline(path, Color("#ffffff", strength), width, true)

func _draw_body_arcs(center: Vector2, size: Vector2, age: float) -> void:
	if age < 0.0 or age >= 0.18:
		return
	var alpha := (1.0 - smoothstep(0.045, 0.18, age)) * 0.82
	for side in [-1.0, 1.0]:
		var start := center + Vector2(size.x * 0.19 * side, -size.y * 0.29)
		var end := center + Vector2(size.x * 0.12 * side, size.y * 0.25)
		var path := bolt_points(start, end, age + 0.03 * side)
		draw_polyline(path, Color("#d5ebff", alpha * 0.24), 3.2, true)
		draw_polyline(path, Color("#ffffff", alpha), 1.0, true)

func _draw_bolt(start: Vector2, end: Vector2, age: float, duration: float) -> void:
	if start.distance_squared_to(end) < 1.0:
		return
	var p := clampf(age / duration, 0.0, 1.0)
	# A full contact path on the first frame; subsequent frames flicker and extinguish.
	var alpha := (1.0 - smoothstep(0.16, 1.0, p)) * (0.86 + 0.14 * cos(floorf(age * 30.0) * 2.8))
	var path := bolt_points(start, end, age)
	draw_polyline(path, Color("#d0e6f6", alpha * 0.15), 7.0, true)
	draw_polyline(path, Color("#e1effb", alpha * 0.74), 3.1, true)
	draw_polyline(path, Color("#ffffff", alpha), 1.35, true)

func _atlas(texture: Texture2D, center: Vector2, size: Vector2, progress: float, count: int, columns: int, pivot: Vector2, alpha: float = 1.0) -> void:
	draw_texture_rect_region(texture, Rect2(center - size * pivot, size), frame_region(frame_index(progress, count), columns), Color(1.0, 1.0, 1.0, alpha), false, true)

# Irregular local eruptions, no radial painted disk or outline. The same
# positions are used for the crack telegraph and the eruption itself.
static func earth_clusters(center: Vector2, radius: float) -> PackedVector2Array:
	var result := PackedVector2Array([center + Vector2(-0.10, 0.09) * radius])
	var phase := float(posmod(hash(center), 1000)) / 1000.0 * TAU
	for i in range(4):
		var angle := phase + float(i) * TAU / 4.0 + sin(phase + float(i) * 2.3) * 0.22
		var distance := radius * (0.54 + 0.12 * sin(phase * 1.9 + float(i) * 2.7))
		result.append(center + Vector2.from_angle(angle) * distance)
	return result

func _earth_ground(kind: String, center: Vector2, radius: float, progress: float, branch: String) -> void:
	var warning := kind == "earth_telegraph"
	var evolved := kind == "earth_seal"
	var texture := EARTH_WARNING if warning else (EARTH_SEAL if evolved else EARTH_SPIKE)
	var points := earth_clusters(center, radius)
	# Draw distant clusters first, giving the rock sprites believable overlap.
	var ordered: Array[Vector2] = []
	for point in points:
		ordered.append(point)
	ordered.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y < b.y)
	var fade := 1.0 if warning else 1.0 - smoothstep(0.76, 1.0, progress)
	for point in ordered:
		var weight := 0.80 + 0.20 * sin(point.x * 0.083 + point.y * 0.071)
		var size := Vector2.ONE * radius * (1.05 if warning else (0.99 if evolved else 0.86)) * weight
		if not warning and branch == "earthspike":
			size *= Vector2(0.94, 1.15)
		elif not warning and branch == "mountain":
			size *= Vector2(1.04, 0.93)
		_atlas(texture, point, size, progress, 4 if warning else 8, 2 if warning else 4, Vector2(0.5, 0.5 if warning else 0.73), fade)

func _draw() -> void:
	if not is_instance_valid(main_ref):
		return
	for effect in main_ref.skill_effects:
		var kind := str(effect.get("kind", ""))
		var center: Vector2 = effect.get("position", Vector2.ZERO)
		var radius := float(effect.get("radius", 32.0))
		var total := maxf(0.01, float(effect.get("duration", 0.3)))
		var delay := float(effect.get("delay", 0.0))
		var age := total - float(effect.get("time", 0.0)) - delay
		var duration := maxf(0.01, total - delay)
		if age < 0.0 or age >= duration:
			continue
		var progress := clampf(age / duration, 0.0, 1.0)
		if ground_layer:
			var ground := center
			match kind:
				"earth_telegraph", "earth_spike", "earth_seal":
					_earth_ground(kind, ground, radius, progress, str(effect.get("visual_branch", "")))
				"formation_seal":
					_atlas(EARTH_WARNING, ground, Vector2.ONE * radius * 1.8, 1.0, 4, 2, Vector2(0.5, 0.5), 0.62 * (1.0 - progress))
				"lightning", "five_thunder":
					if not effect.has("ground_position"):
						continue
					var impact_age := age - (STRIKE_CONTACT_TIME if bool(effect.get("sky_strike", false)) else 0.0)
					if impact_age < 0.0 or impact_age >= 0.24:
						continue
					var foot: Vector2 = contact_position(effect.get("target_ref"), effect["ground_position"], true)
					_atlas(THUNDER_GROUND, foot, Vector2(radius * 2.0, radius * 1.30), impact_age / 0.24, 8, 4, Vector2(0.5, 0.5), 1.0 - smoothstep(0.16, 0.24, impact_age))
		else:
			match kind:
				"lightning_chain":
					var start: Vector2 = effect.get("from", center)
					var end: Vector2 = effect.get("to", center)
					start = contact_position(effect.get("source_ref"), start)
					end = contact_position(effect.get("target_ref"), end)
					_draw_bolt(start, end, age, duration)
				"lightning", "five_thunder", "cultivation_thunder", "thunder_seal":
					if effect.has("sky_strike"):
						center = contact_position(effect.get("target_ref"), center)
						var sky := bool(effect["sky_strike"])
						if sky:
							_draw_sky_bolt(center, float(effect["sky_height"]), age, kind == "five_thunder")
						var impact_age := age - (STRIKE_CONTACT_TIME if sky else 0.0)
						if impact_age < 0.0:
							continue
						progress = clampf(impact_age / 0.24, 0.0, 1.0)
						if impact_age >= 0.24:
							continue
						_draw_body_arcs(center, effect["body_size"], impact_age)
					var size := radius * (2.2 if kind == "five_thunder" else 2.0)
					if kind in ["cultivation_thunder", "thunder_seal"]:
						size *= 0.72
					_atlas(THUNDER_HIT, center, Vector2.ONE * size, progress, 8, 4, Vector2(0.5, 0.5), 1.0 - smoothstep(0.85, 1.0, progress))
				"earth_hits":
					var points: PackedVector2Array = effect.get("points", PackedVector2Array())
					for hit_center in points:
						_atlas(EARTH_HIT, hit_center, Vector2.ONE * 54.0, progress, 8, 4, Vector2(0.5, 0.5), 0.88 * (1.0 - smoothstep(0.78, 1.0, progress)))
				"cultivation_earth":
					_atlas(EARTH_HIT, center, Vector2.ONE * radius * 1.5, progress, 8, 4, Vector2(0.5, 0.5), 0.72 * (1.0 - progress))
