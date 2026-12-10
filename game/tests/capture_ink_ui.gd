extends SceneTree
# Deterministic graphic-runtime fixture, not a live gameplay run.
const SCENE = preload("res://scenes/main.tscn")
const ENEMY = preload("res://scripts/enemy.gd")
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
	if "--water-ultimate-only" in args:
		await _capture_forward_frost()
		quit(0)
		return
	if "--production-only" in args:
		await _capture_production_fusions()
		quit(0)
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
	main.player.xp_to_next = 25
	main.player.xp = 16
	main.elapsed_seconds = 444
	main.kills = 126
	main.boss_spawned = true
	main.spawn_enemy("boss")
	var boss = main.get_boss()
	boss.position = main.player.position + Vector2(100,-165)
	boss.hp = boss.max_hp*0.38
	boss.boss_phase = 2
	main.gameplay_camera.global_position = main.player.global_position
	# Frozen projectile instance uses the actual game sprite and draw method.
	var sword = main._spawn_skill_projectile(boss,"copper_coin_sword",17.0)
	sword.position = main.player.position.lerp(boss.position,0.50)
	sword.queue_redraw()
	await _shot("01-hud")
	var saved: Dictionary = main.skills.duplicate(true)
	main.skills.erase("water_array")
	await _shot("06-hud-three-skills")
	main.skills = saved
	await _capture_hud_edges()
	await _capture_blink()
	await _capture_manor()
	await _capture_refinements()
	await _capture_artifact_eligibility()
	await _capture_lingfu_cards()
	await _capture_supplement_and_depth()
	await _capture_fire_actor_visibility()
	await _capture_kill_pulse()
	await _capture_health_pulse()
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
	await _capture_ultimates()
	await _capture_forward_frost()
	await _capture_altar_and_elites()
	await _capture_clock_hud()
	await _capture_b3_navigation()
	await _capture_dual_specialization()
	await _capture_fusion_framework()
	await _capture_production_fusions()
	quit(0)


func _choose_fixture_card(kind: String, field: String, value: String) -> bool:
	for i in range(main.level_cards.size()):
		var card: Dictionary=main.level_cards[i]
		if card.get("kind")==kind and str(card.get(field,""))==value:
			main._select_upgrade(i)
			return main.state=="playing"
	push_error("Missing real progression card: "+kind+" "+value)
	quit(1)
	return false


func _capture_dual_specialization() -> void:
	var folder:=out_dir.path_join("dual-specialization")
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))!=OK:
		quit(1)
		return
	main=SCENE.instantiate()
	root.add_child(main)
	main.set_process(false)
	main.merit_save_path=""
	for enemy in main.enemies:
		enemy.queue_free()
	main.enemies.clear()
	main.player.position=Vector2(1100,800)
	main.player.z_index=main.manor.depth(830)
	main.gameplay_camera.position=main.player.position
	main.gameplay_camera.force_update_scroll()
	main.player.facing=Vector2.RIGHT
	main.elapsed_seconds=344
	main.player.level=15
	main.player.xp_to_next=10000
	main.primary_element="metal"
	main.skills={"copper_coin_sword":{"level":5,"branch":"pierce","evolved":"golden_sword_array"},"water_array":{"level":3,"branch":"cold","evolved":""},"fire_talisman":{"level":3,"branch":"flame","evolved":""},"earth_formation":{"level":3,"branch":"mountain","evolved":""}}
	main.artifacts={"sword_manual":{"level":1},"talisman_scroll":{"level":1}}
	main.altar.completed=[true,false]
	main.altar.materials={main.SECONDARY_MATERIAL:1}
	main.ultimate.sync_unlock()
	# Seed only the fixture starting build. All selected cards use the real pool.
	# Two random eligible breakthroughs among three: guarantee the desired fixture pair.
	seed(20261208)
	for i in range(20):
		main._open_upgrade_choices()
		if main.level_cards.any(func(card): return card.get("kind")=="secondary_breakthrough" and card.get("element_id")=="water"):
			break
	await _shot("dual-specialization/01-breakthrough")
	if not _choose_fixture_card("secondary_breakthrough","element_id","water"):
		return
	main._open_upgrade_choices()
	await _shot("dual-specialization/02-core-and-level")
	if not _choose_fixture_card("artifact_acquire","artifact_id","cold_relic"):
		return
	main._open_upgrade_choices()
	if not _choose_fixture_card("skill_level","skill_id","water_array"):
		return
	main._open_upgrade_choices()
	await _shot("dual-specialization/03-evolution")
	if not _choose_fixture_card("skill_evolution","element_id","water"):
		return
	main.elapsed_seconds=392
	main.player.level=19
	main.altar.completed=[true,true]
	main.altar.materials["两仪合道符"]=1
	for i in range(7):
		var enemy: Node2D=ENEMY.new()
		enemy.setup(["walker","armored","jumper"][i%3])
		enemy.manor=main.manor
		enemy.position=main.player.position+Vector2(90+float(i%3)*64,float(i/3-1)*70+float(i%2)*15)
		enemy.z_as_relative=false
		enemy.z_index=main.manor.depth(enemy.position.y+30)
		enemy.max_hp=600
		enemy.hp=600
		main.add_child(enemy)
		main.enemies.append(enemy)
	await _shot("dual-specialization/04-two-ready")
	var key:=InputEventKey.new()
	key.pressed=true
	key.keycode=KEY_2
	main._input(key)
	main.secondary_ultimate.tick(1.1)
	await _shot("dual-specialization/05-secondary-cast")
	main.secondary_ultimate.tick(10.0)
	main.secondary_ultimate.tick(25.0)
	await _shot("dual-specialization/06-independent-charge")
	main.state="paused"
	await _shot("dual-specialization/07-pause-ledger")
	main.queue_free()
	await process_frame


