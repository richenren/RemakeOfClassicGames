extends Node2D
## Separate ground warning layer and above-actor projectile layer.
## Gameplay geometry is shared with the attack resolver, not guessed from art.
const COMBAT = preload("res://scripts/boss_combat.gd")
const AREA = preload("res://scripts/ground_area_vfx.gd")
const ATLAS: Texture2D = preload("res://assets/sprites/boss_corpse_vfx.png")
const CELL := 256
var main_ref
var ground_layer := true

static func frame_region(index: int) -> Rect2:
	return Rect2((index % 2) * CELL, int(index / 2) * CELL, CELL, CELL)

func _texture(index: int, pivot: Vector2, extent: Vector2, tint: Color, angle: float = 0.0, anchor: Vector2 = Vector2(0.5, 0.5)) -> void:
	draw_set_transform(pivot, angle, Vector2.ONE)
	draw_texture_rect_region(ATLAS, Rect2(-extent * anchor, extent), frame_region(index), tint)
	draw_set_transform(Vector2.ZERO)

func _capsule(a: Vector2, b: Vector2, radius: float, pulse: float) -> void:
	if a.is_equal_approx(b):
		AREA.draw_footprint(self, a, radius, Color(0.60, 0.09, 0.05, 0.16), Color(1.0, 0.36, 0.24, pulse))
		return
	var points := COMBAT.capsule_points(a, b, radius)
	draw_colored_polygon(points, Color(0.64, 0.09, 0.06, 0.12 + pulse * 0.10))
	points.append(points[0])
	draw_polyline(points, Color(1.0, 0.38, 0.24, pulse), 1.5, true)

func _warn_circle(center: Vector2, radius: float, pulse: float) -> void:
	AREA.draw_footprint(self, center, radius, Color(0.70, 0.08, 0.05, 0.12 + pulse * 0.11), Color(1.0, 0.40, 0.24, pulse))
	# Rising smoke stays inside the precise warning marker.
	_texture(1, center, Vector2.ONE * radius * 1.58, Color(1.0, 0.78, 0.70, 0.26 + pulse * 0.30))

func _draw() -> void:
	if not is_instance_valid(main_ref) or main_ref.state in ["victory", "game_over"]:
		return
	for boss in main_ref.enemies:
		if not is_instance_valid(boss) or not boss.is_boss or boss.hp <= 0.0:
			continue
		_draw_boss(boss)
	for hazard in main_ref.boss_hazards:
		_draw_hazard(hazard)

