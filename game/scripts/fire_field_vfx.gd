extends RefCounted
# Persistent fire is a collection of independently animated low flame clusters.
# The circular radius belongs to gameplay; no disk, border or geometric mask is drawn.
const FLAMES: Texture2D = preload("res://assets/sprites/fire_cluster_frames.png")
const FLOW: Texture2D = preload("res://assets/sprites/fire_flow_frames.png")
const SCORCH: Texture2D = preload("res://assets/sprites/fire_scorch_overlay.png")
const FRAME_SIZE := Vector2(192.0, 192.0)
const LOOP_FRAMES := 8
const FPS := 12.0
const NORMAL_CLUSTERS := 28
const EVOLVED_CLUSTERS := 34
const EVOLVED_STREAMS := 4
const GOLDEN_ANGLE := 2.399963229728653

static func frame_region(index: int) -> Rect2:
	return Rect2(Vector2(index % 4, floori(float(index) / 4.0)) * FRAME_SIZE, FRAME_SIZE)

static func frame_index(age: float, phase: int, speed: float = 1.0, variant: int = 0) -> int:
	return variant * LOOP_FRAMES + posmod(floori(maxf(age, 0.0) * FPS * speed) + phase, LOOP_FRAMES)

static func cluster_layout(seed_value: int, evolved: bool) -> Array[Dictionary]:
	# Local seeded RNG never perturbs combat RNG. Generate once at zone creation.
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	var count := EVOLVED_CLUSTERS if evolved else NORMAL_CLUSTERS
	var layout: Array[Dictionary] = []
	var angle_offset := random.randf_range(0.0, TAU)
	for i in range(count):
		# Equal-area distribution, with bounded jitter. No grid, ring or T-shaped group.
		var radial := sqrt((float(i) + 0.25) / float(count)) * 0.88
		if i == 0:
			radial = 0.06
		var angle := angle_offset + float(i) * GOLDEN_ANGLE + random.randf_range(-0.21, 0.21)
		var offset := Vector2.from_angle(angle) * radial
		var edge_scale := lerpf(1.0, 0.67, smoothstep(0.55, 0.88, radial))
		var size := random.randf_range(0.47, 0.68) * edge_scale
		layout.append({
			"offset": offset,
			"size": size,
			"height": random.randf_range(0.92, 1.17),
			"phase": (i * 3 + random.randi_range(0, 3)) % LOOP_FRAMES,
			"speed": random.randf_range(0.88, 1.15),
			"variant": i % 2,
			"alpha": lerpf(0.98, 0.72, smoothstep(0.56, 0.88, radial)),
			"flip": random.randf() < 0.5
		})
	return layout

static func flow_layout(seed_value: int) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ 0x229AB
	var rotation := rng.randf_range(0.0, TAU)
	var layout: Array[Dictionary] = []
	for i in range(EVOLVED_STREAMS):
		var angle := rotation + TAU * float(i) / float(EVOLVED_STREAMS) + rng.randf_range(-0.20, 0.20)
		layout.append({"offset": Vector2.from_angle(angle) * rng.randf_range(0.25, 0.37),
			"rotation": angle + PI * 0.5, "phase": i * 2, "speed": rng.randf_range(0.9, 1.13)})
	return layout

static func draw_zone(canvas: CanvasItem, zone: Dictionary) -> void:
	var center: Vector2 = zone.get("position", Vector2.ZERO)
	var radius := float(zone.get("radius", 78.0))
	var remaining := float(zone.get("time", 0.0))
	if remaining <= 0.0 or radius <= 0.0:
		return
	var age := maxf(0.0, float(zone.get("duration", 3.0)) - remaining)
	var evolved := bool(zone.get("evolved_visual", false))
	var seed_value := int(zone.get("visual_seed", hash(center)))
	var fade := clampf(remaining / 0.15, 0.0, 1.0)
	var layout: Array = zone.get("visual_clusters", [])
	if layout.is_empty():
		layout = cluster_layout(seed_value, evolved)
	# One translucent irregular scorch overlay, never an opaque circle.
	var scorch_size := Vector2.ONE * radius * 1.98
	canvas.draw_texture_rect(SCORCH, Rect2(center - scorch_size * 0.5, scorch_size), false, Color(1.0, 1.0, 1.0, fade * (0.72 if evolved else 0.62)))
	if evolved:
		var streams: Array = zone.get("visual_streams", [])
		if streams.is_empty():
			streams = flow_layout(seed_value)
		for stream in streams:
			var offset: Vector2 = stream["offset"]
			var angle := float(stream["rotation"])
			var index := frame_index(age, int(stream["phase"]), float(stream["speed"]))
			var size := Vector2(radius * 1.30, radius * 0.96)
			# Curved, broken local streams; slow sway, not a rotating perimeter ring.
			var sway := sin(age * 2.4 + float(stream["phase"])) * 0.09
			canvas.draw_set_transform(center + offset * radius, angle + sway)
			canvas.draw_texture_rect_region(FLOW, Rect2(-size * 0.5, size), frame_region(index), Color(1.0, 1.0, 1.0, fade * 0.91), false, true)
		canvas.draw_set_transform(Vector2.ZERO)
	for flame in layout:
		var offset: Vector2 = flame["offset"]
		var anchor := center + offset * radius
		var width := radius * float(flame["size"])
		var size := Vector2(width, width * float(flame["height"]))
		var index := frame_index(age, int(flame["phase"]), float(flame["speed"]), int(flame["variant"]))
		# All anchors remain fixed. Slight upward art offset keeps toes clear.
		var rect := Rect2(anchor - Vector2(size.x * 0.5, size.y * 0.62), size)
		# Mirror around the local pivot to avoid repeated silhouettes.
		if bool(flame["flip"]):
			canvas.draw_set_transform(anchor, 0.0, Vector2(-1.0, 1.0))
			rect.position -= anchor
		canvas.draw_texture_rect_region(FLAMES, rect, frame_region(index), Color(1.0, 1.0, 1.0, fade * float(flame["alpha"])), false, true)
		if bool(flame["flip"]):
			canvas.draw_set_transform(Vector2.ZERO)
	# Sparse independently drifting embers, with no expensive per-particle nodes.
	for i in range(0, layout.size(), 2):
		var flame: Dictionary = layout[i]
		var offset: Vector2 = flame["offset"]
		var phase := fposmod(age * (0.7 + float(i % 3) * 0.16) + float(i) * 0.381, 1.0)
		var point := center + offset * radius + Vector2(sin(float(i) * 2.1 + phase * 4.0) * radius * 0.035, -phase * radius * 0.14)
		var alpha := sin(phase * PI) * fade * 0.75
		canvas.draw_circle(point, 1.5 if evolved else 1.15, Color("#ff8b35", alpha), true, -1.0, true)
		canvas.draw_circle(point, 0.6, Color("#ffe3a0", alpha), true, -1.0, true)