# Test-only runtime: actual HUD/input/lifecycle captures, NOT the formal fusion VFX.
func _capture_fusion_framework() -> void:
	var folder:=out_dir.path_join("fusion-framework-fixture")
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))!=OK:
		quit(1)
		return
	var fixture_script=preload("res://tests/fusion_fixture.gd")
	var fixture=fixture_script.new()
	main=SCENE.instantiate()
	root.add_child(main)
	main.set_process(false)
	main.merit_save_path=""
	for enemy in main.enemies:
		enemy.queue_free()
	main.enemies.clear()
	main.player.position=Vector2(1100,800)
	main.player.z_index=main.manor.depth(830)
	main.gameplay_camera.position=main.player.position
	main.gameplay_camera.force_update_scroll()
	main.elapsed_seconds=395
	main.player.level=20
	main.player.xp=0
	main.player.xp_to_next=10000
	fixture_script.build(main,"metal","wood")
	main.altar.completed=[true,true]
	main.altar.materials={main.FUSION_MATERIAL:1}
	await _shot("fusion-framework-fixture/01-locked-production")
	fixture_script.build(main,"metal","thunder")
	if not main.fusion_ultimate.register_runtime("metal_thunder",fixture.runtime()) or not main._maybe_offer_fusion():
		push_error("Fusion fixture registration or confirmation failed")
		quit(1)
		return
	await _shot("fusion-framework-fixture/02-confirm")
	main._defer_fusion(main.fusion_confirmation_token)
	main.state="paused"
	await _shot("fusion-framework-fixture/03-deferred")
	main._open_fusion_confirmation("paused")
	if not main._confirm_fusion(main.fusion_confirmation_token):
		push_error("Fusion fixture confirmation failed")
		quit(1)
		return
	main.state="playing"
	await _shot("fusion-framework-fixture/04-three-slots")
	var key:=InputEventKey.new()
	key.keycode=KEY_3
	key.pressed=true
	main._input(key)
	main.ultimate_coordinator.tick(0.8)
	await _shot("fusion-framework-fixture/05-release-lock")
	main.ultimate_coordinator.tick(3.0)
	main.ultimate_coordinator.tick(36.0)
	await _shot("fusion-framework-fixture/06-independent-charge")
	main.state="paused"
	await _shot("fusion-framework-fixture/07-ledger")
	main.queue_free()
	await process_frame



func _capture_production_fusions() -> void:
	var folder:=out_dir.path_join("fusion-production")
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))!=OK:
		quit(1)
		return
	var fixture=preload("res://tests/fusion_fixture.gd")
	var phases: Dictionary={"metal_thunder":[0.30,0.73,1.18,3.25],"water_thunder":[0.54,1.08,1.55,3.25],"fire_earth":[0.48,0.96,2.72,4.22],"wood_fire":[0.34,1.26,2.68,3.66]}
	for pair in [["metal","thunder"],["water","thunder"],["fire","earth"],["wood","fire"]]:
		main=SCENE.instantiate()
		root.add_child(main)
		main.set_process(false)
		main.merit_save_path=""
		for enemy in main.enemies: enemy.queue_free()
		main.enemies.clear()
		main.player.position=Vector2(1100,800)
		main.player.facing=Vector2.RIGHT
		main.player.z_index=main.manor.depth(830)
		main.gameplay_camera.position=Vector2(1200,800)
		main.gameplay_camera.force_update_scroll()
		main.elapsed_seconds=400
		main.player.level=22
		main.player.xp=0
		main.player.xp_to_next=10000
		fixture.build(main,pair[0],pair[1])
		main.altar.completed=[true,true]
		main.altar.materials={main.FUSION_MATERIAL:1}
		var id: String=main.FUSION_RECIPES.pair_id(pair[0],pair[1])
		if not main._maybe_offer_fusion():
			push_error("Production fusion not eligible "+id)
			quit(1)
			return
		await _shot("fusion-production/"+id+"-confirm")
		if not main._confirm_fusion(main.fusion_confirmation_token) or not main.fusion_ultimate.cast():
			push_error("Production fusion failed "+id)
			quit(1)
			return
		var ctl: Variant=main.fusion_ultimate
		for i in range(7):
			var enemy: Node2D=ENEMY.new()
			enemy.setup(["walker","armored","jumper"][i%3])
			enemy.manor=main.manor
			enemy.position=main.player.position+Vector2(90+float(i%3)*95,float(i/3-1)*80+float(i%2)*17)
			enemy.z_as_relative=false
			enemy.z_index=main.manor.depth(enemy.position.y+30)
			enemy.max_hp=2000
			enemy.hp=2000
			main.add_child(enemy)
			main.enemies.append(enemy)
		for i in range(4):
			ctl.tick(float(phases[id][i])-ctl.age)
			await _shot("fusion-production/%s-%d"%[id,i+1])
		ctl.tick(10)
		if id=="wood_fire":
			main.player.position=Vector2(1600,700)
			main.player.z_index=main.manor.depth(730)
			main.gameplay_camera.position=Vector2(1720,700)
			main.gameplay_camera.force_update_scroll()
			ctl.energy=90
			if not ctl.cast():
				push_error("Wood-fire wall capture cast failed")
				quit(1)
				return
			ctl.tick(2.68)
			await _shot("fusion-production/wood_fire-wall")
			ctl.cancel()
		main.queue_free()
		await process_frame
	print("Saved 21 real production fusion viewport captures")

