extends Node2D

const BOSS_COMBAT = preload("res://scripts/boss_combat.gd")
const FIRE_WATER_STATUS = preload("res://scripts/fire_water_vfx.gd")

const BOSS_PHASE1_FRAMES: SpriteFrames = preload("res://assets/sprites/enemy_boss_phase1_frames.tres")
const BOSS_PHASE2_FRAMES: SpriteFrames = preload("res://assets/sprites/enemy_boss_phase2_frames.tres")
const ARMORED_FRAMES: SpriteFrames = preload("res://assets/sprites/enemy_armored_frames.tres")
const JUMPER_FRAMES: SpriteFrames = preload("res://assets/sprites/enemy_jumper_frames.tres")
const WALKER_FRAMES: SpriteFrames = preload("res://assets/sprites/enemy_walker_frames.tres")
const ENEMY_FRAME_SIZE := 192.0
const ENEMY_FRAME_FOOT_Y := 180.0
const ENEMY_FRAME_BODY_HEIGHT := 170.0
const WALKER_IDLE_TEXTURE: Texture2D = preload("res://assets/sprites/enemy_walker.svg")
const WALKER_WALK_TEXTURE: Texture2D = preload("res://assets/sprites/enemy_walker_walk.svg")
const JUMPER_TEXTURE: Texture2D = preload("res://assets/sprites/enemy_jumper.svg")
const ARMORED_IDLE_TEXTURE: Texture2D = preload("res://assets/sprites/enemy_armored.svg")
const ARMORED_WALK_TEXTURE: Texture2D = preload("res://assets/sprites/enemy_armored_walk.svg")
const BOSS_IDLE_TEXTURE: Texture2D = preload("res://assets/sprites/enemy_boss.svg")
const BOSS_WALK_TEXTURE: Texture2D = preload("res://assets/sprites/enemy_boss_walk.svg")
const BOSS_PHASE2_TEXTURE: Texture2D = preload("res://assets/sprites/enemy_boss_phase2.svg")
const ENEMY_CONCEPT_ATLAS: Texture2D = preload("res://assets/sprites/enemy_concept_atlas.webp")
const WALKER_DRAW_SIZE := Vector2(56.0, 76.0)
const JUMPER_DRAW_SIZE := Vector2(56.0, 64.0)
const ARMORED_DRAW_SIZE := Vector2(62.0, 80.0)
const BOSS_DRAW_SIZE := Vector2(96.0, 116.0)

var manor
var nav_waypoint := Vector2.INF
var nav_repath_time := 0.0
var spawn_grace := 0.0
var kind: String = "walker"
var max_hp: float = 30.0
var hp: float = 30.0
var move_speed: float = 65.0
var contact_damage: float = 8.0
var collision_radius: float = 12.0
signal damaged(enemy, amount: float)
const ELITE_AFFIXES := {"swift":"迅捷","tough":"坚韧","fury":"狂暴","stout":"霸体"}
var is_boss: bool = false
var is_elite := false
var elite_affix := ""
var damage_reduction := 0.0
var knockback_multiplier := 1.0
const BAR_FONT: Font = preload("res://assets/sprites/ui_ink/zhenmo_ink_ui.otf")
var hit_flash: float = 0.0
var slow_timer: float = 0.0
var slow_multiplier: float = 1.0
var freeze_timer: float = 0.0
var wood_bind_timer: float = 0.0
var wet_timer: float = 0.0
var burn_timer: float = 0.0
var burn_dps: float = 0.0
var animation_time: float = 0.0
var gait_phase: float = 0.0
var facing_direction: Vector2 = Vector2.LEFT
var is_moving: bool = false
var velocity: Vector2 = Vector2.ZERO
var attack_pose: float = 0.0
var hop_height: float = 0.0
var footstep_flash: float = 0.0
var footstep_side: float = 1.0
var boss_phase: int = 1
var boss_action: String = "idle"
var boss_action_timer: float = 0.0
var boss_cooldown: float = 2.4
var boss_last_action: String = ""
var boss_charge_direction: Vector2 = Vector2.LEFT
var boss_attack_target: Vector2 = Vector2.ZERO
var boss_attack_event: String = ""
var boss_attack_origin := Vector2.ZERO
var boss_attack_direction := Vector2.LEFT
var boss_charge_end := Vector2.ZERO
var boss_charge_segment_from := Vector2.ZERO
var boss_charge_segment_to := Vector2.ZERO
var boss_charge_segment_active := false
var boss_charge_hit := false
var boss_blockade_centers := PackedVector2Array()
var boss_skill_cooldowns: Dictionary = {}
static var _concept_enemy_textures: Array[Texture2D] = []


