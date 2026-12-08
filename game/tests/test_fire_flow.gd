extends SceneTree
const SCENE=preload("res://scenes/main.tscn")
const FIRE=preload("res://scripts/fire_field_vfx.gd")
const ENEMY=preload("res://scripts/enemy.gd")
var main
var out: String
func _initialize() -> void:
	call_deferred("_run")
func _actors(center: Vector2) -> void:
	for e in main.enemies: e.queue_free()
	main.enemies.clear()
	for i in range(7):
		var e=ENEMY.new()
		e.setup(["walker","armored","jumper"][i%3])
		e.manor=main.manor
		e.position=center+[Vector2(-40,-35),Vector2(45,33),Vector2(10,-15),Vector2(-55,32),Vector2(90,10),Vector2(-128,-22),Vector2(20,100)][i]
		e.max_hp=2000
		e.hp=2000
		e.set_process(false)
		e.z_as_relative=false
		e.z_index=main.manor.depth(e.position.y+30)
		main.add_child(e)
		main.enemies.append(e)
func _set_age(age: float) -> void:
	for z in main.fire_zones:
		z["time"]=maxf(0,float(z["duration"])-age)
	main.area_depth_vfx_layer.sync()
func _shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	if im==null or im.is_empty() or im.save_png(out.path_join(name+".png"))!=OK:
		push_error("Capture failed "+name)
		quit(1)
# Runtime fixture: the player actually accepts an evolution card while both
# basic fire and another school's attack are present.
func _replacement_setup(center: Vector2) -> void:
	main.fire_zones.clear()
	main.skill_effects.clear()
	main.primary_element="fire"
	main.secondary_element="earth"
	main.skills={"fire_talisman":{"level":5,"branch":"flame","evolved":""},"earth_formation":{"level":5,"branch":"mountain","evolved":"earth_seal"}}
	main.artifacts={"talisman_scroll":{"level":1},"formation_manual":{"level":1}}
	main.player.position=center-Vector2(140,-25)
	main.player.z_index=main.manor.depth(main.player.position.y+30)
	main.gameplay_camera.position=center
	main.gameplay_camera.force_update_scroll()
	_actors(center)
	main.fire_zone_timer=0.0
	main._tick_fire_zones(0.01)
	assert(main.fire_zones.size()==1 and not main.fire_zones[0]["evolved_visual"])
	_set_age(0.75)

func _replace_fire() -> void:
	var choices: Array=main._collect_evolution_candidates()
	assert(choices.size()==1 and choices[0]["skill_id"]=="fire_talisman")
	main._apply_upgrade(choices[0])
	assert(main.fire_zones.is_empty() and main.area_depth_vfx_layer.used==0)
	assert(main.skills["earth_formation"]["evolved"]=="earth_seal")

func _cast_evolved_fire() -> void:
	main._cast_auto_skill("fire_talisman",main.enemies[0])
	for projectile in main.projectiles: projectile.speed=10000
	main._tick_projectiles(0.1)
	assert(not main.fire_zones.is_empty())
	for zone in main.fire_zones: assert(zone["evolved_visual"])
	for effect in main.skill_effects: assert(effect["kind"]!="fire")