func _capture_b3_navigation() -> void:
	var folder:=out_dir.path_join("altar-b3")
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))!=OK:
		quit(1)
		return
	main=SCENE.instantiate()
	root.add_child(main)
	main.set_process(false)
	main.merit_save_path=""
	for enemy in main.enemies:
		enemy.queue_free()
	main.enemies.clear()
	main.elapsed_seconds=156
	main.player.position=Vector2(1200,800)
	main.player.z_index=main.manor.depth(main.player.position.y+30)
	main.gameplay_camera.position=main.player.position
	main.gameplay_camera.force_update_scroll()
	await _shot("altar-b3/01-west")
	main.altar.completed[0]=true
	main.elapsed_seconds=345
	main.player.position=Vector2(1200,1150)
	main.player.z_index=main.manor.depth(main.player.position.y+30)
	main.gameplay_camera.position=main.player.position
	main.gameplay_camera.force_update_scroll()
	await _shot("altar-b3/02-east")
	main.player.position=main.manor.ALTAR_SITES[1]
	main.gameplay_camera.position=main.player.position
	main.gameplay_camera.force_update_scroll()
	await _shot("altar-b3/03-arrived")
	main.altar.completed[1]=true
	main.elapsed_seconds=506
	main.kills=1007
	main.elite_kills=7
	main.run_merit=76
	main.player.level=22
	main.primary_element="fire"
	main.skills={"fire_talisman":{"level":5,"branch":"flame","evolved":"heavenfire_array"},"thunder_talisman":{"level":3,"branch":"","evolved":""},"peachwood_sword":{"level":1,"branch":"","evolved":""},"water_array":{"level":3,"branch":"","evolved":""}}
	main.artifacts={"talisman_scroll":{"level":2},"thunder_seal":{"level":1},"cold_relic":{"level":2}}
	main.element_cultivation_levels["fire"]=1
	main.element_cultivation_levels["water"]=1
	main.state="victory"
	await _shot("altar-b3/04-victory")
	main.skills={"water_array":{"level":3,"branch":"cold","evolved":""}}
	main.artifacts.clear()
	main.element_cultivation_levels["fire"]=0
	main.element_cultivation_levels["water"]=0
	main.general_upgrade_levels["vitality"]=1
	main.state="game_over"
	await _shot("altar-b3/05-defeat")
	main.queue_free()
	await process_frame


func _capture_clock_hud() -> void:
	var folder:=out_dir.path_join("clock-hud")
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))!=OK:
		quit(1)
		return
	main=SCENE.instantiate()
	root.add_child(main)
	main.set_process(false)
	main.merit_save_path=""
	for enemy in main.enemies:
		enemy.queue_free()
	main.enemies.clear()
	# Match the reported early-game upgrade modal, with the altar still locked.
	main.elapsed_seconds=16
	main.kills=6
	main.player.level=2
	main.state="level_up"
	main.level_cards.assign([main._skill_card("earth_formation","skill_acquire"),main._general_card("swift_step"),main._skill_card("copper_coin_sword","skill_acquire")])
	await _shot("clock-hud/04-early-choice")
	main.state="playing"
	main.level_cards.clear()
	main.elapsed_seconds=156
	main.player.level=18
	main.kills=545
	main.player.position=main.manor.ALTAR_SITES[0]
	main.player.z_index=main.manor.depth(main.player.position.y+30)
	main.gameplay_camera.position=main.player.position
	main.gameplay_camera.force_update_scroll()
	main.primary_element="metal"
	main.skills={"copper_coin_sword":{"level":5,"branch":"pierce","evolved":"golden_sword_array"},"fire_talisman":{"level":3,"branch":"flame","evolved":""},"water_array":{"level":3,"branch":"cold","evolved":""},"thunder_talisman":{"level":3,"branch":"chain","evolved":""}}
	main.artifacts={"sword_manual":{"level":1}}
	main.ultimate.sync_unlock()
	main.altar.start()
	main.altar.tick(18.0)
	await _shot("clock-hud/01-altar-active")
	main.player.position+=Vector2(180,0)
	main.altar.tick(1.0)
	await _shot("clock-hud/02-altar-decay")
	main.player.position=main.manor.ALTAR_SITES[0]
	main.altar.tick(0.0)
	# This isolated graphic fixture uses source art for single-element slots;
	# the third slot is intentionally a blank marked future placeholder.
	main.ultimate.element=""
	var hud: Node2D=main.hud
	var preview: Callable=func():
		var view:=root.get_visible_rect().size
		var layout: Array[Vector2]=hud._ultimate_slot_layout(view)
		var unit:=minf(view.x/1280.0,view.y/720.0)
		hud._draw_ultimate_slot(layout[0],36*unit,unit,"metal",1.0,false,"1")
		hud._draw_ultimate_slot(layout[1],36*unit,unit,"water",0.62,false,"2")
		var c: Vector2=layout[2]
		hud.draw_circle(c,36*unit,Color("#141d1b",0.90))
		hud.draw_arc(c,36*unit,0,TAU,48,Color("#c9a872"),2*unit,true)
		hud._center_text_outline(Rect2(c-Vector2(30,18)*unit,Vector2(60,36)*unit),"融合",maxi(10,roundi(17*unit)),Color("#e4c994"),1)
		hud._center_text_outline(Rect2(c+Vector2(-43,39)*unit,Vector2(86,18)*unit),"图标待设计",maxi(9,roundi(11*unit)),Color("#cfbd9d"),1)
		hud._center_text_outline(Rect2(c+Vector2(-36,-36)*unit,Vector2(18,18)*unit),"3",maxi(9,roundi(12*unit)),Color("#f4dfad"),1)
		hud._center_text_outline(Rect2(layout[0]+Vector2(-38,-72)*unit,Vector2(256,23)*unit),"未来奥义排版 · 仅预览",maxi(10,roundi(13*unit)),Color("#f0d7a5"),1)
	hud.draw.connect(preview)
	hud.queue_redraw()
	await _shot("clock-hud/03-future-layout-only")
	hud.draw.disconnect(preview)
	main.queue_free()
	await process_frame