func setup(enemy_kind: String) -> void:
	kind = enemy_kind
	match kind:
		"jumper":
			max_hp = 25.0
			move_speed = 108.0
			contact_damage = 10.0
			collision_radius = 11.0
		"armored":
			max_hp = 92.0
			move_speed = 42.0
			contact_damage = 14.0
			collision_radius = 16.0
		"boss":
			is_boss = true
			max_hp = 2100.0
			damage_reduction = 0.18
			knockback_multiplier = 0.65
			move_speed = 54.0
			contact_damage = 22.0
			collision_radius = 34.0
		_:
			kind = "walker"
			max_hp = 34.0
			move_speed = 64.0
			contact_damage = 8.0
			collision_radius = 12.0
	hp = max_hp
	queue_redraw()


func make_elite(affix: String) -> bool:
	if is_boss or is_elite or not ELITE_AFFIXES.has(affix) or (kind=="armored" and affix=="stout"):
		return false
	is_elite=true
	elite_affix=affix
	max_hp*=3.0
	move_speed*=1.08
	contact_damage*=1.25
	match affix:
		"swift": move_speed*=1.32
		"tough": max_hp*=1.40
		"fury": contact_damage*=1.35
		"stout": knockback_multiplier=0.25
	hp=max_hp
	queue_redraw()
	return true

func shows_health_bar() -> bool:
	return is_elite or is_boss

func _navigation_target(delta: float, player_position: Vector2) -> Vector2:
	if manor==null:
		return player_position
	if manor.clear_path(position,player_position,collision_radius):
		nav_waypoint=Vector2.INF
		return player_position
	nav_repath_time -= delta
	if nav_repath_time<=0.0 or not nav_waypoint.is_finite() or position.distance_squared_to(nav_waypoint)<100.0:
		nav_waypoint=manor.chase_target(position,player_position,collision_radius)
		nav_repath_time=randf_range(0.22,0.35)
	return nav_waypoint


func tick(delta: float, player_position: Vector2, separation: Vector2, fire_pull: Vector2=Vector2.INF) -> void:
	animation_time += delta
	spawn_grace=maxf(0.0,spawn_grace-delta)
	hit_flash = maxf(0.0, hit_flash - delta)
	footstep_flash = maxf(0.0, footstep_flash - delta)
	wet_timer = maxf(0.0, wet_timer - delta)
	if burn_timer > 0.0:
		var burning_delta:=minf(delta,burn_timer)
		burn_timer = maxf(0.0, burn_timer - delta)
		if not is_boss or boss_action != "phase_shift":
			_receive_damage(burn_dps * burning_delta, false)
		if burn_timer <= 0.0:
			burn_dps = 0.0
	if slow_timer > 0.0:
		slow_timer = maxf(0.0, slow_timer - delta)
		if slow_timer <= 0.0:
			slow_multiplier = 1.0
	freeze_timer = maxf(0.0, freeze_timer - delta)
	wood_bind_timer = maxf(0.0, wood_bind_timer - delta)

	if is_boss:
		_tick_boss(delta, player_position)
		position = position.clamp(BOSS_COMBAT.ARENA_MIN, BOSS_COMBAT.ARENA_MAX)
		queue_redraw()
		return

	var chase := _navigation_target(delta,player_position)
	var direction := chase - position
	if direction.length_squared() > 1.0:
		direction = direction.normalized()
	else:
		direction = Vector2.ZERO

	if separation.length_squared() > 0.001:
		direction = (direction + separation * 0.75).normalized()

	var desired_velocity := Vector2.ZERO if freeze_timer > 0.0 or wood_bind_timer > 0.0 else direction * move_speed * slow_multiplier
	if fire_pull.is_finite() and freeze_timer<=0.0 and wood_bind_timer<=0.0:
		# Pull replaces chase for this tick; separation remains bounded. Existing
		# acceleration and manor.slide enforce collision and no teleport.
		desired_velocity=fire_pull+separation.limit_length(1.0)*minf(38.0,fire_pull.length()*0.85)
	var acceleration := 300.0 if kind == "armored" else (1050.0 if kind == "jumper" else 560.0)
	velocity = velocity.move_toward(desired_velocity, acceleration * delta)
	if velocity.length_squared() < 1.0 and direction == Vector2.ZERO:
		velocity = Vector2.ZERO
	is_moving = velocity.length_squared() > 25.0
	if velocity.length_squared() > 4.0:
		facing_direction = facing_direction.lerp(velocity.normalized(), clampf(delta * 8.5, 0.0, 1.0)).normalized()
	position = manor.slide(position,(position+velocity*delta).clamp(BOSS_COMBAT.ARENA_MIN,BOSS_COMBAT.ARENA_MAX),collision_radius) if manor!=null else position+velocity*delta

	var cadence := 14.0 if kind == "jumper" else (4.2 if kind == "armored" else 7.2)
	var speed_ratio := clampf(velocity.length() / maxf(1.0, move_speed), 0.0, 1.0)
	var old_phase := gait_phase
	gait_phase += delta * lerpf(1.25, cadence, speed_ratio)
	if is_moving and floori(gait_phase / PI) > floori(old_phase / PI):
		footstep_flash = 0.12 if kind != "armored" else 0.16
		footstep_side *= -1.0
	var desired_hop := pow(maxf(0.0, sin(gait_phase)), 2.0) * 7.5 if kind == "jumper" and is_moving else 0.0
	hop_height = lerpf(hop_height, desired_hop, clampf(delta * 13.0, 0.0, 1.0))
	var distance_to_player := position.distance_to(player_position)
	attack_pose = move_toward(attack_pose, 1.0 if distance_to_player < collision_radius + 24.0 else 0.0, delta * 7.0)

	position.x = clampf(position.x, 30.0, 2370.0)
	position.y = clampf(position.y, 30.0, 1570.0)
	queue_redraw()


