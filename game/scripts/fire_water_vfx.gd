extends Node2D

const GROUND_AREA = preload("res://scripts/ground_area_vfx.gd")

const FIRE_HIT: Texture2D = preload("res://assets/sprites/fire_hit_frames_v2.png")
const WATER_HIT: Texture2D = preload("res://assets/sprites/water_hit_frames.png")
const WATER_FIELD: Texture2D = preload("res://assets/sprites/water_current_frames.png")
const ICE_FIELD: Texture2D = preload("res://assets/sprites/ice_crystal_overlay_frames.png")
const STEAM: Texture2D = preload("res://assets/sprites/steam_hit_frames.png")
const ICE_STATUS: Texture2D = preload("res://assets/sprites/ice_status_frames.png")
const BURN_STATUS: Texture2D = preload("res://assets/sprites/burn_status_frames.png")
const FRAME_SIZE := Vector2(192.0, 192.0)
const FRAME_COUNT := 8
const STATUS_FPS := 12.0
# Art padding is included. The visible water footprint is approximately the
# original damage diameter, with soft irregular rivulets instead of a ring.
const WATER_FIELD_DIAMETER := 2.38
const ICE_OVERLAY_DIAMETER := 2.16

var main_ref
var ground_layer := false

static func frame_index(progress: float) -> int:
	return clampi(int(clampf(progress, 0.0, 1.0) * FRAME_COUNT), 0, FRAME_COUNT - 1)

static func frame_region(index: int, columns: int = 4) -> Rect2:
	return Rect2(Vector2(index % columns, floori(float(index) / columns)) * FRAME_SIZE, FRAME_SIZE)

static func status_frame(age: float) -> int:
	return posmod(floori(age * STATUS_FPS), FRAME_COUNT)

static func water_field_rect(center: Vector2, radius: float, overlay: bool = false) -> Rect2:
	var size := Vector2.ONE * radius * (ICE_OVERLAY_DIAMETER if overlay else WATER_FIELD_DIAMETER)
	return Rect2(center - size * 0.5, size)

static func water_field_frame(age: float, center: Vector2) -> int:
	# Loop the water movement independently from the one-shot ice growth.
	return posmod(floori(maxf(age, 0.0) * STATUS_FPS) + posmod(hash(center), FRAME_COUNT), FRAME_COUNT)

func _atlas(texture: Texture2D, center: Vector2, size: Vector2, progress: float, alpha: float = 1.0) -> void:
	draw_texture_rect_region(texture, Rect2(center - size * 0.5, size), frame_region(frame_index(progress)), Color(1, 1, 1, alpha), false, true)

func _draw() -> void:
	if not is_instance_valid(main_ref):
		return
	for effect in main_ref.skill_effects:
		var kind := str(effect.get("kind", ""))
		var center: Vector2 = effect.get("position", Vector2.ZERO)
		var radius := float(effect.get("radius", 32.0))
		var duration := maxf(0.01, float(effect.get("duration", 0.3)))
		var progress := clampf(1.0 - float(effect.get("time", 0.0)) / duration, 0.0, 1.0)
		var alpha := 1.0 - smoothstep(0.8, 1.0, progress)
		if ground_layer:
			if kind in ["water_field", "ice_field"]:
				# The radial damage has already resolved. Use a translucent,
				# flowing organic texture only; no colored fill or outline.
				var age := progress * duration
				draw_texture_rect_region(WATER_FIELD, water_field_rect(center, radius), frame_region(water_field_frame(age, center)), Color(1, 1, 1, alpha), false, true)
				if kind == "ice_field":
					# Independent one-shot crystallization on top of the same current.
					draw_texture_rect_region(ICE_FIELD, water_field_rect(center, radius, true), frame_region(frame_index(progress)), Color(1, 1, 1, alpha), false, true)
			elif kind in ["fire", "steam"] and effect.has("area_center"):
				var area_center: Vector2 = effect["area_center"]
				var tint := Color("#b9c4bd") if kind == "steam" else Color("#e68a36")
				GROUND_AREA.draw_footprint(self, area_center, radius, Color(tint, alpha * 0.10), Color(tint, alpha * 0.38))
		else:
			match kind:
				"fire", "heavenfire_impact":
					var size := radius * (2.45 if kind == "heavenfire_impact" else 2.05)
					_atlas(FIRE_HIT, center, Vector2.ONE * size, progress, alpha)
				"water_splash", "water":
					_atlas(WATER_HIT, center, Vector2(radius * 2.25, radius * 1.65), progress, alpha)
				"ice_splash", "ice":
					_atlas(ICE_STATUS, center, Vector2(radius * 1.65, radius * 1.25), progress, alpha * 0.9)
				"steam":
					_atlas(STEAM, center, Vector2.ONE * radius * 1.9, progress, alpha * 0.8)
				"cultivation_fire", "talisman_seal":
					_atlas(FIRE_HIT, center, Vector2.ONE * radius * 1.35, progress, alpha * 0.65)
				"cultivation_water", "cold_relic":
					var texture := ICE_STATUS if kind == "cold_relic" else WATER_HIT
					_atlas(texture, center, Vector2.ONE * radius * 1.45, progress, alpha * 0.7)
