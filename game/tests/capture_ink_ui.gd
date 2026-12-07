extends SceneTree
# Deterministic graphic-runtime fixture, not a live gameplay run.
const SCENE = preload("res://scenes/main.tscn")
var out_dir := ""
var main: Variant

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	if DisplayServer.get_name()=="headless":
		print("Capture requires a graphic display; use Xvfb or a desktop.")
		quit(0)
		return
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if not args.is_empty() else "user://ink-ui-preview"
	var absolute := ProjectSettings.globalize_path(out_dir)
	if DirAccess.make_dir_recursive_absolute(absolute) != OK:
		push_error("Cannot create screenshot directory: "+absolute)
		quit(1)
		return
	main = SCENE.instantiate()
	root.add_child(main)
	main.set_process(false)
	main.skills = {
		"copper_coin_sword":{"level":3,"branch":"pierce","evolved":""},
		"peachwood_sword":{"level":2,"branch":"","evolved":""},
		"water_array":{"level":5,"branch":"cold","evolved":"ice_array"},
		"fire_talisman":{"level":1,"branch":"","evolved":""}
	}
	main.primary_element = "water"
	main.element_cultivation_levels["water"] = 3
	main.general_upgrade_levels = {"swift_step":3,"spirit_gain":2,"spirit_sense":3,"vitality":2}
	main.artifacts = {"cold_relic":{"level":2},"body_jade":{"level":1}}
	main.active_skill_level = 2
	main.active_skill_cooldown = 3.2
	main.player.hp = 82
	main.player.level = 8
	main.elapsed_seconds = 444
	main.kills = 126
	main.boss_spawned = true
	main.spawn_enemy("boss")
	var boss = main.get_boss()
	boss.position = main.player.position + Vector2(100,-165)
	boss.hp = boss.max_hp*0.38
	boss.boss_phase = 2
	main.gameplay_camera.global_position = main.player.global_position
	await _shot("01-hud")
	var saved: Dictionary = main.skills.duplicate(true)
	main.skills.erase("water_array")
	await _shot("06-hud-three-skills")
	main.skills = saved
	await _capture_kill_pulse()
	main.kills = 126
	main.hud.kill_last_count = -1
	main.hud._advance_kill_feedback(0.0)
	var cards: Array[Dictionary] = [main._skill_card("earth_formation","skill_acquire"),main._general_card("spirit_gain"),main._active_skill_card()]
	main.level_cards = cards
	main.state = "level_up"
	await _shot("02-choice")
	main.state = "paused"
	await _shot("03-pause")
	main.state = "victory"
	main.elapsed_seconds = 638
	main.kills = 286
	main.player.level = 12
	await _shot("04-victory")
	main.state = "game_over"
	await _shot("05-defeat")
	main.queue_free()
	await process_frame
	quit(0)

func _shot(name: String) -> void:
	# Let the HUD state entrance finish, then capture the actual viewport.
	await create_timer(0.45).timeout
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.is_empty() or image.save_png(out_dir.path_join(name+".png")) != OK:
		push_error("Failed to capture: "+name)
		quit(1)
		return
	print("Saved graphic viewport: "+name)

func _capture_kill_pulse() -> void:
	# Record the actual viewport clipped to the right-side feedback area.
	# Advance the UI clock deterministically rather than relying on Xvfb frame rate.
	var folder := out_dir.path_join("kill-pulse")
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder)) != OK:
		push_error("Cannot create kill pulse capture directory")
		quit(1)
		return
	main.hud.set_process(false)
	main.hud.kill_last_count = -1
	main.kills = 49
	main.hud._advance_kill_feedback(0.0)
	for i in range(21):
		if i==2:
			main.kills=50
		if i==6:
			main.kills=53
		main.hud._advance_kill_feedback(0.045)
		main.hud.queue_redraw()
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var crop := image.get_region(Rect2i(980,0,300,230))
		if crop.save_png(folder.path_join("%02d.png"%i)) != OK:
			push_error("Failed to save kill feedback frame")
			quit(1)
			return
	main.hud.set_process(true)
	print("Saved 21 kill feedback viewport frames")