func _begin_boss_attack(kind_name: String, player_position: Vector2) -> void:
	boss_last_action = kind_name
	boss_attack_origin = position
	boss_attack_target = player_position.clamp(BOSS_COMBAT.ARENA_MIN, BOSS_COMBAT.ARENA_MAX)
	boss_attack_direction = (boss_attack_target - position).normalized()
	if boss_attack_direction.length_squared() < 0.001:
		boss_attack_direction = facing_direction if facing_direction.length_squared() > 0.001 else Vector2.LEFT
	facing_direction = boss_attack_direction
	boss_charge_direction = boss_attack_direction
	boss_charge_end = BOSS_COMBAT.ray_end(position, boss_charge_direction, BOSS_COMBAT.CHARGE_DISTANCE[BOSS_COMBAT.phase_index(boss_phase)])
	if manor!=null:
		boss_charge_end = manor.clip_segment(position,boss_charge_end,collision_radius)
	boss_charge_hit = false
	boss_blockade_centers = BOSS_COMBAT.blockade_centers(boss_attack_target, boss_attack_direction) if kind_name == "blockade" else PackedVector2Array()
	boss_action = kind_name + "_windup"
	boss_action_timer = BOSS_COMBAT.windup(kind_name, boss_phase)
	boss_skill_cooldowns[kind_name] = float(BOSS_COMBAT.ATTACKS[kind_name]["cooldown"])
	is_moving = false
	velocity = Vector2.ZERO


func _finish_boss_attack(kind_name: String) -> void:
	boss_action = "recovery"
	boss_action_timer = BOSS_COMBAT.recovery(kind_name, boss_phase)
	is_moving = false
	velocity = Vector2.ZERO