func _capture_altar_and_elites() -> void:
	var folder:=out_dir.path_join("altar-elites")
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))!=OK:
		quit(1)
		return
	main=SCENE.instantiate()
	root.add_child(main)
	main.set_process(false)
	main.merit_save_path=""
	for enemy in main.enemies:
		enemy.queue_free()
	main.enemies.clear()
	main.elapsed_seconds=114
	main.player.position=main.manor.ALTAR_SITES[0]
	main.player.z_index=main.manor.depth(main.player.position.y+30)
	main.gameplay_camera.position=main.player.position
	main.gameplay_camera.force_update_scroll()
	var feedback_folder:=out_dir.path_join("feedback-refine")
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(feedback_folder))!=OK:
		quit(1)
		return
	main.heal_charges=2
	main.spawn_heal_pickup(main.player.position+Vector2(72,15))
	main._tick_heal_pickups(0.0)
	main.altar.tick(0.0)
	await _shot("feedback-refine/01-countdown-full-potion")
	main.elapsed_seconds=130
	main.altar.tick(0.0)
	await _shot("altar-elites/01-ready")
	main.altar.start()
	main.altar.tick(17)
	for i in range(9):
		var mob: Variant=ENEMY.new()
		mob.setup(["walker","jumper","armored"][i%3])
		if i in [2,5]:
			mob.make_elite("tough" if i==2 else "fury")
		mob.manor=main.manor
		mob.position=main.player.position+Vector2(65+(i%3)*64,45+float(i/3)*65)
		mob.z_as_relative=false
		mob.z_index=main.manor.depth(mob.position.y+30)
		main.add_child(mob)
		main.enemies.append(mob)
		mob.damaged.connect(main.damage_numbers.record)
		mob.take_damage([0.3,0.4,12.0,0.7,16.0,18.0,20.0,0.6,24.0][i])
	main.damage_numbers.tick(0.14)
	await _shot("altar-elites/02-active-combat")
	await _shot("feedback-refine/02-red-integer-damage")
	main.player.hp=60.0
	main.use_heal()
	main._tick_heal_pickups(0.01)
	await _shot("feedback-refine/03-potion-available")
	main.player.position+=Vector2(35,0)
	main._tick_heal_pickups(0.01)
	await _shot("feedback-refine/04-potion-collected")
	main.player.position=main.manor.ALTAR_SITES[0]
	main.altar.tick(13)
	await _shot("altar-elites/03-rare-reward")
	main.player.xp_to_next=10000
	main._select_upgrade(0)
	for mob in main.enemies:
		mob.queue_free()
	main.enemies.clear()
	main.damage_numbers.entries.clear()
	main.damage_numbers.queue_redraw()
	main.elapsed_seconds=560
	main.boss_spawned=true
	main.player.position=main.manor.ALTAR_SITES[1]
	main.player.z_index=main.manor.depth(main.player.position.y+30)
	main.gameplay_camera.position=main.player.position
	main.gameplay_camera.force_update_scroll()
	main.spawn_enemy("boss")
	var boss: Variant=main.get_boss()
	boss.position=main.player.position+Vector2(-210,95)
	boss.z_index=main.manor.depth(boss.position.y+30)
	boss.hp=boss.max_hp*0.46
	boss.boss_phase=2
	boss.take_damage(58)
	main.altar.start()
	main.altar.tick(29)
	main.damage_numbers.tick(0.24)
	await _shot("altar-elites/04-second-boss")
	main.altar.tick(16)
	# Deterministically display the real universal reward in a non-metal build.
	main.skills={"fire_talisman":{"level":3,"branch":"flame","evolved":""},"earth_formation":{"level":3,"branch":"mountain","evolved":""}}
	var rare_pool: Array[Dictionary]=main.altar._reward_cards(1)
	main.level_cards.assign([rare_pool[3],rare_pool[1],rare_pool[0]])
	await _shot("altar-elites/05-second-reward")
	main._select_upgrade(0)
	main.state="victory"
	await _shot("altar-elites/06-settlement")
	main.queue_free()
	await process_frame
	print("Saved 6 actual altar, elite and damage viewport captures")


func _capture_ultimates() -> void:
	var folder:=out_dir.path_join("ultimates")
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))!=OK:
		quit(1)
		return
	main=SCENE.instantiate()
	root.add_child(main)
	main.set_process(false)
	for enemy in main.enemies:
		enemy.queue_free()
	main.enemies.clear()
	main.player.position=Vector2(1100,800)
	main.player.z_index=main.manor.depth(830)
	main.gameplay_camera.position=Vector2(1200,800)
	main.gameplay_camera.force_update_scroll()
	main.player.facing=Vector2.RIGHT
	main.elapsed_seconds=405.0
	main.player.level=14
	var phases: Dictionary={"metal":[0.44,0.91,1.60],"wood":[0.55,1.25,2.7],"water":[0.55,1.3,2.3],"fire":[0.67,2.5,5.45],"earth":[0.83,1.58,2.25],"thunder":[0.63,1.74,2.96]}
	for id in phases:
		main.primary_element=id
		var def: Dictionary=main.ELEMENT_DEFS[id]
		var sid: String=def["skill_id"]
		main.skills={sid:{"level":5,"branch":main.SKILL_BRANCHES[sid][0]["id"],"evolved":def["evolution_id"]}}
		main.artifacts={def["artifact_id"]:{"level":1}}
		for i in range(7):
			var enemy: Node2D=ENEMY.new()
			enemy.setup(["walker","armored","jumper"][i%3])
			enemy.manor=main.manor
			enemy.position=main.player.position+Vector2(90+float(i%3)*63,float(i/3-1)*82+float(i%2)*15)
			enemy.z_as_relative=false
			enemy.z_index=main.manor.depth(enemy.position.y+30)
			enemy.max_hp=600
			enemy.hp=600
			main.add_child(enemy)
			main.enemies.append(enemy)
		main.ultimate.sync_unlock()
		if id=="fire":
			await _shot("ultimates/fire-ready")
		main.ultimate.cast()
		for i in range(3):
			main.ultimate.tick(float(phases[id][i])-main.ultimate.age)
			await _shot("ultimates/%s-%d"%[id,i+1])
		main.ultimate.tick(10)
		if id=="fire":
			await _shot("ultimates/fire-recharge")
		for enemy in main.enemies:
			enemy.queue_free()
		main.enemies.clear()
		main.skills.clear()
		main.ultimate.sync_unlock()
	main.queue_free()
	await process_frame
	print("Saved 20 actual single-element ultimate viewport captures")

