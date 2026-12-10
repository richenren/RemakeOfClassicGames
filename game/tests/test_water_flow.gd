extends SceneTree
const SCENE = preload("res://scenes/main.tscn")
const WATER = preload("res://scripts/fire_water_vfx.gd")
const ENEMY = preload("res://scripts/enemy.gd")
var main
var out: String
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _verify(condition: bool, message: String) -> bool:
	if not condition:
		push_error("FAIL: " + message)
		quit(1)
		return false
	checks += 1
	return true

func _shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_verify(image != null and not image.is_empty() and image.save_png(out.path_join(name + ".png")) == OK, "capture " + name)

func _age(value: float) -> void:
	for effect in main.skill_effects:
		effect["time"] = maxf(0.0, float(effect["duration"]) - value)
	main._queue_element_vfx_redraw()
	main.area_depth_vfx_layer.sync()

func _reset() -> void:
	main.skill_effects.clear()
	main._queue_element_vfx_redraw()
	main.area_depth_vfx_layer.sync()

# Exercise the real cast, impact, status resistance, and enemy movement.
func _test_water_control(center: Vector2) -> bool:
	var targets: Array = []
	for i in range(6):
		var e = ENEMY.new()
		e.setup(["walker","armored","jumper","walker","boss","walker"][i])
		e.position = center + [Vector2.ZERO,Vector2(30,0),Vector2(0,30),Vector2(-30,0),Vector2(0,-30),Vector2(86,0)][i]
		if i == 3:
			e.make_elite("tough")
		e.hp = e.max_hp
		main.add_child(e)
		targets.append(e)
		main.enemies.append(e)
	main._cast_auto_skill("water_array",targets[0])
	if not _verify(main.projectiles.size()==1 and is_equal_approx(main.projectiles[0].slow_duration,1.6) and is_equal_approx(float(main.skill_cooldowns["water_array"]),3.0), "basic cast 1.6 s, cooldown unchanged"): return false
	main.projectiles[0].speed=10000.0
	main._tick_projectiles(0.1)
	if not _verify(is_equal_approx(targets[0].hp,targets[0].max_hp-10.0) and main.skill_effects.back()["kind"]=="water_field" and is_equal_approx(float(main.skill_effects.back()["duration"]),1.6), "base damage unchanged and puddle duration 1.6 s"): return false
	for i in range(3):
		var e = targets[i]
		if not _verify(is_equal_approx(e.slow_multiplier,0.5) and is_equal_approx(e.slow_timer,1.6) and e.freeze_timer==0 and e.wet_timer>0 and e.hp<e.max_hp, "ordinary target hit, 50% slow, wet but not frozen"): return false
		# Test actual displacement after the acceleration transient, on open ground.
		e.position=Vector2(1000,800)
		e.velocity=Vector2.RIGHT*e.move_speed
		for frame in range(15):
			e.tick(1.0/60.0,Vector2(1500,800),Vector2.ZERO)
		if not _verify(is_equal_approx(e.velocity.length(),e.move_speed*0.5), "chase decelerates from full speed within 0.25 seconds"): return false
		e.position=Vector2(1000,800)
		for frame in range(60):
			e.tick(1.0/60.0,Vector2(1500,800),Vector2.ZERO)
		if not _verify(absf(e.position.x-1000.0-e.move_speed*0.5)<0.02 and e.slow_timer>0, "one second at half walking speed"): return false
		for frame in range(60):
			e.tick(1.0/60.0,Vector2(1500,800),Vector2.ZERO)
		if not _verify(e.slow_timer==0 and e.slow_multiplier==1.0 and is_equal_approx(e.velocity.length(),e.move_speed), "slow expiry restores real speed"): return false
	if not _verify(is_equal_approx(targets[3].slow_timer,0.96) and is_equal_approx(targets[3].slow_multiplier,0.75), "tough elite resistance retained"): return false
	if not _verify(is_equal_approx(targets[4].slow_timer,0.56) and is_equal_approx(targets[4].slow_multiplier,0.72) and targets[4].freeze_timer==0, "boss resistance retained"): return false
	if not _verify(targets[5].slow_timer==0 and targets[5].wet_timer==0 and targets[5].hp==targets[5].max_hp, "outside hit radius unaffected"): return false
	var hp: float=targets[0].hp
	main._tick_skill_effects(0.8)
	if not _verify(targets[0].hp==hp and targets[0].slow_timer==0, "visual-only puddle never reapplies damage/slow"): return false
	_reset()
	for e in targets:
		main.enemies.erase(e)
		e.queue_free()
	# Cold branch, relic duration, and original ice stats remain distinct.
	main.skills["water_array"]={"level":3,"branch":"cold","evolved":""}
	main.artifacts["cold_relic"]={"level":1}
	var e=ENEMY.new()
	e.setup("walker")
	e.position=center
	main.add_child(e)
	main.enemies.append(e)
	main._cast_auto_skill("water_array",e)
	if not _verify(is_equal_approx(main.projectiles[0].slow_duration,1.84*1.7*1.12), "cold branch and relic duration multipliers"): return false
	for projectile in main.projectiles:
		projectile.queue_free()
	main.projectiles.clear()
	main.skills["water_array"]={"level":5,"branch":"cold","evolved":"ice_array"}
	main._cast_auto_skill("water_array",e)
	if not _verify(is_equal_approx(main.projectiles[0].slow_duration,2.25) and main.projectiles[0].applies_freeze, "evolved duration and freeze unchanged"): return false
	main.projectiles[0].speed=10000.0
	main._tick_projectiles(0.1)
	if not _verify(is_equal_approx(e.slow_multiplier,0.68) and is_equal_approx(e.slow_timer,2.25) and is_equal_approx(e.freeze_timer,0.55), "actual ice impact unchanged"): return false
	if not _verify(main.skill_effects.back()["kind"]=="ice_field" and is_equal_approx(float(main.skill_effects.back()["duration"]),1.15), "ice-only surface and timeline unchanged"): return false
	main.enemies.erase(e)
	e.queue_free()
	main.skills["water_array"]={"level":1,"branch":"","evolved":""}
	main.artifacts.clear()
	_reset()
	print("WATER CONTROL: actual cast, ordinary movement x0.5, recovery, resistance, cold branch and ice verified")
	return true

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	main = SCENE.instantiate()
	root.add_child(main)
	main.set_process(false)
	main.merit_save_path = ""
	main.skills = {"water_array":{"level":1,"branch":"","evolved":""}}
	var center := Vector2(1200, 800)
	main.player.position = center - Vector2(130, 30)
	main.player.z_index = main.manor.depth(main.player.position.y + 30)
	main.gameplay_camera.position = center
	main.gameplay_camera.force_update_scroll()
	main.elapsed_seconds = 70
	var ground = main.fire_water_ground_vfx_layer
	if "--test" in args:
		if not _test_water_control(center): return
		# Exercise the actual bounded pool maximum, then repeatedly alternate
		# basic/evolved on the same slots, including time/region/material changes.
		for i in range(81):
			main._spawn_skill_effect("water_field", center + Vector2(i%10*12, floori(float(i)/10.0)*12), 85.0, main.WATER_FIELD_VISUAL_DURATION)
		if not _verify(main.skill_effects.size() == 80 and ground._water_slots.size() == 80 and ground.get_child_count() == 80, "bounded one-sprite water pool and skill effect cap"): return
		_reset()
		var count: int = ground.get_child_count()
		var materials: Array[ShaderMaterial] = []
		for slot in ground._water_slots:
			materials.append(slot.material)
		for cycle in range(200):
			for i in range(8):
				var basic := (i+cycle)%2==0
				main._spawn_skill_effect("water_field" if basic else "ice_field", center + Vector2(i*12,0), 85.0, main.WATER_FIELD_VISUAL_DURATION if basic else main.ICE_FIELD_VISUAL_DURATION)
			for tick in range(16):
				_age(tick*1.14/15.0)
				for i in range(8):
					var slot: Sprite2D = ground._water_slots[i]
					var basic := (i+cycle)%2==0
					var duration: float=main.WATER_FIELD_VISUAL_DURATION if basic else main.ICE_FIELD_VISUAL_DURATION
					var progress := tick*1.14/15.0/duration
					var mat: ShaderMaterial = slot.material
					if not _verify(slot.visible and not slot.region_enabled and slot.texture == WATER.WATER_SURFACE, "mixed slot texture reset"): return
					if not _verify(mat == materials[i] and mat.shader == WATER.WATER_SURFACE_SHADER and mat.get_shader_parameter("walkable_mask") == main.manor.walkable_mask and bool(mat.get_shader_parameter("frozen")) == not basic and is_equal_approx(float(mat.get_shader_parameter("progress")),progress), "both surface timelines and ground mask"): return
			_age(1.45)
			for i in range(8):
				var slot: Sprite2D=ground._water_slots[i]
				if not _verify(slot.visible==(i<4) and (i>=4 or not bool(slot.material.get_shader_parameter("frozen"))), "short ice lifetime expires before extended basic puddle"): return
			main._tick_skill_effects(1.7)
			if not _verify(main.skill_effects.is_empty() and ground.get_child_count() == count and ground._water_slots.size() == 80, "expiry and stable bounded nodes"): return
			for slot in ground._water_slots:
				if not _verify(not slot.visible, "expired slot or ice remains"): return
		print("WATER FLOW STRESS finished ", checks, " checks; 200 cycles; stable slots=80")
		main.queue_free()
		await process_frame
		quit()
		return
	out = args[0] if not args.is_empty() else "/tmp/water-flow"
	DirAccess.make_dir_recursive_absolute(out)
	for i in range(5):
		var e = ENEMY.new()
		e.setup(["walker","armored","jumper"][i%3])
		e.manor = main.manor
		e.position = center + [Vector2(0,0),Vector2(35,35),Vector2(-54,24),Vector2(65,-15),Vector2(-55,-45)][i]
		e.hp = 1000
		e.max_hp = 1000
		e.set_process(false)
		e.z_as_relative = false
		e.z_index = main.manor.depth(e.position.y + 30)
		main.add_child(e)
		main.enemies.append(e)
	main._spawn_skill_effect("water_field",center,85.0,main.WATER_FIELD_VISUAL_DURATION)
	for age in [0.05,0.43,0.86,1.49]:
		_age(age)
		await _shot("water-%03d"%roundi(age*100))
	# Same stationary scene, fully formed shallow puddle: no moving wave or ripple.
	var a := Image.load_from_file(out.path_join("water-043.png"))
	var b := Image.load_from_file(out.path_join("water-086.png"))
	var water_crop := Rect2i(440,240,380,260)
	if not _verify(a.get_region(water_crop).get_data()==b.get_region(water_crop).get_data(), "steady shallow surface is pixel-identical across time"): return
	_reset()
	# Real frozen actor status is independent of the shallow frost surface.
	main._spawn_skill_effect("ice_field",center,110.0,1.15)
	for age in [0.12,0.38,0.72,0.93,1.09]:
		for e in main.enemies:
			e.freeze_timer = maxf(0.0, 0.55-age)
			e.queue_redraw()
		_age(age)
		await _shot("ice-%03d"%roundi(age*100))
	_reset()
	main._spawn_skill_effect("water_field",center+Vector2(-70,0),85.0,main.WATER_FIELD_VISUAL_DURATION)
	main._spawn_skill_effect("ice_field",center+Vector2(68,0),85.0,1.15)
	_age(0.75)
	await _shot("mixed-water-ice")
	_reset()
	# Use the existing fire-wall fixture: known open point by the east prop wall.
	var boundary := Vector2(1800,720)
	main.player.position = Vector2(1750,765)
	main.player.z_index = main.manor.depth(795)
	main.gameplay_camera.position = Vector2(1820,740)
	main.gameplay_camera.force_update_scroll()
	main._spawn_skill_effect("water_field",boundary,85.0,main.WATER_FIELD_VISUAL_DURATION)
	_age(0.86)
	await _shot("water-wall")
	_reset()
	main._spawn_skill_effect("ice_field",boundary,110.0,1.15)
	_age(0.72)
	await _shot("ice-wall")
	_reset()
	main.queue_free()
	await process_frame
	print("WATER FLOW CAPTURE finished")
	quit()
