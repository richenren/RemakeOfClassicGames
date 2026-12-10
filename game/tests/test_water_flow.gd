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
		# Exercise the actual bounded pool maximum, then repeatedly alternate
		# basic/evolved on the same slots, including time/region/material changes.
		for i in range(81):
			main._spawn_skill_effect("water_field", center + Vector2(i%10*12, floori(float(i)/10.0)*12), 85.0, 1.15)
		if not _verify(main.skill_effects.size() == 80 and ground._water_slots.size() == 80 and ground.get_child_count() == 80, "bounded one-sprite water pool and skill effect cap"): return
		_reset()
		var count: int = ground.get_child_count()
		var materials: Array[ShaderMaterial] = []
		for slot in ground._water_slots:
			materials.append(slot.material)
		for cycle in range(200):
			for i in range(8):
				main._spawn_skill_effect("water_field" if (i+cycle)%2==0 else "ice_field", center + Vector2(i*12,0), 85.0, 1.15)
			for tick in range(16):
				_age(tick*1.14/15.0)
				for i in range(8):
					var slot: Sprite2D = ground._water_slots[i]
					var basic := (i+cycle)%2==0
					var progress := tick*1.14/15.0/1.15
					var mat: ShaderMaterial = slot.material
					if not _verify(slot.visible and not slot.region_enabled and slot.texture == WATER.WATER_SURFACE, "mixed slot texture reset"): return
					if not _verify(mat == materials[i] and mat.shader == WATER.WATER_SURFACE_SHADER and mat.get_shader_parameter("walkable_mask") == main.manor.walkable_mask and bool(mat.get_shader_parameter("frozen")) == not basic and is_equal_approx(float(mat.get_shader_parameter("progress")),progress), "both surface timelines and ground mask"): return
			main._tick_skill_effects(1.2)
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
	main._spawn_skill_effect("water_field",center,85.0,1.15)
	for age in [0.05,0.43,0.86,1.07]:
		_age(age)
		await _shot("water-%03d"%roundi(age*100))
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
	main._spawn_skill_effect("water_field",center+Vector2(-70,0),85.0,1.15)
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
	main._spawn_skill_effect("water_field",boundary,85.0,1.15)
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