func _capture_forward_frost() -> void:
	var folder:=out_dir.path_join("ice-ultimate")
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))!=OK:
		quit(1)
		return
	main=SCENE.instantiate()
	root.add_child(main)
	main.set_process(false)
	main.merit_save_path=""
	for enemy in main.enemies:
		enemy.queue_free()
	main.enemies.clear()
	var at:=Vector2(1050,840)
	main.player.position=at
	main.player.z_index=main.manor.depth(at.y+30.0)
	main.player.facing=Vector2(1,-0.3).normalized()
	main.gameplay_camera.position=at+Vector2(135,-20)
	main.gameplay_camera.force_update_scroll()
	main.elapsed_seconds=405
	main.player.level=14
	main.primary_element="water"
	main.skills={"water_array":{"level":5,"branch":"cold","evolved":"ice_array"}}
	main.artifacts={"cold_relic":{"level":1}}
	main.ultimate.sync_unlock()
	main.ultimate.cast()
	var dir: Vector2=main.ultimate.direction
	for i in range(9):
		var enemy: Node2D=ENEMY.new()
		enemy.setup(["walker","armored","jumper"][i%3])
		enemy.manor=main.manor
		var offsets: Array[Vector2]=[Vector2(66,12),Vector2(123,-53),Vector2(143,42),Vector2(203,-66),Vector2(209,88),Vector2(274,16),Vector2(295,-97),Vector2(-80,-15),Vector2(140,180)]
		enemy.position=at+offsets[i].rotated(dir.angle())
		enemy.z_as_relative=false
		enemy.z_index=main.manor.depth(enemy.position.y+30)
		enemy.max_hp=600
		enemy.hp=600
		main.add_child(enemy)
		main.enemies.append(enemy)
	# Capture actual viewport frames at fixed simulation timestamps, not resized art.
	# Hold actors at fixed positions to make the cast origin and front easy to compare.
	for i in range(33):
		var t:=float(i)*0.10
		var delta:=maxf(0.0,t-main.ultimate.age) if main.ultimate.active else 0.0
		for enemy in main.enemies:
			enemy.freeze_timer=maxf(0.0,enemy.freeze_timer-delta)
			enemy.wet_timer=maxf(0.0,enemy.wet_timer-delta)
			enemy.hit_flash=maxf(0.0,enemy.hit_flash-delta)
			enemy.queue_redraw()
		main.ultimate.tick(delta)
		main.damage_numbers.tick(delta)
		await process_frame
		await RenderingServer.frame_post_draw
		var frame:=root.get_texture().get_image()
		if frame==null or frame.is_empty() or frame.save_jpg(folder.path_join("frame-%02d.jpg"%i),0.92)!=OK:
			push_error("Failed to capture forward frost frame %d"%i)
			quit(1)
			return
		if i in [1,4,8,12,23]:
			if frame.save_png(folder.path_join("phase-%02d.png"%i))!=OK:
				quit(1)
				return
	# East station footprint: both quads must use the true manor mask.
	for e in main.enemies:
		e.queue_free()
	main.enemies.clear()
	main.player.position=Vector2(1750,720)
	main.player.facing=Vector2.RIGHT
	main.player.z_index=main.manor.depth(750)
	main.gameplay_camera.position=Vector2(1880,740)
	main.gameplay_camera.force_update_scroll()
	main.ultimate.energy=main.ultimate.RECHARGE
	if not main.ultimate.cast():
		push_error("Failed C2 wall cast")
		quit(1)
		return
	main.ultimate.tick(1.2)
	await _shot("ice-ultimate/wall")
	main.ultimate.cancel()
	main.queue_free()
	await process_frame
	print("Saved 33 actual forward frost viewport frames and 6 phase/wall captures")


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

func _lingfu_frame(folder: String, name: String, delta: float, pointer: Vector2) -> void:
	main.hud.ui_clock+=delta
	main.hud._advance_card_animation(delta,pointer)
	main.hud.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var frame:=root.get_texture().get_image()
	if frame.save_jpg(folder.path_join(name+".jpg"),0.91)!=OK:
		push_error("Failed to capture lingfu animation "+name)
		quit(1)


func _capture_lingfu_cards() -> void:
	var folder:=out_dir.path_join("lingfu")
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))!=OK:
		push_error("Cannot create lingfu capture folder")
		quit(1)
		return
	var saved_cards: Array[Dictionary]=main.level_cards.duplicate(true)
	var saved_skills: Dictionary=main.skills.duplicate(true)
	var saved_general: Dictionary=main.general_upgrade_levels.duplicate(true)
	var saved_artifacts: Dictionary=main.artifacts.duplicate(true)
	var saved_cooldowns: Dictionary=main.skill_cooldowns.duplicate(true)
	var saved_primary: String=main.primary_element
	var saved_state: String=main.state
	var saved_elapsed: float=main.elapsed_seconds
	var saved_rerolls: int=main.rerolls_remaining
	var saved_xp: int=main.player.xp
	var boss=main.get_boss()
	main.enemies.erase(boss)
	boss.hide()
	main.boss_spawned=false
	main.elapsed_seconds=22.0
	main.skills={"fire_talisman":{"level":1,"branch":"","evolved":""}}
	main.primary_element=""
	main.general_upgrade_levels.clear()
	main.artifacts.clear()
	main.rerolls_remaining=3
	main.player.xp=0
	main.hud.set_process(false)
	var normal: Array[Dictionary]=[main._skill_card("thunder_talisman","skill_acquire"),main._skill_card("fire_talisman","skill_level"),main._general_card("spirit_sense")]
	main.level_cards=normal.duplicate(true)
	main.state="level_up"
	main.hud.card_signature=""
	var layout: Dictionary=main.hud._level_up_layout(root.get_texture().get_size())
	var middle: Vector2=layout["cards"][1].get_center()
	var away:=Vector2(20,20)
	for i in range(8):
		await _lingfu_frame(folder,"enter-%02d"%i,0.045,away)
	for i in range(4):
		await _lingfu_frame(folder,"hover-%02d"%i,0.04,middle)
	var still:=root.get_texture().get_image()
	if still.save_png(folder.path_join("confirmed-hover.png"))!=OK:
		push_error("Failed to save hovered card screenshot")
		quit(1)
	if not main.hud.request_card_selection(1):
		push_error("Fixture could not select fire card")
		quit(1)
	for i in range(7):
		await _lingfu_frame(folder,"select-%02d"%i,0.04,middle)
	# Restore the old set to demonstrate the real refresh transaction independently.
	main.skills={"fire_talisman":{"level":1,"branch":"","evolved":""}}
	main.level_cards=normal.duplicate(true)
	main.state="level_up"
	main.hud._advance_card_animation(0.4,away)
	if not main.hud.request_card_refresh():
		push_error("Fixture could not refresh normal cards")
		quit(1)
	for i in range(10):
		await _lingfu_frame(folder,"refresh-%02d"%i,0.045,away)
	# A real evolution candidate shows the exclusive gold border sweep.
	main.primary_element="water"
	main.skills={"water_array":{"level":5,"branch":"cold","evolved":""}}
	main.artifacts={"cold_relic":{"level":1}}
	var evolutions: Array[Dictionary]=main._collect_evolution_candidates()
	main.level_cards.assign([evolutions[0],main._general_card("vitality"),main._skill_card("thunder_talisman","skill_acquire")])
	main.hud._advance_card_animation(0.4,away)
	await _lingfu_frame(folder,"evolution-00",0.12,away)
	main.skills=saved_skills
	main.general_upgrade_levels=saved_general
	main.artifacts=saved_artifacts
	main.skill_cooldowns=saved_cooldowns
	main.primary_element=saved_primary
	main.level_cards=saved_cards
	main.state=saved_state
	main.elapsed_seconds=saved_elapsed
	main.rerolls_remaining=saved_rerolls
	main.player.xp=saved_xp
	main.enemies.append(boss)
	boss.show()
	main.boss_spawned=true
	main.hud.card_signature=""
	main.hud.set_process(true)
	print("Saved 30 lingfu animation frames and hovered real viewport")