func _tick_boss(delta: float, player_position: Vector2) -> void:
	boss_attack_event = ""
	boss_charge_segment_active = false
	for kind_name in boss_skill_cooldowns:
		boss_skill_cooldowns[kind_name] = maxf(0.0, float(boss_skill_cooldowns[kind_name]) - delta)
	if boss_phase == 1 and hp <= max_hp * 0.5:
		boss_phase = 2
		boss_action = "phase_shift"
		boss_attack_event = "phase_shift"
		boss_action_timer = BOSS_COMBAT.PHASE_SHIFT_DURATION
		boss_cooldown = 1.0
		boss_skill_cooldowns.clear()
		boss_blockade_centers.clear()
		is_moving = false
		velocity = Vector2.ZERO
		return

	if boss_action == "phase_shift":
		is_moving = false
		velocity = Vector2.ZERO
		boss_action_timer -= delta
		if boss_action_timer <= 0.0:
			boss_action = "idle"
			boss_cooldown = BOSS_COMBAT.PHASE_SHIFT_COOLDOWN
		return

	if boss_action.ends_with("_windup"):
		is_moving = false
		velocity = Vector2.ZERO
		boss_action_timer -= delta
		if boss_action_timer <= 0.0:
			var kind_name := boss_action.trim_suffix("_windup")
			if kind_name == "charge":
				boss_action = "charge"
				boss_action_timer = position.distance_to(boss_charge_end) / float(BOSS_COMBAT.CHARGE_SPEED[BOSS_COMBAT.phase_index(boss_phase)])
				boss_charge_hit = false
				if boss_action_timer <= 0.001:
					_finish_boss_attack("charge")
			elif BOSS_COMBAT.ATTACKS.has(kind_name):
				boss_attack_event = kind_name
				_finish_boss_attack(kind_name)
		return

	if boss_action == "charge":
		is_moving = true
		facing_direction = boss_charge_direction
		var charge_speed := float(BOSS_COMBAT.CHARGE_SPEED[BOSS_COMBAT.phase_index(boss_phase)])
		velocity = boss_charge_direction * charge_speed
		boss_charge_segment_from = position
		position = position.move_toward(boss_charge_end, charge_speed * maxf(0.0, minf(delta, boss_action_timer)))
		boss_charge_segment_to = position
		boss_charge_segment_active = true
		gait_phase += delta * 15.0
		boss_action_timer -= delta
		if boss_action_timer <= 0.001 or position.distance_squared_to(boss_charge_end) < 0.01:
			_finish_boss_attack("charge")
		return

	if boss_action == "recovery":
		is_moving = false
		velocity = Vector2.ZERO
		boss_action_timer -= delta
		if boss_action_timer <= 0.0:
			boss_action = "idle"
			var index := BOSS_COMBAT.phase_index(boss_phase)
			boss_cooldown = randf_range(BOSS_COMBAT.GLOBAL_COOLDOWN_MIN[index], BOSS_COMBAT.GLOBAL_COOLDOWN_MAX[index])
		return

	var to_player: Vector2 = player_position - position
	var distance := to_player.length()
	var desired_velocity := Vector2.ZERO
	if distance > 112.0 and to_player.length_squared() > 1.0:
		var chase := _navigation_target(delta,player_position)
		var aim := (chase-position).normalized()
		facing_direction = facing_direction.lerp(aim, clampf(delta * 4.0, 0.0, 1.0)).normalized()
		var walk_speed := 64.0 if boss_phase == 2 else move_speed
		desired_velocity = facing_direction * walk_speed * slow_multiplier
	velocity = velocity.move_toward(desired_velocity, 320.0 * delta)
	position = manor.slide(position,(position+velocity*delta).clamp(BOSS_COMBAT.ARENA_MIN,BOSS_COMBAT.ARENA_MAX),collision_radius) if manor!=null else position+velocity*delta
	is_moving = velocity.length_squared() > 64.0
	var old_phase := gait_phase
	gait_phase += delta * (5.0 if is_moving else 1.5)
	if is_moving and floori(gait_phase / PI) > floori(old_phase / PI):
		footstep_flash = 0.16
		footstep_side *= -1.0

	boss_cooldown -= delta
	if boss_cooldown > 0.0:
		return
	position = position.clamp(BOSS_COMBAT.ARENA_MIN, BOSS_COMBAT.ARENA_MAX)
	distance = position.distance_to(player_position)
	var choices := BOSS_COMBAT.legal_attacks(distance, boss_phase, boss_skill_cooldowns, boss_last_action)
	if manor!=null and choices.has("charge"):
		var charge_aim := (player_position-position).normalized()
		var charge_limit: Vector2 = manor.clip_segment(position,BOSS_COMBAT.ray_end(position,charge_aim,BOSS_COMBAT.CHARGE_DISTANCE[BOSS_COMBAT.phase_index(boss_phase)]),collision_radius)
		if charge_limit.distance_to(position)<40.0:
			choices.erase("charge")
	if choices.is_empty():
		boss_cooldown = 0.18
		return
	_begin_boss_attack(BOSS_COMBAT.choose_attack(choices, distance), player_position)



func take_damage(amount: float) -> void:
	_receive_damage(amount,true)

func _receive_damage(amount: float, flash: bool) -> void:
	if amount<=0 or hp<=0 or (is_boss and boss_action=="phase_shift"):
		return
	var reduction:=0.26 if is_boss and boss_phase==2 else damage_reduction
	var actual:=minf(hp,amount*(1.0-reduction))
	hp-=actual
	if flash:
		hit_flash=0.12
	damaged.emit(self,actual)
	queue_redraw()


func apply_slow(duration: float, multiplier: float) -> void:
	if is_boss:
		duration *= 0.35
		multiplier = maxf(multiplier, 0.72)
	if elite_affix=="tough":
		duration*=0.60
		multiplier=maxf(multiplier,0.75)
	slow_timer = maxf(slow_timer, duration)
	slow_multiplier = minf(slow_multiplier, multiplier)
	queue_redraw()


func apply_freeze(duration: float) -> void:
	if is_boss:
		# Bosses resist hard crowd control; a freeze application becomes a short slow.
		apply_slow(minf(0.35, duration * 0.25), 0.82)
		return
	freeze_timer = maxf(freeze_timer, duration*(0.5 if elite_affix=="tough" else 1.0))
	velocity *= 0.15
	queue_redraw()



func apply_wood_bind(duration: float) -> void:
	if is_boss:
		# Boss keeps its action, charge and phase transitions; only walking slows briefly.
		apply_slow(minf(0.9, duration), 0.82)
		return
	wood_bind_timer = maxf(wood_bind_timer, duration*(0.5 if elite_affix=="tough" else 1.0))
	velocity = Vector2.ZERO
	queue_redraw()


