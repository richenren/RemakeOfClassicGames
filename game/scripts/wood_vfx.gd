extends Node2D
## Ground ribbons and actor-space coils are driven by the same combat timeline.
const STRIP: Texture2D = preload("res://assets/sprites/wood_vine_strip.png")
const SEED: Texture2D = preload("res://assets/sprites/wood_seed.png")
const LEAF: Texture2D = preload("res://assets/sprites/wood_leaf.png")
const ICON: Texture2D = preload("res://assets/sprites/wood_vine_icon.png")
const FADE_TIME := 0.28
const MAX_VINES := 24
var main_ref
var ground_layer := true

static func growth_path(origin: Vector2, destination: Vector2, progress: float, seed: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var difference := destination - origin
	var lateral := difference.normalized().orthogonal()
	var length := difference.length()
	var steps := maxi(2, ceili(length * clampf(progress, 0.0, 1.0) / 8.0))
	for i in range(steps + 1):
		var t := float(i) / float(steps) * clampf(progress, 0.0, 1.0)
		var bend := sin(t * PI) * (sin(t * TAU * 1.65 + seed) * minf(25.0, length * 0.17) + sin(t * TAU * 3.0 + seed * 0.6) * 4.0)
		points.append(origin + difference * t + lateral * bend)
	return points

func _draw() -> void:
	if not is_instance_valid(main_ref):
		return
	var drawn_roots: Array[Vector2] = []
	for vine in main_ref.wood_vines:
		var age := float(vine["age"])
		if age < 0.0:
			continue
		var grow := float(vine["grow"])
		var bound := float(vine["bound"])
		var fading := clampf(float(vine.get("fade", 0.0)) / FADE_TIME, 0.0, 1.0)
		var alpha := 1.0 - fading
		var origin: Vector2 = vine["origin"]
		var contact: Vector2 = vine["foot"]
		var size: Vector2 = vine["size"]
		var evolved := bool(vine["evolved"])
		var tightening := clampf((age - grow - 0.14) / maxf(0.1, bound * 0.55), 0.0, 1.0)
		var width := (10.0 if evolved else 7.5) * lerpf(1.0, 1.15, tightening) * lerpf(1.0, 0.65, fading)
		var growth := clampf(age / grow, 0.0, 1.0)
		var tint := Color(1.13, 1.19, 0.90, alpha)
		if fading > 0.0:
			tint = Color(0.82, 0.73, 0.48, alpha)
		if ground_layer:
			var points := growth_path(origin, contact, growth, float(vine["seed"]) + age * 0.7)
			if points.size() > 1:
				var shadow := PackedVector2Array()
				for p in points:
					shadow.append(p + Vector2(1.5, 3.0))
				draw_polyline(shadow, Color(0.02, 0.03, 0.01, alpha * 0.52), width + 3.0, true)
				_draw_ribbon(points, width, tint, true)
				for i in range(4, points.size(), 5):
					var angle := (points[i] - points[i - 1]).angle() + (0.9 if i % 2 == 0 else -0.9)
					_draw_leaf(points[i], angle, 12.0 if evolved else 9.0, alpha)
				if growth < 1.0 and points.size() > 2:
					_draw_leaf(points[-1], (points[-1] - points[-2]).angle() + PI * 0.5, 16.0, alpha)
			var seed_size := Vector2(28, 26) * (1.24 if evolved else 1.0) * lerpf(0.45, 1.0, minf(age / 0.12, 1.0))
			if not drawn_roots.has(origin):
				draw_texture_rect(SEED, Rect2(origin - seed_size * Vector2(0.5, 0.78), seed_size), false, tint)
				drawn_roots.append(origin)
		if age >= grow and bool(vine["hit"]):
			var wrap_progress := clampf((age - grow) / 0.14, 0.0, 1.0)
			# A projected helix around the actual actor; back half is below actors,
			# front half overlays clothing. Never a screen-space circular border.
			var coil_radius := size.x * 0.31 * lerpf(1.08, 0.84, tightening)
			var height := size.y * 0.62 * lerpf(1.0, 0.94, tightening)
			var total := 2.2 * TAU * wrap_progress
			for turn in range(5):
				var start := float(turn) * PI
				if start >= total:
					break
				var front := turn % 2 == 0
				if front == ground_layer:
					continue
				var end := minf(start + PI, total)
				var coil := PackedVector2Array()
				for j in range(13):
					var theta := lerpf(start, end, float(j) / 12.0)
					var h := theta / (2.2 * TAU)
					coil.append(contact + Vector2(cos(theta) * coil_radius * (1.0 - h * 0.22) * minf(theta / 0.8, 1.0), -height * h + sin(theta) * 5.5))
				_draw_ribbon(coil, width * 0.92, tint, false)
				if front and coil.size() > 3:
					_draw_leaf(coil[6], -0.7 + turn * 0.3 + sin(age * 9.0 + turn) * 0.14, 12.0, alpha)
			if not ground_layer:
				var pulse := maxf(0.0, 1.0 - absf(age - grow - 0.06) / 0.13)
				pulse = maxf(pulse, maxf(0.0, 1.0 - absf(age - grow - bound * 0.55) / 0.10))
				for i in range(5):
					var phase := float(i) * TAU / 5.0
					var p := contact + Vector2(cos(phase) * coil_radius, -height * (0.2 + float(i) * 0.12))
					draw_circle(p, 2.1 * pulse, Color(0.69, 0.94, 0.35, pulse * alpha * 0.7))
		if not ground_layer and fading > 0.0:
			for i in range(3):
				var phase := float(i) * 2.4 + float(vine["seed"])
				_draw_leaf(contact + Vector2(cos(phase) * fading * 22.0, -size.y * 0.3 + sin(phase) * fading * 18.0), phase + fading * 2.0, 8.0, alpha)

func _draw_ribbon(points: PackedVector2Array, width: float, tint: Color, taper: bool) -> void:
	var distance := 0.0
	for i in range(1, points.size()):
		var a := points[i - 1]
		var b := points[i]
		var length := a.distance_to(b)
		if length < 0.01:
			continue
		var thickness := width * (lerpf(1.0, 0.50, float(i) / float(points.size())) if taper else 1.0)
		var tex_width := STRIP.get_width()
		var source_x := fposmod(distance * 2.0, float(tex_width) - 32.0)
		var source_length := minf(length * 2.0 + 3.0, float(tex_width) - source_x)
		draw_set_transform(a, (b - a).angle(), Vector2.ONE)
		draw_texture_rect_region(STRIP, Rect2(-0.7, -thickness * 0.5, length + 1.4, thickness), Rect2(source_x, 0, source_length, STRIP.get_height()), tint, false)
		distance += length
	draw_set_transform(Vector2.ZERO)

func _draw_leaf(center: Vector2, angle: float, size: float, alpha: float) -> void:
	draw_set_transform(center, angle, Vector2.ONE)
	draw_texture_rect(LEAF, Rect2(Vector2(-size * 0.25, -size * 0.65), Vector2(size, size)), false, Color(1.12, 1.25, 0.90, alpha))
	draw_set_transform(Vector2.ZERO)