func _capture_boss_warning() -> void:
	var folder:=out_dir.path_join("boss-warning")
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))!=OK:
		quit(1)
		return
	# Same viewport, two complete slow cycles at 100 ms intervals.
	for i in range(26):
		main.elapsed_seconds=450.0+float(i)*0.1
		main.hud.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_jpg(folder.path_join("pulse-%02d.jpg"%i),0.91)!=OK:
			push_error("Failed to capture boss warning")
			quit(1)
	print("Saved 26 blood warning pulse frames")


func _capture_refinements() -> void:
	var folder := out_dir.path_join("refinements")
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder)) != OK:
		push_error("Cannot create refinement capture folder")
		quit(1)
		return
	var boss = main.get_boss()
	var elapsed: float = main.elapsed_seconds
	var saved: Array[Dictionary] = main.level_cards.duplicate(true)
	var old_state: String = main.state
	var p = main.player
	var old_pos: Vector2 = p.position
	var old_cam: Vector2 = main.gameplay_camera.position
	main.enemies.erase(boss)
	boss.hide()
	main.boss_spawned=false
	main.elapsed_seconds=147.0
	main.level_cards.assign([main._artifact_card("sword_manual","artifact_acquire"),main._skill_card("peachwood_sword","skill_level"),main._general_card("vitality")])
	main.state="level_up"
	await _shot("refinements/01-choice-countdown")
	main.state="playing"
	main.elapsed_seconds=450.625
	await _shot("refinements/02-final-countdown")
	await _capture_boss_warning()
	main.elapsed_seconds=451.25
	# Place the actor at the exact physical stop in front of the diagonal coffin.
	var start: Vector2 = Vector2(1135,443)*main.manor.SCALE
	p.position=main.manor.clip_segment(start,Vector2(1179,443)*main.manor.SCALE,13.0)
	p.z_index=main.manor.depth(p.position.y+30.0)
	main.gameplay_camera.position=p.position
	main.gameplay_camera.force_update_scroll()
	p.queue_redraw()
	await _shot("refinements/03-coffin-contact")
	p.position=old_pos
	p.z_index=main.manor.depth(p.position.y+30.0)
	main.gameplay_camera.position=old_cam
	main.gameplay_camera.force_update_scroll()
	p.queue_redraw()
	main.enemies.append(boss)
	boss.show()
	main.boss_spawned=true
	main.elapsed_seconds=elapsed
	main.level_cards=saved
	main.state=old_state


func _capture_artifact_eligibility() -> void:
	var folder := out_dir.path_join("artifact-eligibility")
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder)) != OK:
		push_error("Cannot create artifact eligibility capture folder")
		quit(1)
		return
	var saved_skills: Dictionary = main.skills.duplicate(true)
	var saved_artifacts: Dictionary = main.artifacts.duplicate(true)
	var saved_cards: Array[Dictionary] = main.level_cards.duplicate(true)
	var saved_primary: String = main.primary_element
	var saved_state: String = main.state
	main.primary_element = "metal"
	main.skills = {
		"fire_talisman":{"level":3,"branch":"flame","evolved":""},
		"thunder_talisman":{"level":3,"branch":"chain","evolved":""},
		"copper_coin_sword":{"level":5,"branch":"pierce","evolved":"golden_sword_array"},
		"water_array":{"level":3,"branch":"cold","evolved":""}
	}
	main.artifacts = {"sword_manual":{"level":1}}
	main.level_cards.assign([main._artifact_card("cold_relic","artifact_acquire"),main._artifact_card("sword_manual","artifact_level"),main._general_card("vitality")])
	main.state = "level_up"
	await _shot("artifact-eligibility/01-owned-secondary")
	main.skills = saved_skills
	main.artifacts = saved_artifacts
	main.level_cards = saved_cards
	main.primary_element = saved_primary
	main.state = saved_state


func _capture_manor() -> void:
	var folder := out_dir.path_join("manor")
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder)) != OK:
		push_error("Cannot create manor capture directory")
		quit(1)
		return
	var p = main.player
	var cam: Camera2D = main.gameplay_camera
	var old_pos: Vector2 = p.position
	var old_zoom: Vector2 = cam.zoom
	var old_cam: Vector2 = cam.position
	# Actual complete map and native-size foreground/behind-roof views.
	var positions := [Vector2(1200,800),Vector2(1200,590),Vector2(1000,110)]
	for i in range(3):
		p.position=positions[i]
		p.z_index=main.manor.depth(p.position.y+30.0)
		cam.position=p.position
		cam.zoom=Vector2.ONE*0.45 if i==0 else Vector2.ONE
		cam.force_update_scroll()
		p.queue_redraw()
		main.hud.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		if frame.save_png(folder.path_join("%02d.png"%i)) != OK:
			push_error("Failed to capture manor viewport")
			quit(1)
			return
	p.position=old_pos
	p.z_index=main.manor.depth(p.position.y+30.0)
	cam.zoom=old_zoom
	cam.position=old_cam
	cam.force_update_scroll()
	p.queue_redraw()
	print("Saved 3 actual manor viewport images")


