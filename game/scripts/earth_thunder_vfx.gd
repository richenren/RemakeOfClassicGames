extends Node2D

const GROUND_AREA = preload("res://scripts/ground_area_vfx.gd")

const EARTH_WARNING: Texture2D = preload("res://assets/sprites/earth_warning_frames.png")
const EARTH_SPIKE: Texture2D = preload("res://assets/sprites/earth_spike_frames.png")
const EARTH_SEAL: Texture2D = preload("res://assets/sprites/earth_seal_frames.png")
const EARTH_HIT: Texture2D = preload("res://assets/sprites/earth_hit_frames.png")
const THUNDER_HIT: Texture2D = preload("res://assets/sprites/thunder_hit_frames.png")
const FRAME_SIZE := Vector2(192.0, 192.0)
const EARTH_WARNING_DURATION := 0.18
const EARTH_HIT_DURATION := 0.32
const CHAIN_STAGGER := 0.025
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
			# Warning/impact footprint always matches the actual radial damage.
			# Only the vertical rock silhouette uses its artistic pivot.
			var ground := center
			match kind:
				"earth_telegraph":
					GROUND_AREA.draw_footprint(self, ground, radius, Color("#8b704c", 0.18), Color("#b39a72", 0.72))
					_atlas(EARTH_WARNING, ground, Vector2.ONE * radius * 2.0, progress, 4, 2, Vector2(0.5, 0.5))
				"earth_spike", "earth_seal":
					var texture := EARTH_SEAL if kind == "earth_seal" else EARTH_SPIKE
					var size := Vector2(radius * 2.0, clampf(radius * 1.4, 96.0, 180.0))
					var branch := str(effect.get("visual_branch", ""))
					if kind == "earth_spike":
						if branch == "earthspike":
							size *= Vector2(0.94, 1.15)
						elif branch == "mountain":
							size *= Vector2(1.04, 0.93)
					# The circular ground footprint is separate from the upright rock silhouettes.
					var fade := 1.0 - smoothstep(0.76, 1.0, progress)
					GROUND_AREA.draw_footprint(self, ground, radius, Color("#70543d", fade * 0.22), Color("#aa8b62", fade * 0.5))
					_atlas(texture, ground, size, progress, 8, 4, Vector2(0.5, 0.73), fade)
				"formation_seal":
					_atlas(EARTH_WARNING, ground, Vector2.ONE * radius * 1.8, 1.0, 4, 2, Vector2(0.5, 0.5), 0.62 * (1.0 - progress))
		else:
			match kind:
				"lightning_chain":
					var start: Vector2 = effect.get("from", center)
					var end: Vector2 = effect.get("to", center)
					_draw_bolt(start, end, age, duration)
				"lightning", "five_thunder", "cultivation_thunder", "thunder_seal":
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
