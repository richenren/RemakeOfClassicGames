extends SceneTree
const MAIN=preload("res://scenes/main.tscn")
const ENEMY=preload("res://scripts/enemy.gd")
var checks:=0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool,label: String) -> void:
	if not ok:
		push_error("FAIL: "+label)
		quit(1)
		assert(ok,label)
	checks+=1

func _run() -> void:
	var main=MAIN.instantiate()
	root.add_child(main)
	main.set_process(false)
	main.merit_save_path=""
	for e in main.enemies:
		e.queue_free()
	main.enemies.clear()
	main.player.position=Vector2(1100,800)
	main.player.facing=Vector2.RIGHT
	main.primary_element="water"
	main.skills={"water_array":{"level":5,"branch":"cold","evolved":"ice_array"}}
	main.artifacts={"cold_relic":{"level":1}}
	var u=main.ultimate
	u.sync_unlock()
	var n: int=u.vfx.get_child_count()
	var tex: Texture2D=u.vfx.water_flow.texture
	var victims: Array=[]
	for i in range(40):
		var e=ENEMY.new()
		e.setup("walker")
		e.manor=main.manor
		e.position=main.player.position+Vector2(50,0) if i==0 else main.player.position+Vector2(100+float(i%8)*27,float(i/8-2)*38)
		e.max_hp=1000
		e.hp=1000
		main.add_child(e)
		main.enemies.append(e)
		victims.append(e)
	for cycle in range(200):
		for e in victims:
			e.hp=1000
			e.freeze_timer=0
		u.energy=u.RECHARGE
		_check(u.cast() and u.direction==Vector2.RIGHT,"actual cast locked")
		u.tick(.4)
		_check(u.vfx.water_flow.visible and u.vfx.water_flow.texture==tex,"flow reused")
		u.tick(.8)
		_check(u.affected.size()==40 and u.vfx.frost.visible,"full rectangle contact")
		u.tick(.4)
		_check(not u.vfx.water_flow.visible and u.vfx.frost.visible,"handoff")
		main.state="paused"
		u.tick(1.0)
		_check(is_equal_approx(u.age,1.6),"pause")
		main.state="playing"
		u.tick(.6)
		_check(u.water_shatters.size()==32,"bounded shatter roots")
		for e in victims:
			_check(is_equal_approx(e.hp,840.0),"all 40 targets paid exactly 160; visual cap not damage cap")
		u.tick(1.0)
		_check(not u.active and not u.vfx.frost.visible and not u.vfx.water_flow.visible and u.affected.is_empty() and u.water_shatters.is_empty(),"clear")
		_check(u.vfx.get_child_count()==n and u.vfx.water_flow.texture==tex,"stable nodes and texture")
		for prop in u.vfx.props:
			_check(not prop.visible,"props hidden")
	main.skills.clear()
	u.sync_unlock()
	_check(u.vfx.water_flow.texture==null,"unlock loss releases atlas")
	main.queue_free()
	await process_frame
	print("WATER ULTIMATE STRESS finished ",checks," checks; 200 cycles; stable nodes=",n)
	quit(0)