func _capture_blink() -> void:
	var folder := out_dir.path_join("blink")
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder)) != OK:
		push_error("Cannot create blink capture folder")
		quit(1)
		return
	# Deterministic ready, active trail and cooled-down frames; real viewport.
	var p = main.player
	var original: Vector2 = p.position
	var original_facing: Vector2 = p.facing
	var original_invuln: float = p.invuln_time
	for i in range(3):
		if i == 1:
			p.try_blink(Vector2.RIGHT)
			p.tick(p.BLINK_MOVE_DURATION*0.5)
			main.gameplay_camera.global_position = p.global_position
		elif i == 2:
			p.tick(p.BLINK_MOVE_DURATION*0.5)
			p.blink_trail_time = 0.0
			p.blink_cooldown = 2.8
		p.queue_redraw()
		main.hud.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		if frame.save_png(folder.path_join("%02d.png"%i)) != OK:
			push_error("Failed to capture blink frame")
			quit(1)
			return
	p.position = original
	p.facing = original_facing
	p.blink_cooldown = 0.0
	p.blink_trail_time = 0.0
	p.blink_elapsed = p.BLINK_MOVE_DURATION
	p.invuln_time = original_invuln
	# Fixed inspection camera: real intermediate player positions, one sample every 20ms.
	p.try_blink(Vector2.RIGHT)
	main.gameplay_camera.global_position=original
	main.gameplay_camera.force_update_scroll()
	for i in range(14):
		if i>0:
			p.tick(0.02)
		p.queue_redraw()
		main.hud.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_jpg(folder.path_join("motion-%02d.jpg"%i),0.91)!=OK:
			push_error("Failed to capture moving blink")
			quit(1)
	p.position=original
	p.facing=original_facing
	p.blink_cooldown=0.0
	p.blink_trail_time=0.0
	p.blink_elapsed=p.BLINK_MOVE_DURATION
	p.invuln_time=original_invuln
	main.gameplay_camera.global_position = p.global_position
	p.queue_redraw()
	print("Saved 3 blink viewport states")


func _capture_supplement_and_depth() -> void:
	var folder:=out_dir.path_join("supplement-depth")
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))!=OK:
		quit(1)
		return
	var saved_cards: Array[Dictionary]=main.level_cards.duplicate(true)
	var state: String=main.state
	var original_pos: Vector2=main.player.position
	var original_camera: Vector2=main.gameplay_camera.position
	var saved_skills: Dictionary=main.skills.duplicate(true)
	var saved_artifacts: Dictionary=main.artifacts.duplicate(true)
	var saved_cultivation: Dictionary=main.element_cultivation_levels.duplicate(true)
	var saved_fields: Array[Dictionary]=main.fire_zones.duplicate(true)
	var saved_effects: Array[Dictionary]=main.skill_effects.duplicate(true)
	var saved_wood: Array[Dictionary]=main.wood_vines.duplicate(true)
	var boss=main.get_boss()
	var was_spawned: bool=main.boss_spawned
	var saved_elapsed: float=main.elapsed_seconds
	if boss!=null:
		main.enemies.erase(boss)
		boss.hide()
	main.boss_spawned=false
	main.elapsed_seconds=132.0
	main.state="level_up"
	var ids:=["metal","wood","water","fire","earth","thunder"]
	for row in range(2):
		for group in range(2):
			var cards: Array[Dictionary]=[]
			for c in range(3):
				var id: String=ids[group*3+c]
				cards.append(main._artifact_card(main.ELEMENT_DEFS[id]["artifact_id"],"artifact_acquire") if row==0 else main._element_cultivation_card(id))
			main.level_cards.assign(cards)
			await _shot("supplement-depth/icons-%d-%d"%[row,group])
	main.artifacts={"sword_manual":{"level":1},"talisman_scroll":{"level":1},"thunder_seal":{"level":1}}
	for id in ids:
		main.element_cultivation_levels[id]=1
	main.state="paused"
	await _shot("supplement-depth/ledger")
	main.state="playing"
	main.player.position=Vector2(1200,540)*main.manor.SCALE
	main.player.z_index=main.manor.depth(main.player.position.y+30)
	main.gameplay_camera.position=main.player.position
	main.gameplay_camera.force_update_scroll()
	main.fire_zones.clear()
	main.skill_effects.clear()
	main.wood_vines.clear()
	var c: Vector2=Vector2(1270,521)*main.manor.SCALE
	main._spawn_fire_zone(c,5,true)
	main.fire_zones[0]["time"]=2.7
	main.area_depth_vfx_layer.sync()
	main.queue_redraw()
	await _shot("supplement-depth/fire-edge")
	main.fire_zones.clear()
	main.skill_effects.clear()
	main._spawn_skill_effect("ice_field",c,110,2)
	main.skill_effects[0]["time"]=1.4
	main._queue_element_vfx_redraw()
	main.area_depth_vfx_layer.sync()
	await _shot("supplement-depth/water-edge")
	main.skill_effects.clear()
	main._spawn_skill_effect("earth_seal",c,120,0.75)
	main.skill_effects[0]["time"]=0.35
	main._queue_element_vfx_redraw()
	main.area_depth_vfx_layer.sync()
	await _shot("supplement-depth/earth-edge")
	main.skill_effects.clear()
	main.wood_vines.assign([{"age":0.4,"fade":0.0,"foot":c+Vector2(0,30),"size":Vector2(52,75),"evolved":true,"hit":true,"grow":0.3,"bound":1.0,"seed":0}])
	main._queue_wood_redraw()
	main._queue_element_vfx_redraw()
	main.area_depth_vfx_layer.sync()
	await _shot("supplement-depth/wood-edge")
	main.player.position=original_pos
	main.player.z_index=main.manor.depth(original_pos.y+30)
	main.gameplay_camera.position=original_camera
	main.gameplay_camera.force_update_scroll()
	main.skills=saved_skills
	main.artifacts=saved_artifacts
	main.element_cultivation_levels=saved_cultivation
	main.level_cards=saved_cards
	main.fire_zones=saved_fields
	main.skill_effects=saved_effects
	main.wood_vines=saved_wood
	main._queue_element_vfx_redraw()
	main._queue_wood_redraw()
	main.area_depth_vfx_layer.sync()
	main.state=state
	main.elapsed_seconds=saved_elapsed
	main.boss_spawned=was_spawned
	if boss!=null:
		main.enemies.append(boss)
		boss.show()
	print("Saved 9 supplement and depth viewport captures")


