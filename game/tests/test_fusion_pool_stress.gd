extends SceneTree
## Deterministic headless lifecycle stress; not an FPS or GPU/device benchmark.
## Run with a process timeout to detect a stalled lifecycle. Keep all enemies alive.
const SCENE=preload("res://scenes/main.tscn")
const FIXTURE=preload("res://tests/fusion_fixture.gd")
const ENEMY=preload("res://scripts/enemy.gd")
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var start:=Time.get_ticks_msec()
	for pair in [["metal","thunder"],["water","thunder"],["fire","earth"],["wood","fire"]]:
		var main=SCENE.instantiate()
		root.add_child(main)
		main.set_process(false)
		main.merit_save_path=""
		for e in main.enemies: e.queue_free()
		main.enemies.clear()
		main.player.position=Vector2(1100,800)
		main.player.facing=Vector2.RIGHT
		main.player.xp=0
		main.player.xp_to_next=10000000
		FIXTURE.build(main,pair[0],pair[1])
		main.altar.completed=[true,true]
		main.altar.materials={main.FUSION_MATERIAL:1}
		assert(main._maybe_offer_fusion())
		assert(main._confirm_fusion(main.fusion_confirmation_token))
		for i in range(192):
			var e=ENEMY.new()
			e.setup("walker")
			e.manor=main.manor
			e.position=Vector2(1100+float(i%16)*22,670+float(i/16)*23)
			e.hp=1000000
			e.max_hp=e.hp
			e.set_process(false)
			main.add_child(e)
			main.enemies.append(e)
		var ctl=main.fusion_ultimate
		var pool=-1
		for n in range(25):
			ctl.energy=90
			assert(ctl.cast())
			for i in range(54):
				ctl.tick(0.09)
			assert(not ctl.active and ctl.context.is_empty() and ctl.get_child_count()==1)
			var count=ctl.get_child(0).get_child_count()
			if pool<0: pool=count
			assert(pool==count)
			await process_frame
		print("STRESS ",ctl.recipe_id," enemies=192 casts=25 stable_visual_nodes=",pool)
		main.queue_free()
		await process_frame
	print("STRESS finished milliseconds=",Time.get_ticks_msec()-start)
	quit()