func _run() -> void:
	var args:=OS.get_cmdline_user_args()
	main=SCENE.instantiate()
	root.add_child(main)
	main.set_process(false)
	main.merit_save_path=""
	main.skills={"fire_talisman":{"level":1,"branch":"","evolved":""}}
	main.player.position=Vector2(1060,825)
	main.player.z_index=main.manor.depth(855)
	main.gameplay_camera.position=Vector2(1200,800)
	main.gameplay_camera.force_update_scroll()
	main.elapsed_seconds=70
	var center:=Vector2(1200,800)
	_actors(center)
	main.fire_zones.clear()
	main._spawn_fire_zone(center,1,false)
	main.skill_effects.clear()
	if "--test" in args:
		var checks:=0
		for repeat in range(200):
			main.fire_zones.clear()
			for i in range(4): main._spawn_fire_zone(center+Vector2(i*40,0),5 if i%2 else 1,i%2==1)
			main.skill_effects.clear()
			for t in range(40):
				_set_age(t*0.075)
				assert(main.area_depth_vfx_layer.used==4)
				var pool: Array=main.area_depth_vfx_layer.slots
				assert(pool.size()==4)
				for s in pool:
					assert(s.texture==(FIRE.EVOLVED_FLOW if s.get_index()%2 else FIRE.BASIC_FLOW) and s.z_index==14)
					if s.texture==FIRE.EVOLVED_FLOW: assert(not s.flip_h)
					assert(Rect2(Vector2.ZERO,s.texture.get_size()).encloses(s.region_rect))
				checks+=6
			main.fire_zones.clear()
			main.area_depth_vfx_layer.sync()
			for s in main.area_depth_vfx_layer.slots: assert(not s.visible)
			checks+=1
		print("FLOW MIXED FIRE ",checks," checks, 200 repetitions x 4 fields, stable slots=",main.area_depth_vfx_layer.slots.size())
		_replacement_setup(center)
		# Another evolved school's queued hit must survive the fire card.
		main._cast_auto_skill("earth_formation",main.enemies[0])
		# Remove only its visual telegraph in this fixture so the ground pool is fire-only.
		main.skill_effects.clear()
		assert(main.pending_area_attacks.size()==1)
		_replace_fire()
		assert(main.pending_area_attacks.size()==1 and main.pending_area_attacks[0]["evolved"])
		main._tick_pending_area_attacks(0.2)
		assert(main.pending_area_attacks.is_empty())
		main.skill_effects.clear()
		for e in main.enemies:
			e.max_hp=1000000
			e.hp=1000000
			e.wet_timer=0
		for cycle in range(200):
			main.fire_zone_timer=0.0
			_cast_evolved_fire()
			for t in range(40):
				main._tick_fire_zones(0.1)
				main._tick_skill_effects(0.1)
				main.area_depth_vfx_layer.sync()
				assert(main.fire_zones.size()<=4)
				for zone in main.fire_zones: assert(zone["evolved_visual"])
			assert(main.fire_zones.is_empty() and main.area_depth_vfx_layer.used==0)
			assert(main.area_depth_vfx_layer.slots.size()==4)
		print("EVOLUTION REPLACEMENT FIRE 200 cycles, no base fields, stable slots=4")
		quit()
		return
	if DisplayServer.get_name()=="headless":
		push_error("Actual display required")
		quit(1)
		return
	out=args[0]
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	for i in range(4):
		_set_age([0.0,0.18,0.75,2.95][i])
		await _shot("basic-%d"%i)
	main.fire_zones.clear()
	for i in range(4):
		main._spawn_fire_zone(center+Vector2((i%2)*105-52,(i/2)*85-42),1,false)
	main.skill_effects.clear()
	_set_age(1.42)
	await _shot("four")
	main.fire_zones.clear()
	main.player.position=Vector2(1750,765)
	main.player.z_index=main.manor.depth(795)
	main.gameplay_camera.position=Vector2(1820,740)
	main.gameplay_camera.force_update_scroll()
	_actors(Vector2(1750,740))
	main._spawn_fire_zone(Vector2(1800,720),2,false)
	main.skill_effects.clear()
	_set_age(1.42)
	await _shot("wall")
	main.fire_zones.clear()
	main.gameplay_camera.position=center
	main.gameplay_camera.force_update_scroll()
	main.player.position=Vector2(1060,825)
	main.player.z_index=main.manor.depth(855)
	_actors(center)
	main._spawn_fire_zone(center,5,true)
	main.skill_effects.clear()
	for i in range(6):
		_set_age([0.10,0.28,0.52,0.79,1.35,3.63][i])
		await _shot("evolved-%d"%i)
	main.fire_zones.clear()
	for i in range(4):
		main._spawn_fire_zone(center+Vector2((i%2)*130-65,(i/2)*95-47),5 if i%2 else 1,i%2==1)
	main.skill_effects.clear()
	_set_age(1.4)
	await _shot("mixed")
	main.fire_zones.clear()
	main.player.position=Vector2(1750,765)
	main.player.z_index=main.manor.depth(795)
	main.gameplay_camera.position=Vector2(1820,740)
	main.gameplay_camera.force_update_scroll()
	_actors(Vector2(1750,740))
	main._spawn_fire_zone(Vector2(1800,720),5,true)
	main.skill_effects.clear()
	_set_age(1.4)
	await _shot("evolved-wall")
	_replacement_setup(center)
	await _shot("transition-before")
	_replace_fire()
	await _shot("transition-retired")
	_cast_evolved_fire()
	_set_age(1.35)
	await _shot("transition-after")
	print("Actual game viewport: 17 Flow fire captures including real evolution transition")
	quit()