func _capture_fire_actor_visibility() -> void:
	# Actual viewport: compare the same actors with no fire, basic fire, and
	# evolved/overlapping fire. Their poses and positions stay unchanged.
	var folder := out_dir.path_join("fire-actors")
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))!=OK:
		quit(1)
		return
	var saved_pos: Vector2=main.player.position
	var saved_camera: Vector2=main.gameplay_camera.position
	var saved_fields: Array[Dictionary]=main.fire_zones.duplicate(true)
	var saved_effects: Array[Dictionary]=main.skill_effects.duplicate(true)
	var saved_wood: Array[Dictionary]=main.wood_vines.duplicate(true)
	var saved_enemies: Array=main.enemies.duplicate()
	for enemy in saved_enemies:
		enemy.hide()
	var center := Vector2(1200,800)
	main.player.position=center+Vector2(75,30)
	main.player.z_index=main.manor.depth(main.player.position.y+30)
	main.player.queue_redraw()
	main.gameplay_camera.position=center
	main.gameplay_camera.force_update_scroll()
	main.fire_zones.clear()
	main.skill_effects.clear()
	main.wood_vines.clear()
	main._queue_element_vfx_redraw()
	main._queue_wood_redraw()
	var actors: Array[Node2D]=[]
	for i in range(4):
		var actor: Node2D=ENEMY.new()
		actor.setup(["walker","armored","jumper","boss"][i])
		actor.position=center+[Vector2(-52,-47),Vector2(-55,36),Vector2(6,3),Vector2(55,-68)][i]
		actor.z_as_relative=false
		actor.z_index=main.manor.depth(actor.position.y+30)+(1 if i==3 else 0)
		if i==2:
			actor.hop_height=15.0
		main.add_child(actor)
		actors.append(actor)
	main.area_depth_vfx_layer.sync()
	await _shot("fire-actors/01-control")
	main._spawn_fire_zone(center,5,false)
	main.skill_effects.clear()
	main.area_depth_vfx_layer.sync()
	await _shot("fire-actors/02-normal")
	main.fire_zones.clear()
	main._spawn_fire_zone(center,5,true)
	main._spawn_fire_zone(center+Vector2(-40,18),4,false)
	main.skill_effects.clear()
	main.area_depth_vfx_layer.sync()
	await _shot("fire-actors/03-evolved-overlap")
	for actor in actors:
		actor.queue_free()
	for enemy in saved_enemies:
		enemy.show()
	main.player.position=saved_pos
	main.player.z_index=main.manor.depth(saved_pos.y+30)
	main.player.queue_redraw()
	main.gameplay_camera.position=saved_camera
	main.gameplay_camera.force_update_scroll()
	main.fire_zones=saved_fields
	main.skill_effects=saved_effects
	main.wood_vines=saved_wood
	main._queue_element_vfx_redraw()
	main._queue_wood_redraw()
	main.area_depth_vfx_layer.sync()
	print("Saved 3 actual ground-fire actor visibility viewport captures")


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

func _capture_health_pulse() -> void:
	var folder := out_dir.path_join("health-pulse")
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder)) != OK:
		push_error("Cannot create health feedback capture directory")
		quit(1)
		return
	main.hud.set_process(false)
	var boss = main.get_boss()
	var original_hp: float = main.player.hp
	var original_boss_hp: float = boss.hp
	main.hud._advance_vital_feedback(0.0)
	for i in range(24):
		if i == 2:
			main.player.hp = 37
			boss.hp = boss.max_hp * 0.22
		if i == 14:
			main.player.hp = 64
			main.player.xp = 20
		main.hud.ui_clock += 0.05
		main.hud._advance_vital_feedback(0.05)
		main.hud.queue_redraw()
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if image.save_png(folder.path_join("%02d.png"%i)) != OK:
			push_error("Failed to save health feedback frame")
			quit(1)
			return
	main.player.hp = original_hp
	boss.hp = original_boss_hp
	main.player.xp = 16
	main.hud.set_process(true)
	print("Saved 24 health feedback viewport frames")

# Snapshot real HUD at low/full/zero HP and a two-skill build, then restore the original fixture.
func _capture_hud_edges() -> void:
	var folder := out_dir.path_join("hud-edges")
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder)) != OK:
		push_error("Cannot create HUD edge capture directory")
		quit(1)
		return
	var saved_skills: Dictionary = main.skills.duplicate(true)
	var saved_general: Dictionary = main.general_upgrade_levels.duplicate(true)
	var saved_hp: float = main.player.hp
	var saved_level: int = main.player.level
	main.skills = {"fire_talisman":{"level":3,"branch":"","evolved":""},"thunder_talisman":{"level":1,"branch":"","evolved":""}}
	main.general_upgrade_levels = {"swift_step":0,"spirit_gain":0,"spirit_sense":0,"vitality":0}
	main.player.level = 5
	for entry in [["full",1.0],["low",0.01],["zero",0.0]]:
		main.player.hp = main.player.max_hp*float(entry[1])
		main.hud.player_health_fx.clear()
		main.hud._advance_vital_feedback(0.0)
		main.hud.queue_redraw()
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if image.save_png(folder.path_join(str(entry[0])+".png")) != OK:
			push_error("Failed to save HUD edge capture")
			quit(1)
			return
	main.skills = saved_skills
	main.general_upgrade_levels = saved_general
	main.player.hp = saved_hp
	main.player.level = saved_level
	main.hud.player_health_fx.clear()
	main.hud._advance_vital_feedback(0.0)
