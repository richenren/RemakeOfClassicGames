extends Node2D

const GROUND_AREA = preload("res://scripts/ground_area_vfx.gd")

const FIRE_HIT: Texture2D = preload("res://assets/sprites/fire_hit_frames_v2.png")
const WATER_HIT: Texture2D = preload("res://assets/sprites/water_hit_frames.png")
const BASIC_WATER_FLOW: Texture2D = preload("res://assets/sprites/water_basic_flow_frames.png")
const BASIC_FLOW_FRAME_SIZE := Vector2(240, 240)
const BASIC_FLOW_PITCH := 244
const BASIC_FLOW_COUNT := 32
const BASIC_FLOW_COLUMNS := 8
const WATER_FIELD: Texture2D = preload("res://assets/sprites/water_vortex_flow.png")
const WATER_FLOW_SHADER: Shader = preload("res://shaders/water_vortex.gdshader")
const ICE_FIELD: Texture2D = preload("res://assets/sprites/ice_crystal_overlay_frames.png")
const STEAM: Texture2D = preload("res://assets/sprites/steam_hit_frames.png")
const ICE_STATUS: Texture2D = preload("res://assets/sprites/ice_status_frames.png")
const BURN_STATUS: Texture2D = preload("res://assets/sprites/burn_status_frames.png")
const FRAME_SIZE := Vector2(192.0, 192.0)
const FRAME_COUNT := 8
const STATUS_FPS := 12.0
# Art padding gives the warped current irregular tips near the damage radius.
const WATER_FIELD_DIAMETER := 2.48
const ICE_OVERLAY_DIAMETER := 2.16

var main_ref
var ground_layer := false
# Reuse one sprite/material per simultaneous field. No particles or material
# instances allocated every frame. The max matches the transient effect cap.
var _water_slots: Array[Sprite2D] = []
const MAX_WATER_FIELDS := 80

static func frame_index(progress: float) -> int:
	return clampi(int(clampf(progress, 0.0, 1.0) * FRAME_COUNT), 0, FRAME_COUNT - 1)

static func frame_region(index: int, columns: int = 4) -> Rect2:
	return Rect2(Vector2(index % columns, floori(float(index) / columns)) * FRAME_SIZE, FRAME_SIZE)

static func status_frame(age: float) -> int:
	return posmod(floori(age * STATUS_FPS), FRAME_COUNT)

static func water_field_rect(center: Vector2, radius: float, overlay: bool = false) -> Rect2:
	var size := Vector2.ONE * radius * (ICE_OVERLAY_DIAMETER if overlay else WATER_FIELD_DIAMETER)
	return Rect2(center - size * 0.5, size)

static func basic_flow_frame_index(progress: float) -> int:
	return clampi(int(clampf(progress, 0.0, 1.0) * BASIC_FLOW_COUNT), 0, BASIC_FLOW_COUNT - 1)

static func basic_flow_region(index: int) -> Rect2:
	return Rect2(Vector2(index % BASIC_FLOW_COLUMNS, floori(float(index) / BASIC_FLOW_COLUMNS)) * BASIC_FLOW_PITCH + Vector2(2, 2), BASIC_FLOW_FRAME_SIZE)

static func basic_flow_alpha(progress: float) -> float:
	# Retain the initial explosive frame and fade only during the last quarter.
	return (1.0 - smoothstep(0.77, 1.0, progress))

static func water_flow_spin(age: float, normalized_radius: float) -> float:
	# Keep in sync with the shader's differential angular speed.
	return age * (0.72 + 2.45 * (1.0 - smoothstep(0.06, 0.95, normalized_radius)))