func _draw_boss(boss) -> void:
	var action: String = boss.boss_action
	var phase: int = boss.boss_phase
	if not ground_layer:
		if action == "phase_shift":
			var progress := 1.0 - clampf(boss.boss_action_timer / COMBAT.PHASE_SHIFT_DURATION, 0.0, 1.0)
			_texture(1, boss.position + Vector2(0, 8), Vector2.ONE * lerpf(90.0, 152.0, progress), Color(1.0, 0.72, 0.62, sin(progress * PI) * 0.65), progress * 0.45)
		return
	if action.ends_with("_windup"):
		var kind_name := action.trim_suffix("_windup")
		var t := 1.0 - clampf(boss.boss_action_timer / COMBAT.windup(kind_name, phase), 0.0, 1.0)
		var pulse := lerpf(0.48, 0.96, t)
		match kind_name:
			"charge":
				_capsule(boss.boss_attack_origin, boss.boss_charge_end, boss.collision_radius + main_ref.player.collision_radius, pulse)
				var start: Vector2 = boss.boss_attack_origin
				var end: Vector2 = boss.boss_charge_end
				var dir: Vector2 = boss.boss_charge_direction
				for i in range(1, 5):
					var pos: Vector2 = start.lerp(end, float(i) / 5.0)
					draw_polyline(PackedVector2Array([pos - dir * 9 + dir.orthogonal() * 6, pos, pos - dir * 9 - dir.orthogonal() * 6]), Color(1.0, 0.46, 0.30, pulse * 0.75), 1.8, true)
			"slam":
				_warn_circle(boss.boss_attack_origin, COMBAT.SLAM_RADIUS, pulse)
			"zone":
				_warn_circle(boss.boss_attack_target, COMBAT.ZONE_RADIUS, pulse)
			"claw":
				for dir in COMBAT.claw_directions(boss.boss_attack_direction, phase):
					var end := COMBAT.ray_end(boss.boss_attack_origin, dir, COMBAT.CLAW_RANGE[COMBAT.phase_index(phase)])
					_capsule(boss.boss_attack_origin, end, COMBAT.CLAW_RADIUS + main_ref.player.collision_radius, pulse * 0.7)
			"blockade":
				for center in boss.boss_blockade_centers:
					_warn_circle(center, COMBAT.BLOCKADE_RADIUS, pulse)
	elif action == "charge":
		var start: Vector2 = boss.boss_attack_origin
		var position_now: Vector2 = boss.position
		var dir: Vector2 = boss.boss_charge_direction
		_capsule(position_now, boss.boss_charge_end, boss.collision_radius + main_ref.player.collision_radius, 0.48)
		var distance := start.distance_to(position_now)
		if distance > 2.0:
			# Dust and translucent afterimages only occupy already-travelled space.
			for i in range(1, 4):
				var offset := minf(distance, float(i) * 23.0)
				var p := position_now - dir * offset
				_texture(3, p + Vector2(0, 24), Vector2(108, 70), Color(1.0, 0.88, 0.80, 0.45 / float(i)), dir.angle(), Vector2(0.75, 0.5))
				if offset > 10.0:
					var tex: Texture2D = boss._sprite_texture_for_kind("boss")
					var extent: float = boss.BOSS_DRAW_SIZE.y * boss.ENEMY_FRAME_SIZE / boss.ENEMY_FRAME_BODY_HEIGHT
					draw_texture_rect(tex, Rect2(p - Vector2(extent * 0.5, extent * boss.ENEMY_FRAME_FOOT_Y / boss.ENEMY_FRAME_SIZE - boss.BOSS_DRAW_SIZE.y * 0.4), Vector2.ONE * extent), false, Color(0.88, 0.54, 0.42, 0.22 / float(i)))
	elif action == "phase_shift":
		var t := 1.0 - clampf(boss.boss_action_timer / COMBAT.PHASE_SHIFT_DURATION, 0.0, 1.0)
		_texture(2, boss.position, Vector2.ONE * lerpf(90.0, 208.0, t), Color(1.0, 0.75, 0.68, sin(t * PI) * 0.75))

func _draw_hazard(hazard: Dictionary) -> void:
	var center: Vector2 = hazard["position"]
	var age := float(hazard["age"])
	var kind_name := str(hazard["kind"])
	if kind_name == "claw":
		if ground_layer:
			return
		var dir: Vector2 = hazard["direction"]
		# Leading claws sit at the actual moving hit point; the smoky tail is cosmetic.
		_texture(0, center, Vector2(64, 42), Color(1.0, 0.93, 0.86, 0.95), dir.angle(), Vector2(0.76, 0.5))
	elif ground_layer and kind_name == "blockade":
		var radius := float(hazard["radius"])
		var life := clampf(1.0 - age / float(hazard["duration"]), 0.0, 1.0)
		var pulse := 0.87 + sin(age * 7.5 + center.x * 0.03) * 0.13
		AREA.draw_footprint(self, center, radius, Color(0.48, 0.06, 0.04, 0.17), Color(0.94, 0.30, 0.17, lerpf(0.48, 0.86, life)))
		_texture(1, center, Vector2.ONE * radius * 2.08, Color(1.0, 0.85, 0.76, pulse * minf(1.0, life * 5.0)), age * 0.11)
		_texture(1, center + Vector2(0, -5), Vector2.ONE * radius * 1.30, Color(0.75, 0.50, 0.45, pulse * life * 0.25), -age * 0.18)
	elif ground_layer and kind_name == "burst":
		var radius := float(hazard["radius"])
		var t := clampf(age / float(hazard["duration"]), 0.0, 1.0)
		var life := 1.0 - t
		var style := str(hazard["style"])
		var extent := radius * 2.07 * lerpf(0.45, 1.0, smoothstep(0.0, 0.42, t))
		AREA.draw_footprint(self, center, radius, Color(0.70, 0.10, 0.06, life * 0.13), Color(0.96, 0.31, 0.18, life * 0.60))
		_texture(2 if style == "slam" else 1, center, Vector2.ONE * extent, Color(1.0, 0.92, 0.84, life), t * 0.14)