func apply_wet(duration: float) -> void:
	wet_timer = maxf(wet_timer, duration)
	queue_redraw()


func apply_burn(duration: float, damage_per_second: float) -> void:
	burn_timer = maxf(burn_timer, duration)
	burn_dps = maxf(burn_dps, damage_per_second)
	queue_redraw()


func _animated_frames_for_kind(enemy_kind: String) -> SpriteFrames:
	if enemy_kind == "boss":
		return BOSS_PHASE2_FRAMES if boss_phase >= 2 else BOSS_PHASE1_FRAMES
	if enemy_kind == "armored":
		return ARMORED_FRAMES
	if enemy_kind == "jumper":
		return JUMPER_FRAMES
	if enemy_kind == "walker":
		return WALKER_FRAMES
	return null


func _sprite_direction_name() -> String:
	if absf(facing_direction.x) > absf(facing_direction.y):
		return "east" if facing_direction.x > 0.0 else "west"
	return "south" if facing_direction.y > 0.0 else "north"


func _sprite_animation_name(enemy_kind: String = "") -> String:
	var active_kind := kind if enemy_kind.is_empty() else enemy_kind
	if active_kind == "boss":
		match boss_action:
			"charge_windup", "charge":
				return "charge_" + _sprite_direction_name()
			"slam_windup", "claw_windup":
				return "slam_" + _sprite_direction_name()
			"zone_windup", "blockade_windup", "phase_shift":
				return "zone_" + _sprite_direction_name()
			"recovery":
				return "idle_" + _sprite_direction_name()
	var action := "hop_" if active_kind == "jumper" else "walk_"
	return (action if is_moving else "idle_") + _sprite_direction_name()


func _animated_frame_texture(frames: SpriteFrames, enemy_kind: String) -> Texture2D:
	var animation := _sprite_animation_name(enemy_kind)
	var count := frames.get_frame_count(animation)
	if count <= 0:
		return null
	var index := posmod(floori(animation_time * frames.get_animation_speed(animation)), count)
	if enemy_kind == "jumper" and is_moving:
		# Crouch, airborne tuck, landing, upright recovery follow the movement cycle.
		var cycle := fposmod(gait_phase, TAU) / TAU
		index = 0 if cycle < 0.10 else (1 if cycle < 0.48 else (2 if cycle < 0.70 else 3))
	elif enemy_kind in ["armored", "boss"] and animation.begins_with("walk_"):
		index = clampi(floori(fposmod(gait_phase, TAU) / TAU * count), 0, count - 1)
	return frames.get_frame_texture(animation, index)


func _sprite_texture_for_kind(enemy_kind: String) -> Texture2D:
	var frames := _animated_frames_for_kind(enemy_kind)
	if frames != null:
		var animated_texture := _animated_frame_texture(frames, enemy_kind)
		if animated_texture != null:
			return animated_texture
	var concept_texture := _concept_texture_for_kind(enemy_kind)
	if concept_texture != null:
		return concept_texture
	match enemy_kind:
		"jumper":
			return JUMPER_TEXTURE
		"armored":
			return ARMORED_WALK_TEXTURE if is_moving else ARMORED_IDLE_TEXTURE
		"boss":
			if boss_phase >= 2:
				return BOSS_PHASE2_TEXTURE
			return BOSS_WALK_TEXTURE if is_moving else BOSS_IDLE_TEXTURE
		_:
			return WALKER_WALK_TEXTURE if is_moving else WALKER_IDLE_TEXTURE


func _concept_texture_for_kind(enemy_kind: String) -> Texture2D:
	if _concept_enemy_textures.is_empty():
		var atlas_regions := [
			Rect2(0.0, 0.0, 64.0, 80.0),
			Rect2(64.0, 0.0, 64.0, 80.0),
			Rect2(0.0, 80.0, 64.0, 80.0),
			Rect2(64.0, 80.0, 64.0, 80.0)
		]
		for region in atlas_regions:
			var atlas_view := AtlasTexture.new()
			atlas_view.atlas = ENEMY_CONCEPT_ATLAS
			atlas_view.region = region
			_concept_enemy_textures.append(atlas_view)
	match enemy_kind:
		"jumper":
			return _concept_enemy_textures[1]
		"armored":
			return _concept_enemy_textures[2]
		"boss":
			return _concept_enemy_textures[3]
		_:
			return _concept_enemy_textures[0]


