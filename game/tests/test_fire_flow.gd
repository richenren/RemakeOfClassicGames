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
	print("Actual game viewport: 14 Flow fire captures")
	quit()
