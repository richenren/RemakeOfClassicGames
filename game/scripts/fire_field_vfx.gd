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
const EVOLVED_INTRO_FRAMES := 10
const EVOLVED_INTRO_DURATION := 10.0 / 12.0
const EVOLVED_FLOW: Texture2D = preload("res://assets/sprites/fire_evolved_flow_frames.png")
const FRAME_SIZE := Vector2(256.0, 256.0)
const FPS := 12.0
# Transparent atlas padding is included in these sizes.
const BASE_DIAMETER := 2.44

static func basic_frame_index(age: float, seed_value: int) -> int:
	if age < BASIC_INTRO_DURATION:
		return clampi(floori(maxf(age,0.0)*BASIC_INTRO_FPS),0,BASIC_INTRO_FRAMES-1)
	return BASIC_INTRO_FRAMES+posmod(floori((age-BASIC_INTRO_DURATION)*FPS)+posmod(seed_value,BASIC_LOOP_FRAMES),BASIC_LOOP_FRAMES)

static func basic_frame_region(index: int) -> Rect2:
	var i:=clampi(index,0,BASIC_INTRO_FRAMES+BASIC_LOOP_FRAMES-1)
	return Rect2(Vector2(i%6*BASIC_PITCH+2,floori(float(i)/6.0)*BASIC_PITCH+2),FRAME_SIZE)

# Keep the eight talisman glyphs upright: no reflection or rigid rotation.
static func evolved_frame_index(age: float) -> int:
	if age < EVOLVED_INTRO_DURATION:
		return clampi(floori(maxf(age,0.0)*FPS),0,EVOLVED_INTRO_FRAMES-1)
	return EVOLVED_INTRO_FRAMES+posmod(floori((age-EVOLVED_INTRO_DURATION)*FPS),BASIC_LOOP_FRAMES)

static func evolved_frame_region(index: int) -> Rect2:
	var i:=clampi(index,0,EVOLVED_INTRO_FRAMES+BASIC_LOOP_FRAMES-1)
	return Rect2(Vector2(i%6*BASIC_PITCH+2,floori(float(i)/6.0)*BASIC_PITCH+2),FRAME_SIZE)

static func field_rect(center: Vector2, radius: float) -> Rect2:
	var size := Vector2.ONE * radius * BASE_DIAMETER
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
	var mirror_x := -1.0 if not evolved and posmod(seed_value, 2) == 0 else 1.0
	canvas.draw_set_transform(center, 0.0, Vector2(mirror_x, 1.0))
	var frame := evolved_frame_index(age) if evolved else basic_frame_index(age,seed_value)
	var atlas := EVOLVED_FLOW if evolved else BASIC_FLOW
	var region := evolved_frame_region(frame) if evolved else basic_frame_region(frame)
	if evolved: fade *= clampf(age/0.08,0.0,1.0)
	canvas.draw_texture_rect_region(atlas,field_rect(Vector2.ZERO,radius),region,Color(1,1,1,fade),false,true)
	canvas.draw_set_transform(Vector2.ZERO)