func _new_water_slot() -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = WATER_FIELD
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var shader_material := ShaderMaterial.new()
	shader_material.shader = WATER_FLOW_SHADER
	if is_instance_valid(main_ref.manor) and main_ref.manor.walkable_mask!=null:
		shader_material.set_shader_parameter("walkable_mask",main_ref.manor.walkable_mask)
		shader_material.set_shader_parameter("use_world_mask",true)
	sprite.material = shader_material
	sprite.set_meta("vortex_material", shader_material)
	sprite.region_filter_clip_enabled = true
	add_child(sprite)
	var ice := Sprite2D.new()
	ice.name = "IceCrystals"
	ice.texture = ICE_FIELD
	ice.region_enabled = true
	ice.region_filter_clip_enabled = true
	ice.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# Sibling z order relative to the water, still below enemy sprites.
	ice.z_index = 1
	if is_instance_valid(main_ref.manor):
		ice.material = main_ref.manor.ground_mask_material
	add_child(ice)
	sprite.set_meta("ice", ice)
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
		var alpha := smoothstep(0.0, 0.075, age) * (1.0 - smoothstep(0.8, 1.0, progress))
		var center: Vector2 = effect.get("position", Vector2.ZERO)
		var radius := float(effect.get("radius", 32.0))
		var evolved := kind == "ice_field"
		var sprite: Sprite2D = _water_slots[used] if used < _water_slots.size() else _new_water_slot()
		used += 1
		sprite.visible = true
		sprite.position = center
		var ice: Sprite2D = sprite.get_meta("ice")
		ice.visible = evolved
		if evolved:
			# The evolved spell keeps its original animated vortex and crystals.
			sprite.texture = WATER_FIELD
			sprite.region_enabled = false
			sprite.modulate = Color.WHITE
			sprite.material = sprite.get_meta("vortex_material")
			sprite.scale = water_field_rect(center, radius).size / WATER_FIELD.get_size()
			var mat := sprite.material as ShaderMaterial
			mat.set_shader_parameter("age", age)
			mat.set_shader_parameter("opacity", alpha)
			mat.set_shader_parameter("phase", float(posmod(hash(center), 1000)) * TAU / 1000.0)
			mat.set_shader_parameter("frozen", 1.0)
			ice.position = center
			ice.scale = water_field_rect(center, radius, true).size / FRAME_SIZE
			ice.region_rect = frame_region(frame_index(progress))
			ice.modulate.a = alpha
		else:
			# A single shared atlas; both kinds reuse the same bounded slot pool.
			sprite.texture = BASIC_WATER_FLOW
			sprite.region_enabled = true
			sprite.region_rect = basic_flow_region(basic_flow_frame_index(progress))
			sprite.scale = water_field_rect(center, radius).size / BASIC_FLOW_FRAME_SIZE
			sprite.modulate = Color(1, 1, 1, basic_flow_alpha(progress))
			sprite.material = main_ref.manor.ground_mask_material if is_instance_valid(main_ref.manor) else null
	for i in range(used, _water_slots.size()):
		_water_slots[i].hide()
		var ice: Sprite2D = _water_slots[i].get_meta("ice")
		ice.hide()

# Deterministic, staggered droplets follow the flow then fall under gravity.
# Purely visual; no consume gameplay RNG or alter status/damage.
static func spray_sample(center: Vector2, radius: float, age: float, index: int) -> Dictionary:
	var seed := float(posmod(hash(center), 997)) / 997.0 * TAU
	var life := fposmod(age * 2.4 + float(index) * 0.618, 1.0)
	var r := radius * (0.27 + 0.56 * fposmod(float(index) * 0.382 + seed, 1.0))
	var theta := seed + float(index) * 2.39996 + water_flow_spin(age, r / radius)
	var launch := center + Vector2.from_angle(theta) * r
	var tangent := Vector2.from_angle(theta + PI * 0.5)
	var ground := launch + tangent * (life * radius * 0.12)
	var height := sin(life * PI) * radius * (0.035 + 0.035 * (index % 3))
	return {"point": ground - Vector2(0.0, height), "ground": ground, "life": life}

func _draw_water_spray(center: Vector2, radius: float, age: float, alpha: float) -> void:
	for i in range(16):
		var sample := spray_sample(center, radius, age, i)
		var point: Vector2 = sample["point"]
		var life: float = sample["life"]
		var strength := alpha * sin(life * PI) * 0.72
		var size := (0.8 + float(i % 3) * 0.26) * clampf(radius / 85.0, 0.8, 1.35)
		draw_circle(point, size, Color("#c2e4e9", strength), true, -1.0, true)
		if life > 0.86:
			var foot: Vector2 = sample["ground"]
			draw_line(foot - Vector2(size * 1.4, 0), foot + Vector2(size * 1.4, 0), Color("#b4dce3", alpha * (1.0 - life)), 1.0, true)
	# Brief contact splashes at feet of living targets inside this field.
	var contacts := 0
	for enemy in main_ref.enemies:
		if not is_instance_valid(enemy) or enemy.hp <= 0.0 or enemy.position.distance_to(center) > radius:
			continue
		var size: Vector2 = enemy._sprite_draw_size_for_kind(enemy.kind)
		var feet: Vector2 = enemy.position + Vector2(0.0, size.y * 0.40)
		var p := fposmod(age * 2.0 + float(posmod(enemy.get_instance_id(), 100)) / 100.0, 1.0)
		_atlas(WATER_HIT, feet, Vector2(23.0, 17.0), p, alpha * 0.52 * sin(p * PI))
		contacts += 1
		if contacts >= 8:
			break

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
			if kind in ["fire", "steam"] and effect.has("area_center"):
				var area_center: Vector2 = effect["area_center"]
				var tint := Color("#b9c4bd") if kind == "steam" else Color("#e68a36")
				GROUND_AREA.draw_footprint(self, area_center, radius, Color(tint, alpha * 0.10), Color(tint, alpha * 0.38))
		else:
			match kind:
				"ice_field":
					_draw_water_spray(center, radius, progress * duration, alpha * smoothstep(0.0, 0.075, progress * duration))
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
