extends Node2D

const GROUND_AREA = preload("res://scripts/ground_area_vfx.gd")

const FIRE_HIT: Texture2D = preload("res://assets/sprites/fire_hit_frames_v2.png")
const WATER_HIT: Texture2D = preload("res://assets/sprites/water_hit_frames.png")
const WATER_SURFACE: Texture2D = preload("res://assets/sprites/water_ground_rime.png")
const WATER_SURFACE_SHADER = preload("res://shaders/water_ground_surface.gdshader")
const MANOR_GROUND: Texture2D = preload("res://assets/sprites/ruined_manor/ground.webp")
const STEAM: Texture2D = preload("res://assets/sprites/steam_hit_frames.png")
const ICE_STATUS: Texture2D = preload("res://assets/sprites/ice_status_frames.png")
const BURN_STATUS: Texture2D = preload("res://assets/sprites/burn_status_frames.png")
const FRAME_SIZE := Vector2(192.0, 192.0)
const FRAME_COUNT := 8
const STATUS_FPS := 12.0
# Ground-only art; taper around the true hit radius.
const WATER_FIELD_DIAMETER := 2.2
const ICE_ORIGINAL_VISUAL_DURATION := 1.15
const ICE_FADE_START := 0.78

var main_ref
var ground_layer := false
# Reuse one sprite and one independent shader material per allocated slot.
# No per-frame allocation, screen copy or particle nodes; cap matches effect list.
var _water_slots: Array[Sprite2D] = []
const MAX_WATER_FIELDS := 80

static func frame_index(progress: float) -> int:
	return clampi(int(clampf(progress, 0.0, 1.0) * FRAME_COUNT), 0, FRAME_COUNT - 1)

static func frame_region(index: int, columns: int = 4) -> Rect2:
	return Rect2(Vector2(index % columns, floori(float(index) / columns)) * FRAME_SIZE, FRAME_SIZE)

static func status_frame(age: float) -> int:
	return posmod(floori(age * STATUS_FPS), FRAME_COUNT)

static func water_field_rect(center: Vector2, radius: float) -> Rect2:
	var size := Vector2.ONE * radius * WATER_FIELD_DIAMETER
	return Rect2(center - size * 0.5, size)

# Extend only the stable thin-ice stage, retaining the approved formation
# and fade timing in absolute seconds. Basic puddles keep their own timeline.
static func surface_progress(age: float, duration: float, evolved: bool) -> float:
	if not evolved or duration <= ICE_ORIGINAL_VISUAL_DURATION:
		return clampf(age / duration, 0.0, 1.0)
	var fade_duration := ICE_ORIGINAL_VISUAL_DURATION * (1.0 - ICE_FADE_START)
	if age >= duration - fade_duration:
		return clampf(1.0 - (duration - age) / ICE_ORIGINAL_VISUAL_DURATION, ICE_FADE_START, 1.0)
	return minf(age / ICE_ORIGINAL_VISUAL_DURATION, ICE_FADE_START)


func _new_water_slot() -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.texture = WATER_SURFACE
	var material := ShaderMaterial.new()
	material.shader = WATER_SURFACE_SHADER
	material.set_shader_parameter("walkable_mask", main_ref.manor.walkable_mask)
	material.set_shader_parameter("stone_ground", MANOR_GROUND)
	sprite.material = material
	add_child(sprite)
	_water_slots.append(sprite)
	return sprite

func sync_water_fields() -> void:
	if not ground_layer or not is_instance_valid(main_ref):
		return
	var used := 0
	for effect in main_ref.skill_effects:
		var kind := str(effect.get("kind", ""))
		if kind not in ["water_field", "ice_field"] or used >= MAX_WATER_FIELDS:
			continue
		var duration := maxf(0.01, float(effect.get("duration", 0.3)))
		var age := clampf(duration - float(effect.get("time", 0.0)), 0.0, duration)
		var progress := age / duration
		if progress >= 1.0:
			continue
		var center: Vector2 = effect.get("position", Vector2.ZERO)
		var radius := float(effect.get("radius", 32.0))
		var evolved := kind == "ice_field"
		var sprite: Sprite2D = _water_slots[used] if used < _water_slots.size() else _new_water_slot()
		used += 1
		sprite.position = center
		sprite.scale = water_field_rect(center, radius).size / WATER_SURFACE.get_size()
		var material: ShaderMaterial = sprite.material
		material.set_shader_parameter("frozen", evolved)
		material.set_shader_parameter("progress", surface_progress(age, duration, evolved))
		sprite.show()
	for i in range(used, _water_slots.size()):
		_water_slots[i].hide()

func _atlas(texture: Texture2D, center: Vector2, size: Vector2, progress: float, alpha: float = 1.0) -> void:
	draw_texture_rect_region(texture, Rect2(center - size * 0.5, size), frame_region(frame_index(progress)), Color(1, 1, 1, alpha), false, true)

func _draw() -> void:
	if not is_instance_valid(main_ref):
		return
	if not ground_layer:
		for zone in main_ref.fire_zones:
			if not bool(zone.get("evolved_visual",false)):
				continue
			var center: Vector2=zone["position"]
			var radius:=float(zone["radius"])
			var remaining:=float(zone["time"])
			var age:=float(zone["duration"])-remaining
			var fade:=clampf(remaining/0.15,0.0,1.0)
			var phase:=posmod(int(zone["visual_seed"]),8)
			for i in range(12):
				var t:=fposmod(age*(0.8+float(i%3)*0.16)+float(i)*0.381,1.0)
				var angle:=float(i)*2.399963+float(phase)
				var anchor:=Vector2.from_angle(angle)*radius*sqrt((float(i)+0.5)/12.0)*0.76
				if not main_ref.manor.is_free(center+anchor,0.0):
					continue
				var point:=center+anchor+Vector2(sin(angle+t*3.0)*radius*0.045,-t*radius*0.15)
				var alpha:=sin(t*PI)*fade*0.83
				draw_circle(point,1.5,Color("#ff8b35",alpha),true,-1.0,true)
				draw_circle(point,0.65,Color("#ffe3a0",alpha),true,-1.0,true)
	for effect in main_ref.skill_effects:
		var kind := str(effect.get("kind", ""))
		var center: Vector2 = effect.get("position", Vector2.ZERO)
		var radius := float(effect.get("radius", 32.0))
		var duration := maxf(0.01, float(effect.get("duration", 0.3)))
		var progress := clampf(1.0 - float(effect.get("time", 0.0)) / duration, 0.0, 1.0)
		var alpha := 1.0 - smoothstep(0.8, 1.0, progress)
		if ground_layer:
			if kind in ["cold_relic", "cultivation_water"]:
				# Restrained ground-bound feedback; no duplicate fountain/crystal burst.
				var size := Vector2.ONE * radius * (0.95 if kind == "cold_relic" else 1.15)
				draw_texture_rect(WATER_SURFACE, Rect2(center-size*0.5,size), false, Color(0.65,0.82,0.85,alpha*0.3))
			if kind in ["fire", "steam"] and effect.has("area_center"):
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