func _draw_enemy_signature() -> void:
	# Compact high-contrast accents distinguish enemy types at gameplay scale.
	var eye_y := -19.0
	var eye_spacing := 4.8
	var eye_color := Color("#e6a24e")
	match kind:
		"jumper":
			eye_y = -16.0
			eye_spacing = 5.0
			eye_color = Color("#a9f0d8")
		"armored":
			eye_y = -22.0
			eye_spacing = 5.4
			eye_color = Color("#d8f0c0")
		"boss":
			eye_y = -40.0
			eye_spacing = 8.0
			eye_color = Color("#ff5a42") if boss_phase >= 2 else Color("#e7a15b")
	for side in [-1.0, 1.0]:
		var eye_center := Vector2(side * eye_spacing, eye_y)
		draw_circle(eye_center, 2.25, Color(eye_color.r, eye_color.g, eye_color.b, 0.18))
		draw_circle(eye_center, 1.15, eye_color)
		draw_circle(eye_center + Vector2(-0.25, -0.25), 0.42, Color("#fff1cf"))
	match kind:
		"walker":
			for side in [-1.0, 1.0]:
				var sway := sin(animation_time * 3.0 + side) * 2.0
				draw_line(Vector2(side * 15.0, -5.0), Vector2(side * (21.0 + sway), 7.0), Color("#7f2d29", 0.72), 1.8, true)
				draw_line(Vector2(side * 18.0, 1.0), Vector2(side * (23.0 + sway), 13.0), Color("#bd4933", 0.52), 1.0, true)
			draw_circle(Vector2(0.0, 4.0), 4.0, Color(0.63, 0.17, 0.10, 0.10))
			draw_arc(Vector2(0.0, 4.0), 4.0, 0.2, 2.9, 16, Color("#c18a4c", 0.72), 0.8, true)
		"jumper":
			for side in [-1.0, 1.0]:
				draw_line(Vector2(side * 18.0, 3.0), Vector2(side * 25.0, 12.0), Color("#d6c6a6", 0.74), 1.1, true)
				draw_line(Vector2(side * 20.0, 5.0), Vector2(side * 27.0, 14.0), Color("#8c302b", 0.62), 1.0, true)
			draw_arc(Vector2(0.0, -1.0), 21.0 + sin(animation_time * 8.0) * 1.2, 3.4, 5.8, 18, Color("#a43b31", 0.38), 1.2, true)
		"armored":
			for side in [-1.0, 1.0]:
				var rivet := Vector2(side * 20.0, -12.0)
				draw_circle(rivet, 2.0, Color("#3a2920", 0.92))
				draw_circle(rivet, 1.15, Color("#d8b56c", 0.94))
			draw_arc(Vector2(0.0, 2.0), 7.0, 0.15, PI - 0.15, 20, Color("#b58a4c", 0.64), 1.0, true)
			draw_circle(Vector2(0.0, 2.0), 1.8, Color("#a23b2e", 0.8))
		"boss":
			for seal_index in range(4):
				var angle := animation_time * 0.62 + TAU * float(seal_index) / 4.0
				var seal_center := Vector2(cos(angle) * 39.0, -13.0 + sin(angle) * 20.0)
				draw_circle(seal_center, 4.0, Color(0.65, 0.13, 0.08, 0.12))
				draw_rect(Rect2(seal_center + Vector2(-1.6, -3.2), Vector2(3.2, 6.4)), Color("#d9bf83", 0.86))
				draw_line(seal_center + Vector2(0.0, -2.0), seal_center + Vector2(0.0, 2.0), Color("#a12f27", 0.95), 0.8, true)
			if boss_phase >= 2:
				draw_arc(Vector2(0.0, -8.0), 46.0 + sin(animation_time * 4.5) * 1.8, 0.2, 2.8, 36, Color("#ef5938", 0.46), 1.8, true)


func _sprite_draw_size_for_kind(enemy_kind: String) -> Vector2:
	match enemy_kind:
		"jumper":
			return JUMPER_DRAW_SIZE
		"armored":
			return ARMORED_DRAW_SIZE
		"boss":
			return BOSS_DRAW_SIZE
		_:
			return WALKER_DRAW_SIZE


