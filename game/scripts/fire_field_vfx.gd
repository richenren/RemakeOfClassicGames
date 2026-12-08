extends RefCounted
# A continuous fire sea, not a disk or a stack of individual campfires.
# Damage radius stays circular; the painted edge moves independently of it.
const BASIC_FLOW: Texture2D = preload("res://assets/sprites/fire_basic_flow_frames.png")
# Four ignition cells, then twenty continuous loop cells; two-pixel gutters.
const BASIC_INTRO_FRAMES := 4
const BASIC_INTRO_FPS := 16.0
const BASIC_INTRO_DURATION := 0.25
const BASIC_LOOP_FRAMES := 20
const BASIC_PITCH := 260
const FLAMES: Texture2D = preload("res://assets/sprites/fire_sea_frames.png")
const FLOW: Texture2D = preload("res://assets/sprites/fire_sea_flow_frames.png")
const FRAME_SIZE := Vector2(256.0, 256.0)
const LOOP_FRAMES := 8
const FPS := 12.0
# Transparent atlas padding is included in these sizes.
const BASE_DIAMETER := 2.44
const FLOW_DIAMETER := 1.94

static func frame_region(index: int) -> Rect2:
	return Rect2(Vector2(index % 4, floori(float(index) / 4.0)) * FRAME_SIZE, FRAME_SIZE)

static func frame_index(age: float, phase: int, speed: float = 1.0) -> int:
	return posmod(floori(maxf(age, 0.0) * FPS * speed) + phase, LOOP_FRAMES)

static func basic_frame_index(age: float, seed_value: int) -> int:
	if age < BASIC_INTRO_DURATION:
		return clampi(floori(maxf(age,0.0)*BASIC_INTRO_FPS),0,BASIC_INTRO_FRAMES-1)
	return BASIC_INTRO_FRAMES+posmod(floori((age-BASIC_INTRO_DURATION)*FPS)+posmod(seed_value,BASIC_LOOP_FRAMES),BASIC_LOOP_FRAMES)

static func basic_frame_region(index: int) -> Rect2:
	var i:=clampi(index,0,BASIC_INTRO_FRAMES+BASIC_LOOP_FRAMES-1)
	return Rect2(Vector2(i%6*BASIC_PITCH+2,floori(float(i)/6.0)*BASIC_PITCH+2),FRAME_SIZE)

static func field_rect(center: Vector2, radius: float, overlay: bool = false) -> Rect2:
	var size := Vector2.ONE * radius * (FLOW_DIAMETER if overlay else BASE_DIAMETER)
	return Rect2(center - size * 0.5, size)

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
	var phase := posmod(seed_value, LOOP_FRAMES)
	# Alternate mirrored footprints between concurrent casts; never rotate or
	# breathe the whole field, which would make the damage range appear to move.
	var mirror_x := -1.0 if posmod(seed_value, 2) == 0 else 1.0
	canvas.draw_set_transform(center, 0.0, Vector2(mirror_x, 1.0))
	var base_frame := frame_index(age, phase)
	if evolved:
		canvas.draw_texture_rect_region(FLAMES, field_rect(Vector2.ZERO, radius), frame_region(base_frame), Color(1.0, 1.0, 1.0, fade), false, true)
	else:
		canvas.draw_texture_rect_region(BASIC_FLOW, field_rect(Vector2.ZERO, radius), basic_frame_region(basic_frame_index(age,seed_value)), Color(1.0, 1.0, 1.0, fade), false, true)
	if evolved:
		# Independent golden inner wave loop, on top of the same full flame sea.
		var flow_frame := frame_index(age, phase + 3, 1.15)
		canvas.draw_texture_rect_region(FLOW, field_rect(Vector2.ZERO, radius, true), frame_region(flow_frame), Color(1.0, 1.0, 1.0, fade * 0.94), false, true)
	canvas.draw_set_transform(Vector2.ZERO)
	# No scorch, gray veil or dust. Evolved fire alone gets warm flying sparks.
	if evolved:
		for i in range(12):
			var t := fposmod(age * (0.8 + float(i % 3) * 0.16) + float(i) * 0.381, 1.0)
			var angle := float(i) * 2.399963 + float(phase)
			var anchor := Vector2.from_angle(angle) * radius * sqrt((float(i) + 0.5) / 12.0) * 0.76
			var point := center + anchor + Vector2(sin(angle + t * 3.0) * radius * 0.045, -t * radius * 0.15)
			var alpha := sin(t * PI) * fade * 0.83
			canvas.draw_circle(point, 1.5, Color("#ff8b35", alpha), true, -1.0, true)
			canvas.draw_circle(point, 0.65, Color("#ffe3a0", alpha), true, -1.0, true)
