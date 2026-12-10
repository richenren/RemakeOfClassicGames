extends SceneTree
const MAIN=preload("res://scenes/main.tscn")
const ENEMY=preload("res://scripts/enemy.gd")
const FIXTURE=preload("res://tests/fusion_fixture.gd")
var main
var out: String
var checks:=0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool,label: String) -> void:
	if not ok:
		push_error("FAIL: "+label)
		quit(1)
		assert(ok,label)
	checks+=1

func _clear() -> void:
	for e in main.enemies:
		e.queue_free()
	main.enemies.clear()

func _enemy(at: Vector2, kind: String="walker", elite: bool=false, hp: float=1000.0):
	var e=ENEMY.new()
	e.setup(kind)
	if elite: e.make_elite("tough")
	e.max_hp=hp
	e.hp=hp
	e.manor=main.manor
	e.position=at
	e.z_as_relative=false
	e.z_index=main.manor.depth(at.y+30)
	main.add_child(e)
	main.enemies.append(e)
	return e

func _cast(ctl) -> void:
	ctl.energy=ctl.RECHARGE
	_check(ctl.cast(),"cast")
	_check(ctl.vfx.fire_pages.size()==5,"five fixed atlas pages")

func _run() -> void:
	var args:=OS.get_cmdline_user_args()
	main=MAIN.instantiate()
	root.add_child(main)
	main.set_process(false)
	main.merit_save_path=""
	main.player.position=Vector2(1100,800)
	main.player.facing=Vector2.RIGHT
	main.player.invuln_time=999.0
	main.gameplay_camera.position=Vector2(1200,800)
	main.gameplay_camera.force_update_scroll()
	main.player.z_index=main.manor.depth(830)
	_clear()
	FIXTURE.build(main,"fire","earth")
	var u=main.ultimate
	# Full source timeline: every original frame is addressable in monotonic order.
	for i in range(190):
		_check(u.vfx.fire_frame_at((float(i)+0.5)*6.0/190.0)==i,"monotonic source frame")
	_check(u.definition()["name"]=="离火天旋" and u.definition()["duration"]==6.0,"name/duration")
	_cast(u)
	var c: Vector2=u.center
	var close=_enemy(c+Vector2(140,0))
	var outside=_enemy(c+Vector2(200,0))
	var far=_enemy(c+Vector2(281,0))
	var elite=_enemy(c+Vector2(200,0),"walker",true)
	var boss=_enemy(c+Vector2(100,15),"boss",false,1000)
	var dying=_enemy(c+Vector2(20,0),"walker",false,2)
	_check(u.fire_pull_velocity(outside).length()>50 and u.fire_pull_velocity(outside).dot(c-outside.position)>0,"outer inward force")
	_check(is_equal_approx(u.fire_pull_velocity(elite).length()/u.fire_pull_velocity(outside).length(),0.4),"elite 40% pull")
	_check(not u.fire_pull_velocity(boss).is_finite() and not u.fire_pull_velocity(far).is_finite(),"boss/outside immune")
	_check(u.fire_pull_velocity(close).length()>u.fire_pull_velocity(outside).length(),"stronger inside")
	var core=_enemy(c+Vector2(4,0))
	_check(u.fire_pull_velocity(core).dot(c-core.position)<0,"soft core prevents stacking")
	u.tick(.3)
	_check(close.hp<1000 and outside.hp==1000 and far.hp==1000,"damage only 150 radius")
	_check(dying.hp<=0,"death resolves on immediate tick")
	var before: Vector2=outside.position
	for i in range(10):
		main._tick_enemies(.05)
	_check(outside.position.distance_to(c)<before.distance_to(c),"movement integrates inward pull")
	_check(main.manor.is_free(outside.position,outside.collision_radius),"pull uses collision")
	# Reset fixed targets for exact damage partition, no enemy movement.
	close.position=c+Vector2(80,0)
	close.hp=1000
	u.damage_paid.clear()
	u.cancel()
	_clear()
	_cast(u)
	c=u.center
	close=_enemy(c+Vector2(80,0))
	outside=_enemy(c+Vector2(200,0))
	boss=_enemy(c+Vector2(60,0),"boss",false,1000)
	u.tick(5.1)
	_check(absf(close.hp-(1000-161*.7))<.02,"17 ticks total 70 percent")
	_check(outside.hp==1000,"pull radius not damage radius")
	var late=_enemy(c+Vector2(20,0))
	u.tick(.251)
	_check(absf(close.hp-(1000-161))<.02,"final burst 30 percent once")
	_check(absf(late.hp-(1000-161*.3))<.02,"late target gets burst only")
	_check(boss.hp>=900 and boss.hp<1000,"boss cap retained")
	_check(not u.fire_pull_velocity(close).is_finite(),"pull ends at burst")
	u.tick(10)
	_check(not u.active and not u.vfx.fire_body.visible and not u.vfx.fire_ground.visible and u.damage_paid.is_empty(),"finish clears state and sprites")
	_clear()
	_cast(u)
	# Across actual scenery: a pull must never teleport an enemy through a footprint.
	var wall: Rect2=main.manor.footprints[0]
	var mid:=wall.get_center()
	u.center=Vector2(wall.end.x+30,mid.y)
	var blocked=_enemy(Vector2(wall.position.x-20,mid.y))
	# This footprint is wider than the pull radius; use the near upper/lower edge instead.
	u.center=Vector2(mid.x,wall.position.y-20)
	blocked.position=Vector2(mid.x,wall.end.y+20)
	_check(main.manor.is_free(blocked.position,blocked.collision_radius),"wall fixture starts legal")
	for i in range(60):
		main._tick_enemies(1.0/60.0)
		_check(main.manor.is_free(blocked.position,blocked.collision_radius),"wall-safe pull")
	u.cancel()
	_clear()
	# Secondary slot shares immutable texture resources and exclusive cast lock.
	FIXTURE.build(main,"earth","fire")
	var s=main.secondary_ultimate
	_check(u.vfx.fire_pages.is_empty(),"release pages on slot change")
	_cast(s)
	_check(not u.cast(),"shared cast lock")
	_check(s.vfx.fire_body.visible and s.vfx.fire_ground.z_index==14,"secondary split depth")
	main.state="paused"
	var a: float=s.age
	s.tick(5)
	_check(s.age==a,"pause freezes frame and timeline")
	main.state="playing"
	s.cancel()
	_check(not s.vfx.fire_body.visible and not s.vfx.fire_ground.visible,"cancel hides both")
	FIXTURE.build(main,"fire","earth")
	if "--test" in args:
		# Bounded high-density lifecycle, actual move pass and low-FPS event catchup.
		for i in range(100):
			var at:=Vector2(1200,800)+Vector2.from_angle(i*TAU/100)*(60+float(i%5)*50)
			_enemy(at,"walker",false,100000)
		var node_count: int=main.get_child_count()
		var vfx_count: int=u.vfx.get_child_count()
		for repeat in range(60):
			_cast(u)
			for i in range(20):
				main._tick_enemies(.05)
				u.tick(.27)
				_check(u.vfx.fire_frame>=0 and u.vfx.fire_frame<190,"frame range")
				_check(Rect2(Vector2.ZERO,u.vfx.fire_body.texture.get_size()).encloses(u.vfx.fire_body.region_rect),"body region in page")
				_check(Rect2(Vector2.ZERO,u.vfx.fire_ground.texture.get_size()).encloses(u.vfx.fire_ground.region_rect),"ground region in page")
			u.tick(.6)
			_check(not u.active and u.damage_paid.is_empty() and not u.vfx.fire_body.visible,"bounded cycle cleanup")
			_check(main.get_child_count()==node_count and u.vfx.get_child_count()==vfx_count,"no node growth")
			for e in main.enemies:
				_check(e.position.is_finite() and main.manor.is_free(e.position,e.collision_radius),"finite legal enemy")
		print("FIRE ULTIMATE STRESS finished ",checks," checks; 60 casts x 100 enemies")
		quit()
		return
	if DisplayServer.get_name()=="headless":
		push_error("Actual display required")
		quit(1)
		return
	out=args[0]
	DirAccess.make_dir_recursive_absolute(out)
	_cast(u)
	c=u.center
	for i in range(15):
		var e=_enemy(c+Vector2.from_angle(i*TAU/15)*(75+float(i%3)*60),"armored",false,1000)
		e.damaged.connect(main.damage_numbers.record)
	for i in range(8):
		var t: float=[0.18,0.65,1.4,2.5,3.7,4.8,5.35,5.75][i]
		while u.age<t-0.00001:
			var dt:=minf(1.0/60.0,t-u.age)
			main._tick_enemies(dt)
			u.tick(dt)
			main.damage_numbers.tick(dt)
		await _shot("fire-%d"%i)
	u.tick(1)
	await _shot("fire-cleanup")
	_clear()
	# Near scenery, depth and walkable ground masking.
	main.player.position=Vector2(1750,765)
	main.player.z_index=main.manor.depth(795)
	main.gameplay_camera.position=Vector2(1820,740)
	main.gameplay_camera.force_update_scroll()
	_cast(u)
	u.tick(2.3)
	await _shot("fire-wall")
	u.cancel()
	print("FIRE ULTIMATE actual viewport captures=10")
	quit()
func _shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	_check(im!=null and not im.is_empty() and im.save_png(out.path_join(name+".png"))==OK,"capture "+name)
