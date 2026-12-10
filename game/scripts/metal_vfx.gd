extends Node2D

# One isolated alpha atlas drives normal contacts, returning hits and evolved slashes.
const IMPACT_TEXTURE: Texture2D = preload("res://assets/sprites/metal_blade_impact_frames.png")
const FRAME_SIZE := Vector2(192.0, 192.0)
const FRAME_COUNT := 8
const IMPACT_DURATION := 0.28
const EVOLVED_DURATION := 0.45
const SECOND_STRIKE_DELAY := 0.16
# The painted crescent's brightest edge is right of its cell center.
const IMPACT_PIVOT := Vector2(0.67, 0.5)

var main_ref

static func frame_index(progress: float) -> int:
	return clampi(int(clampf(progress, 0.0, 1.0) * FRAME_COUNT), 0, FRAME_COUNT - 1)

static func frame_region(index: int) -> Rect2:
	var frame := clampi(index, 0, FRAME_COUNT - 1)
	return Rect2(Vector2(frame % 4, floori(float(frame) / 4.0)) * FRAME_SIZE, FRAME_SIZE)

func _draw_slash(center: Vector2, radius: float, angle: float, age: float, opacity: float = 1.0) -> void:
	if age < 0.0 or age >= IMPACT_DURATION:
		return
	var size := Vector2.ONE * radius * 3.4
	draw_set_transform(center, angle, Vector2.ONE)
	draw_texture_rect_region(IMPACT_TEXTURE, Rect2(-size * IMPACT_PIVOT, size), frame_region(frame_index(age / IMPACT_DURATION)), Color(1.0, 1.0, 1.0, opacity), false, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw() -> void:
	if not is_instance_valid(main_ref):
		return
	for effect in main_ref.skill_effects:
		var kind := str(effect.get("kind", ""))
		if kind not in ["metal_impact", "slash", "golden_sword_array"]:
			continue
		var center: Vector2 = effect.get("position", Vector2.ZERO)
		var duration := maxf(0.01, float(effect.get("duration", IMPACT_DURATION)))
		var age := clampf(duration - float(effect.get("time", 0.0)), 0.0, duration)
		var radius := float(effect.get("radius", 25.0))
		var angle := float(effect.get("angle", 0.0))
		if kind == "golden_sword_array":
			# Both strokes use the same painted appearance, but different timing and angles.
			_draw_slash(center, radius * 0.88, angle - 0.64, age, 0.92)
			_draw_slash(center, radius * 0.88, angle + 0.76, age - SECOND_STRIKE_DELAY, 0.92)
		else:
			_draw_slash(center, radius, angle, age / duration * IMPACT_DURATION, 0.94)