func _draw() -> void:
	var sprite_size := _sprite_draw_size_for_kind(kind)
	var sprite_rect := Rect2(-sprite_size * 0.5, sprite_size)
	var uses_frames := _animated_frames_for_kind(kind) != null
	if uses_frames:
		# Keep the approved body height and existing ground shadow; avoid square-cell distortion.
		var frame_scale := sprite_size.y / ENEMY_FRAME_BODY_HEIGHT
		var frame_extent := ENEMY_FRAME_SIZE * frame_scale
		sprite_rect = Rect2(Vector2(-frame_extent * 0.5, sprite_size.y * 0.40 - ENEMY_FRAME_FOOT_Y * frame_scale), Vector2(frame_extent, frame_extent))
	var stride := sin(gait_phase) if is_moving else sin(animation_time * 1.6) * 0.12
	var bob := -hop_height
	if kind == "walker":
		bob += absf(stride) * 1.0
	elif kind == "armored":
		bob += absf(stride) * 0.5
	elif is_boss:
		bob += absf(stride) * 1.1
	else:
		bob += sin(animation_time * 2.0) * 0.3
	var speed_ratio := clampf(velocity.length() / maxf(1.0, move_speed), 0.0, 1.0)
	var squash_x := 1.0 + absf(stride) * 0.025 * speed_ratio
	var stretch_y := 1.0 - absf(stride) * 0.016 * speed_ratio
	var gait_lean := sin(gait_phase) * 0.035 * speed_ratio if is_moving else 0.0
	var sprite_tilt := clampf(facing_direction.x * 0.11, -0.11, 0.11) + gait_lean if is_moving else sin(animation_time * 0.8) * 0.009
	if uses_frames:
		# Baked directional poses already contain the motion. No synthetic bob/tilt or mirroring.
		bob = -hop_height if kind == "jumper" else 0.0
		squash_x = 1.0
		stretch_y = 1.0
		sprite_tilt = 0.0
	var attack_offset := facing_direction * attack_pose * 2.6
	var flip_x := -1.0 if not uses_frames and facing_direction.x < -0.1 else 1.0

	# A separate ground shadow and small body inertia make the sprite sit inside the scene.
	var shadow_radius := 30.0 if is_boss else (21.0 if kind == "armored" else (18.5 if kind == "jumper" else 16.5))
	var shadow_y := sprite_size.y * 0.40
	# Broad soft ground shadow and a smaller contact shadow anchor the larger artwork to the stone floor.
	draw_set_transform(Vector2(0.0, shadow_y + absf(bob) * 0.12), 0.0, Vector2(1.42 - hop_height * 0.012, 0.34 - hop_height * 0.004))
	draw_circle(Vector2.ZERO, shadow_radius, Color(0.01, 0.012, 0.01, 0.42))
	draw_circle(Vector2.ZERO, shadow_radius * 0.66, Color(0.01, 0.012, 0.01, 0.22))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_set_transform(Vector2(0.0, shadow_y + 3.0), 0.0, Vector2(1.4, 0.34))
	draw_circle(Vector2.ZERO, shadow_radius * 0.65, Color(0.015, 0.014, 0.012, 0.32))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if is_boss:
		draw_circle(Vector2(0.0, 16.0), 42.0, Color(0.36, 0.08, 0.07, 0.13 if boss_phase == 1 else 0.24))
		if boss_phase == 2:
			draw_arc(Vector2(0.0, 20.0), 50.0 + sin(animation_time * 5.0) * 2.5, 0.0, TAU, 48, Color(0.72, 0.16, 0.10, 0.62), 2.2)

	elif is_elite:
		var elite_color:=Color("#d5ac62")
		draw_set_transform(Vector2(0,shadow_y),0,Vector2(1,0.45))
		draw_arc(Vector2.ZERO,shadow_radius+5,0,TAU,36,Color(elite_color,0.75),2,true)
		for j in range(4):
			var a:=j*TAU/4+PI/4
			draw_line(Vector2.from_angle(a)*(shadow_radius+1),Vector2.from_angle(a)*(shadow_radius+9),elite_color,2,true)
		draw_set_transform(Vector2.ZERO)
	elif kind == "armored":
		draw_circle(Vector2(0.0, 12.0), 18.0, Color(0.45, 0.40, 0.29, 0.10))

	if slow_timer > 0.0 and wet_timer <= 0.0 and freeze_timer <= 0.0:
		draw_arc(Vector2(0.0, 9.0), collision_radius + 6.0, 0.0, TAU, 36, Color(0.45, 0.74, 0.62, 0.72), 1.7)

	var tint := Color("#fff0d0") if hit_flash > 0.0 else Color("#eee5d0")
	if is_boss and boss_phase == 2 and hit_flash <= 0.0 and not uses_frames:
		tint = Color(1.0, 0.84, 0.78, 1.0)
	draw_set_transform(attack_offset + Vector2(0.0, bob), sprite_tilt, Vector2(flip_x * squash_x, stretch_y))
	draw_texture_rect(_sprite_texture_for_kind(kind), sprite_rect, false, tint)
	if not uses_frames:
		_draw_enemy_signature()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Independent body-bound status effects follow the actor, including a jumping corpse.
	var status_center := attack_offset + Vector2(0.0, bob)
	if wet_timer > 0.0 and freeze_timer <= 0.0:
		for i in range(3):
			var phase := fposmod(animation_time * 2.0 + float(i) * 0.33, 1.0)
			var drop := status_center + Vector2((float(i) - 1.0) * sprite_size.x * 0.23, sprite_size.y * (-0.1 + phase * 0.37))
			draw_circle(drop, 1.15, Color("#a4d5d5", (1.0 - phase) * 0.7))
	if burn_timer > 0.0:
		var size := Vector2(sprite_size.x * 0.83, sprite_size.y * 0.76)
		var center := status_center + Vector2(0.0, sprite_size.y * 0.14)
		draw_texture_rect_region(FIRE_WATER_STATUS.BURN_STATUS, Rect2(center - size * 0.5, size), FIRE_WATER_STATUS.frame_region(FIRE_WATER_STATUS.status_frame(animation_time)), Color(1.0, 1.0, 1.0, minf(0.92, burn_timer * 4.0)), false, true)
	if freeze_timer > 0.0:
		var size := Vector2(sprite_size.x * 1.08, sprite_size.y * 0.60)
		var center := status_center + Vector2(0.0, sprite_size.y * 0.29)
		var phase := 1.0 - clampf(freeze_timer / 0.55, 0.0, 1.0)
		draw_texture_rect_region(FIRE_WATER_STATUS.ICE_STATUS, Rect2(center - size * 0.5, size), FIRE_WATER_STATUS.frame_region(FIRE_WATER_STATUS.frame_index(phase)), Color(1, 1, 1, minf(0.94, freeze_timer * 6.0)), false, true)

	if hit_flash > 0.0:
		draw_arc(Vector2(0.0, 8.0), collision_radius + 3.0, 0.0, TAU, 28, Color(1.0, 0.82, 0.66, hit_flash * 3.0), 1.4)
	if footstep_flash > 0.0 and is_moving:
		var dust_alpha := footstep_flash / 0.16 * 0.16
		draw_circle(Vector2(-7.0 * footstep_side, sprite_size.y * 0.4), 2.6, Color(0.70, 0.62, 0.43, dust_alpha))
		draw_circle(Vector2(-10.0 * footstep_side, sprite_size.y * 0.42), 1.8, Color(0.70, 0.62, 0.43, dust_alpha * 0.7))

	if is_elite:
		var bar_width := 48.0 if kind == "walker" else (46.0 if kind == "jumper" else 54.0)
		var bar_y := sprite_rect.position.y - 6.0 + bob
		var bar_rect := Rect2(-bar_width * 0.5, bar_y, bar_width, 4.5)
		var ratio := clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
		var hp_color := Color("#cea45d") if ratio >= 0.3 else Color("#d17a4e")
		_draw_health_pill(bar_rect, ratio, hp_color)
		var label: String="精英 · "+ELITE_AFFIXES[elite_affix]
		var label_at:=Vector2(-BAR_FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x*0.5,bar_y-4)
		draw_string_outline(BAR_FONT,label_at,label,HORIZONTAL_ALIGNMENT_LEFT,-1,12,2,Color("#21170e"))
		draw_string(BAR_FONT,label_at,label,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#f6ce81"))



func _draw_health_pill(rect: Rect2, ratio: float, fill_color: Color) -> void:
	var background := Color("#171612")
	var border := Color(0.72, 0.60, 0.42, 0.72)
	var radius := minf(rect.size.y * 0.5, rect.size.x * 0.5)
	var center_y := rect.get_center().y
	var left_center := Vector2(rect.position.x + radius, center_y)
	var right_center := Vector2(rect.end.x - radius, center_y)
	draw_circle(left_center, radius, background)
	draw_circle(right_center, radius, background)
	if right_center.x > left_center.x:
		draw_rect(Rect2(left_center.x, rect.position.y, right_center.x - left_center.x, rect.size.y), background)
	var fill_width := rect.size.x * clampf(ratio, 0.0, 1.0)
	if fill_width > 0.0:
		var pill_width := minf(rect.size.x, maxf(rect.size.y, fill_width))
		var fill_right := Vector2(rect.position.x + pill_width - radius, center_y)
		draw_circle(left_center, radius, fill_color)
		draw_circle(fill_right, radius, fill_color)
		if fill_right.x > left_center.x:
			draw_rect(Rect2(left_center.x, rect.position.y, fill_right.x - left_center.x, rect.size.y), fill_color)
	draw_line(Vector2(left_center.x, rect.position.y), Vector2(right_center.x, rect.position.y), border, 0.8, true)
	draw_line(Vector2(left_center.x, rect.end.y), Vector2(right_center.x, rect.end.y), border, 0.8, true)
	draw_arc(left_center, radius, PI * 0.5, PI * 1.5, 12, border, 0.8, true)
	draw_arc(right_center, radius, -PI * 0.5, PI * 0.5, 12, border, 0.8, true)
