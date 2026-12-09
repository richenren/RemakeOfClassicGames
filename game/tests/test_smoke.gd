extends SceneTree

const PLAYER_SCRIPT = preload("res://scripts/player.gd")
const ENEMY_SCRIPT = preload("res://scripts/enemy.gd")
const XP_ORB_SCRIPT = preload("res://scripts/xp_orb.gd")
const PROJECTILE_SCRIPT = preload("res://scripts/projectile.gd")
const HUD_SCRIPT = preload("res://scripts/hud.gd")
const MAIN_SCENE = preload("res://scenes/main.tscn")

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	print("=== 镇邪录 Godot 原型自动化测试 ===")
	_test_player()
	_test_player_animation_frames()
	_test_enemy_variants()
	_test_xp_orb()
	_test_end_screen_layout()
	_test_responsive_layout()
	_test_reference_hud_layout()
	_test_compact_hud_layout()
	_test_skill_art_assets()

	var main: Variant = MAIN_SCENE.instantiate()
	root.add_child(main)
	await process_frame

	_check(main.player != null, "主场景创建玩家")
	_check(main.enemies.size() == 7, "开局生成 7 个普通敌人")
	_test_camera_follow(main)
	_test_render_hierarchy(main)
	_test_hud_presentation(main)
	_test_hud_tooltips_and_boss_profile(main)
	_test_sprite_assets(main)
	_test_upgrade_rerolls(main)
	await _test_card_animation_transactions()
	_test_skill_build_system(main)
	await _test_artifact_skill_gate()

	if main.player != null and not main.enemies.is_empty():
		_test_combat_and_progression(main)
	_test_combat_visuals(main)
	_test_round_area_boundaries(main)
	await _test_wood_runtime()
	await _test_evolution_replacement()
	await _test_boss_runtime()
	await _test_blink_runtime()
	await _test_manor_runtime()
	await _test_area_depth_runtime()
	await _test_ultimate_runtime()
	await _test_water_forward_ultimate()
	await _test_altar_elites_and_damage()
	await _test_universal_altar_damage_reward()
	await _test_altar_navigation_and_results()
	await _test_dual_specialization()
	await _test_fusion_framework()
	await _test_production_fusions()
	await _test_wood_fire_flow()

	main.queue_free()
	await process_frame
	# Isolate the multi-frame UI fixture from the combat fixture and its timers.
	await _test_painted_selection_cards()
	await _test_ink_ui_runtime()
	print("=== 测试汇总：%d 通过，%d 失败 ===" % [passed, failed])
	quit(1 if failed > 0 else 0)

func _test_production_fusions() -> void:
	var fixture=preload("res://tests/fusion_fixture.gd")
	for pair in [["metal","thunder"],["water","thunder"],["fire","earth"],["thunder","metal"],["thunder","water"],["earth","fire"]]:
		var main: Variant=MAIN_SCENE.instantiate()
		root.add_child(main)
		main.set_process(false)
		main.merit_save_path=""
		for enemy in main.enemies: enemy.queue_free()
		main.enemies.clear()
		main.player.position=Vector2(1100,800)
		main.player.facing=Vector2.RIGHT
		main.player.xp=0
		main.player.xp_to_next=10000
		fixture.build(main,pair[0],pair[1])
		var ctl: Variant=main.fusion_ultimate
		var id: String=main.FUSION_RECIPES.pair_id(pair[0],pair[1])
		main.altar.completed=[true,false]
		main.altar.materials={main.FUSION_MATERIAL:1}
		_check(main.fusion_eligible_id()=="" and not ctl.available(id) and ctl.get_child_count()==0,"正式融合延迟加载 "+id)
		main.altar.completed=[true,true]
		_check(main._maybe_offer_fusion() and main.fusion_confirmation_id==id,"正式融合双进化合道 "+id)
		_check(main._confirm_fusion(main.fusion_confirmation_token) and ctl.icon() is Texture2D and ctl.get_child_count()==0,"正式图标及解锁无预先特效池 "+id)
		_check(ctl.cast() and ctl.active and ctl.energy==0,"真实反应通过释放契约 "+id)
		if not ctl.active:
			main.queue_free()
			await process_frame
			continue
		var edges: Array=ctl.context["edges"]
		var anchors: Array=ctl.context["anchors"]
		_check(edges.size()<=24 and edges.size()>0 and anchors.size()<=5,"有界合法反应几何 "+id)
		var geometry_ok:=true
		for edge in edges:
			geometry_ok=geometry_ok and main.manor.clear_path(edge["a"],edge["b"],0)
		_check(geometry_ok,"反应路径不穿实体 "+id)
		var target_pos: Vector2=anchors[0] if id=="fire_earth" else (edges[0]["a"]+edges[0]["b"])*0.5
		for at in [target_pos,main.player.position-Vector2(130,0)]:
			var enemy=ENEMY_SCRIPT.new()
			enemy.setup("walker")
			enemy.manor=main.manor
			enemy.position=at
			enemy.max_hp=2000
			enemy.hp=2000
			main.add_child(enemy)
			main.enemies.append(enemy)
		var near: Variant=main.enemies[0]
		var dry: Variant=main.enemies[1]
		ctl.tick(0.5)
		_check(near.hp==2000 and dry.hp==2000,"初始铺设阶段不提前扣血 "+id)
		main.state="paused"
		ctl.tick(10)
		_check(ctl.age==0.5 and near.hp==2000,"正式效果暂停时间轴 "+id)
		main.state="playing"
		ctl.tick(1.2)
		_check(near.hp<2000 and dry.hp==2000,"反应沿实际几何命中且不伤后方干区 "+id)
		var visual: Node=ctl.get_child(0)
		_check(visual.get_child_count()<=ctl.MAX_VISUAL_SLOTS,"实际池受限 "+id)
		ctl.tick(10)
		_check(not ctl.active and ctl.context.is_empty() and dry.hp==2000,"正式反应清理 "+id)
		var hidden:=true
		for child in visual.get_children():
			if child is Sprite2D: hidden=hidden and not child.visible
		_check(hidden,"正式池全部隐藏 "+id)
		ctl.energy=90
		_check(ctl.cast() and ctl.get_child_count()==1 and ctl.get_child(0)==visual,"重复释放复用同池 "+id)
		ctl.cancel()
		main.queue_free()
		await process_frame

func _test_wood_fire_flow() -> void:
	var fixture=preload("res://tests/fusion_fixture.gd")
	var strategy=preload("res://scripts/fusion_wood_fire.gd")
	for pair in [["wood","fire"],["fire","wood"]]:
		var main: Variant=MAIN_SCENE.instantiate()
		root.add_child(main)
		main.set_process(false)
		main.merit_save_path=""
		for enemy in main.enemies: enemy.queue_free()
		main.enemies.clear()
		main.player.position=Vector2(1100,800)
		main.player.facing=Vector2.RIGHT
		main.player.xp=0
		main.player.xp_to_next=10000
		fixture.build(main,pair[0],pair[1])
		var ctl: Variant=main.fusion_ultimate
		main.altar.completed=[true,false]
		main.altar.materials={main.FUSION_MATERIAL:1}
		_check(main.fusion_eligible_id()=="" and not ctl.available("wood_fire") and ctl.get_child_count()==0,"木火未达条件零池及未注册")
		main.altar.completed=[true,true]
		_check(main._maybe_offer_fusion() and main.fusion_confirmation_id=="wood_fire","木火双修顺序无关合法合道")
		_check(main._confirm_fusion(main.fusion_confirmation_token) and ctl.icon() is Texture2D and ctl.get_child_count()==0,"木火图标与原子确认、无预建池")
		# Synthetic wall within the field, not in the path to the ignition core.
		main.manor.footprints.append(Rect2(1410,650,22,310))
		_check(ctl.cast(),"木火首次释放")
		if not ctl.active:
			main.queue_free()
			await process_frame
			continue
		var ctx: Dictionary=ctl.context
		var rect: Rect2=ctx["rect"]
		var core: Vector2=rect.position+Vector2(15.5,8.5)*rect.size/Vector2(32,18)
		var outer: Vector2=rect.position+Vector2(3.5,9.5)*rect.size/Vector2(32,18)
		var across: Vector2=rect.position+Vector2(25.5,8.5)*rect.size/Vector2(32,18)
		var dry: Vector2=rect.position+Vector2(0.5,0.5)*rect.size/Vector2(32,18)
		_check(ctx["reach"].size()==576 and strategy.hot_at(ctx,0,core) and not strategy.hot_at(ctx,0,outer) and strategy.hot_at(ctx,2,outer),"木火实际热区逐步传播、固定576格预算")
		_check(not strategy.hot_at(ctx,2,across) and not strategy.hot_at(ctx,2,dry),"木火墙后及干区不进入热区")
		for at in [core,outer,across,dry]:
			var e=ENEMY_SCRIPT.new()
			e.setup("walker")
			e.manor=main.manor
			e.position=at
			e.max_hp=2000
			e.hp=2000
			e.set_process(false)
			main.add_child(e)
			main.enemies.append(e)
		var boss=ENEMY_SCRIPT.new()
		boss.setup("boss")
		boss.manor=main.manor
		boss.position=core
		boss.max_hp=500
		boss.hp=500
		boss.set_process(false)
		main.add_child(boss)
		main.enemies.append(boss)
		var sprite: Sprite2D=ctl.get_child(0).get_child(0)
		var tex: Texture2D=sprite.texture
		var reach: Texture2D=sprite.material.get_shader_parameter("reach_mask")
		_check(sprite.z_index==14 and tex.get_size()==Vector2(3104,1320) and reach.get_size()==Vector2(32,18),"木火单图集地表层与遮罩")
		ctl.tick(0.5)
		var frozen: Rect2=sprite.region_rect
		main.state="paused"
		ctl.tick(10)
		_check(ctl.age==0.5 and sprite.region_rect==frozen and main.enemies[0].hp==2000,"木火暂停动画和伤害同步冻结")
		main.state="playing"
		ctl.tick(0.76)
		_check(main.enemies[0].hp<2000 and main.enemies[1].hp==2000,"木火第一阶段只在点燃范围命中")
		ctl.tick(1.42)
		_check(main.enemies[1].hp<2000 and main.enemies[2].hp==2000 and main.enemies[3].hp==2000,"木火火势扩散命中外缘、实体背后与干区无伤")
		_check(boss.hp>=425 and boss.hp<500 and ctl.reaction_nodes.size()==3,"木火Boss实际伤害不超过15%且三事件有界")
		ctl.tick(10)
		_check(not ctl.active and not sprite.visible and ctl.context.is_empty(),"木火完整退场无状态残留")
		ctl.energy=90
		_check(ctl.cast() and ctl.get_child(0).get_child_count()==1 and sprite.texture==tex and sprite.material.get_shader_parameter("reach_mask")==reach,"木火复用单Sprite和遮罩纹理")
		main.state="game_over"
		ctl.tick(0.1)
		_check(not ctl.active and not sprite.visible and ctl.context.is_empty(),"木火终局取消")
		main.state="playing"
		main.manor.footprints.pop_back()
		main.player.position=Vector2(1600,700)
		ctl.energy=90
		var clipped: Vector2=ctl.legal_point(main.player.position,main.player.position+Vector2(240,0))
		_check(ctl.cast() and Vector2(ctl.context["center"]).distance_to(clipped)>=43.0,"木火真实障碍边引燃核心退离墙体")
		ctl.cancel()
		main.player.position=Vector2(1790,700)
		ctl.energy=90
		_check(not ctl.cast() and ctl.energy==90 and not sprite.visible,"木火近墙无法合法落点时不扣能")
		main.queue_free()
		await process_frame

func _test_fusion_framework() -> void:
	var fixture_script=preload("res://tests/fusion_fixture.gd")
	var main: Variant=MAIN_SCENE.instantiate()
	root.add_child(main)
	main.set_process(false)
	main.merit_save_path=""
	main.player.xp=0
	main.player.xp_to_next=10000
	var ctl: Variant=main.fusion_ultimate
	var hud: Variant=main.hud
	var fixture=fixture_script.new()
	var registry=main.FUSION_RECIPES
	var slots: Array[Vector2]=hud._ultimate_slot_layout(root.get_visible_rect().size)
	var seen: Dictionary={}
	fixture_script.build(main,"metal","wood")
	main.altar.completed=[true,true]
	main.altar.materials={main.FUSION_MATERIAL:1}
	_check(main.fusion_eligible_id()=="" and not main._maybe_offer_fusion() and not ctl.cast() and hud.reference_action_at(slots[2])=="" and main.altar.materials.get(main.FUSION_MATERIAL)==1,"正式未完成配方即使双进化及材料齐全仍不曝光、不消费")
	_check(registry.RECIPES.size()==15 and ctl.get_child_count()==0,"融合15个设计配方、未解锁无额外渲染池")
	_check(registry.pair_id("metal","metal")=="" and registry.pair_id("fake","wood")=="","非法同系/未知元素无配方")
	for id in registry.RECIPES:
		_check(not ctl.available(id),"正式游戏未注册的融合配方不可解锁 "+id)
		var def: Dictionary=registry.definition(id)
		var glyphs:=true
		for ch in str(def["name"]+def["detail"]+"双系合道融合奥义暂缓消耗两仪合道符"):
			glyphs=glyphs and hud.INK_FONT.has_char(ch.unicode_at(0))
		_check(glyphs,"融合字体完整 "+id)
		_check(ctl.register_runtime(id,fixture.runtime()),"测试配方运行契约可注册 "+id)
	var malformed: Dictionary=fixture.runtime()
	malformed["events"]=[0.1,0.1]
	_check(not ctl.register_runtime("fake",malformed),"非法配方不可注册")
	for a in registry.ELEMENTS:
		for b in registry.ELEMENTS:
			if a==b: continue
			var id: String=registry.pair_id(a,b)
			seen[id]=true
			fixture_script.build(main,a,b)
			main.altar.completed=[true,false]
			main.altar.materials={main.FUSION_MATERIAL:1}
			_check(main.fusion_eligible_id()=="" and not main._maybe_offer_fusion(),"未完成第二坛阻止合道 "+a+"/"+b)
			main.altar.completed=[true,true]
			main.altar.materials.clear()
			_check(main.fusion_eligible_id()=="","缺材料不可合道 "+a+"/"+b)
			main.altar.materials={main.FUSION_MATERIAL:1}
			_check(id==registry.pair_id(b,a) and main.fusion_eligible_id()==id,"有序配方归一且双进化资格正确 "+a+"/"+b)
			var sid: String=main.ELEMENT_DEFS[b]["skill_id"]
			main.skills[sid]["evolved"]=""
			_check(main.fusion_eligible_id()=="","伪造辅修进化不可合道 "+a+"/"+b)
	_check(seen.size()==15,"30有序组合归一为15融合配方")
	fixture_script.build(main,"metal","thunder")
	main.altar.completed=[true,false]
	main.altar.materials.clear()
	main.ultimate.energy=23
	main.secondary_ultimate.energy=41
	_check(not ctl.cast() and hud.reference_action_at(slots[2])=="","未解锁无释放/热区")
	main.altar._complete(1)
	_check(main.state=="level_up" and main.altar.reward_pending==1 and not main._maybe_offer_fusion(),"第二坛真实奖励优先于合道确认")
	main._select_upgrade(0)
	_check(main.state=="fusion_confirm" and main.fusion_confirmation_id=="metal_thunder","奖励完成自动进入独立合道确认")
	var old_token: int=main.fusion_confirmation_token
	_check(not main._confirm_fusion(old_token+1) and not ctl.commit_unlock("water_thunder",old_token),"拒绝过期令牌及不匹配配方")
	_check(main._defer_fusion(old_token) and main.altar.materials.get(main.FUSION_MATERIAL)==1 and main.state=="playing" and not main._maybe_offer_fusion(),"暂缓不消耗、无反复强弹")
	main.state="paused"
	var reopen: Vector2=hud._fusion_reopen_rect(root.get_visible_rect().size).get_center()
	var mouse:=InputEventMouseButton.new()
	mouse.button_index=MOUSE_BUTTON_LEFT
	mouse.pressed=true
	mouse.position=reopen
	main._input(mouse)
	_check(main.state=="fusion_confirm" and not main._confirm_fusion(old_token),"暂停账册可重开且旧令牌失效")
	var token: int=main.fusion_confirmation_token
	main.altar.materials.clear()
	_check(not main._confirm_fusion(token) and ctl.recipe_id=="","确认时再次校验材料")
	main.altar.materials[main.FUSION_MATERIAL]=1
	var touch:=InputEventScreenTouch.new()
	touch.index=21
	touch.pressed=true
	touch.position=hud._fusion_confirm_layout(root.get_visible_rect().size)["confirm"].get_center()
	main._input(touch)
	_check(main.state=="paused" and ctl.recipe_id=="metal_thunder" and ctl.energy==90 and not main.altar.materials.has(main.FUSION_MATERIAL),"触屏确认原子解锁、一次材料消费、恢复暂停")
	_check(not main._confirm_fusion(token) and main.ultimate.energy==23 and main.secondary_ultimate.energy==41,"确认不重复消耗或重置单系能量")
	_check(main.skills.size()==2 and main.artifacts.size()==2 and hud.reference_action_at(slots[2])=="ultimate_fusion","第三槽不占原槽位且真实热区")
	hud.overlay_inspect(hud._fusion_ledger_rect(root.get_visible_rect().size,false).get_center())
	_check(hud.summary_selected=="ultimate_fusion" and hud._ledger_detail("ultimate_fusion")["name"]=="天劫剑阵","暂停账册展示已得融合详情")
	main.state="playing"
	_check(hud.tooltip_details("ultimate_fusion")["stat"].contains("3 使用"),"融合详情3键")
	var key:=InputEventKey.new()
	key.keycode=KEY_3
	key.pressed=true
	fixture.prepare_ok=false
	main._input(key)
	_check(not ctl.active and ctl.energy==90 and ctl.context.is_empty(),"准备失败不扣能、清空上下文")
	fixture.prepare_ok=true
	main.ultimate.energy=60
	main.secondary_ultimate.energy=60
	_check(main.ultimate.cast() and not ctl.cast() and ctl.energy==90,"主修演出阻止第三槽、不扣能")
	main.ultimate.cancel()
	main.ultimate.energy=60
	main._input(key)
	_check(ctl.active and ctl.energy==0 and not main.ultimate.cast() and not main.secondary_ultimate.cast(),"3键释放并阻止两个独立奥义")
	for i in range(64):
		_check(ctl.visit_reaction(i,i%5),"融合有界反应节点 "+str(i))
	_check(not ctl.visit_reaction(65,0) and not ctl.visit_reaction(2,0) and not ctl.visit_reaction(66,5),"节点上限、去重、最大深度")
	main.spawn_enemy("boss")
	var boss: Variant=main.get_boss()
	fixture.target=boss
	var hp: float=boss.hp
	main.ultimate_coordinator.tick(0.6)
	_check(fixture.events==[0] and ctl.age>0 and ctl.energy==0,"事件时间轴首事件")
	main.state="paused"
	var age: float=ctl.age
	main.ultimate_coordinator.tick(100)
	main.ultimate_coordinator.on_kill()
	_check(ctl.age==age and ctl.energy==0 and fixture.events==[0],"暂停冻结第三槽事件及蓄能")
	main.state="playing"
	main.ultimate_coordinator.tick(10)
	_check(fixture.events==[0,1,2] and not ctl.active and ctl.context.is_empty() and ctl.damage_paid.is_empty() and ctl.reaction_nodes.is_empty(),"大delta跨越全部事件一次、回收上下文")
	_check(hp-boss.hp<=boss.max_hp*0.15+0.001 and hp>boss.hp,"Boss融合实际扣减不超过15%")
	main.ultimate_coordinator.tick(20)
	main.ultimate_coordinator.on_kill()
	_check(is_equal_approx(ctl.energy,20.2) and main.ultimate.energy==60 and main.secondary_ultimate.energy==60,"融合90秒及击杀0.2秒独立蓄能")
	ctl.energy=90
	_check(hud.begin_touch_inspect(42,slots[2]) and hud.end_touch_inspect(42,slots[2])=="ultimate_fusion","融合触屏短按")
	_check(hud.begin_touch_inspect(43,slots[2]),"融合触屏长按开始")
	hud._advance_tooltips(1)
	_check(hud.end_touch_inspect(43,slots[2])=="","融合长按不会误释放")
	touch.index=44
	touch.position=slots[2]
	touch.pressed=true
	main._input(touch)
	touch.pressed=false
	main._input(touch)
	_check(ctl.active and ctl.energy==0,"真实触屏松手释放第三奥义")
	main.state="victory"
	main.ultimate_coordinator.cancel()
	_check(not ctl.active and ctl.context.is_empty() and fixture.cleanup_count==2,"终局回收第三槽且清理仅一次")
	hud.overlay_inspect(hud._fusion_ledger_rect(root.get_visible_rect().size,true).get_center())
	_check(hud.summary_selected=="ultimate_fusion","结算仅已得融合可查详情")
	main.queue_free()
	await process_frame
	# Different order: altar material already saved, second evolution arrives later.
	main=MAIN_SCENE.instantiate()
	root.add_child(main)
	main.set_process(false)
	main.merit_save_path=""
	main.player.xp=0
	main.player.xp_to_next=10000
	ctl=main.fusion_ultimate
	fixture=fixture_script.new()
	var config:=fixture.runtime()
	config["events"]=[0.4,0.4]
	_check(not ctl.register_runtime("metal_thunder",config),"拒绝重复事件时点")
	config=fixture.runtime()
	config["duration"]=INF
	_check(not ctl.register_runtime("metal_thunder",config),"拒绝非有限时间轴")
	_check(ctl.register_runtime("metal_thunder",fixture.runtime()),"合法运行时替代")
	fixture_script.build(main,"thunder","metal")
	main.altar.completed=[true,true]
	main.altar.materials={main.FUSION_MATERIAL:1}
	var skill: String=main.ELEMENT_DEFS["metal"]["skill_id"]
	main.skills[skill]["evolved"]=""
	main.secondary_ultimate.sync_unlock()
	_check(not main._maybe_offer_fusion(),"先取材料但未第二进化不弹出")
	main.level_cards.assign(main._collect_evolution_candidates())
	main.state="level_up"
	main._select_upgrade(0)
	_check(main.state=="fusion_confirm" and main.fusion_confirmation_id=="metal_thunder","后完成第二进化也自动确认")
	key.keycode=KEY_2
	main._input(key)
	_check(main.state=="playing" and not ctl.active and main.altar.materials.has(main.FUSION_MATERIAL),"模态2键暂缓不触发辅修奥义")
	main.queue_free()
	await process_frame


func _test_dual_specialization() -> void:
	var main: Variant=MAIN_SCENE.instantiate()
	root.add_child(main)
	main.set_process(false)
	main.merit_save_path=""
	main.player.level=15
	main.player.xp=0
	main.player.xp_to_next=10000
	var first: Variant=main.ultimate
	var second: Variant=main.secondary_ultimate
	var hud: Variant=main.hud
	var altar: Variant=main.altar
	var slots: Array[Vector2]=hud._ultimate_slot_layout(root.get_visible_rect().size)
	_check(second.vfx==null and second.element=="","辅修奥义未解锁不建立额外渲染池")
	var combinations:=0
	for a in main.ELEMENT_DEFS:
		for b in main.ELEMENT_DEFS:
			if a==b:
				continue
			combinations+=1
			var d1: Dictionary=main.ELEMENT_DEFS[a]
			var d2: Dictionary=main.ELEMENT_DEFS[b]
			var sid: String=d2["skill_id"]
			var aid: String=d2["artifact_id"]
			var pair: String=a+"/"+b
			main.state="playing"
			main.primary_element=a
			main.secondary_element=""
			main.skills={d1["skill_id"]:{"level":5,"branch":main.SKILL_BRANCHES[d1["skill_id"]][0]["id"],"evolved":d1["evolution_id"]},sid:{"level":3,"branch":main.SKILL_BRANCHES[sid][0]["id"],"evolved":""}}
			main.artifacts={d1["artifact_id"]:{"level":1}}
			altar.completed=[false,false]
			altar.materials.clear()
			first.sync_unlock()
			first.energy=23
			second.sync_unlock()
			_check(not main._can_commit_secondary(sid) and main._skill_level_cap(sid)==3 and main._element_cultivation_cap(b)==1,"无材料保持原兼修上限 "+pair)
			altar.materials[main.SECONDARY_MATERIAL]=1
			_check(not main._can_commit_secondary(sid),"未完成第一坛不接受非法注入的残印 "+pair)
			altar.completed[0]=true
			main.skills[d1["skill_id"]]["evolved"]=""
			_check(not main._can_commit_secondary(sid),"主修未完成进化不可辅修 "+pair)
			main.skills[d1["skill_id"]]["evolved"]=d1["evolution_id"]
			main.skills[sid]["branch"]="invalid"
			_check(not main._can_commit_secondary(sid),"非法分支不可突破 "+pair)
			main.skills[sid]["branch"]=main.SKILL_BRANCHES[sid][0]["id"]
			main._open_upgrade_choices()
			var index: int=-1
			for j in range(main.level_cards.size()):
				if main.level_cards[j].get("kind")=="secondary_breakthrough": index=j
			_check(index>=0 and main.level_cards.size()<=3,"合法辅修突破有候选且保持三选一 "+pair)
			if index<0:
				continue
			var card: Dictionary=main.level_cards[index].duplicate(true)
			# Stale/forged card must not consume a material or exit the dialog.
			altar.materials.erase(main.SECONDARY_MATERIAL)
			main._select_upgrade(index)
			_check(main.state=="level_up" and main.secondary_element=="","过期辅修卡拒绝提交 "+pair)
			altar.materials[main.SECONDARY_MATERIAL]=1
			main._select_upgrade(index)
			_check(main.state=="playing" and main.secondary_element==b and main.skills[sid]["level"]==4 and not altar.materials.has(main.SECONDARY_MATERIAL),"真实确认消费残印一次、锁定辅修升Lv4 "+pair)
			_check(main._skill_level_cap(sid)==5 and main._element_cultivation_cap(b)==3 and main._skill_level_cap(d1["skill_id"])==5,"主辅双系可继续完整成长 "+pair)
			main._apply_upgrade(card)
			_check(main.skills[sid]["level"]==4 and main.secondary_element==b and main._collect_secondary_breakthrough_candidates().is_empty(),"重复确认不能再突破或重置辅修 "+pair)
			_check(second.element.is_empty() and not second.ready_to_cast() and not second.cast() and hud.reference_action_at(slots[1])!="ultimate_secondary","Lv4不显示第二奥义或释放 "+pair)
			main._open_upgrade_choices()
			var has_core:=false
			var has_level:=false
			for option in main.level_cards:
				has_core=has_core or (option.get("kind")=="artifact_acquire" and option.get("artifact_id")==aid)
				has_level=has_level or (option.get("kind")=="skill_level" and option.get("skill_id")==sid)
			_check(has_core and has_level and main._artifact_category(aid)=="辅修法器" and main._artifact_description(aid).contains("辅修 Lv5"),"辅修专属法器及Lv5有候选保障 "+pair)
			main._apply_upgrade(main._skill_card(sid,"skill_level"))
			_check(main._collect_evolution_candidates().is_empty() and second.element.is_empty(),"Lv5未持有法器不进化 "+pair)
			main._apply_upgrade(main._artifact_card(aid,"artifact_acquire"))
			var evos: Array=main._collect_evolution_candidates()
			_check(evos.size()==1 and evos[0].get("element_id")==b,"仅合法辅修获得第二次进化 "+pair)
			if evos.is_empty():
				continue
			main._apply_upgrade(evos[0])
			_check(second.element==b and second.energy==second.RECHARGE and first.element==a and first.energy==23 and main.skills.size()==2,"辅修进化解锁独立第二奥义，主修能量保持 "+pair)
			_check(is_instance_valid(second.vfx) and second.vfx.props.size()==32 and hud.reference_action_at(slots[1])=="ultimate_secondary" and hud.reference_action_at(slots[2])=="","第二奥义有实际热区、融合位仍不存在 "+pair)
			_check(hud.tooltip_details("ultimate_secondary")["stat"].contains("2 使用"),"辅修奥义说明键位正确 "+pair)
			main.state="playing"
			var key:=InputEventKey.new()
			key.pressed=true
			key.keycode=KEY_2
			main._input(key)
			_check(second.active and second.energy==0 and not first.active and first.energy==23,"2键独立释放 "+pair)
			first.energy=first.RECHARGE
			key.keycode=KEY_1
			main._input(key)
			_check(not first.active and first.energy==first.RECHARGE,"另一奥义动画期间不抢占或消耗 "+pair)
			main.state="paused"
			var paused_age: float=second.age
			second.tick(10)
			_check(second.age==paused_age,"暂停冻结辅修时间轴 "+pair)
			main.state="playing"
			second.tick(10)
			_check(not second.active and second.energy==0 and second.anchors.is_empty() and second.strikes.is_empty(),"第二奥义完整时间轴与清理 "+pair)
			second.tick(10)
			second.on_kill()
			_check(is_equal_approx(second.energy,10.4) and first.energy==first.RECHARGE,"第二套独立蓄能和击杀奖励 "+pair)
			main._input(key)
			_check(first.active and not second.active and is_equal_approx(second.energy,10.4),"1键主修独立释放 "+pair)
			main.state="game_over"
			first.tick(10)
			second.tick(10)
			_check(not first.active and not second.active,"双奥义结算统一清理 "+pair)
	_check(combinations==30,"六系30个有序主辅组合覆盖全部15个无序组合")
	# Full artifact slots: no silent replacement, no fourth slot.
	main.state="playing"
	main.primary_element="metal"
	main.secondary_element=""
	main.skills={"copper_coin_sword":{"level":5,"branch":"pierce","evolved":"golden_sword_array"},"water_array":{"level":3,"branch":"cold","evolved":""},"fire_talisman":{"level":3,"branch":"flame","evolved":""},"earth_formation":{"level":3,"branch":"mountain","evolved":""}}
	main.artifacts={"sword_manual":{"level":1},"talisman_scroll":{"level":1},"formation_manual":{"level":1}}
	altar.completed=[true,true]
	altar.materials={main.SECONDARY_MATERIAL:1,"两仪合道符":1}
	_check(not main._can_commit_secondary("water_array") and main._can_commit_secondary("fire_talisman") and main.artifacts.size()==3,"槽满只允许已有专属法器的辅修")
	main.artifacts.erase("formation_manual")
	main._open_upgrade_choices()
	var before_materials: Dictionary=altar.materials.duplicate()
	main._reroll_level_cards()
	_check(altar.materials==before_materials and main.secondary_element=="","F刷新不消耗合道残印或锁定辅修")
	for card in main.level_cards:
		if card.get("kind")=="secondary_breakthrough":
			_check(main._can_commit_secondary(card["skill_id"]),"刷新后辅修候选仍合法")
	main.state="playing"
	var cards: Array=main._collect_secondary_breakthrough_candidates()
	for card in cards:
		if card["element_id"]=="water": main._apply_upgrade(card)
	_check(main.secondary_element=="water" and main.artifacts.size()==2 and not main._can_acquire_artifact("formation_manual") and main._can_acquire_artifact("cold_relic"),"选定缺核心法器时保留最后槽位")
	_check(altar.materials.get("两仪合道符",0)==1 and main._artifact_slot_cap()==3 and main.MAX_AUTO_SKILL_SLOTS==4,"不消耗融合材料或扩大槽位")
	altar.materials[main.SECONDARY_MATERIAL]=1
	_check(not main._can_commit_secondary("fire_talisman") and main._skill_level_cap("fire_talisman")==3,"即使再有残印也不得第三主修")
	main._apply_upgrade(main._artifact_card("cold_relic","artifact_acquire"))
	main._apply_upgrade(main._skill_card("water_array","skill_level"))
	main._apply_upgrade(main._collect_evolution_candidates()[0])
	var touchpos: Vector2=slots[1]
	_check(hud.begin_touch_inspect(42,touchpos) and hud.end_touch_inspect(42,touchpos)=="ultimate_secondary","辅修触屏短按动作")
	var touch:=InputEventScreenTouch.new()
	touch.index=43
	touch.position=touchpos
	touch.pressed=true
	main._handle_screen_touch(touch)
	touch.pressed=false
	main._handle_screen_touch(touch)
	_check(second.active,"第二奥义真实触屏释放")
	# Real first altar completion -> reward claim -> natural XP level-up.
	main.state="playing"
	main.primary_element="metal"
	main.secondary_element=""
	main.skills={"copper_coin_sword":{"level":5,"branch":"pierce","evolved":"golden_sword_array"},"water_array":{"level":3,"branch":"cold","evolved":""}}
	main.artifacts={"sword_manual":{"level":1}}
	first.sync_unlock()
	second.sync_unlock()
	altar.completed=[false,false]
	altar.materials.clear()
	altar.progress=[0.0,0.0]
	altar.active=-1
	altar.reward_pending=-1
	main.elapsed_seconds=140
	main.player.position=main.manor.ALTAR_SITES[0]
	_check(altar.start(),"实际第一净化法坛启动")
	altar.tick(30)
	_check(main.state=="level_up" and altar.materials.get(main.SECONDARY_MATERIAL,0)==1 and altar.reward_pending==0,"实际净化完成固定发放残印")
	main._select_upgrade(0)
	_check(main.state=="playing" and altar.reward_pending==-1 and main.secondary_element=="","稀有奖励先确认，尚未自动选辅修")
	main.player.xp=main.player.xp_to_next
	main._maybe_level_up()
	_check(main.level_cards.any(func(card): return card.get("kind")=="secondary_breakthrough"),"自然升级包含真实材料解锁的辅修卡")
	# No branch bypass via stale skill_level payload.
	main.skills["water_array"]["level"]=2
	main.skills["water_array"]["branch"]=""
	_check(not main._can_commit_secondary("water_array") and not main._can_level_skill("water_array"),"Lv2必须选择合法Lv3分支，不能绕过")

	for ch in "辅修突破消耗合道残印，术法升至 Lv4；可升 Lv5 并进化，解锁第二奥义。辅修最终进化辅修独立奥义待释放可择辅修辅修专精效果×":
		_check(hud.INK_FONT.has_char(ch.unicode_at(0)),"辅修新界面字形 "+ch)
	main.queue_free()
	await process_frame


func _test_altar_navigation_and_results() -> void:
	var main: Variant=MAIN_SCENE.instantiate()
	root.add_child(main)
	main.set_process(false)
	main.merit_save_path=""
	var hud: Variant=main.hud
	var altar: Variant=main.altar
	var view:=Vector2(1280,720)
	main.elapsed_seconds=119
	_check(hud._altar_navigation_target()==-1,"B3 未开放隐藏")
	main.elapsed_seconds=155
	main.player.position=Vector2(1200,800)
	_check(hud._altar_navigation_target()==0,"B3 第一法坛开放时导航")
	hud._advance_altar_navigation(0.0)
	_check(hud.altar_nav_target==0 and is_equal_approx(hud.altar_nav_angle,hud._altar_navigation_angle(0)),"B3 首帧立即使用实际方位")
	for size in [view,Vector2(640,360),Vector2(720,1280),Vector2(1920,1080)]:
		var u: float=minf(size.x/1280,size.y/720)
		for i in range(8):
			var angle: float=i*TAU/8
			var layout: Dictionary=hud._altar_navigation_layout(size,size*0.5,angle)
			var center: Vector2=layout["center"]
			var pointer: Vector2=layout["pointer_center"]
			var body: Rect2=layout["body"]
			var arrow_size: Vector2=layout["pointer_size"]
			_check((pointer-center).normalized().dot(Vector2.from_angle(angle))>0.999 and pointer.distance_to(center)-arrow_size.x/2>body.size.x/2,"B3 外置三角方位正确且不嵌入圆章")
			_check(absf(center.distance_to(size*0.5)-100*u)<3*u and Rect2(Vector2.ZERO,size).encloses(body),"B3 近人物指引保持实际比例")
	main.player.position=main.manor.ALTAR_SITES[0]
	_check(hud._altar_navigation_target()==-1,"B3 抵达可开启位置隐藏")
	altar.active=0
	main.player.position=Vector2(1200,800)
	_check(hud._altar_navigation_target()==-1,"B3 挑战中/离坛不出现前往箭头")
	altar.active=-1
	altar.completed[0]=true
	_check(hud._altar_navigation_target()==-1,"B3 第二坛未开放隐藏")
	main.elapsed_seconds=345
	_check(hud._altar_navigation_target()==1,"B3 第二坛独立导航")
	for state in ["paused","level_up","victory","game_over"]:
		main.state=state
		_check(hud._altar_navigation_target()==-1,"B3 界面状态隐藏 "+state)
	main.state="playing"
	altar.reward_pending=0
	_check(hud._altar_navigation_target()==-1,"B3 奖励待领隐藏")
	altar.reward_pending=-1
	altar.completed[1]=true
	_check(hud._altar_navigation_target()==-1,"B3 全部完成隐藏")
	for texture in [hud.ALTAR_NAV_MEDALLION,hud.ALTAR_NAV_POINTER]:
		var image: Image=texture.get_image()
		_check(image.get_pixel(0,0).a<0.01 and image.get_used_rect().has_area(),"B3 正式分层素材透明")
	main.skills.clear()
	main.artifacts.clear()
	main.primary_element="water"
	for id in main.GENERAL_UPGRADE_DEFS:
		main.general_upgrade_levels[id]=0
	for id in main.ELEMENT_DEFS:
		main.element_cultivation_levels[id]=0
	for state in ["victory","game_over"]:
		main.state=state
		_check(hud._ledger_entries(view).is_empty() and hud._result_ledger_sections(view).is_empty(),"结算不显示Lv0或空槽 "+state)
	main.skills={"water_array":{"level":3,"branch":"cold","evolved":""}}
	main.general_upgrade_levels["vitality"]=1
	main.artifacts={"cold_relic":{"level":2}}
	main.element_cultivation_levels["fire"]=1
	var entries: Array=hud._ledger_entries(view)
	var keys: Array=[]
	for entry in entries:
		keys.append(entry["key"])
	_check(keys==["skill:water_array","general:vitality","artifact:cold_relic","element:fire"],"结算仅显示已获得的四类条目")
	var sections: Array=hud._result_ledger_sections(view)
	_check(sections.size()==4 and sections[2]["title"].x<entries[0]["rect"].position.x+150,"法宝紧随已获得通用强化")
	_check(sections[3]["title"].y-15.0>=entries[2]["rect"].end.y+12.0+6.0,"结算元素标题与法宝名称保持可读间距")
	_check(entries[3]["rect"].end.y<hud._ledger_layout(view)["button"].position.y,"结算末行不遮挡重开按钮")
	main.general_upgrade_levels["vitality"]=0
	main.artifacts.clear()
	sections=hud._result_ledger_sections(view)
	_check(sections.size()==2 and sections[1]["label"]=="元素修炼" and sections[1]["entries"][0]["rect"].position.y<entries[3]["rect"].position.y,"无强化类别隐藏标题并向上整理")
	hud.overlay_inspect(entries[1]["rect"].get_center()+Vector2(325,0))
	_check(hud.summary_selected=="","隐藏槽位无残留点击热区")
	main.state="paused"
	_check(hud._ledger_entries(view).size()>4,"暂停账册保留完整说明")
	for character in "本局未习得术法及强化":
		_check(hud.INK_FONT.has_char(character.unicode_at(0)),"结算空状态字形 "+character)
	main.queue_free()
	await process_frame


func _test_universal_altar_damage_reward() -> void:
	var main: Variant=MAIN_SCENE.instantiate()
	root.add_child(main)
	main.set_process(false)
	main.merit_save_path=""
	for enemy in main.enemies: enemy.queue_free()
	main.enemies.clear()
	main.skills={"fire_talisman":{"level":3,"branch":"flame","evolved":""},"earth_formation":{"level":3,"branch":"mountain","evolved":""}}
	main.player.xp_to_next=10000
	main.player.position=Vector2(1200,800)
	var enemy: Variant=ENEMY_SCRIPT.new()
	enemy.setup("walker")
	enemy.position=main.player.position+Vector2(70,0)
	main.add_child(enemy)
	main.enemies.append(enemy)
	var initial_damage: float=main.player.damage
	var fire_damage: float=main._skill_damage("fire_talisman",15.0)
	var earth_damage: float=main._skill_damage("earth_formation",21.0)
	var metal_damage: float=main._skill_damage("copper_coin_sword",17.0)
	for i in range(2):
		var pool: Array[Dictionary]=main.altar._reward_cards(i)
		var card: Dictionary=pool[3]
		_check(pool.size()==4 and card.get("reward")=="damage","保持法坛四选三通用奖励池")
		_check(card.get("icon")=="basic_talisman" and card.get("desc").contains("基础符箓") and card.get("desc").contains("通用") and card.get("desc").contains(str(30+20*i)) and not card.get("desc").contains("铜钱"),"镇邪精华图文明确自带普攻、不误导为金系 "+str(i))
		for character in str(card.get("desc")):
			_check(main.hud.INK_FONT.has_char(character.unicode_at(0)),"镇邪精华文案字形 "+character)
		main.altar._complete(i)
		_check(main.level_cards.size()==3 and not main.can_reroll_level_cards(),"实际法坛奖励仍为不可刷新三选一")
		# Use the same production pool in the deterministic test if shuffle omitted damage.
		if not main.level_cards.has(card):
			main.level_cards[0]=card
		var index: int=main.level_cards.find(card)
		var before: float=main.player.damage
		main._select_upgrade(index)
		_check(is_equal_approx(main.player.damage,before+3+2*i) and not main.skills.has("copper_coin_sword"),"无金系时镇邪精华实际增加通用普攻 "+str(i))
		_check(not main.altar.claim(card),"镇邪精华不可重复领取")
		main._auto_attack()
		_check(not main.projectiles.is_empty() and main.projectiles.back().skill_id=="basic_talisman" and is_equal_approx(main.projectiles.back().damage,main.player.damage),"真实基础符箓投射物采用奖励后伤害")
		_check(is_equal_approx(main._skill_damage("fire_talisman",15.0),fire_damage) and is_equal_approx(main._skill_damage("earth_formation",21.0),earth_damage) and is_equal_approx(main._skill_damage("copper_coin_sword",17.0),metal_damage),"不修改六系独立术法伤害")
	_check(is_equal_approx(main.player.damage,initial_damage+8),"两坛内核合计增加8，界面增加80")
	main.queue_free()
	await process_frame

func _test_altar_elites_and_damage() -> void:
	var main: Variant=MAIN_SCENE.instantiate()
	root.add_child(main)
	main.set_process(false)
	main.merit_save_path=""
	var altar: Variant=main.altar
	var p: Variant=main.player
	_check(main.COMBAT_DISPLAY.amount(100)==1000 and main.COMBAT_DISPLAY.health(0.01)==1 and main.COMBAT_DISPLAY.health(0)==0,"生命与伤害统一十倍显示，存活生命不会显示零")
	_check(main.damage_numbers.display_label(0.3)=="3" and main.damage_numbers.display_label(0.4)=="4" and main.damage_numbers.display_label(7.25)=="73","小数实际伤害统一转换整数显示")
	_check(main.damage_numbers.display_label(0.01)=="" and main.damage_numbers.display_label(0)=="" ,"不足半显示单位的伤害不虚报")
	_check(main.damage_numbers.NORMAL_SIZE==26 and main.damage_numbers.STRONG_SIZE==30 and main.damage_numbers.NORMAL_COLOR.r>0.9 and main.damage_numbers.NORMAL_COLOR.g<0.5,"普通和精英伤害均放大为亮红")
	_check(main.player.max_hp==100.0 and main.GENERAL_UPGRADE_DEFS["vitality"]["desc"].contains("200"),"生命显示与强化说明十倍换算，不改变模拟数值")
	for view in [Vector2(1280,720),Vector2(960,540),Vector2(1920,1080),Vector2(720,1280),Vector2(640,360)]:
		var altar_rect: Rect2=main.hud._altar_rect(view)
		var time_rect: Rect2=main.hud._reference_hud_layout(view)["time"]
		_check(not altar_rect.intersects(time_rect) and Rect2(Vector2.ZERO,view).encloses(altar_rect),"净化面板不遮挡计时器且位于屏幕内 "+str(view))
		var parts: Dictionary=main.hud._altar_status_parts(view)
		for key in parts:
			_check(altar_rect.grow(0.1).encloses(parts[key]),"方案C法坛内容不越界 "+key+" "+str(view))
		_check(not parts["badge"].intersects(parts["title"]) and not parts["title"].intersects(parts["count"]),"方案C净字徽记、标题、计数互不重叠")
		_check(not parts["progress"].intersects(parts["percent"]) and not parts["progress"].intersects(parts["hint"]),"净化刻度槽、百分比及启动提示互不遮挡")
	var clock_image: Image=main.hud.BRONZE_HOURGLASS.get_image()
	_check(clock_image.get_pixel(0,0).a<0.01 and clock_image.get_used_rect().has_area(),"刻漏正式图标保持透明背景")
	for character in "镇邪时长净化法坛离坛衰减镇压尸潮斩邪未来奥义排版仅预览融合图标待设计":
		_check(main.hud.INK_FONT.has_char(character.unicode_at(0)),"刻漏HUD及未来奥义说明字形完整 "+character)
	_check(not altar.start() and not altar.available(0),"法坛开放前不可启动")
	main.elapsed_seconds=120
	_check(main._ordinary_enemy_cap()==52 and is_equal_approx(main._spawn_interval(),0.98),"中期提高尸潮频率与预算")
	_check(altar.available(0) and not altar.available(1) and not altar.start(),"第一坛按时间开放，远处不能启动")
	p.position=main.manor.ALTAR_SITES[0]
	_check(main.hud.reference_action_at(main.hud._altar_rect(Vector2(1280,720)).get_center())=="altar","法坛触屏与鼠标启动热区")
	_check(altar.start() and not altar.start(),"法坛自主启动，防重复")
	_check(main._ordinary_enemy_cap()==58 and main._spawn_interval()<0.98,"守护期间有受控尸潮压力")
	altar.tick(10)
	_check(altar.progress[0]==10,"坛内守护推进")
	main.state="paused"
	altar.tick(10)
	_check(altar.progress[0]==10,"暂停冻结净化")
	main.state="playing"
	p.position=Vector2(1200,800)
	altar.tick(10)
	_check(is_equal_approx(altar.progress[0],5.5),"离开范围净化衰减")
	altar.tick(20)
	_check(altar.active==-1 and altar.progress[0]==0 and altar.available(0),"衰减至零可再次启动")
	p.position=main.manor.ALTAR_SITES[0]
	_check(altar.start(),"重新尝试不锁死")
	altar.tick(30)
	_check(altar.completed[0] and main.state=="level_up" and main.level_cards.size()==3 and main.run_merit==20,"完成固定奖励及暂停三选一")
	_check(altar.materials.get("合道残印",0)==1 and not main.can_reroll_level_cards(),"合道残印仅一次且稀有卡不刷新")
	var old_cards: Array=main.level_cards.duplicate()
	var old_xp: int=p.xp
	p.xp_to_next=10000
	main._select_upgrade(0)
	_check(altar.reward_pending==-1 and main.state=="playing" and not altar.claim(old_cards[0]),"稀有奖励一次性消费，旧卡无效")
	_check(p.xp>=old_xp and not altar.start(),"已完成第一坛不可重复")
	main.elapsed_seconds=330
	p.position=main.manor.ALTAR_SITES[1]
	_check(altar.available(1) and altar.start(),"第二坛按阶段开放")
	_check(main._ordinary_enemy_cap()==78 and main._spawn_interval()<0.76,"第二坛压力高于第一坛")
	main.elapsed_seconds=480
	main.boss_spawned=true
	main.spawn_enemy("boss")
	var boss: Variant=main.get_boss()
	altar.tick(40)
	_check(altar.active==1 and altar.progress[1]==40,"尸王在场时第二坛仍可挑战")
	altar.tick(5)
	_check(altar.completed[1] and altar.materials.get("两仪合道符",0)==1 and main.run_merit==55,"第二坛给独立核心材料及功德")
	main._select_upgrade(0)
	_check(main.state=="playing" and not altar.start(),"两坛完成无重复发放")
	_check(boss.max_hp==2100 and boss.shows_health_bar(),"尸王生命提高，保留血条")
	var hp: float=boss.hp
	boss.take_damage(100)
	_check(is_equal_approx(hp-boss.hp,82),"尸王一期统一18%减伤")
	boss.boss_phase=2
	hp=boss.hp
	boss.take_damage(100)
	_check(is_equal_approx(hp-boss.hp,74),"尸王二期统一26%减伤")
	boss.apply_burn(1.0,100)
	hp=boss.hp
	boss.tick(0.1,p.position,Vector2.ZERO)
	_check(is_equal_approx(hp-boss.hp,7.4),"灼烧也应用防御")
	boss.boss_action="phase_shift"
	hp=boss.hp
	boss.take_damage(999)
	_check(boss.hp==hp,"转阶段免伤维持")
	_check(main.BOSS_COMBAT.GLOBAL_COOLDOWN_MIN[0]<2.25 and main.BOSS_COMBAT.GLOBAL_COOLDOWN_MIN[1]<1.45 and main.BOSS_COMBAT.windup("charge",1)==0.85,"提高技能频率但保留预警")
	for affix in ["swift","tough","fury","stout"]:
		var normal: Variant=ENEMY_SCRIPT.new()
		normal.setup("walker")
		var elite: Variant=ENEMY_SCRIPT.new()
		elite.setup("walker")
		_check(elite.make_elite(affix) and elite.is_elite and elite.shows_health_bar() and not normal.shows_health_bar(),"精英词条及专属血条 "+affix)
		_check(elite.max_hp>=normal.max_hp*3 and not elite.make_elite(affix),"精英生命强化且不可叠加 "+affix)
		match affix:
			"swift": _check(elite.move_speed>normal.move_speed*1.3,"迅捷实际移速提升")
			"tough":
				elite.apply_freeze(2)
				elite.apply_wood_bind(2)
				_check(elite.freeze_timer==1 and elite.wood_bind_timer==1,"坚韧缩短控制")
			"fury": _check(elite.contact_damage>normal.contact_damage*1.5,"狂暴接触伤害提高")
			"stout": _check(elite.knockback_multiplier==0.25,"霸体降低击退")
		normal.free()
		elite.free()
	var armored: Variant=ENEMY_SCRIPT.new()
	armored.setup("armored")
	_check(not armored.make_elite("stout"),"铁甲尸排除霸体重复词条")
	armored.free()
	main.boss_spawned=false
	main.elapsed_seconds=90
	main.elite_next_time=90
	p.position=Vector2(1200,800)
	main._tick_elites()
	_check(main.elite_spawned_count==1 and main._live_elites()==1,"阶段配额合法生成一只精英")
	main._tick_elites()
	_check(main._live_elites()==1 and main.elite_spawned_count==1,"同一时刻不会连续生成精英")
	var elite_target: Variant=null
	for mob in main.enemies:
		if mob.is_elite:
			elite_target=mob
			break
	_check(elite_target!=null,"精英实例存在")
	if elite_target!=null:
		main.damage_numbers.entries.clear()
		elite_target.take_damage(5)
		elite_target.take_damage(7)
		_check(main.damage_numbers.entries.size()==1 and is_equal_approx(main.damage_numbers.entries[0]["amount"],12),"同目标真实伤害合并飘字")
		elite_target.hp=2
		elite_target.take_damage(50)
		_check(is_equal_approx(main.damage_numbers.entries[0]["amount"],14),"溢出伤害不虚报实际扣血")
		var drops: int=main.heal_pickups.size()
		main._remove_dead_enemies()
		_check(main.elite_kills==1 and main.heal_pickups.size()==drops+1 and main.run_merit==58,"精英击杀奖励及受控疗丹")
		main.damage_numbers.tick(1)
		_check(main.damage_numbers.entries.is_empty(),"伤害飘字到期回收")
	main.heal_charges=2
	main.spawn_heal_pickup(p.position)
	var count: int=main.heal_pickups.size()
	main._tick_heal_pickups(0.01)
	_check(main.heal_pickups.size()==count and main.heal_charges==2,"满回春丹库存不拾取")
	var potion: Variant=main.heal_pickups.back()
	_check(potion.notice_text()=="回春丹 · 已满" and potion.FLASK!=null,"丹瓶明确区别灵气球，满库存显示原因")
	potion.update_notice(p.position+Vector2(150,0),true)
	_check(potion.notice_text().is_empty(),"远处丹瓶不显示提示")
	main.heal_charges=1
	potion.position=p.position+Vector2(40,0)
	potion.update_notice(p.position,false)
	_check(potion.notice_text()=="回春丹" and potion.PICKUP_RADIUS==48.0,"可拾取丹瓶标签及扩大拾取距离")
	main._tick_heal_pickups(0.01)
	_check(main.heal_charges==2 and main.heal_pickups.size()==count-1,"靠近自动拾取且库存封顶")
	main.queue_free()
	await process_frame
	var unsuccessful: Variant=MAIN_SCENE.instantiate()
	root.add_child(unsuccessful)
	unsuccessful.set_process(false)
	unsuccessful.merit_save_path=""
	unsuccessful.elapsed_seconds=120
	unsuccessful.player.position=unsuccessful.manor.ALTAR_SITES[0]
	unsuccessful.altar.start()
	unsuccessful.altar.tick(29)
	unsuccessful.player.hp=0
	unsuccessful.altar.tick(10)
	_check(not unsuccessful.altar.completed[0] and unsuccessful.run_merit==0 and unsuccessful.altar.materials.is_empty(),"死亡前未完成法坛无奖励")
	unsuccessful.player.hp=100
	unsuccessful.state="victory"
	unsuccessful.altar.tick(10)
	_check(not unsuccessful.altar.completed[0],"尸王击败后禁止完成法坛")
	unsuccessful.queue_free()
	await process_frame

func _test_manor_runtime() -> void:
	var main: Variant = MAIN_SCENE.instantiate()
	root.add_child(main)
	main.set_process(false)
	var map: Variant = main.manor
	var p: Variant = main.player
	_check(map.sprites.size()==12 and map.footprints.size()>12,"方案C场景对象拆成12个独立精灵及多个实体基脚")
	_check(map.GROUND.get_size()==Vector2(1536,1024),"独立无物件地面保持3:2")
	var goal := Vector2(1200,800)
	map.update_flow(goal)
	for entry in map.ENTRANCES:
		var point: Vector2 = entry*map.SCALE
		_check(map.is_free(point,34.0),"五入口具备尸王尺度可通行空间")
		var nav: int = map._nearest_nav_cell(point)
		_check(nav>=0 and map.flow[nav]>=0,"入口与中央庭院共享可达导航")
	_check(map.is_free(map.BOSS_EXIT,34.0),"尸王从停灵房门前合法出现")
	for site in map.ALTAR_SITES:
		_check(map.is_free(site,13.0) and map.flow[map._nearest_nav_cell(site)]>=0,"两处净化点可达")
	for enemy in main.enemies:
		_check(map.is_free(enemy.position,enemy.collision_radius) and enemy.position.distance_to(p.position)>=300.0,"开局敌人合法入口生成、保持距离")
	var visible := Rect2(560,440,1280,720)
	for i in range(20):
		var at: Vector2 = map.spawn_point(goal,visible,16.0)
		_check(at.is_finite() and map.is_free(at,16.0) and not visible.grow(40).has_point(at),"入口随机刷新始终在屏幕外合法位置")
	_check(not map.spawn_point(goal,Rect2(Vector2.ZERO,map.WORLD_SIZE),16.0).is_finite(),"全图可见时推迟普通刷新而非贴脸凭空出现")
	# Verify visible coffin bodies, rather than just the stone table's center.
	for local in [Vector2(1170,438),Vector2(1194,411),Vector2(1219,389),Vector2(1270,384),Vector2(1280,416),Vector2(1396,435),Vector2(1429,484),Vector2(1270,466)]:
		var blocked_point: Vector2 = local*map.SCALE
		_check(not map.is_free(blocked_point,0.0), "东侧斜棺、叠棺、独立棺与石台实体覆盖 %s" % local)
	var coffin_start: Vector2 = Vector2(1135,443)*map.SCALE
	var coffin_target: Vector2 = Vector2(1179,443)*map.SCALE
	var coffin_stop: Vector2 = map.clip_segment(coffin_start,coffin_target,13.0)
	_check(map.is_free(coffin_start,13.0) and map.is_free(coffin_stop,13.0) and coffin_stop.x<coffin_target.x, "东侧斜放棺材从左侧连续碰撞阻挡")
	p.position=coffin_start
	p.mobile_move=Vector2.RIGHT
	p.velocity=Vector2.RIGHT*215.0
	p.tick(0.5)
	_check(p.position.x<=coffin_stop.x+1.0 and map.is_free(p.position,13.0),"人物低帧率移动无法进入东侧棺材")
	p.position=coffin_start
	p.blink_cooldown=0.0
	_check(main.cast_blink() and p.position==coffin_start,"闪身首先锁定方向与路径")
	p.tick(p.BLINK_MOVE_DURATION)
	_check(p.position.x<=coffin_stop.x+1.0 and map.is_free(p.position,13.0),"人物闪身无法穿过东侧斜棺")
	_check(map.is_free(Vector2(1280,535)*map.SCALE,39.0),"东侧净化任务预留位置仍具备通行空间")
	var start := Vector2(1200,580)
	var wall := Vector2(1200,250)
	var stopped: Vector2 = map.clip_segment(start,wall,13.0)
	_check(stopped.y>457.0 and stopped.y<start.y and map.is_free(stopped,13.0),"连续扫掠阻挡穿越停灵房")
	_check(not map.clear_path(start,wall,13.0),"建筑遮挡路径")
	var diagonal: Vector2 = map.slide(start,Vector2(1400,250),13.0)
	_check(diagonal.x>start.x and map.is_free(diagonal,13.0),"斜向贴墙滑动不穿入")
	p.position=start
	p.mobile_move=Vector2.UP
	p.velocity=Vector2.UP*215
	p.tick(1.2)
	_check(p.position.y>=stopped.y-1.0 and map.is_free(p.position,13.0),"低帧率玩家正常走动不穿墙")
	p.position=start
	p.blink_cooldown=0
	_check(main.cast_blink(),"合法短距闪身成功启动")
	p.tick(p.BLINK_MOVE_DURATION)
	_check(p.position.y>=stopped.y-1.0 and p.position.distance_to(start)<p.BLINK_DISTANCE,"闪身被建筑截断、仍可短距突围")
	_check(p.blink_to==p.position,"闪身残影终点与碰撞一致")
	p.position=stopped
	p.blink_cooldown=0
	p.invuln_time=0
	_check(not main.cast_blink() and p.blink_cooldown==0 and p.invuln_time==0,"贴墙无有效闪身不消耗冷却")
	var boss: Variant = ENEMY_SCRIPT.new()
	boss.setup("boss")
	boss.manor=map
	boss.position=Vector2(1200,620)
	main.add_child(boss)
	boss._begin_boss_attack("charge",wall)
	var locked: Vector2 = boss.boss_charge_end
	_check(locked.y>480 and locked.y<boss.position.y and map.is_free(locked,34.0),"尸王预警预先裁剪至实体建筑")
	boss.tick(1.0,wall,Vector2.ZERO)
	boss.tick(1.0,wall,Vector2.ZERO)
	_check(boss.position.is_equal_approx(locked) and boss.boss_action=="recovery","尸王冲锋碰墙位置与预警完全一致")
	var mob: Variant = ENEMY_SCRIPT.new()
	mob.setup("walker")
	mob.manor=map
	mob.position=Vector2(460,100)
	main.add_child(mob)
	var target := Vector2(1600,700)
	map.update_flow(target)
	var initial: float = mob.position.distance_to(target)
	var all_clear := true
	for i in range(300):
		mob.tick(0.14,target,Vector2.ZERO)
		if not map.is_free(mob.position,mob.collision_radius):
			all_clear=false
	_check(all_clear and mob.position.distance_to(target)<70 and mob.position.distance_to(target)<initial,"普通怪沿共享导航绕过停灵房并抵达目标")
	_check(map.depth(350)<map.depth(500) and map.depth(501)<=map.depth(505),"物件与演员按脚底深度稳定排序")
	main.queue_free()
	await process_frame


func _test_area_depth_runtime() -> void:
	var main: Variant=MAIN_SCENE.instantiate()
	root.add_child(main)
	main.set_process(false)
	var map: Variant=main.manor
	var mask: Image=map.walkable_mask.get_image()
	var blocked: Vector2=Vector2(1270,466)*map.SCALE
	var open: Vector2=Vector2(1280,535)*map.SCALE
	_check(mask.get_size()==Vector2i(600,400) and mask.get_pixelv(Vector2i(blocked/4)).r<0.05 and mask.get_pixelv(Vector2i(open/4)).r>0.95,"地表遮罩与真实建筑基脚一致")
	var layers: Variant=main.area_depth_vfx_layer
	main._spawn_fire_zone(open,5,true)
	layers.sync()
	_check(layers.used==1 and layers.slots[0].material==map.ground_mask_material,"八符火海使用单一共享图集及真实地表遮罩")
	var base: Sprite2D=layers.slots[0]
	_check(base.z_index<map.depth(0),"完整八符火海始终位于所有演员和建筑深度以下")
	_check(base.region_rect.size==Vector2(256,256),"八符火海完整帧无切片")
	var fire: Dictionary=main.fire_zones[0]
	var base_rect:=Rect2(base.position,base.region_rect.size*base.scale)
	_check(base_rect.get_center().is_equal_approx(open) and is_equal_approx(base_rect.size.x,float(fire["radius"])*2.44),"八符火海绘制中心和实际伤害半径一致")
	_check(not base.flip_h,"八符字形不镜像")
	var all_below := true
	for y in [30.0,open.y-100.0,open.y,open.y+100.0,1570.0]:
		all_below=all_below and base.z_index<map.depth(y+30)
	for prop in map.sprites:
		all_below=all_below and base.z_index<prop.z_index
	_check(all_below,"玩家、普通怪、跳尸、尸王及实体建筑在任意脚底深度均不受地表火海遮挡")
	_check(int(map.prop_material.get_shader_parameter("field_count"))>=1,"屋檐局部淡化仅跟随有效技能区域")
	var slots_count: int=layers.slots.size()
	layers.sync()
	_check(layers.slots.size()==slots_count,"持续特效复用精灵而非每帧新建")
	main._spawn_fire_zone(open+Vector2(20,0),1,false)
	layers.sync()
	_check(layers.used==2 and layers.slots[1].z_index==base.z_index and layers.slots[1].material==map.ground_mask_material,"普通和进阶重叠火海均保持地面层，不抬高遮挡演员")
	var fire_art=main.FIRE_FIELD_VFX_SCRIPT
	_check(layers.slots[1].texture==fire_art.BASIC_FLOW and base.texture==fire_art.EVOLVED_FLOW,"基础和进阶分别使用共享Flow图集")
	main.fire_zones.clear()
	main.skill_effects.clear()
	main._spawn_skill_effect("earth_spike",open,100,0.5)
	layers.sync()
	_check(layers.used>0 and layers.used<=5 and layers.slots[0].z_index>=20,"岩刺簇按独立脚底排序，实体内根点不绘制")
	main.skill_effects.clear()
	main.wood_vines.assign([{"age":0.4,"fade":0.0,"foot":open+Vector2(0,30),"size":Vector2(52,75),"evolved":true,"hit":true}])
	layers.sync()
	_check(layers.used==2 and layers.slots[0].z_index<map.depth(open.y+30) and layers.slots[1].z_index>map.depth(open.y+30),"木系枝条分别在目标脚底前后排序")
	main.wood_vines.clear()
	layers.sync()
	_check(layers.used==0 and not layers.slots[0].visible and int(map.prop_material.get_shader_parameter("field_count"))==0,"技能结束后隐藏池化切片并恢复建筑不透明")
	main.queue_free()
	await process_frame


func _test_ultimate_runtime() -> void:
	var main: Variant=MAIN_SCENE.instantiate()
	root.add_child(main)
	main.set_process(false)
	var u: Variant=main.ultimate
	var p: Variant=main.player
	var at:=Vector2(1200,800)
	p.position=at
	p.facing=Vector2.RIGHT
	for enemy in main.enemies:
		enemy.queue_free()
	main.enemies.clear()
	_check(u.element.is_empty() and not u.cast(),"无进化时奥义隐藏且不可释放")
	var hud_pos: Vector2=main.hud._touch_layout(root.get_visible_rect().size)["ultimate_center"]
	_check(main.hud.reference_action_at(hud_pos)!="ultimate","未解锁奥义没有可点击的热区")
	for view in [Vector2(640,360),Vector2(1280,720),Vector2(1920,1080),Vector2(960,720),Vector2(2340,1080),Vector2(720,1280)]:
		var layout: Dictionary=main.hud._touch_layout(view)
		var center: Vector2=layout["ultimate_center"]
		var radius: float=layout["ultimate_hit_radius"]
		var skill_row: Rect2=main.hud._reference_hud_layout(view,4,4)["skill_row"]
		_check(center.distance_to(layout["heal_center"])>radius+layout["heal_hit_radius"] and center.distance_to(layout["blink_center"])>radius+layout["blink_hit_radius"] and not Rect2(center-Vector2.ONE*radius,Vector2.ONE*2*radius).intersects(skill_row),"奥义热区避让其他操作及术法栏 "+str(view))
		var future: Array[Vector2]=main.hud._ultimate_slot_layout(view)
		var bounds:=Rect2(Vector2.ZERO,view)
		var gap_ok:=future.size()==3 and future[0]==center
		for i in range(future.size()):
			var rect:=Rect2(future[i]-Vector2.ONE*radius,Vector2.ONE*2*radius)
			gap_ok=gap_ok and bounds.encloses(rect) and not rect.intersects(skill_row) and not rect.intersects(main.hud._reference_hud_layout(view)["kills"])
			for other_key in ["heal","skill","blink"]:
				gap_ok=gap_ok and future[i].distance_to(layout[other_key+"_center"])>radius+float(layout[other_key+"_hit_radius"])
			if i>0:
				gap_ok=gap_ok and future[i].distance_to(future[i-1])>2*radius
		_check(gap_ok,"预留三奥义固定位置并避让全部真实按钮及HUD "+str(view))
	var atlas: Image=u.vfx.atlas.get_image()
	_check(atlas.get_size()==Vector2i(768,1024),"六系12张原创奥义独立图集")
	for id in u.DEFINITIONS:
		for secondary in [false,true]:
			var region: Rect2=u.vfx.region(id,secondary)
			var tile: Image=atlas.get_region(Rect2i(region))
			_check(tile.get_pixel(0,0).a<0.01 and tile.get_used_rect().has_area(),"奥义素材有内容且边缘透明："+id+str(secondary))
		var def: Dictionary=main.ELEMENT_DEFS[id]
		var sid: String=def["skill_id"]
		var aid: String=def["artifact_id"]
		main.primary_element=id
		main.skills={sid:{"level":5,"branch":main.SKILL_BRANCHES[sid][0]["id"],"evolved":""}}
		main.artifacts={aid:{"level":1}}
		u.sync_unlock()
		_check(u.element.is_empty(),"未进化不能解锁奥义 "+id)
		var choices: Array=main._collect_evolution_candidates()
		_check(choices.size()==1,"合法主修具有进化资格 "+id)
		main._apply_upgrade(choices[0])
		_check(u.element==id and u.energy==u.RECHARGE and main.skills.size()==1,"合法进化首次满能量且不占自动术法槽 "+id)
		var glyphs:=true
		for ch in str(u.definition()["name"]+u.definition()["detail"]+"独立终极奥义蓄能释放中"):
			glyphs=glyphs and main.hud.INK_FONT.has_char(ch.unicode_at(0))
		_check(glyphs,"奥义中文字体子集完整 "+id)
		_check(main.hud.reference_action_at(hud_pos)=="ultimate" and main.hud.reference_tooltip_at(hud_pos)=="ultimate","奥义鼠标与触屏热区/说明正确 "+id)
		var unused: Array[Vector2]=main.hud._ultimate_slot_layout(root.get_visible_rect().size)
		_check(main.hud.reference_action_at(unused[1])!="ultimate" and main.hud.reference_action_at(unused[2])!="ultimate","未实现兼修和融合位没有热区 "+id)
		var targets: Array=[]
		for j in range(6):
			var enemy: Variant=ENEMY_SCRIPT.new()
			enemy.setup("boss" if j==0 else "armored")
			enemy.manor=main.manor
			enemy.position=at+Vector2([95,110,150,180,220,560][j],float(j%3-1)*35)
			enemy.max_hp=1000 if j==0 else 500
			enemy.hp=enemy.max_hp
			main.add_child(enemy)
			main.enemies.append(enemy)
			targets.append(enemy)
		# R is the real gameplay path; repeated keypress must not restart ability.
		var key:=InputEventKey.new()
		key.pressed=true
		key.keycode=KEY_R
		main._input(key)
		_check(u.active and u.energy==0 and not u.cast(),"R释放并阻止重复消费 "+id)
		var cd_age: float=u.age
		main.state="paused"
		u.tick(5)
		_check(u.age==cd_age and u.energy==0,"暂停不推进奥义事件 "+id)
		main.state="playing"
		u.tick(1.0)
		_check(u.event_index>0 and u.active,"奥义实际分阶段执行 "+id)
		u.tick(10.0)
		_check(not u.active and u.event_index==0 and u.energy==0,"低帧率完整执行且结束清理 "+id)
		_check(targets[0].hp<targets[0].max_hp and targets[0].hp>=targets[0].max_hp*0.90,"Boss奥义总伤害不超过10%且有命中 "+id)
		_check(targets[1].hp<targets[1].max_hp and targets[5].hp==targets[5].max_hp,"合法范围敌人受伤，远处敌人不误伤 "+id)
		_check(targets[0].freeze_timer==0 and targets[0].wood_bind_timer==0,"Boss不受硬控制 "+id)
		u.tick(20)
		var energy: float=u.energy
		u.on_kill()
		_check(is_equal_approx(u.energy,energy+u.KILL_ENERGY),"击杀加速独立蓄能 "+id)
		u.tick(100)
		_check(u.energy==u.RECHARGE and u.ready_to_cast(),"充能封顶，重新可用 "+id)
		_check(main.hud.begin_touch_inspect(42,hud_pos) and main.hud.end_touch_inspect(42,hud_pos)=="ultimate","触屏短按奥义动作 "+id)
		_check(u.cast(),"第二次正常释放 "+id)
		main.state="game_over"
		u.tick(10)
		_check(not u.active and u.strikes.is_empty() and u.anchors.is_empty(),"结算清理全部奥义状态 "+id)
		main.state="playing"
		main.skills.clear()
		u.sync_unlock()
		for enemy in targets:
			enemy.queue_free()
		main.enemies.clear()
		_check(u.element.is_empty() and u.energy==0,"构筑无效时销毁奥义资格 "+id)
	main.queue_free()
	await process_frame


func _test_water_forward_ultimate() -> void:
	var main: Variant=MAIN_SCENE.instantiate()
	root.add_child(main)
	main.set_process(false)
	for enemy in main.enemies:
		enemy.queue_free()
	main.enemies.clear()
	var u: Variant=main.ultimate
	var origin:=Vector2(1100,800)
	main.player.position=origin
	main.player.facing=Vector2.RIGHT
	main.primary_element="water"
	main.skills={"water_array":{"level":5,"branch":"cold","evolved":"ice_array"}}
	main.artifacts={"cold_relic":{"level":1}}
	u.sync_unlock()
	_check(u.cast() and u.origin==origin and u.direction==Vector2.RIGHT,"冰封施法原点及方向锁定")
	var victims: Array=[]
	# Spawn after cast, avoiding target selection changing the test heading.
	for relative in [Vector2(50,0),Vector2(180,65),Vector2(290,0),Vector2(-50,0),Vector2(70,150),Vector2(350,0),Vector2(70,30)]:
		var enemy: Variant=ENEMY_SCRIPT.new()
		enemy.setup("walker")
		enemy.manor=main.manor
		enemy.position=origin+relative
		enemy.max_hp=600
		enemy.hp=600
		main.add_child(enemy)
		main.enemies.append(enemy)
		victims.append(enemy)
	var frost: Sprite2D=u.vfx.frost
	var material: ShaderMaterial=u.vfx.frost_material
	var art: Image=u.vfx.WATER_FROST.get_image()
	_check(art.get_size()==Vector2i(768,512) and art.get_pixel(0,0).a<0.01 and art.get_used_rect().has_area(),"独立冰封透明原画尺寸与Alpha正确")
	_check(frost.z_index<main.manor.depth(0) and material.get_shader_parameter("walkable_mask")==main.manor.walkable_mask,"冰封地表低于演员且使用真实建筑遮罩")
	u.tick(0.12)
	_check(not frost.visible and u.affected.is_empty(),"聚气阶段无地表范围、无提前冻结")
	u.tick(0.28)
	var fixed_scale:=frost.scale
	var fixed_position:=frost.position
	_check(frost.visible and frost.position==origin and absf(float(material.get_shader_parameter("front"))-u.water_front_reach(0.4))<0.01,"地表与真实前缘共用连续扩散参数")
	_check(victims[0].freeze_timer>0 and victims[1].hp==600 and victims[2].hp==600,"近处先冻结，远处尚未受到伤害")
	var first_hp: float=victims[0].hp
	main.player.position+=Vector2(-85,90)
	main.player.facing=Vector2.LEFT
	u.tick(0.43)
	_check(victims[1].freeze_timer>0 and victims[2].hp==600 and victims[0].hp==first_hp,"冰封前缘向前及两侧增长，每目标仅初次命中")
	_check(frost.position==fixed_position and frost.scale==fixed_scale and frost.rotation==0.0,"移动主角不拖动、不放大、不旋转已冻结区域")
	u.tick(0.42)
	_check(victims[2].freeze_timer>0 and u.affected.size()==4 and is_equal_approx(float(material.get_shader_parameter("front")),u.WATER_REACH),"冰封最终覆盖前向合法扇区")
	_check(victims[3].hp==600 and victims[4].hp==600 and victims[5].hp==600,"后方、侧方、超过最大半径的敌人保持原血量")
	var crystal: Sprite2D=u.vfx.props[0]
	_check(crystal.visible and crystal.z_index>=main.manor.depth(0) and crystal.region_rect==u.vfx.region("water",true),"冰晶在独立根点生长并参与真实深度排序")
	var crystal_at:=crystal.position
	main.state="paused"
	u.tick(1.0)
	_check(is_equal_approx(u.age,1.25) and crystal.position==crystal_at and is_equal_approx(float(material.get_shader_parameter("age")),1.25),"暂停锁定冰封时间和晶簇位置")
	main.state="playing"
	u.tick(0.9)
	_check(victims[0].hp<first_hp and victims[3].hp==600 and u.water_shatters.size()==4,"碎冰终结只结算已冻结的前方敌人，原伤害不重复")
	u.tick(2.0)
	_check(not u.active and not frost.visible and not crystal.visible and u.water_shatters.is_empty(),"冰封结束复用节点隐藏且清理命中缓存")
	# Diagonal orientation uses the same sector; boundary is finite and excludes rear.
	u.origin=origin
	u.direction=Vector2(1,-1).normalized()
	_check(u.water_contains(origin+u.direction*300,u.WATER_REACH) and not u.water_contains(origin-u.direction*60,u.WATER_REACH) and not u.water_contains(origin+u.direction.orthogonal()*100,u.WATER_REACH),"斜向几何前缘及排除后方一致")
	_check(u.water_front_reach(0.2)<u.water_front_reach(0.4) and u.water_front_reach(0.4)<u.water_front_reach(0.8) and u.water_front_reach(1.2)==u.WATER_REACH,"前缘半径逐帧单调增长并在1.2秒封顶")
	main.queue_free()
	await process_frame


func _test_blink_runtime() -> void:
	var main: Variant = MAIN_SCENE.instantiate()
	root.add_child(main)
	main.set_process(false)
	var p: Variant = main.player
	var hud: Variant = main.hud
	var start := Vector2(900,800)
	p.position = start
	p.mobile_move = Vector2(1,-1)
	var active_cd: float = main.active_skill_cooldown
	var heal: int = main.heal_charges
	_check(main.cast_blink(), "闪身开局即可以使用")
	_check(p.position==start and p.blink_to.is_equal_approx(start+Vector2(1,-1).normalized()*150),"斜向闪身锁定150px目标而不瞬移")
	_check(p.blink_from==start and p.blink_to!=p.position and p.blink_texture!=null and p.blink_trail_time>0,"残影锁定实际闪身起止点")
	_check(is_equal_approx(p.blink_cooldown,p.BLINK_COOLDOWN) and is_equal_approx(p.invuln_time,p.BLINK_INVULN),"独立4秒冷却和0.20秒无敌")
	_check(main.active_skill_cooldown==active_cd and main.heal_charges==heal and main.skills.is_empty(),"不占法术槽或消耗主动技能及治疗")
	var hp: float = p.hp
	p.take_damage(10)
	_check(p.hp==hp,"闪身无敌复用现有伤害保护")
	var end: Vector2 = p.position
	_check(not main.cast_blink() and p.position==end,"冷却内连续按键不重复位移")
	p.mobile_move = Vector2.LEFT
	p.tick(0.09)
	_check(p.position.distance_to(start)>65 and p.position.distance_to(start)<85 and p.position.distance_to(p.blink_to)>60,"闪身中段真实移动至约半程，不受方向输入干扰")
	p.mobile_move = Vector2.ZERO
	p.tick(0.09)
	_check(p.position.is_equal_approx(p.blink_to),"连续位移在0.18秒抵达锁定终点")
	p.tick(0.03)
	_check(p.invuln_time==0.0 and p.blink_cooldown>0,"无敌先于冷却结束")
	p.take_damage(10)
	_check(p.hp==hp-10,"无敌结束后恢复受伤")
	p.tick(4.0)
	_check(p.blink_cooldown==0.0 and p.blink_trail_time==0.0,"冷却及残影按战斗时间完整结束")
	p.position = Vector2(PLAYER_SCRIPT.WORLD_MAX.x-20,900)
	p.facing = Vector2.RIGHT
	p.invuln_time = 0.6
	_check(main.cast_blink() and p.blink_to.x==PLAYER_SCRIPT.WORLD_MAX.x,"静止按朝向闪身，场界截断")
	_check(p.invuln_time==0.6,"闪身不会缩短已有受击无敌")
	p.tick(p.BLINK_MOVE_DURATION)
	p.blink_cooldown = 0
	p.invuln_time = 0
	_check(not main.cast_blink() and p.blink_cooldown==0 and p.invuln_time==0,"朝场界无有效位移不消耗冷却或获得无敌")
	for state in ["paused","level_up","victory","game_over"]:
		main.state = state
		p.position = start
		_check(not main.cast_blink() and p.position==start,"非战斗状态不能闪身： "+state)
	main.state = "playing"
	p.hp = 0
	_check(not main.cast_blink(),"死亡不可闪身")
	p.hp = p.max_hp
	p.position = start
	p.mobile_move = Vector2.LEFT
	var key := InputEventKey.new()
	key.keycode = KEY_SHIFT
	key.pressed = true
	main._input(key)
	_check(p.position==start and p.blink_to==start+Vector2.LEFT*150 and p.blink_cooldown>0,"Shift触发独立闪身")
	p.tick(p.BLINK_MOVE_DURATION)
	p.blink_cooldown=0
	key.echo=true
	main._input(key)
	_check(p.position==start+Vector2.LEFT*150 and p.blink_cooldown==0,"按键回显不重复触发")
	var view: Vector2 = main.get_viewport_rect().size
	var touch: Dictionary = hud._touch_layout(view)
	var center: Vector2 = touch["blink_center"]
	_check(hud.reference_action_at(center)=="blink" and hud.reference_tooltip_at(center)=="blink","闪身独立热区和提示")
	_check(hud.tooltip_details("blink")["name"]=="闪身" and hud.INK_FONT.has_char("闪".unicode_at(0)),"闪身说明与内置字形")
	var mouse := InputEventMouseButton.new()
	mouse.position = center
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	p.position = start
	main._input(mouse)
	_check(p.position==start and p.blink_to==start+Vector2.LEFT*150 and p.blink_cooldown>0,"鼠标点击闪身")
	p.tick(p.BLINK_MOVE_DURATION)
	p.blink_cooldown=0
	p.position=start
	var press := InputEventScreenTouch.new()
	press.index=42
	press.position=center
	press.pressed=true
	main._handle_screen_touch(press)
	_check(p.position==start and hud.pressed_touch_index==42,"触屏按下不提前位移")
	press.pressed=false
	main._handle_screen_touch(press)
	_check(p.position==start and p.blink_to==start+Vector2.LEFT*150 and p.blink_cooldown>0,"触屏短按释放")
	p.tick(p.BLINK_MOVE_DURATION)
	p.blink_cooldown=0
	p.position=start
	press.pressed=true
	main._handle_screen_touch(press)
	hud._advance_tooltips(0.6)
	press.pressed=false
	main._handle_screen_touch(press)
	_check(p.position==start and p.blink_cooldown==0,"触屏长按仅查看说明")
	main.queue_free()
	await process_frame


func _test_boss_runtime() -> void:
	var main: Variant = MAIN_SCENE.instantiate()
	root.add_child(main)
	main.set_process(false)
	for enemy in main.enemies:
		enemy.queue_free()
	main.enemies.clear()
	var boss: Variant = ENEMY_SCRIPT.new()
	boss.setup("boss")
	main.add_child(boss)
	main.enemies.append(boss)
	var p: Variant = main.player
	var combat = main.BOSS_COMBAT
	var start := Vector2(900, 800)
	var phase1: Array[String] = combat.legal_attacks(230, 1, {}, "")
	var phase2: Array[String] = combat.legal_attacks(230, 2, {}, "")
	_check(phase1.has("charge") and phase1.has("claw") and not phase1.has("blockade") and phase2.has("blockade"), "尸王一阶段四招、二阶段解锁封路")
	_check(combat.legal_attacks(90, 2, {}, "").has("slam") and not combat.legal_attacks(90, 2, {}, "").has("charge"), "近身不选冲锋，远程不选震地")
	_check(combat.legal_attacks(580, 2, {}, "") == ["charge"], "远距离冲锋合法，超距技能不会空放")
	_check(combat.legal_attacks(730, 2, {}, "").is_empty(), "过远目标先追击，不释放无意义技能")
	_check(not combat.legal_attacks(230, 2, {"claw": 1.0}, "charge").has("claw") and not combat.legal_attacks(230, 2, {}, "charge").has("charge"), "独立冷却和最近招式限制有效")
	for phase in [1, 2]:
		boss.boss_phase = phase
		boss.hp = boss.max_hp if phase == 1 else boss.max_hp * 0.45
		boss.position = start
		p.position = start + Vector2(250, 0)
		p.hp = p.max_hp
		p.invuln_time = 0.0
		boss._begin_boss_attack("charge", p.position)
		var end: Vector2 = boss.boss_charge_end
		main._apply_area_damage(start + Vector2(-10,0), 40.0, 0.0, "earth", 0.0, false, 30.0)
		_check(boss.position == start and boss.boss_charge_end == end, "土系击退不改变已锁定的冲锋预警轨迹")
		_check(is_equal_approx(start.distance_to(end), float(combat.CHARGE_DISTANCE[phase - 1])), "尸王阶段%d冲锋预警终点拥有准确距离" % phase)
		p.position = start + Vector2(250, 120)
		main._tick_enemies(combat.windup("charge", phase) + 0.01)
		_check(boss.boss_action == "charge" and boss.boss_charge_end == end and boss.boss_charge_direction.is_equal_approx(Vector2.RIGHT), "预警锁定方向与终点，不追踪侧移玩家")
		for n in range(20):
			if boss.boss_action != "charge":
				break
			main._tick_enemies(0.071)
			await process_frame
		_check(boss.position.is_equal_approx(end) and boss.boss_action == "recovery", "实际冲锋精确停在预警终点并进入硬直")
		_check(p.hp == p.max_hp, "离开冲锋走廊不受伤")
	# Swept hit must not tunnel even on a single large tick, and can occur only once.
	boss.boss_phase = 1
	boss.hp = boss.max_hp
	boss.position = start
	p.position = start + Vector2(190, 0)
	p.hp = p.max_hp
	p.invuln_time = 0.0
	boss._begin_boss_attack("charge", p.position)
	main._tick_enemies(0.86)
	main._tick_enemies(1.0)
	var after_charge: float = p.hp
	_check(is_equal_approx(after_charge, p.max_hp - boss.contact_damage * 1.3) and boss.boss_charge_hit, "大步长冲锋连续碰撞命中一次且没有附加接触伤害")
	p.invuln_time = 0.0
	main._resolve_boss_charge(boss)
	_check(p.hp == after_charge, "同一次冲锋不能重复伤害")
	var wall_start := Vector2(2260, 1450)
	var dir := Vector2(1, 0.5).normalized()
	var wall_end: Vector2 = combat.ray_end(wall_start, dir, 400)
	_check(is_equal_approx(wall_end.x, combat.ARENA_MAX.x) and (wall_end - wall_start).normalized().is_equal_approx(dir), "边界沿原方向提前终止，不产生折线冲锋")
	p.invuln_time = 1.0
	var safe_pos: Vector2 = p.position
	_check(not main._boss_hit_player(boss, "slam", start) and p.position == safe_pos and p.hp == after_charge, "无敌期间伤害及击退均不执行")
	# Stationary area attack uses the location saved by the windup.
	for name in ["slam", "zone"]:
		boss.position = start
		p.position = start + Vector2(110, 0)
		boss._begin_boss_attack(name, p.position)
		var center: Vector2 = start if name == "slam" else boss.boss_attack_target
		var radius: float = combat.SLAM_RADIUS if name == "slam" else combat.ZONE_RADIUS
		p.hp = p.max_hp
		p.invuln_time = 0.0
		p.position = center + Vector2(radius + 1.0, 0)
		main._tick_enemies(combat.windup(name, 1) + 0.01)
		_check(p.hp == p.max_hp and main.boss_hazards[-1]["position"] == center, "%s 预警锁点与爆发半径一致，范围外安全" % name)
		p.position = center + Vector2(radius - 1.0, 0)
		main._resolve_boss_attack(boss, name)
		_check(p.hp < p.max_hp, "%s 半径内确实受伤" % name)
		main._clear_boss_hazards()
	for phase in [1, 2]:
		boss.boss_phase = phase
		boss.hp = boss.max_hp if phase == 1 else boss.max_hp * 0.45
		boss.position = start
		p.position = start + Vector2(250, 0)
		boss._begin_boss_attack("claw", p.position)
		p.position = start + Vector2(250, 0).rotated(deg_to_rad(12))
		p.hp = p.max_hp
		p.invuln_time = 0.0
		main._tick_enemies(combat.windup("claw", phase) + 0.01)
		_check(main.boss_hazards.size() == (3 if phase == 1 else 5), "阶段%d释放真实爪波数量" % phase)
		for n in range(30):
			main._tick_boss_hazards(0.061)
			await process_frame
		_check(p.hp == p.max_hp and main.boss_hazards.is_empty(), "扇形爪波间隙可安全穿行，越界/到达终点后清除")
	boss.position = start
	boss._begin_boss_attack("claw", start + Vector2(220, 0))
	p.position = start + Vector2(220, 0)
	p.hp = p.max_hp
	p.invuln_time = 0.0
	main._tick_enemies(0.70)
	main._tick_boss_hazards(1.1)
	_check(is_equal_approx(p.hp, p.max_hp - boss.contact_damage * 1.1) and main.boss_hazards.size() == 4, "爪波扫掠命中一次后销毁该弹体")
	main._clear_boss_hazards()
	# Fixed, separated blockade centers remain in bounds at all four corners.
	for corner in [Vector2(30, 30), Vector2(2370, 30), Vector2(30, 1570), Vector2(2370, 1570)]:
		var centers: PackedVector2Array = combat.blockade_centers(corner, Vector2(1, 1))
		var valid := centers.size() == 3
		for c in centers:
			valid = valid and c.x >= combat.ARENA_MIN.x + combat.BLOCKADE_RADIUS - 0.01 and c.x <= combat.ARENA_MAX.x - combat.BLOCKADE_RADIUS + 0.01 and c.y >= combat.ARENA_MIN.y + combat.BLOCKADE_RADIUS - 0.01 and c.y <= combat.ARENA_MAX.y - combat.BLOCKADE_RADIUS + 0.01
		_check(valid and is_equal_approx(centers[0].distance_to(centers[1]), combat.BLOCKADE_SPACING) and centers[0].distance_to(centers[1]) > 2.0 * (combat.BLOCKADE_RADIUS + p.collision_radius), "封路靠边不重叠且留有可通行间隙")
	boss.position = start
	p.position = start + Vector2(200, 0)
	boss._begin_boss_attack("blockade", p.position)
	var points: PackedVector2Array = boss.boss_blockade_centers.duplicate()
	p.position = (points[0] + points[1]) * 0.5
	p.hp = p.max_hp
	p.invuln_time = 0.0
	main._tick_enemies(0.94)
	_check(main.boss_hazards.is_empty() and p.hp == p.max_hp, "封路预警期间不伤害玩家")
	main._tick_enemies(0.02)
	main._tick_boss_hazards(0.1)
	_check(main.boss_hazards.size() == 3 and main.boss_hazards[1]["position"] == points[1] and p.hp == p.max_hp, "三个封路区锁定且间隙无伤害")
	p.position = points[1]
	main._tick_boss_hazards(0.1)
	var after_field: float = p.hp
	p.invuln_time = 0.0
	main._tick_boss_hazards(0.1)
	_check(is_equal_approx(after_field, p.max_hp - boss.contact_damage * 0.65) and p.hp == after_field, "持续区域伤害有独立节拍，不逐帧伤害")
	p.position = (points[0] + points[1]) * 0.5
	main._tick_boss_hazards(2.5)
	_check(main.boss_hazards.is_empty(), "封路持续结束后清除")
	# Phase shift discards phase-one projectiles and does not strike nearby players.
	boss.boss_phase = 1
	boss.hp = boss.max_hp
	boss.position = start
	p.position = start + Vector2(240, 0)
	boss._begin_boss_attack("claw", p.position)
	main._resolve_boss_attack(boss, "claw")
	boss.hp = boss.max_hp * 0.5
	p.position = boss.position
	p.hp = p.max_hp
	p.invuln_time = 0.0
	main._tick_enemies(0.02)
	_check(boss.boss_phase == 2 and boss.boss_action == "phase_shift" and main.boss_hazards.is_empty() and p.hp == p.max_hp, "转阶段清掉上一阶段危险并不造成接触伤害")
	var before: float = boss.hp
	boss.take_damage(50)
	boss.burn_timer = 0.5
	boss.burn_dps = 20
	main._tick_enemies(0.1)
	_check(boss.hp == before, "转阶段短暂无敌覆盖直伤和灼烧，不能被火系绕过")
	boss.burn_timer = 0.0
	boss.burn_dps = 0.0
	# Exercise autonomous legal selection across longer encounters without forcing moves.
	seed(20261204)
	for phase in [1, 2]:
		boss.boss_phase = phase
		boss.hp = boss.max_hp if phase == 1 else boss.max_hp * 0.45
		boss.boss_action = "idle"
		boss.boss_cooldown = 0.0
		boss.boss_skill_cooldowns.clear()
		boss.boss_last_action = ""
		var seen: Array[String] = []
		var bounded := true
		var locked := true
		for tick_index in range(1500):
			var old_action: String = boss.boss_action
			var old_end: Vector2 = boss.boss_charge_end
			var distances := [100.0, 240.0, 390.0, 570.0]
			var distance: float = distances[int(tick_index / 65) % distances.size()]
			var direction := Vector2.from_angle(float(tick_index) * 0.009)
			boss.position = boss.position.clamp(combat.ARENA_MIN, combat.ARENA_MAX)
			p.position = (boss.position + direction * distance).clamp(PLAYER_SCRIPT.WORLD_MIN, PLAYER_SCRIPT.WORLD_MAX)
			p.invuln_time = 1.0
			main._tick_enemies(0.06)
			main._tick_boss_hazards(0.06)
			bounded = bounded and main.boss_hazards.size() <= combat.MAX_HAZARDS
			if old_action in ["charge_windup", "charge"]:
				locked = locked and boss.boss_charge_end == old_end
			if boss.boss_action.ends_with("_windup") and boss.boss_action != old_action:
				var action_name: String = boss.boss_action.trim_suffix("_windup")
				if not seen.has(action_name):
					seen.append(action_name)
		_check(seen.size() == (4 if phase == 1 else 5) and bounded and locked, "阶段%d自主战斗循环覆盖全部合法招式、锁定轨迹且危险数量受控" % phase)
		main._clear_boss_hazards()
	boss._begin_boss_attack("blockade", start + Vector2(200, 0))
	main._resolve_boss_attack(boss, "blockade")
	boss.hp = 0.0
	main._remove_dead_enemies()
	_check(main.state == "victory" and main.boss_hazards.is_empty(), "尸王死亡立即清理所有危险并保持胜利结算")
	_check(main.boss_ground_vfx_layer.z_index < p.z_index and main.boss_hit_vfx_layer.z_index > p.z_index, "Boss预警在角色下方、爪波位于角色上方")
	var atlas: Texture2D = main.BOSS_VFX_SCRIPT.ATLAS
	_check(atlas.get_size() == Vector2(512, 512), "尸王正式透明特效图集尺寸")
	for i in range(4):
		var img := atlas.get_image().get_region(Rect2i(main.BOSS_VFX_SCRIPT.frame_region(i)))
		_check(img.get_used_rect().has_area() and img.get_pixel(0,0).a < 0.01, "尸王素材第%d格有效且透明" % i)
	main.queue_free()
	await process_frame



func _test_wood_runtime() -> void:
	var main: Variant = MAIN_SCENE.instantiate()
	root.add_child(main)
	main.set_process(false)
	var player: Variant = main.player
	var enemies: Array = main.enemies
	for i in range(enemies.size()):
		enemies[i].position = player.position + Vector2(130.0 + float(i % 3) * 45.0, float(i / 3) * 43.0 - 50.0)
		enemies[i].max_hp = 300.0
		enemies[i].hp = 300.0
	var target: Variant = enemies[0]
	main.skills["peachwood_sword"] = {"level": 5, "branch": "guardian", "evolved": "greenwood_guardian"}
	player.hp = player.max_hp - 15.0
	var before_hp: float = player.hp
	main._cast_auto_skill("peachwood_sword", target)
	_check(main.wood_vines.size() == 4 and main.projectiles.is_empty(), "万藤锁魂真实捕获四个不同目标")
	var roots: Array[Vector2] = []
	for vine in main.wood_vines:
		var foot: Vector2 = vine["foot"]
		var enemy: Variant = vine["target"].get_ref()
		_check(foot.is_equal_approx(enemy.position + Vector2(0, vine["size"].y * 0.4)), "每株枝条从独立目标脚下发芽")
		if not roots.has(foot):
			roots.append(foot)
	_check(roots.size() == 4, "进阶四个目标拥有四个独立根点")
	var player_pos: Vector2 = player.position
	var target_pos: Vector2 = target.position
	player.position += Vector2(-20, 10)
	target.position += Vector2(13, -6)
	target.hop_height = 20.0
	main._tick_wood_vines(0.02)
	_check(main.wood_vines[0]["foot"].is_equal_approx(roots[0] + Vector2(13, -6)), "枝条只跟随目标地面足点，不随施法者移动或跳跃离地")
	player.position = player_pos
	target.position = target_pos
	target.hop_height = 0.0

	_check(main.wood_ground_vfx_layer.z_index < player.z_index and main.wood_bind_vfx_layer.z_index > player.z_index, "木系枝条前后景分层")
	var vfx = main.WOOD_VFX_SCRIPT
	_check(vfx.visual_weights(-0.01, 0.0, false) == Vector4.ZERO, "起手预备期不绘制地面长藤")
	_check(vfx.visual_weights(0.05, 0.0, false) == Vector4(1, 0, 0, 0), "萌芽阶段")
	_check(vfx.visual_weights(0.2, 0.0, false).is_equal_approx(Vector4(0, 1, 0, 0)), "生长阶段")
	_check(vfx.visual_weights(0.3, 0.0, true) == Vector4(0, 0, 1, 0), "命中成熟阶段")
	_check(vfx.visual_weights(0.4, 0.12, true) == Vector4(0, 0, 0, 1), "命中后枯萎阶段")
	_check(vfx.visual_weights(0.05, 0.12, false) == Vector4(1, 0, 0, 0), "提前取消只淡出萌芽而非突然长成枯枝")
	var foot := Vector2(200, 100)
	for age in [0.0, 0.05, 0.2, 0.3, 0.7]:
		var rect: Rect2 = vfx.branch_rect(foot, Vector2(56, 76), age, 0.0, false)
		_check((rect.position + rect.size * vfx.FOOT_PIVOT).is_equal_approx(foot) and rect.size.x < 90.0, "枝条始终固定于目标足底且限制为局部特效")
	var basic_rect: Rect2 = vfx.branch_rect(foot, Vector2(56, 76), 0.4, 0.0, false)
	var evolved_rect: Rect2 = vfx.branch_rect(foot, Vector2(56, 76), 0.4, 0.0, true)
	_check(evolved_rect.size.x > basic_rect.size.x and evolved_rect.size.y > basic_rect.size.y, "进阶枝条轮廓更强但仍局限于目标脚下")
	_check(vfx.frame_region(2, true).position == Vector2(384, 0) and vfx.frame_region(2, false).position == Vector2(384, 192), "成熟枝条前后层使用不同帧")
	for texture in [vfx.BRANCH_ATLAS, vfx.LEAF, vfx.ICON]:
		var image: Image = texture.get_image()
		_check(not image.is_empty() and image.detect_alpha() != Image.ALPHA_NONE, "木系正式组件具备有效透明通道")
	# Exercise the real draw callbacks during growth, bind, tightening and fading.
	for t in range(65):
		main._tick_wood_vines(0.033)
		await process_frame
	_check(player.hp > before_hp and player.hp < player.max_hp, "噬灵分支按真实伤害恢复少量生命且不超出上限")
	_check(main.wood_vines.is_empty(), "木系运行时最终释放所有藤蔓")
	main.skills["peachwood_sword"] = {"level": 1, "branch": "", "evolved": ""}
	target.hp = 300.0
	main._cast_auto_skill("peachwood_sword", target)
	_check(main.wood_vines.size() == 1, "基础木系只锁定一个敌人")
	target.hp = 0.0
	main._tick_wood_vines(0.05)
	_check(not main.wood_vines[0]["hit"] and main.wood_vines[0]["fade"] > 0.0, "提前死亡的目标不会被重复结算，藤蔓安全退场")
	main._tick_wood_vines(0.4)
	_check(main.wood_vines.is_empty(), "取消的藤蔓也会完整清理")
	main.queue_free()
	await process_frame


# Use the actual upgrade transaction and automatic cooldown, not just a pre-evolved fixture.
func _test_evolution_replacement() -> void:
	var old_kinds := {"fire":["fire"],"water":["water_splash","water_field"],"metal":["metal_impact"],"wood":["wood"],"earth":["earth_spike","earth"],"thunder":["lightning"]}
	var evolved_kind := {"fire":"heavenfire_impact","water":"ice_field","metal":"golden_sword_array","earth":"earth_seal","thunder":"five_thunder"}
	for element in ["fire","water","metal","wood","earth","thunder"]:
		var main: Variant = MAIN_SCENE.instantiate()
		root.add_child(main)
		main.set_process(false)
		main.merit_save_path=""
		main.primary_element=element
		var def: Dictionary=main.ELEMENT_DEFS[element]
		var sid: String=def["skill_id"]
		main.skills={sid:{"level":5,"branch":main.SKILL_BRANCHES[sid][0]["id"],"evolved":""}}
		main.artifacts={def["artifact_id"]:{"level":1}}
		for i in range(main.enemies.size()):
			main.enemies[i].position=main.player.position+Vector2(75+(i%3)*25,(i/3)*40-35)
			main.enemies[i].max_hp=100000
			main.enemies[i].hp=100000
		var target: Variant=main.enemies[0]
		# Produce a real base impact, then leave one additional cast outstanding.
		main._cast_auto_skill(sid,target)
		for projectile in main.projectiles: projectile.speed=10000
		main._tick_projectiles(0.1)
		main._tick_pending_area_attacks(0.2)
		if element=="fire":
			main.fire_zone_timer=0.0
			main._tick_fire_zones(0.01)
			_check(not main.fire_zones.is_empty(),"基础火海进化前正常出现")
		if element!="thunder": main._cast_auto_skill(sid,target)
		main._auto_attack()
		var unrelated: Variant=main.projectiles.back()
		main._spawn_skill_effect("hit",target.position,18,1.0)
		var choices: Array=main._collect_evolution_candidates()
		_check(choices.size()==1,"实际进化候选 "+element)
		if choices.size()!=1:
			main.queue_free()
			await process_frame
			continue
		main._apply_upgrade(choices[0])
		_check(main.skills[sid]["evolved"]==def["evolution_id"],"实际进化生效 "+element)
		var retired:=true
		for projectile in main.projectiles:
			retired=retired and projectile.skill_id!=sid
		for kind in old_kinds[element]:
			retired=retired and not _has_skill_effect(main,kind)
		_check(retired and main.fire_zones.is_empty() and main.wood_vines.is_empty() and main.pending_area_attacks.is_empty(),"进化即时移除本系旧投射物、待结算攻击及特效 "+element)
		_check(main.projectiles.has(unrelated) and _has_skill_effect(main,"hit"),"进化不删除公共普攻和其他反馈 "+element)
		# Remove the unrelated projectile from this damage fixture only.
		unrelated.queue_free()
		main.projectiles.erase(unrelated)
		var hp_before: float=target.hp
		if element=="fire":
			main.fire_zone_timer=0.0
			for t in range(60): main._tick_fire_zones(0.1)
			_check(main.fire_zones.is_empty() and target.hp==hp_before,"进化后跨过基础火海周期也不生成或暗中扣血")
		main.skill_cooldowns[sid]=0.0
		main._tick_combat_skills(0.01)
		for projectile in main.projectiles: projectile.speed=10000
		main._tick_projectiles(0.1)
		main._tick_pending_area_attacks(0.2)
		if element=="wood":
			var only_evolved: bool=not main.wood_vines.is_empty()
			for vine in main.wood_vines: only_evolved=only_evolved and bool(vine["evolved"])
			_check(only_evolved,"万藤只生成进化藤蔓")
			main._tick_wood_vines(0.6)
		else:
			_check(_has_skill_effect(main,evolved_kind[element]),"正常自动冷却释放进化特效 "+element)
		var no_base:=true
		for kind in old_kinds[element]: no_base=no_base and not _has_skill_effect(main,kind)
		_check(no_base and target.hp<hp_before,"进化释放只使用新形态且实际伤害有效 "+element)
		if element=="fire":
			var evolved_only: bool=not main.fire_zones.is_empty()
			for zone in main.fire_zones: evolved_only=evolved_only and bool(zone["evolved_visual"])
			_check(evolved_only,"真实命中只生成焚天符阵")
		if element=="water":
			_check(target.freeze_timer>0 and not _has_skill_effect(main,"water_field"),"冰魄阵冻结有效并替代基础水域")
		main.queue_free()
		await process_frame


func _test_camera_follow(main: Variant) -> void:
	var camera := main.get_node_or_null("GameplayCamera") as Camera2D
	_check(camera != null, "主场景创建独立 GameplayCamera")
	if camera == null or main.player == null:
		return
	_check(main.get_viewport().get_camera_2d() == camera, "GameplayCamera 成为当前活动相机")
	_check(camera.global_position.is_equal_approx(main.player.global_position), "启动时相机中心对准主角")
	_check(is_equal_approx(main._camera_zoom_for_size(Vector2(1280.0, 720.0)), 1.0), "基准窗口保持 1:1 战斗镜头")
	_check(is_equal_approx(main._camera_zoom_for_size(Vector2(800.0, 600.0)), 0.625), "800×600 窗口自动缩小镜头以扩大可见战场")
	_check(is_equal_approx(main._camera_zoom_for_size(Vector2(640.0, 360.0)), 0.5), "640×360 窗口按比例缩小镜头，保留基准战场视野比例")
	var original_position: Vector2 = main.player.position
	main.player.position = original_position + Vector2(25.0, 10.0)
	main._process(0.0)
	_check(camera.global_position.is_equal_approx(main.player.global_position), "主角移动后相机同步跟随")
	main.player.position = original_position
	main._process(0.0)


func _test_render_hierarchy(main: Variant) -> void:
	_check(main.player.visible and main.player.z_index >= 20, "主角位于背景上方且可见")
	_check(not main.player.z_as_relative, "主角使用明确的世界绘制层级")
	if not main.enemies.is_empty():
		_check(main.enemies[0].visible and main.enemies[0].z_index >= 20, "怪物位于背景上方且可见")
	var canvas_layer := main.hud.get_parent() as CanvasLayer
	_check(canvas_layer != null, "HUD 挂载在 CanvasLayer 上")
	if canvas_layer != null:
		_check(canvas_layer.layer >= 10 and not canvas_layer.follow_viewport_enabled, "HUD 使用独立屏幕空间图层")
	_check(main.hud.visible and main.hud.z_index >= 100, "HUD 可见且位于 UI 图层前景")


func _test_hud_presentation(main: Variant) -> void:
	var hud: Variant = main.hud
	var objective: Dictionary = hud.objective_data()
	_check(str(main.player.character_display_name) == "龙虎山天师", "默认玩家角色名固定为龙虎山天师")
	_check(objective.get("title", "").contains("镇压尸潮"), "战斗 HUD 显示当前阶段目标")
	_check(objective.get("detail", "").contains("倒计时"), "战斗 HUD 显示尸王登场倒计时")
	_check(float(objective.get("progress", -1.0)) >= 0.0 and float(objective.get("progress", 2.0)) <= 1.0, "任务进度条比例限制在 0 到 1")
	_check(hud._upgrade_category("fire_talisman") == "攻击技能", "攻击技能卡显示正确类别")
	_check(hud._upgrade_category("general_swift_step") == "通用强化", "通用强化卡显示正确类别")
	_check(hud._upgrade_category("active_skill_upgrade") == "主动道术", "主动道术升级卡显示正确类别")
	_check(hud._upgrade_category("cultivation_water") == "元素修炼", "元素修炼卡显示独立类别")


func _test_hud_tooltips_and_boss_profile(main: Variant) -> void:
	var hud: Variant = main.hud
	var original_state: String = main.state
	var original_elapsed: float = main.elapsed_seconds
	var original_boss_profile: Dictionary = main.stage_boss_profile.duplicate(true)
	main.state = "playing"
	main.elapsed_seconds = 23.0
	var profile: Dictionary = main.get_boss_ui_profile()
	_check(str(profile.get("name", "")) == "义庄尸王" and str(profile.get("portrait_path", "")).ends_with("enemy_boss.svg"), "首关尸王使用该关专属Boss名称和头像资源")
	_check(hud.BOSS_UI_PORTRAIT_DEFAULT.get_size() == Vector2(128.0, 128.0), "当前Boss使用独立写实头像资源")
	_check(hud.HUD_ACTION_ATLAS.get_size() == Vector2(384.0, 128.0), "E/Q/R三个技能按钮使用独立插画图集")
	var goal: Dictionary = hud.objective_data()
	_check(int(goal.get("remaining_seconds", -1)) == 457 and str(goal.get("boss_name", "")) == "义庄尸王", "Boss倒计时与Boss身份按关卡配置动态计算")
	main.elapsed_seconds = 421.0
	_check(int(hud.objective_data().get("remaining_seconds", -1)) == 59, "尸王登场前一分钟进入预警区间")
	main.elapsed_seconds = 23.0
	var view: Vector2 = main.get_viewport_rect().size
	var touch: Dictionary = hud._touch_layout(view)
	var pause_center: Vector2 = hud._reference_hud_layout(view)["pause_center"]
	_check(hud.reference_action_at(pause_center) == "pause", "鎏金暂停徽章中心保持可点击热区")
	var cast_pos: Vector2 = touch["skill_center"]
	var heal_pos: Vector2 = touch["heal_center"]
	_check(hud.reference_tooltip_at(cast_pos) == "active" and hud.reference_tooltip_at(heal_pos) == "heal", "主动道术与青瓷丹瓶均支持技能说明热区")
	_check(not touch.has("secondary_center"), "移除未实现第三主动技能与幽灵热区")
	_check(hud.reference_action_at(heal_pos) == "heal" and hud.reference_action_at(cast_pos) == "cast", "E/Q可正常操作，R预留槽不会误触发")
	_check(str(hud.tooltip_details("active").get("name", "")) == "镇尸诀" and str(hud.tooltip_details("heal").get("name", "")) == "回春丹", "技能说明与实际技能、治疗名称一致")
	_check(hud.begin_touch_inspect(31, heal_pos), "触屏按下治疗图标进入长按判断而非立即使用")
	hud._advance_tooltips(0.53)
	_check(hud.touch_tooltip_long and hud.end_touch_inspect(31, heal_pos).is_empty(), "长按青瓷丹瓶弹出说明且松手不扣除治疗次数")
	_check(hud.begin_touch_inspect(32, heal_pos) and hud.end_touch_inspect(32, heal_pos) == "heal", "短按青瓷丹瓶仍能触发原治疗行为")
	_check(hud.begin_touch_inspect(33, cast_pos) and hud.end_touch_inspect(33, cast_pos) == "cast", "短按主动法术仍能释放")
	_check(hud.begin_touch_inspect(34, cast_pos), "主动技能支持长按")
	hud._advance_tooltips(0.55)
	_check(hud.end_touch_inspect(34, cast_pos).is_empty(), "长按主动法术仅查看说明不触发施法")
	var rect: Rect2 = hud._reference_hud_layout(view)["slots"]
	var unit: float = hud._reference_hud_layout(view)["scale"]
	main.skills["copper_coin_sword"] = {"level":3, "branch":"pierce", "evolved":""}
	var icon_center: Vector2 = hud._reference_hud_layout(view)["slot_cells"][hud._equipped_skill_ids().find("copper_coin_sword")].get_center()
	_check(hud.reference_tooltip_at(icon_center) == "skill:copper_coin_sword", "右侧窄技能栏图标支持鼠标悬停与触屏长按识别")
	var details: Dictionary = hud.tooltip_details("skill:copper_coin_sword")
	_check(str(details.get("name", "")) == "铜钱剑" and str(details.get("stat", "")).contains("贯穿"), "技能说明读取当前实际等级、分支与冷却，而不是固定占位数据")
	main.skills.erase("copper_coin_sword")
	main.elapsed_seconds = original_elapsed
	main.stage_boss_profile = original_boss_profile
	main.state = original_state


func _test_sprite_assets(main: Variant) -> void:
	var background := load("res://assets/sprites/graveyard_background.svg") as Texture2D
	var atlas := load("res://assets/sprites/player_taoist_views_hd.webp") as Texture2D
	var walk_atlas := load("res://assets/sprites/player_taoist_walk_cycle.png") as Texture2D
	var portrait := load("res://assets/sprites/player_taoist_portrait.tres") as Texture2D
	var front := load("res://assets/sprites/player_taoist_front.tres") as Texture2D
	var side_left := load("res://assets/sprites/player_taoist_side_left.tres") as Texture2D
	var back := load("res://assets/sprites/player_taoist_back.tres") as Texture2D
	var side_right := load("res://assets/sprites/player_taoist_side_right.tres") as Texture2D
	_check(background != null and background.get_size() == Vector2(2400.0, 1600.0), "义庄背景以 2400×1600 原生画布加载，避免放大模糊")
	var background_source := FileAccess.get_file_as_string("res://assets/sprites/graveyard_background.svg")
	_check(background_source.contains("id=\"ruined-yizhuang-hall\"") and background_source.contains("id=\"ground-ritual-marks\""), "义庄背景包含灵堂建筑与低对比地面符纹细节")
	_check(atlas != null and atlas.get_size() == Vector2(96.0, 220.0), "高清背剑主角图集包含四向视图和 HUD 头像区域")
	_check(walk_atlas != null and walk_atlas.get_size() == Vector2(384.0, 368.0), "主角四向行走动画图集包含 4×4 个透明帧")
	_check(portrait != null and portrait.get_size() == Vector2(48.0, 48.0), "背剑主角 64×64 HUD 头像可加载")
	_check(front != null and side_left != null and back != null and side_right != null, "主角四向背剑 AtlasTexture 资源全部可加载")
	_check(front.get_size() == Vector2(48.0, 86.0) and side_left.get_size() == Vector2(48.0, 86.0) and back.get_size() == Vector2(48.0, 86.0) and side_right.get_size() == Vector2(48.0, 86.0), "高清主角四向视图使用统一 48×86 区域")
	_check(main.player.PLAYER_SPRITE_FRAMES.get_animation_names().size() == 21, "主角运行时引用新背剑 SpriteFrames，共21个动作")
	_check(main.player.PLAYER_DRAW_SIZE.x >= 50.0 and main.player.PLAYER_DRAW_SIZE.x <= 54.0 and main.player.PLAYER_DRAW_SIZE.y >= 70.0 and main.player.PLAYER_DRAW_SIZE.y <= 74.0, "主角绘制尺寸略小于普通行尸且保持统一比例")
	main.player.facing = Vector2.DOWN
	_check(main.player._player_sprite_texture() == main.player.PLAYER_SPRITE_FRAMES.get_frame_texture("idle_south", 0), "向下朝向选择主角正面")
	main.player.facing = Vector2.LEFT
	_check(main.player._player_sprite_texture() == main.player.PLAYER_SPRITE_FRAMES.get_frame_texture("idle_west", 0), "向左朝向选择左侧面且不镜像剑柄")
	main.player.facing = Vector2.UP
	_check(main.player._player_sprite_texture() == main.player.PLAYER_SPRITE_FRAMES.get_frame_texture("idle_north", 0), "向上朝向选择主角背面")
	main.player.facing = Vector2.RIGHT
	_check(main.player._player_sprite_texture() == main.player.PLAYER_SPRITE_FRAMES.get_frame_texture("idle_east", 0), "向右朝向选择右侧面")
	main.player.facing = Vector2.DOWN
	var walker: Variant = ENEMY_SCRIPT.new()
	root.add_child(walker)
	walker.setup("walker")
	_check(walker.WALKER_IDLE_TEXTURE != null and walker.WALKER_WALK_TEXTURE != null, "旧版行尸 SVG 保留为回退资源")
	var concept_walker: Texture2D = walker._sprite_texture_for_kind("walker")
	var concept_jumper: Texture2D = walker._sprite_texture_for_kind("jumper")
	var concept_armored: Texture2D = walker._sprite_texture_for_kind("armored")
	var concept_boss: Texture2D = walker._sprite_texture_for_kind("boss")
	_check(concept_walker != null and concept_walker.get_size() == Vector2(192.0, 192.0), "行尸使用独立透明序列帧")
	_check(concept_jumper != null and concept_armored != null and concept_boss != null, "跳僵、铁甲尸和尸王均使用独立素材")
	_check(concept_walker != concept_jumper and concept_jumper != concept_armored and concept_armored != concept_boss, "四类怪物引用互不混淆的独立 AtlasTexture")
	_check(walker._sprite_draw_size_for_kind("walker").y >= 70.0, "普通行尸恢复可辨认的全身比例")
	_check(walker._sprite_draw_size_for_kind("armored").y >= 76.0, "铁甲尸保留独立且更厚重的绘制比例")
	_check(walker._sprite_draw_size_for_kind("boss").y > walker._sprite_draw_size_for_kind("walker").y, "尸王仍保持独立的精英体型")
	_check(walker.has_method("_draw_enemy_signature"), "怪物绘制包含分类型眼部/符纹/材质识别细节")
	walker.is_moving = false
	_check(walker._sprite_texture_for_kind("walker") == concept_walker, "行尸静止时使用四向待机帧")
	walker.is_moving = true
	_check(walker._sprite_texture_for_kind("walker") != concept_walker, "行尸移动时切换行走序列帧")
	for direction in [Vector2.RIGHT, Vector2.UP, Vector2.DOWN, Vector2.LEFT]:
		walker.facing_direction = direction
		var animation_name: String = walker._sprite_animation_name()
		_check(walker.WALKER_FRAMES.has_animation(animation_name) and walker.WALKER_FRAMES.get_frame_count(animation_name) == 8, "行尸四向独立八帧行走：" + animation_name)
		var initial_frame: Texture2D = walker._sprite_texture_for_kind("walker")
		walker.animation_time += 0.125
		_check(walker._sprite_texture_for_kind("walker") != initial_frame, "行尸动画随时间推进：" + animation_name)
		walker.is_moving = false
		_check(walker.WALKER_FRAMES.get_frame_count(walker._sprite_animation_name()) == 4, "行尸四向四帧待机")
		walker.is_moving = true
	_check(walker._sprite_texture_for_kind("armored") != concept_armored, "铁甲尸移动时切换独立重甲动画")
	walker.boss_phase = 2
	_check(walker._sprite_texture_for_kind("boss") != concept_boss, "尸王二阶段切换独立暴走素材")
	walker.queue_free()
	var jumper: Variant = ENEMY_SCRIPT.new()
	root.add_child(jumper)
	jumper.setup("jumper")
	for direction in [Vector2.RIGHT, Vector2.UP, Vector2.DOWN, Vector2.LEFT]:
		jumper.facing_direction = direction
		jumper.is_moving = false
		_check(jumper.JUMPER_FRAMES.get_frame_count(jumper._sprite_animation_name()) == 4, "跳僵四向待机")
		jumper.is_moving = true
		var name: String = jumper._sprite_animation_name()
		_check(jumper.JUMPER_FRAMES.get_frame_count(name) == 4, "跳僵四向四姿势跳跃：" + name)
		var poses: Array[Texture2D] = []
		for phase in [0.0, TAU * 0.25, TAU * 0.6, TAU * 0.85]:
			jumper.gait_phase = phase
			poses.append(jumper._sprite_texture_for_kind("jumper"))
		_check(poses[0] != poses[1] and poses[1] != poses[2] and poses[2] != poses[3], "跳跃各阶段使用不同姿势而不是静态位移")
	jumper.queue_free()
	var armored: Variant = ENEMY_SCRIPT.new()
	root.add_child(armored)
	armored.setup("armored")
	for direction in [Vector2.RIGHT, Vector2.UP, Vector2.DOWN, Vector2.LEFT]:
		armored.facing_direction = direction
		armored.is_moving = false
		_check(armored.ARMORED_FRAMES.get_frame_count(armored._sprite_animation_name()) == 4, "铁甲尸四向待机")
		armored.is_moving = true
		var name: String = armored._sprite_animation_name()
		_check(armored.ARMORED_FRAMES.get_frame_count(name) == 4 and armored.ARMORED_FRAMES.get_animation_speed(name) < 8, "铁甲尸四向重步动画：" + name)
		armored.gait_phase = 0.0
		var initial: Texture2D = armored._sprite_texture_for_kind("armored")
		armored.gait_phase = PI
		_check(armored._sprite_texture_for_kind("armored") != initial, "铁甲尸重步随实际步态相位推进")
	armored.queue_free()
	var sprite_boss: Variant = ENEMY_SCRIPT.new()
	root.add_child(sprite_boss)
	sprite_boss.setup("boss")
	for direction in [Vector2.RIGHT, Vector2.UP, Vector2.DOWN, Vector2.LEFT]:
		sprite_boss.facing_direction = direction
		sprite_boss.is_moving = false
		sprite_boss.boss_phase = 1
		sprite_boss.boss_action = "idle"
		var phase_one: Texture2D = sprite_boss._sprite_texture_for_kind("boss")
		sprite_boss.boss_phase = 2
		_check(sprite_boss._sprite_texture_for_kind("boss") != phase_one, "尸王四向二阶段独立素材")
		for phase in [1, 2]:
			sprite_boss.boss_phase = phase
			var frames: SpriteFrames = sprite_boss._animated_frames_for_kind("boss")
			sprite_boss.boss_action = "idle"
			sprite_boss.is_moving = true
			_check(frames.get_frame_count(sprite_boss._sprite_animation_name()) == 4, "尸王两阶段四向步态")
			sprite_boss.is_moving = false
			var poses: Array[Texture2D] = []
			for action in ["charge_windup", "slam_windup", "zone_windup"]:
				sprite_boss.boss_action = action
				_check(frames.has_animation(sprite_boss._sprite_animation_name()), "尸王技能独立动作：" + action)
				poses.append(sprite_boss._sprite_texture_for_kind("boss"))
			_check(poses[0] != poses[1] and poses[1] != poses[2] and poses[0] != poses[2], "尸王三个技能使用独立姿势")
			sprite_boss.boss_action = "phase_shift"
			_check(sprite_boss._sprite_texture_for_kind("boss") == poses[2], "尸王转阶段映射施法姿态")
	sprite_boss.queue_free()

	var fire_profile: Dictionary = PROJECTILE_SCRIPT.visual_profile_for_skill("fire_talisman")
	var thunder_profile: Dictionary = PROJECTILE_SCRIPT.visual_profile_for_skill("thunder_talisman")
	var metal_profile: Dictionary = PROJECTILE_SCRIPT.visual_profile_for_skill("copper_coin_sword")
	_check(fire_profile["primary"] != thunder_profile["primary"], "火符和雷符投射物采用不同主色")
	_check(thunder_profile["primary"] == Color("#dcefff") and thunder_profile["core"] == Color("#ffffff"), "雷符统一使用银白主色与纯白核心")
	_check(metal_profile["primary"] != fire_profile["primary"], "金系剑气与火系具备独立颜色")
	var gilded_sword: Texture2D = PROJECTILE_SCRIPT.METAL_SWORD_TEXTURE
	var metal_slash: Texture2D = main.METAL_VFX_SCRIPT.IMPACT_TEXTURE
	_check(gilded_sword != null and gilded_sword.get_size() == Vector2(96.0, 176.0), "金系御剑流加载独立透明鎏金铜钱法剑素材")
	_check(metal_slash != null and metal_slash.get_size() == Vector2(768.0, 384.0), "金系命中加载8帧独立透明锋刃图集")
	_check(main.metal_vfx_layer.z_index > 30, "金系命中动画在怪物和弹体上方绘制")
	_check(main.METAL_VFX_SCRIPT.frame_index(0.0) == 0 and main.METAL_VFX_SCRIPT.frame_index(1.0) == 7, "金系命中序列首尾正确非循环")
	var slash_image := metal_slash.get_image()
	for frame in range(main.METAL_VFX_SCRIPT.FRAME_COUNT):
		var region: Rect2 = main.METAL_VFX_SCRIPT.frame_region(frame)
		var frame_image := slash_image.get_region(Rect2i(region))
		_check(Rect2(Vector2.ZERO, metal_slash.get_size()).encloses(region) and frame_image.get_used_rect().has_area() and frame_image.get_pixel(0, 0).a <= 0.02, "金系第%d帧范围有效、非空且透明" % frame)
	_check(main.METAL_VFX_SCRIPT.SECOND_STRIKE_DELAY > 0.0 and main.METAL_VFX_SCRIPT.SECOND_STRIKE_DELAY + main.METAL_VFX_SCRIPT.IMPACT_DURATION <= main.METAL_VFX_SCRIPT.EVOLVED_DURATION, "金锋剑阵两次斩光错峰且完整播放")
	_check(gilded_sword.get_image().get_pixel(0, 0).a == 0.0, "铜钱剑透明边缘")
	var fluid_vfx = main.FIRE_WATER_VFX_SCRIPT
	for fluid_atlas in [fluid_vfx.FIRE_HIT, fluid_vfx.WATER_HIT, fluid_vfx.ICE_FIELD, fluid_vfx.STEAM, fluid_vfx.ICE_STATUS, fluid_vfx.BURN_STATUS]:
		var texture: Texture2D = fluid_atlas
		var fluid_image := texture.get_image()
		_check(texture.get_size() == Vector2(768, 384), "火水特效为统一8帧透明图集")
		for frame in range(8):
			var region: Rect2 = fluid_vfx.frame_region(frame)
			var piece := fluid_image.get_region(Rect2i(region))
			_check(Rect2(Vector2.ZERO, texture.get_size()).encloses(region) and piece.get_used_rect().has_area() and piece.get_pixel(0, 0).a <= 0.02, "火水图集第%d帧范围有效、非空、透明" % frame)
	_check(fluid_vfx.frame_index(0.0) == 0 and fluid_vfx.frame_index(1.0) == 7 and fluid_vfx.status_frame(8.1 / 12.0) == 0, "非循环命中末帧及灼烧状态循环正确")
	_check(main.fire_water_ground_vfx_layer.z_index < 20 and main.fire_water_hit_vfx_layer.z_index > 30, "水域位于演员下层且火水命中位于受击上层")
	for orb in [PROJECTILE_SCRIPT.FIRE_ORB_TEXTURE, PROJECTILE_SCRIPT.WATER_ORB_TEXTURE]:
		var orb_image: Image = orb.get_image()
		_check(orb.get_size() == Vector2(192, 192) and orb_image.get_used_rect().has_area() and orb_image.get_pixel(0, 0).a == 0.0, "火球和水球采用独立透明绘画素材")

	var terrain_vfx = main.EARTH_THUNDER_VFX_SCRIPT
	var element_atlases: Array = [[terrain_vfx.EARTH_WARNING, 4, 2], [terrain_vfx.EARTH_SPIKE, 8, 4], [terrain_vfx.EARTH_SEAL, 8, 4], [terrain_vfx.EARTH_HIT, 8, 4], [terrain_vfx.THUNDER_HIT, 8, 4], [terrain_vfx.THUNDER_GROUND, 8, 4]]
	for atlas_info in element_atlases:
		var texture: Texture2D = atlas_info[0]
		var image := texture.get_image()
		var count: int = atlas_info[1]
		var columns: int = atlas_info[2]
		_check(texture.get_size() == Vector2(columns * 192, 384) and terrain_vfx.frame_index(1.0, count) == count - 1, "雷土图集尺寸及非循环末帧正确")
		for i in range(count):
			var rect: Rect2 = terrain_vfx.frame_region(i, columns)
			var piece := image.get_region(Rect2i(rect))
			_check(Rect2(Vector2.ZERO, texture.get_size()).encloses(rect) and piece.get_used_rect().has_area() and piece.get_pixel(0, 0).a <= 0.02, "雷土图集第%d帧有效且透明" % i)
	_check(main.earth_ground_vfx_layer.z_index < 20 and main.earth_thunder_hit_vfx_layer.z_index > 30, "地裂岩刺与受击电弧分离图层，保留怪物轮廓")
	var bolt: PackedVector2Array = terrain_vfx.bolt_points(Vector2(20, 40), Vector2(312, 121), 0.0)
	var bolt_next: PackedVector2Array = terrain_vfx.bolt_points(Vector2(20, 40), Vector2(312, 121), 0.07)
	_check(bolt[0] == Vector2(20, 40) and bolt[-1] == Vector2(312, 121) and bolt != bolt_next and bolt_next[0] == bolt[0] and bolt_next[-1] == bolt[-1], "动态雷弧闪烁但起终点始终锁定实际目标")
	var sky_end := Vector2(180.0, 260.0)
	var sky_paths: Array = terrain_vfx.sky_bolt_paths(sky_end, 220.0, 0.04)
	var next_sky: Array = terrain_vfx.sky_bolt_paths(sky_end, 220.0, 0.09)
	var sky_trunk: PackedVector2Array = sky_paths[0]
	_check(sky_paths.size() == 6 and sky_trunk[0].y == sky_end.y - 220.0 and sky_trunk[-1] == sky_end and sky_paths != next_sky, "天雷从高空下击、主干与多级分支自然闪烁且终点固定")
	_check(terrain_vfx.STRIKE_DURATION <= 0.15 and terrain_vfx.STRIKE_CONTACT_TIME < terrain_vfx.CHAIN_START and terrain_vfx.EVOLVED_STAGGER > terrain_vfx.STRIKE_CONTACT_TIME, "短促落雷先触达，再产生错峰连锁")

	_check(PROJECTILE_SCRIPT.METAL_SWORD_DRAW_SIZE.is_equal_approx(Vector2(38.4,70.4)) and PROJECTILE_SCRIPT.PROJECTILE_HIT_RADIUS == 4.0, "御剑仅画面尺寸放大60%，碰撞半径不变")
	_check(not PLAYER_SCRIPT.cast_uses_paper("metal") and PLAYER_SCRIPT.cast_uses_paper("fire") and PLAYER_SCRIPT.cast_uses_paper("lightning"), "金系改用御剑起手，不绘制纸符；其他元素符箓不变")
	var water_profile: Dictionary = PROJECTILE_SCRIPT.visual_profile_for_skill("water_array")
	_check(water_profile["primary"] != fire_profile["primary"] and water_profile["element"] == "water", "水系投射物拥有独立的水球视觉配置")
	_check(thunder_profile["element"] == "lightning", "雷系视觉配置统一标记为 lightning")
	_check(PLAYER_SCRIPT.cast_element_for_skill("copper_coin_sword") == "metal", "铜钱剑施法采用金系聚气特效")
	_check(PLAYER_SCRIPT.cast_element_for_skill("water_array") == "water", "寒潮阵施法采用水系聚气特效")
	_check(PLAYER_SCRIPT.cast_element_for_skill("fire_talisman") == "fire", "火符施法采用火系聚气特效")
	_check(PLAYER_SCRIPT.cast_element_for_skill("thunder_talisman") == "lightning" and PLAYER_SCRIPT.cast_element_for_skill("five_thunder") == "lightning", "雷符与五雷敕令共用雷系聚气特效")
	_check(PLAYER_SCRIPT.cast_element_for_skill("peachwood_sword") == "wood" and PLAYER_SCRIPT.cast_element_for_skill("earth_formation") == "earth", "木系和土系具备独立元素聚气反馈")



func _test_upgrade_rerolls(main: Variant) -> void:
	main.reset_rerolls_for_new_stage()
	_check(main.REROLLS_PER_STAGE == 3 and main.rerolls_remaining == 3, "每个关卡提供3次共享升级刷新机会")
	_check(not main.can_reroll_level_cards() and not main._reroll_level_cards(), "非升级弹窗不能刷新或扣除次数")
	main.player.level = 1
	main.primary_element = ""
	main.skills.clear()
	main.artifacts.clear()
	main.level_cards.clear()
	main.state = "playing"
	main._open_upgrade_choices()
	_check(main.state == "level_up" and main.can_reroll_level_cards(), "普通升级三选一显示可用刷新")
	var old_signature: String = main._level_card_set_signature(main.level_cards)
	var input_refresh := InputEventMouseButton.new()
	input_refresh.button_index = MOUSE_BUTTON_LEFT
	input_refresh.pressed = true
	input_refresh.position = main.hud._level_up_layout(main.get_viewport_rect().size)["reroll"].get_center()
	_check(main.hud.reroll_button_at(input_refresh.position) and main.hud.card_index_at(input_refresh.position) == -1, "刷新按钮热区与三张升级卡互不重叠")
	main.hud._advance_card_animation(0.4,Vector2.ZERO)
	main._input(input_refresh)
	_check(main.rerolls_remaining == 3 and main.hud.card_action=="refresh", "刷新先播放退场动效，不立即扣次数")
	main.hud._advance_card_animation(0.14,Vector2.ZERO)
	_check(main.rerolls_remaining == 2 and main._level_card_set_signature(main.level_cards) != old_signature, "鼠标点击刷新后更换合法候选且消耗1次")
	_check(main.state == "level_up" and main.skills.is_empty() and main.player.level == 1, "刷新不会选择卡片、升级技能或改变角色等级")
	main._open_upgrade_choices()
	_check(main.rerolls_remaining == 2, "普通升级弹窗重新生成不会重置关卡剩余刷新次数")
	_check(main._reroll_level_cards() and main.rerolls_remaining == 1, "第二次刷新继续消耗共享次数")
	_check(main._reroll_level_cards() and main.rerolls_remaining == 0, "第三次刷新耗尽当前关卡配额")
	_check(not main.can_reroll_level_cards() and not main._reroll_level_cards() and main.rerolls_remaining == 0, "刷新次数耗尽后不允许第四次刷新")
	main.reset_rerolls_for_new_stage()
	_check(main.rerolls_remaining == 3, "进入下一关可重新获得3次刷新")

	# Forced Lv3 skill branch is a real two-way choice, never refreshable.
	main.level_cards.clear()
	main.skills["fire_talisman"] = {"level": 2, "branch": "", "evolved": ""}
	main.state = "playing"
	main.player.level = 3
	main._open_upgrade_choices()
	var branch_signature: String = main._level_card_set_signature(main.level_cards)
	_check(not main.can_reroll_level_cards() and not main._reroll_level_cards(), "Lv3强制分支不可刷新或跳过")
	_check(main.rerolls_remaining == 3 and main._level_card_set_signature(main.level_cards) == branch_signature, "强制分支刷新拒绝后不会损失刷新次数或改变分支")
	main.skills["fire_talisman"] = {"level": 3, "branch": "flame", "evolved": ""}
	main.player.level = 6
	main.state = "playing"
	# A single Lv3 skill used to force the only preferred upgrade despite
	# random weighting. Explicit offer gating must remove that guarantee.
	var single_offered:=0
	for i in range(128):
		seed(i+7300)
		main._open_upgrade_choices()
		for card in main.level_cards:
			if str(card.get("category",""))=="立道突破":
				single_offered+=1
	_check(single_offered>=20 and single_offered<=75,"单一Lv3技能在角色Lv6时突破不再必出")
	# With several legal upgrades, Lv6 is no longer a forced break.
	main.skills["water_array"]={"level":1,"branch":"","evolved":""}
	main.skills["thunder_talisman"]={"level":1,"branch":"","evolved":""}
	var offered:=0
	for i in range(128):
		seed(i+8100)
		main._open_upgrade_choices()
		for card in main.level_cards:
			if str(card.get("category",""))=="立道突破":
				offered+=1
	_check(offered>0 and offered<128,"Lv6突破在合法候选池随机出现和缺席")
	print("Lv6 seeded offer samples: single=%d/128, mixed=%d/128"%[single_offered,offered])
	_check(main._collect_primary_breakthrough_candidates().size()==1,"Lv6合法突破仍持续保留资格")
	var before: String=main._level_card_set_signature(main.level_cards)
	_check(main._reroll_level_cards() and main._level_card_set_signature(main.level_cards)!=before,"Lv6刷新仍能随机更新候选")
	# Restore the state expected by later build and combat tests.
	main.skills.clear()
	main.artifacts.clear()
	main.primary_element = ""
	main.player.level = 1
	main.level_cards.clear()
	main.state = "playing"
	main.reset_rerolls_for_new_stage()


func _test_skill_build_system(main: Variant) -> void:
	var original_player_level: int = int(main.player.level)
	_check(main.AUTO_SKILL_DEFS.size() == 6, "首版配置六种自动攻击技能")
	_check(main.ARTIFACT_DEFS.size() == 6, "首版配置六种被动法器")
	_check(main.ELEMENT_DEFS.size() == 6, "六大元素各自拥有攻击、修炼与法宝进化配置")
	_check(main.GENERAL_UPGRADE_DEFS.size() == 4, "通用强化池只包含四项设计内容")
	_check(main._ordinary_enemy_cap() == 36, "前期尸潮存在明确存活上限")
	main.elapsed_seconds = 400.0
	_check(main._ordinary_enemy_cap() == 68, "中后期尸潮压力按阶段提升")
	main.elapsed_seconds = 0.0
	main.player.level = 1
	main.primary_element = ""
	main.artifacts.clear()
	main.skills.clear()
	main.skill_cooldowns.clear()
	main.level_cards.clear()
	main.state = "playing"

	main._open_upgrade_choices()
	var skill_card_index := -1
	var general_count := 0
	var early_artifact_count := 0
	var early_cultivation_count := 0
	for i in range(main.level_cards.size()):
		var card: Dictionary = main.level_cards[i]
		if str(card.get("kind", "")) == "skill_acquire":
			skill_card_index = i
		if str(card.get("kind", "")) == "general_upgrade":
			general_count += 1
		if str(card.get("kind", "")) == "artifact_acquire":
			early_artifact_count += 1
		if str(card.get("kind", "")) == "element_cultivation":
			early_cultivation_count += 1
	_check(skill_card_index >= 0, "早期升级候选优先提供正式攻击技能")
	_check(general_count <= 1, "每次升级最多出现一张通用强化卡")
	_check(early_artifact_count == 0 and early_cultivation_count == 0, "主修未确定前不出现流派法器或元素修炼卡")
	if skill_card_index >= 0:
		main._select_upgrade(skill_card_index)
	_check(main.skills.size() == 1, "选择攻击技能后正式技能进入构筑")
	main.skills.clear()
	main.skill_cooldowns.clear()
	main.level_cards.clear()
	main.state = "playing"

	main.player.level = 3
	main.skills["fire_talisman"] = {"level": 2, "branch": "", "evolved": ""}
	main._open_upgrade_choices()
	var branch_count := 0
	var branch_info_count := 0
	for card in main.level_cards:
		if str(card.get("kind", "")) == "skill_branch" and str(card.get("skill_id", "")) == "fire_talisman":
			branch_count += 1
		if str(card.get("kind", "")) == "branch_required_info":
			branch_info_count += 1
	_check(branch_count == 2 and branch_info_count == 1, "Lv3 关键分支只提供两条有效路线和一张不可选提示")
	main._select_upgrade(2)
	_check(main.state == "level_up" and str(main.skills["fire_talisman"]["branch"]).is_empty(), "点击分支提示卡不会跳过关键分支")
	main._select_upgrade(0)
	_check(main.state == "playing" and int(main.skills["fire_talisman"]["level"]) == 3 and not str(main.skills["fire_talisman"]["branch"]).is_empty(), "选择分支后技能升至 Lv3 并锁定分支")
	main.skills.clear()
	main.level_cards.clear()
	main.state = "playing"

	main.player.level = 4
	main.primary_element = ""
	main.skills["water_array"] = {"level": 3, "branch": "cold", "evolved": ""}
	_check(main._skill_level_cap("water_array") == 3, "角色等级不足 Lv6 时主修技能暂时封顶 Lv3")
	main._open_upgrade_choices()
	var early_breakthrough := false
	var early_water_upgrade := false
	var early_artifact := false
	var early_cultivation := false
	for card in main.level_cards:
		if str(card.get("name", "")).begins_with("立道突破"):
			early_breakthrough = true
		if str(card.get("kind", "")) == "skill_level" and str(card.get("skill_id", "")) == "water_array":
			early_water_upgrade = true
		if str(card.get("kind", "")) == "artifact_acquire":
			early_artifact = true
		if str(card.get("kind", "")) == "element_cultivation":
			early_cultivation = true
	_check(not early_breakthrough and not early_water_upgrade, "角色 Lv4 不会出现确定主修的突破选项")
	_check(not early_artifact and not early_cultivation, "角色 Lv4 不会提前出现核心法器或元素修炼")
	_check(main._collect_element_cultivation_candidates().is_empty(), "主修未确定时元素修炼候选池为空")
	main.level_cards.clear()
	main.state = "playing"

	main.player.level = 6
	var breakthrough_index := -1
	for trial in range(128):
		seed(6000+trial)
		main._open_upgrade_choices()
		for i in range(main.level_cards.size()):
			var card: Dictionary=main.level_cards[i]
			if str(card.get("kind",""))=="skill_level" and str(card.get("skill_id",""))=="water_array" and str(card.get("category",""))=="立道突破":
				breakthrough_index=i
				break
		if breakthrough_index>=0:
			break
	_check(breakthrough_index>=0,"角色达到Lv6后可随机获得明确立道突破卡")
	if breakthrough_index>=0:
		main._select_upgrade(breakthrough_index)
	_check(main.primary_element == "water" and int(main.skills["water_array"]["level"]) == 4, "确认突破后锁定水系主修并将技能升至 Lv4")
	_check(main._skill_level_cap("water_array") == 5 and main._skill_level_cap("fire_talisman") == 3, "主修可升 Lv5，兼修最高 Lv3")

	main.skills["fire_talisman"] = {"level": 3, "branch": "flame", "evolved": ""}
	var core_candidates: Array[Dictionary] = main._collect_core_candidates()
	var secondary_can_breakthrough := false
	for card in core_candidates:
		if str(card.get("kind", "")) == "skill_level" and str(card.get("skill_id", "")) == "fire_talisman":
			secondary_can_breakthrough = true
	_check(not secondary_can_breakthrough, "主修锁定后兼修元素不会再出现 Lv4 突破卡")

	main.element_cultivation_levels = {"metal": 0, "wood": 0, "water": 0, "fire": 0, "earth": 0, "thunder": 0}
	_check(main._element_cultivation_cap("water") == 3 and main._element_cultivation_cap("fire") == 1, "主修修炼可到 Lv3，兼修修炼仅 Lv1")
	var cultivation_candidates: Array[Dictionary] = main._collect_element_cultivation_candidates()
	var has_water_cultivation := false
	var has_fire_cultivation := false
	for card in cultivation_candidates:
		if str(card.get("element_id", "")) == "water":
			has_water_cultivation = true
		if str(card.get("element_id", "")) == "fire":
			has_fire_cultivation = true
	_check(has_water_cultivation and has_fire_cultivation, "主修确定后可选择已获取攻击技能对应的元素修炼")
	main._apply_upgrade(main._element_cultivation_card("fire"))
	_check(main._cultivation_level("fire") == 1, "兼修元素修炼可获得一次辅助效果")
	var secondary_cultivation_available := false
	for card in main._collect_element_cultivation_candidates():
		if str(card.get("element_id", "")) == "fire":
			secondary_cultivation_available = true
	_check(not secondary_cultivation_available, "兼修元素修炼达到 Lv1 后退出候选池")
	main._apply_upgrade(main._element_cultivation_card("water"))
	main._apply_upgrade(main._element_cultivation_card("water"))
	_check(main._cultivation_level("water") == 2, "主修元素修炼可持续强化")
	main.player.hp = 50.0
	main.water_recovery_accumulator = 0.0
	main._tick_element_cultivation(1.0)
	_check(is_equal_approx(main.player.hp, 50.7), "水系清泉回元按修炼等级持续恢复生命")
	main.player.hp = main.player.max_hp
	main.water_recovery_accumulator = 0.0

	main.primary_element = ""
	main.skills.clear()
	main.skills["water_array"] = {"level": 3, "branch": "cold", "evolved": ""}
	main.artifacts.clear()
	main.player.level = 4
	_check(main._artifact_slot_cap() == 2, "立道前保留法器槽位上限，但不提前提供法器获取卡")
	var pre_mainline_candidates: Array[Dictionary] = main._collect_core_candidates()
	var pre_mainline_artifact := false
	for card in pre_mainline_candidates:
		if str(card.get("kind", "")) == "artifact_acquire":
			pre_mainline_artifact = true
	_check(not pre_mainline_artifact, "立道前候选池不出现会误导流派选择的核心法器")
	main.primary_element = "water"
	main.player.level = 6
	main.skills["water_array"] = {"level": 4, "branch": "cold", "evolved": ""}
	main.artifacts.clear()
	main._open_upgrade_choices()
	var core_artifact_guaranteed := false
	for card in main.level_cards:
		if str(card.get("kind", "")) == "artifact_acquire" and str(card.get("artifact_id", "")) == "cold_relic":
			core_artifact_guaranteed = true
	_check(core_artifact_guaranteed, "立道后优先提供主修元素对应的核心法宝")
	main.level_cards.clear()
	main.state = "playing"

	for element_variant in main.ELEMENT_DEFS.keys():
		var element_id := str(element_variant)
		var element_def: Dictionary = main.ELEMENT_DEFS[element_id]
		var skill_id := str(element_def["skill_id"])
		var artifact_id := str(element_def["artifact_id"])
		main.primary_element = element_id
		main.skills.clear()
		main.artifacts.clear()
		var branch_options: Array = main.SKILL_BRANCHES[skill_id]
		main.skills[skill_id] = {"level": 5, "branch": str(branch_options[0]["id"]), "evolved": ""}
		main.artifacts[artifact_id] = {"level": 1}
		var element_evolutions: Array[Dictionary] = main._collect_evolution_candidates()
		var found_evolution := false
		for card in element_evolutions:
			if str(card.get("evolution_id", "")) == str(element_def["evolution_id"]):
				found_evolution = true
		_check(found_evolution, "%s系主修 Lv5 配合专属法宝可解锁最终进化" % str(element_def["name"]))
	main.primary_element = "fire"
	main.skills.clear()
	main.artifacts.clear()
	main.skills["water_array"] = {"level": 5, "branch": "cold", "evolved": ""}
	main.artifacts["cold_relic"] = {"level": 1}
	_check(main._collect_evolution_candidates().is_empty(), "非主修元素即使 Lv5 持有法宝也不能进化")
	main.skills.clear()
	main.artifacts.clear()
	main.primary_element = ""
	main.element_cultivation_levels = {"metal": 0, "wood": 0, "water": 0, "fire": 0, "earth": 0, "thunder": 0}
	main.level_cards.clear()
	main.state = "playing"

	if not main.enemies.is_empty():
		var target: Variant = main.enemies[0]
		target.position = main.player.position + Vector2(100.0, 0.0)
		var projectile_skills: Array[String] = ["fire_talisman", "copper_coin_sword", "water_array"]
		for skill_variant in main.AUTO_SKILL_DEFS.keys():
			var skill_id := str(skill_variant)
			main.skills.clear()
			main.skill_cooldowns.clear()
			main.skills[skill_id] = {"level": 1, "branch": "", "evolved": ""}
			target.hp = target.max_hp
			var projectile_count: int = int(main.projectiles.size())
			var hp_before: float = target.hp
			main._cast_auto_skill(skill_id, target)
			if skill_id == "earth_formation":
				main._tick_pending_area_attacks(0.22)
			if skill_id == "peachwood_sword":
				main._tick_wood_vines(0.8)
				main.wood_vines.clear()
			if skill_id in projectile_skills:
				_check(main.projectiles.size() > projectile_count, "%s 会发射独立技能投射物" % str(main.AUTO_SKILL_DEFS[skill_id]["name"]))
			else:
				_check(target.hp < hp_before, "%s 会对范围内敌人造成伤害" % str(main.AUTO_SKILL_DEFS[skill_id]["name"]))
			for projectile in main.projectiles:
				projectile.queue_free()
			main.projectiles.clear()
		main.skills.clear()
		main.skill_cooldowns.clear()

	main.player.level = original_player_level


func _test_artifact_skill_gate() -> void:
	var main: Variant = MAIN_SCENE.instantiate()
	root.add_child(main)
	main.set_process(false)
	main.player.level=8
	for element in main.ELEMENT_DEFS.keys():
		main.primary_element=element
		main.skills.clear()
		main.artifacts.clear()
		var def: Dictionary=main.ELEMENT_DEFS[element]
		var skill: String=def["skill_id"]
		var relic: String=def["artifact_id"]
		main.skills[skill]={"level":4,"branch":str(main.SKILL_BRANCHES[skill][0]["id"]),"evolved":""}
		var legal: Array[String]=[]
		for card in main._collect_core_candidates():
			if card["kind"]=="artifact_acquire":
				legal.append(card["artifact_id"])
		_check(legal==[relic],"仅拥有%s系时法器候选只允许本系" % element)
		for other in main.ELEMENT_DEFS.keys():
			if other==element:
				continue
			var other_def: Dictionary=main.ELEMENT_DEFS[other]
			var other_relic: String=other_def["artifact_id"]
			var other_skill: String=other_def["skill_id"]
			var invalid: Dictionary=main._artifact_card(other_relic,"artifact_acquire")
			main._apply_upgrade(invalid)
			_check(not main.artifacts.has(other_relic),"未习得%s术法时拒绝直接获取专属法器" % other)
			main.level_cards.assign([invalid])
			main.state="level_up"
			main._select_upgrade(0)
			_check(main.state=="level_up" and not main.artifacts.has(other_relic),"过期法器卡不能消费本次升级")
			main.artifacts[other_relic]={"level":1}
			var invalid_level: Dictionary=main._artifact_card(other_relic,"artifact_level")
			main._apply_upgrade(invalid_level)
			_check(main._artifact_level(other_relic)==1 and not main._can_level_artifact(other_relic),"没有对应术法不允许遗留法器精进")
			main.artifacts.erase(other_relic)
			main.skills[other_skill]={"level":1,"branch":"","evolved":""}
			_check(main._can_acquire_artifact(other_relic),"获取%s兼修后开启对应法器" % other)
			var compatible: Dictionary=main._artifact_card(other_relic,"artifact_acquire")
			_check(compatible["category"]=="兼修法器" and main.hud._card_tag(compatible)=="兼修法器" and not compatible["desc"].contains("进化") and not compatible["desc"].contains("不满足"),"兼修%s卡显示实际被动增益，不误报进化条件" % other)
			if other_relic=="cold_relic":
				_check(main.hud._card_description_lines(compatible["desc"],186.0,12).size()==1,"寒魄法器实际效果在基准卡片宽度完整显示")
			main._apply_upgrade(main._artifact_card(other_relic,"artifact_acquire"))
			_check(main._artifact_level(other_relic)==1 and main._can_level_artifact(other_relic),"有对应术法的兼修法器可以正常获取和升级")
			main.artifacts.clear()
			main.skills.erase(other_skill)
		main._open_upgrade_choices()
		main.rerolls_remaining=main.REROLLS_PER_STAGE
		var valid_choices := true
		for i in range(4):
			for card in main.level_cards:
				if card["kind"] in ["artifact_acquire","artifact_level"] and card["artifact_id"]!=relic:
					valid_choices=false
			main._reroll_level_cards()
		_check(valid_choices,"主修%s的正常升级和刷新均不会出现未学习系法器" % element)
		_check(main._can_acquire_artifact(relic),"主修核心法器仍可获取")
		var core: Dictionary=main._artifact_card(relic,"artifact_acquire")
		_check(core["category"]=="主修法器" and main.hud._card_tag(core)=="主修法器" and core["desc"].contains("Lv5") and core["desc"].contains(def["evolution_name"]),"主修%s卡准确显示进化所需条件" % element)
		main._apply_upgrade(main._artifact_card(relic,"artifact_acquire"))
		main._apply_upgrade(main._artifact_card(relic,"artifact_level"))
		_check(main._artifact_level(relic)==2,"主修核心法器可正常升级")
	main.queue_free()
	await process_frame


func _test_card_animation_transactions() -> void:
	var main: Variant=MAIN_SCENE.instantiate()
	root.add_child(main)
	main.set_process(false)
	var hud: Variant=main.hud
	hud.set_process(false)
	main.skills.clear()
	main.general_upgrade_levels.clear()
	main.player.xp=0
	main.level_cards.assign([main._skill_card("fire_talisman","skill_acquire"),main._skill_card("water_array","skill_acquire"),main._general_card("vitality")])
	main.state="level_up"
	hud._advance_card_animation(0.04,Vector2.ZERO)
	_check(hud._card_opacity(0)>0.0 and hud._card_opacity(1)==0.0 and hud._card_opacity(2)==0.0,"灵符卡错峰入场，首张先淡入")
	_check(not hud.request_card_refresh(),"入场期间禁止误扣刷新次数")
	hud._advance_card_animation(0.35,Vector2.ZERO)
	var layout: Dictionary=hud._level_up_layout(main.get_viewport_rect().size)
	var middle: Rect2=layout["cards"][1]
	var unit: float=layout["scale"]
	_check(hud._card_opacity(0)==1.0 and hud._card_opacity(2)==1.0,"入场动画有限时长后完全可见")
	hud._advance_card_animation(0.12,middle.get_center())
	_check(is_equal_approx(hud._animated_card_rect(middle,1,unit).position.y,middle.position.y-5*unit),"悬停卡片上浮5px")
	_check(hud.card_index_at(hud._animated_card_rect(middle,1,unit).get_center())==1,"悬停后的绘制位置和点击热区一致")
	var click:=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	click.position=hud._animated_card_rect(middle,1,unit).get_center()
	main._input(click)
	_check(hud.card_action=="select" and main.state=="level_up" and main.skills.is_empty(),"鼠标选择先锁定卡片，战斗与构筑保持暂停")
	var old_elapsed: float=main.elapsed_seconds
	main._input(click)
	_check(not hud.request_card_selection(0) and not hud.request_card_refresh(),"确认动画拒绝重复点击及刷新")
	hud._advance_card_animation(0.10,Vector2.ZERO)
	_check(main.state=="level_up" and main.skills.is_empty() and main.elapsed_seconds==old_elapsed,"确认动效中不提前生效或推进计时")
	_check(hud._card_opacity(1)>hud._card_opacity(0),"确认时选中卡保留微光，非选中卡退出")
	hud._advance_card_animation(0.15,Vector2.ZERO)
	_check(main.state=="playing" and main.skills.size()==1 and main.skills.has("water_array"),"动画结束仅提交一次鼠标选择")
	main.level_cards.assign([main._general_card("vitality"),main._general_card("swift_step"),main._general_card("spirit_gain")])
	main.state="level_up"
	hud._advance_card_animation(0.35,Vector2.ZERO)
	var key:=InputEventKey.new()
	key.keycode=KEY_1
	key.pressed=true
	main._input(key)
	_check(hud.card_action=="select" and not main.general_upgrade_levels.has("vitality"),"数字键与鼠标走相同动效事务")
	hud._advance_card_animation(0.25,Vector2.ZERO)
	_check(main.general_upgrade_levels.get("vitality",0)==1 and main.state=="playing","数字键选择准确执行")
	main.level_cards.assign([main._general_card("swift_step"),main._general_card("spirit_gain"),main._general_card("vitality")])
	main.state="level_up"
	hud._advance_card_animation(0.35,Vector2.ZERO)
	var touch:=InputEventScreenTouch.new()
	touch.pressed=true
	touch.index=0
	touch.position=layout["cards"][0].get_center()
	main._handle_screen_touch(touch)
	_check(hud.card_action=="select" and main.state=="level_up","触屏选择使用相同动画事务")
	hud._advance_card_animation(0.25,Vector2.ZERO)
	_check(main.general_upgrade_levels.get("swift_step",0)==1 and main.state=="playing","触屏选择一次生效")
	main._open_upgrade_choices()
	hud._advance_card_animation(0.35,Vector2.ZERO)
	main.rerolls_remaining=3
	_check(hud.request_card_refresh() and not hud.request_card_refresh(),"刷新退场单事务拒绝重复输入")
	hud._advance_card_animation(0.06,Vector2.ZERO)
	_check(main.rerolls_remaining==3 and hud._card_opacity(0)<1.0,"刷新退场期间保留次数")
	hud._advance_card_animation(0.08,Vector2.ZERO)
	_check(main.rerolls_remaining==2 and hud.card_age==0.0 and main.state=="level_up","刷新仅扣一次并触发新卡入场")
	_check(not hud.request_card_refresh(),"刷新后的新卡入场阶段拒绝连续扣除")
	hud._advance_card_animation(0.35,Vector2.ZERO)
	main.level_cards.assign([main._general_card("vitality"),main._general_card("spirit_gain")])
	hud._advance_card_animation(0.35,Vector2.ZERO)
	_check(hud.request_card_selection(0),"接受当前合法卡片")
	main.level_cards.reverse()
	hud._advance_card_animation(0.30,Vector2.ZERO)
	_check(main.state=="level_up" and main.general_upgrade_levels.get("vitality",0)==1,"卡片身份或顺序改变时取消过期确认")
	main.skills["water_array"]={"level":2,"branch":"","evolved":""}
	main._open_upgrade_choices()
	hud._advance_card_animation(0.35,Vector2.ZERO)
	_check(not hud.request_card_selection(2) and not hud.request_card_refresh(),"强制分支提示和刷新保持不可操作")
	main.queue_free()
	await process_frame


func _test_responsive_layout() -> void:
	var hud: Variant = HUD_SCRIPT.new()
	root.add_child(hud)
	var view_sizes: Array[Vector2] = [Vector2(1280.0, 720.0), Vector2(1067.0, 744.0), Vector2(800.0, 600.0), Vector2(640.0, 360.0), Vector2(720,1280), Vector2(1920,1080)]
	for view in view_sizes:
		var layout: Dictionary = hud._level_up_layout(view)
		var panel: Rect2 = layout["panel"]
		var cards: Array = layout["cards"]
		var reroll_rect: Rect2 = layout["reroll"]
		_check(reroll_rect.position.x >= 0.0 and reroll_rect.end.x <= view.x and reroll_rect.end.y <= view.y and reroll_rect.position.y >= panel.end.y, "刷新按钮在小屏幕布局中可见且位于升级卡下方")
		_check(panel.position.x >= 0.0 and panel.position.y >= 0.0 and panel.end.x <= view.x + 0.1 and panel.end.y <= view.y + 0.1, "升级面板适配视口 %dx%d" % [roundi(view.x), roundi(view.y)])
		_check(cards.size() == 3, "升级面板始终保留三张可选卡片")
		var all_inside := true
		var no_overlap := true
		for i in range(cards.size()):
			var card_rect: Rect2 = cards[i]
			if not panel.has_point(card_rect.position) or not panel.has_point(card_rect.end - Vector2(1.0, 1.0)):
				all_inside = false
			if i > 0:
				var previous: Rect2 = cards[i - 1]
				if previous.end.x > card_rect.position.x:
					no_overlap = false
		_check(all_inside, "三张升级卡均位于面板内")
		_check(no_overlap, "三张升级卡之间不重叠")
		var battle: Dictionary=hud._reference_hud_layout(view,4,4)
		_check(reroll_rect.end.y<battle["skill_row"].position.y and panel.position.y>battle["boss_health"].end.y,"升级面板及刷新按钮避让顶部Boss和底部技能区")
		_check(panel.size.x<=view.x*0.56+0.1,"灵符卡区域不超过视口宽度56%")
		var objective: Rect2=battle["objective"]
		var u: float=battle["scale"]
		var detail:=Rect2(objective.position+Vector2(0,28*u),Vector2(objective.size.x,46*u))
		var parts: Dictionary=hud._boss_countdown_parts(detail,480,u)
		var label_rect: Rect2=parts["label_rect"]
		var digit_rect: Rect2=parts["digit_rect"]
		_check(objective.encloses(label_rect) and objective.encloses(digit_rect) and label_rect.end.x<digit_rect.position.x,"血色倒计时放大且标签与数字不重叠")

	_check(hud._boss_countdown_color(333).r>hud._boss_countdown_color(333).g and hud._boss_countdown_color(60).r>hud._boss_countdown_color(333).r,"尸王倒计时使用血红色且末一分钟加强亮度")
	var blood_art: Image=hud.BOSS_BLOOD_CALLIGRAPHY.get_image()
	_check(blood_art.detect_alpha()!=Image.ALPHA_NONE and blood_art.get_size().x>blood_art.get_size().y*2 and blood_art.get_pixel(0,0).a<0.05,"血书尸王现身透明原画无黑底")
	_check(hud._boss_warning_alpha(30.01,"playing",false)==0.0 and hud._boss_warning_alpha(30.0,"playing",false)==0.0,"仅最后30秒开始平滑红色警报")
	_check(is_equal_approx(hud._boss_warning_alpha(29.375,"playing",false),0.15),"单次警报峰值可见且限制遮挡")
	_check(is_equal_approx(hud._boss_warning_alpha(28.125,"playing",false),0.15) and is_zero_approx(hud._boss_warning_alpha(28.75,"playing",false)),"警报按1.25秒规律循环")
	_check(hud._boss_warning_alpha(29.375,"paused",false)==0.0 and hud._boss_warning_alpha(29.375,"level_up",false)==0.0,"暂停和技能选择时停止全屏警报")
	_check(hud._boss_warning_alpha(0.0,"playing",false)==0.0 and hud._boss_warning_alpha(29.375,"playing",true)==0.0 and hud._boss_warning_alpha(29.375,"game_over",false)==0.0,"尸王登场或本局结束立即清除警报")

	hud.queue_free()

func _test_reference_hud_layout() -> void:
	var hud: Variant = HUD_SCRIPT.new()
	root.add_child(hud)
	var center_rect := Rect2(17.0, 23.0, 241.0, 37.0)
	var center_origin: Vector2 = hud._center_text_origin(center_rect, "居中测试 07:43", 16)
	var font: Font = hud.INK_FONT
	var center_width: float = font.get_string_size("居中测试 07:43", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16).x
	var visual_center_x: float = center_origin.x + center_width * 0.5
	var visual_center_y: float = center_origin.y + (font.get_descent(16) - font.get_ascent(16)) * 0.5
	_check(is_equal_approx(visual_center_x, center_rect.get_center().x) and is_equal_approx(visual_center_y, center_rect.get_center().y), "HUD文字按字体实际宽高水平和垂直居中")
	_check(hud._format_kill_count(0) == "0" and hud._format_kill_count(9999) == "9999", "击杀统计在一万以内显示完整整数")
	_check(hud._format_kill_count(12000) == "1.2万" and hud._format_kill_count(100000) == "10万", "击杀统计高数值自动缩写，避免挤压卡片")
	_check(hud._format_kill_count(10000000) == "1000万" and hud._format_kill_count(100000000) == "1.0亿", "超大击杀数仍保持紧凑可读")
	for view in [Vector2(1672,941),Vector2(1303,609),Vector2(1280,720),Vector2(800,600),Vector2(640,360),Vector2(720,1280)]:
		var layout: Dictionary = hud._reference_hud_layout(view)
		var bounds := Rect2(Vector2.ZERO,view)
		for key in ["status","objective","time","slots","xp","boss","kills"]:
			_check(bounds.encloses(layout[key]),"墨玉HUD %s 在 %s 内"%[key,view])
		_check(layout["status"].position.y > layout["boss"].end.y and layout["boss"].end.x < layout["objective"].position.x,"底部生命与顶部Boss及目标不交叠")
		_check(layout["time"].get_center().x == view.x*0.5,"生存时间常驻居中")
		_check(layout["slots"].end.y < layout["health"].position.y and layout["health"].end.y < layout["xp_label"].position.y,"技能在生命上方且经验独立贴底")
		_check(bounds.encloses(layout["health"]) and is_equal_approx(layout["health"].size.y,24*layout["scale"]) and is_equal_approx(layout["health"].size.x,400*layout["scale"]),"人物血条缩至400×24，不越界")
		_check(is_equal_approx(layout["health"].get_center().x,view.x*0.5),"人物血量文字与技能区、经验百分比中轴对齐")
		_check(layout["level"].end.x+4*layout["scale"] < layout["health"].position.x and is_equal_approx(layout["level"].get_center().y, layout["health"].get_center().y),"等级牌独立，不交叠圆形血条")
		var rail: Rect2 = layout["health"]
		_check(hud._hud_capsule_fill(rail,0.0,0.0).is_empty(),"零生命不绘制填充")
		for ratio in [0.01,0.10,0.38,0.82,0.99,1.0]:
			var poly: PackedVector2Array = hud._hud_capsule_fill(rail,0.0,ratio)
			_check(poly.size()>=3 and not Geometry2D.triangulate_polygon(poly).is_empty(),"圆角生命%.0f%%填充可三角化"%[ratio*100])
			var limit: float = rail.position.x+rail.size.x*ratio
			var max_x := -INF
			for point in poly:
				max_x = maxf(max_x,point.x)
			_check(is_equal_approx(max_x,limit),"圆角血条不虚增低血量")
		var full: PackedVector2Array = hud._hud_capsule_fill(rail,0.0,1.0)
		_check(not Geometry2D.is_point_in_polygon(rail.position+Vector2.ONE*0.5*layout["scale"],full),"圆形端头四角不会被填充")
		var residue: PackedVector2Array = hud._hud_capsule_fill(rail,0.82,1.0)
		_check(residue.size()>=3 and not Geometry2D.triangulate_polygon(residue).is_empty(),"满血受伤残影裁切可渲染")
		_check(layout["boss_health"].size.y >= 16*layout["scale"]-0.01 and layout["boss"].grow(0.1).encloses(layout["boss_health"]),"Boss血条加粗且保留原位置")
		_check(layout["slots"].size.y <= 46.1*layout["scale"] and layout["slots"].size.x <= 202.1*layout["scale"],"四个技能缩略图仅占紧凑空间")
		_check(layout["kills"].position.y > layout["objective"].end.y and layout["kills"].position.x > layout["boss"].end.x and not layout["kills"].intersects(layout["status"]),"右侧击杀计数避开目标、Boss及头像")
		for count in range(7):
			var compact: Dictionary = hud._reference_hud_layout(view,count,0)
			_check(compact["slot_cells"].size()==count,"仅为已习得的%d项自动技能分配区域"%count)
			_check(is_equal_approx(compact["slots"].get_center().x,view.x*0.5),"实际技能条始终水平居中")
		var cells: Array = layout["slot_cells"]
		_check(cells.size()==4,"四个自动技能槽完整")
		for i in range(4):
			_check(layout["slots"].grow(0.1).encloses(cells[i]),"自动技能槽在底部栏内")
			var badge: Rect2 = hud._compact_skill_badge_rect(cells[i],layout["row_scale"])
			_check(cells[i].grow(-1.8*layout["row_scale"]).encloses(badge),"等级徽记完整位于内边框，不遮挡外框")
			if i>0:
				_check(not cells[i].intersects(cells[i-1]),"技能槽无热区重叠")
		var touch: Dictionary = hud._touch_layout(view)
		_check(not touch.has("secondary_center"),"无预留按钮")
		var blink: Vector2 = touch["blink_center"]
		var radius: float = touch["blink_hit_radius"]
		_check(bounds.encloses(Rect2(blink-Vector2.ONE*radius,Vector2.ONE*radius*2)),"闪身热区完整可见")
		_check(blink.distance_to(touch["skill_center"])>radius+touch["skill_hit_radius"] and blink.distance_to(touch["heal_center"])>radius+touch["heal_hit_radius"],"闪身与原操作热区互不重叠")
		_check(not Rect2(blink-Vector2.ONE*radius,Vector2.ONE*radius*2).intersects(layout["skill_row"]) and not Rect2(blink-Vector2.ONE*radius,Vector2.ONE*radius*2).intersects(layout["kills"]),"闪身避开技能行与击杀区")
		_check(touch["skill_center"].distance_to(touch["heal_center"]) > touch["skill_hit_radius"]+touch["heal_hit_radius"],"主动与治疗按钮热区不交叠")
		_check(is_equal_approx(layout["xp"].size.x,view.x) and is_equal_approx(layout["xp"].end.y,view.y),"窄蓝紫经验条贴底贯穿全屏")
		_check(layout["xp"].position.y > touch["skill_center"].y+touch["skill_hit_radius"],"经验条与操作热区垂直分离")
		var expanded: Dictionary = hud._reference_hud_layout(view,6,4)
		_check(expanded["slot_cells"].size()==6 and expanded["general_cells"].size()==4,"HUD可扩展六法术四通用图标，无玩法上限改动")
		_check(expanded["skill_row"].end.x < touch["heal_center"].x-touch["heal_hit_radius"] and expanded["skill_row"].position.x > touch["joystick_rect"].end.x,"满图标预览避让操作区")
		for cell in expanded["general_cells"]:
			_check(cell.size.x < expanded["slot_cells"][0].size.x and expanded["skill_row"].grow(0.1).encloses(cell),"通用技能更小，独立区域")
		_check(expanded["slots"].end.x < expanded["general_cells"][0].position.x,"通用与术法分组")
		_check(bounds.encloses(touch["joystick_rect"]),"移动摇杆不越界")
		_check(bounds.encloses(hud._ledger_layout(view)["panel"]) and hud._ledger_layout(view)["panel"].encloses(hud._ledger_layout(view)["button"]),"暂停及结算账册与操作按钮适配")
	_check(hud.INK_FONT.has_char("镇".unicode_at(0)) and hud.INK_FONT.has_char("魔".unicode_at(0)), "墨玉字体内置中文，不依赖系统字体")
	_check(load("res://assets/sprites/ui_ink/general_icons.webp").get_size()==Vector2(576,384),"六张通用及主动道具手绘图标图集正确")
	for id in hud.INK_ICON_IDS:
		_check(hud._ink_icon_region(id).size==Vector2(192,192),"通用图标独立源区域："+id)

	hud.queue_free()


func _test_compact_hud_layout() -> void:
	var hud: Variant = HUD_SCRIPT.new()
	root.add_child(hud)
	for view in [Vector2(1067.0, 600.0), Vector2(800.0, 600.0), Vector2(640.0, 360.0)]:
		var layout: Dictionary = hud._hud_layout(view)
		_check(bool(layout.get("compact", false)), "小视口 %dx%d 启用紧凑 HUD" % [roundi(view.x), roundi(view.y)])
		for key in ["status", "time", "skill", "objective", "boss", "controls", "build"]:
			var rect: Rect2 = layout[key]
			_check(rect.position.x >= -0.1 and rect.position.y >= -0.1 and rect.end.x <= view.x + 0.1 and rect.end.y <= view.y + 0.1, "紧凑 HUD 的 %s 面板不越界 (%dx%d)" % [key, roundi(view.x), roundi(view.y)])
		var status_rect: Rect2 = layout["status"]
		var objective_rect: Rect2 = layout["objective"]
		var time_rect: Rect2 = layout["time"]
		var skill_rect: Rect2 = layout["skill"]
		var controls_rect: Rect2 = layout["controls"]
		var build_rect: Rect2 = layout["build"]
		_check(status_rect.end.x < objective_rect.position.x and objective_rect.end.x < skill_rect.position.x, "小视口目标栏避开左右状态面板")
		var reference_layout: Dictionary = hud._reference_hud_layout(view)
		_check(reference_layout["objective"].position.y < reference_layout["slots"].position.y, "小视口右上Boss追踪栏与右侧技能栏垂直分离")
		_check(reference_layout["time"].has_area(), "墨玉方案常驻显示生存时间")
		_check(controls_rect.end.y < build_rect.position.y, "小视口操作提示与构筑栏不重叠")
		_check(layout["build"].size.y >= 32.0, "紧凑构筑栏为单行图标保留足够高度")
		if view == Vector2(1067.0, 600.0):
			_check(bool(layout.get("compact", false)), "1067×600 游戏视口切换紧凑 HUD，避免标准面板遮挡战场")
		if view == Vector2(640.0, 360.0):
			_check(bool(layout.get("ultra_compact", false)), "640×360 使用超紧凑 HUD")
		var touch: Dictionary = hud._touch_layout(view)
		var skill_center: Vector2 = touch["skill_center"]
		var heal_center: Vector2 = touch["heal_center"]
		_check(skill_center.x + float(touch["skill_radius"]) <= view.x, "小视口道术按钮完整显示")
		_check(heal_center.y + float(touch["heal_radius"]) <= view.y, "小视口治疗按钮完整显示")
		_check(heal_center.x < skill_center.x and absf(heal_center.y-skill_center.y)<=0.1,"双按钮左右排列")
		_check(skill_center.distance_to(heal_center)>float(touch["skill_hit_radius"])+float(touch["heal_hit_radius"]),"双按钮热区不交叠")

	hud.queue_free()

func _test_skill_art_assets() -> void:
	var atlas := load("res://assets/sprites/skill_art_atlas.svg") as Texture2D
	var cultivation_atlas := load("res://assets/sprites/element_cultivation_atlas.svg") as Texture2D
	var card_atlas := load("res://assets/sprites/skill_card_art_atlas.svg") as Texture2D
	var water_card_art := load("res://assets/sprites/water_cold_tide_card.svg") as Texture2D
	_check(atlas != null, "国风技能插画图集可加载")
	_check(cultivation_atlas != null, "六大元素修炼专属插画图集可加载")
	_check(card_atlas != null, "横向高细节技能卡插画图集可加载")
	_check(water_card_art != null, "寒潮阵专属高细节水冰漩涡插画可加载")
	if water_card_art != null:
		_check(water_card_art.get_size() == Vector2(640.0, 416.0), "寒潮阵插画使用 640×416 横向构图")
	if atlas != null:
		_check(atlas.get_size() == Vector2(768.0, 128.0), "六种技能插画共享 768×128 图集")
	if cultivation_atlas != null:
		_check(cultivation_atlas.get_size() == Vector2(768.0, 128.0), "六种元素修炼插画共享 768×128 图集")
	if card_atlas != null:
		_check(card_atlas.get_size() == Vector2(3840.0, 208.0), "十二种技能/修炼卡插画使用 3840×208 横向图集")
	var hud: Variant = HUD_SCRIPT.new()
	root.add_child(hud)
	_check(hud._uses_water_formation_card_art("water_array"), "旧寒潮阵图源仍可用")
	_check(hud._uses_water_formation_card_art("ice_array"), "旧冰魄阵图源仍可用")
	_check(hud._uses_water_formation_card_art("cold_relic"), "寒魄法器卡复用水冰主视觉")
	_check(not hud._uses_water_formation_card_art("fire_talisman"), "火符卡保持火系独立主视觉")
	_check(hud._skill_art_region("fire_talisman").position.x == 0.0, "火符使用专属插画帧")
	_check(hud._skill_art_region("thunder_talisman").position.x == 128.0, "雷符使用专属插画帧")
	_check(hud._skill_art_region("copper_coin_sword").position.x == 256.0, "铜钱剑使用独立武器插画帧")
	_check(hud._wood_icon_for("peachwood_sword") == hud.WOOD_SKILL_ICON, "青藤缚邪使用独立藤蔓插画")
	_check(hud._skill_art_region("water_array").position.x == 512.0, "水阵使用专属插画帧")
	_check(hud._skill_art_region("earth_formation").position.x == 640.0, "地刺使用专属插画帧")
	_check(hud._skill_card_art_region("fire_talisman").position.x == 0.0, "旧火符横向主视觉仍可用")
	_check(hud._skill_card_art_region("thunder_talisman").position.x == 320.0, "旧雷符横向主视觉仍可用")
	_check(hud._skill_card_art_region("copper_coin_sword").position.x == 640.0, "旧御剑横向主视觉仍可用")
	_check(hud._skill_card_art_region("peachwood_sword").size == Vector2.ZERO, "青藤卡不再读取旧剑图集")
	_check(hud._wood_icon_for("greenwood_guardian") == hud.WOOD_EVOLVED_ICON, "万藤锁魂使用独立进阶藤蔓插画")
	_check(hud._skill_card_art_region("body_jade").position.x == 2240.0, "护身玉佩使用灵玉主视觉")
	_check(hud._skill_card_art_region("water_array").position.x == 1280.0, "旧水阵横向主视觉仍可用")
	_check(hud._skill_card_art_region("earth_formation").position.x == 1600.0, "旧地刺横向主视觉仍可用")
	var card_svg_source := FileAccess.get_file_as_string("res://assets/sprites/skill_card_art_atlas.svg")
	var earth_start := card_svg_source.find('<g transform="translate(1600 0)">')
	var earth_end := card_svg_source.find('<g transform="translate(1920 0)">')
	var earth_art := card_svg_source.substr(earth_start, earth_end - earth_start) if earth_start >= 0 and earth_end > earth_start else ""
	_check(earth_art.contains("<title>土系地刺：多格裂地岩柱与石屑震波</title>"), "土系地刺插画明确表达多格裂地岩柱与石屑震波")
	_check(not earth_art.contains("#ef6529") and not earth_art.contains("#ffd16c"), "土系地刺插画不复用火系高饱和火焰配色")
	_check(hud._skill_card_art_region("cultivation_metal").position.x == 1920.0, "金系修炼卡有独立横向插画")
	_check(hud._skill_card_art_region("cultivation_thunder").position.x == 3520.0, "雷系修炼卡有独立横向插画")
	_check(hud._cultivation_art_region("cultivation_metal").position.x == 0.0, "金系修炼使用专属剑意插画")
	_check(hud._cultivation_art_region("cultivation_wood").position.x == 128.0, "木系修炼使用专属青木插画")
	_check(hud._cultivation_art_region("cultivation_water").position.x == 256.0, "水系修炼使用专属清泉插画")
	_check(hud._cultivation_art_region("cultivation_fire").position.x == 384.0, "火系修炼使用专属余烬插画")
	_check(hud._cultivation_art_region("cultivation_earth").position.x == 512.0, "土系修炼使用专属地脉插画")
	_check(hud._cultivation_art_region("cultivation_thunder").position.x == 640.0, "雷系修炼使用专属引雷插画")
	_check(hud.has_method("_center_text") and hud.has_method("_draw_wrapped_text"), "升级卡支持居中标题与多行技能说明")
	hud.queue_free()


func _test_painted_selection_cards() -> void:
	var main: Variant = MAIN_SCENE.instantiate()
	root.add_child(main)
	main.set_process(false)
	var hud: Variant = main.hud
	var atlas: Texture2D = hud.SKILL_SELECTION_PAINTED_ATLAS
	_check(atlas.get_size() == Vector2(1944, 848), "24张手绘卡图集尺寸与保护边正确")
	var image: Image = atlas.get_image()
	var unique_regions := {}
	var unique_pixels := {}
	var elements := ["metal", "wood", "water", "fire", "earth", "thunder"]
	for col in range(elements.size()):
		var element: String = elements[col]
		var definition: Dictionary = main.ELEMENT_DEFS[element]
		var skill: String = definition["skill_id"]
		var branches: Array = main.SKILL_BRANCHES[skill]
		var ids: Array[String] = [skill, skill + "_" + str(branches[0]["id"]), skill + "_" + str(branches[1]["id"]), str(definition["evolution_id"])]
		for row in range(ids.size()):
			var region: Rect2 = hud._skill_selection_art_region(ids[row])
			_check(region == Rect2(col * 324 + 2, row * 212 + 2, 320, 208), "%s 对应独立图集区域" % ids[row])
			if region.has_area():
				var art: Image = image.get_region(Rect2i(region))
				unique_regions[region] = true
				unique_pixels[hash(art.get_data())] = true
				_check(art.get_used_rect() == Rect2i(0, 0, 320, 208), "%s 不含透明空白或缺帧" % ids[row])
				_check(hud._skill_selection_accent(ids[row], "unused") == Color(hud.SKILL_SELECTION_COLORS[col]), "%s 保持系别边框配色" % ids[row])
		main.primary_element = element
		main.skills.clear()
		main.artifacts.clear()
		_check(main._skill_card(skill, "skill_acquire")["icon"] == ids[0], "基础卡使用基础插画")
		main.skills[skill] = {"level": 1, "branch": "", "evolved": ""}
		_check(main._skill_card(skill, "skill_level")["icon"] == ids[0], "未分支精进保持基础插画")
		for b in range(2):
			_check(main._branch_card(skill, branches[b])["icon"] == ids[b + 1], "分支卡使用正确分支插画")
			main.skills[skill] = {"level": 4, "branch": branches[b]["id"], "evolved": ""}
			_check(main._skill_card(skill, "skill_level")["icon"] == ids[b + 1], "分支精进保持选定分支插画")
		main.skills[skill]["level"] = 5
		main.artifacts[definition["artifact_id"]] = {"level": 1}
		var evolutions: Array = main._collect_evolution_candidates()
		_check(evolutions.size() == 1 and evolutions[0]["icon"] == ids[3] and evolutions[0]["id"] == "evolve_" + ids[3], "进化卡使用独立终极插画且保持原ID")
		main.level_cards.assign([main._branch_card(skill, branches[0]), main._branch_card(skill, branches[1]), main._branch_required_info_card(skill)])
		main.state = "level_up"
		await process_frame
		if not evolutions.is_empty():
			main.level_cards[0] = evolutions[0]
			await process_frame
	_check(unique_regions.size() == 24 and unique_pixels.size() == 24, "24张手绘插画无区域或像素重复")
	var supplement: Texture2D=hud.ARTIFACT_CULTIVATION_ICON_ATLAS
	var supplement_pixels: Image=supplement.get_image()
	var seen: Dictionary={}
	for col in range(elements.size()):
		var element: String=elements[col]
		var definition: Dictionary=main.ELEMENT_DEFS[element]
		for row in range(2):
			var id: String=str(definition["artifact_id"]) if row==0 else str(definition["icon"])
			var region: Rect2=hud._artifact_cultivation_icon_region(id)
			_check(region==Rect2(col*260+2,row*260+2,256,256),"补充插画独立区域："+id)
			seen[hash(supplement_pixels.get_region(Rect2i(region)).get_data())]=true
	_check(seen.size()==12 and supplement.get_size()==Vector2(1560,520),"12张正式补充插画无重复且尺寸正确")

	for icon in ["body_jade", "cold_relic", "sword_manual", "cultivation_metal", "cultivation_wood", "cultivation_water", "cultivation_fire", "cultivation_earth", "cultivation_thunder", "control_art", "vitality", ""]:
		_check(not hud._skill_selection_art_region(icon).has_area(), "%s 保留既有非技能插画路径" % icon)
	for view in [Vector2(1280, 720), Vector2(960, 540), Vector2(720, 1280), Vector2(640, 360)]:
		var layout: Dictionary = hud._level_up_layout(view)
		var scale: float = layout["scale"]
		for rect: Rect2 in layout["cards"]:
			var art: Rect2 = hud._selection_art_rect(rect,scale)
			var bounds := art.grow(-1.0)
			var fitted: Rect2 = hud._skill_selection_fit_rect(bounds)
			_check(art.encloses(fitted) and is_equal_approx(fitted.size.aspect(), 320.0 / 208.0), "%s 画幅适配保持比例且不越界" % str(view))
	main.queue_free()
	await process_frame


func _test_end_screen_layout() -> void:
	var hud: Variant = HUD_SCRIPT.new()
	root.add_child(hud)
	var view := Vector2(1280.0, 720.0)
	var panel: Rect2 = hud.end_panel_rect(view)
	_check(panel.has_point(Vector2(view.x * 0.5 - 150.0, view.y * 0.5 - 65.0)), "结算面板覆盖标题区域")
	_check(panel.has_point(Vector2(view.x * 0.5 - 145.0, view.y * 0.5 - 20.0)), "结算面板覆盖统计文字区域")
	_check(panel.has_point(Vector2(view.x * 0.5 - 120.0, view.y * 0.5 + 28.0)), "结算面板覆盖重新开始提示区域")
	hud.queue_free()


func _test_player() -> void:
	var player: Variant = PLAYER_SCRIPT.new()
	root.add_child(player)
	player.position = Vector2(100.0, 100.0)
	player.mobile_move = Vector2.RIGHT
	player.tick(0.1)
	_check(player.position.x > 100.0, "玩家触屏移动输入可驱动位移")
	_check(player.is_moving, "玩家移动时进入行走动画状态")
	_check(player.gait_phase > 0.0, "玩家移动时更新连续步态动画相位")
	var moving_speed: float = player.velocity.length()
	_check(moving_speed > 0.0 and moving_speed < player.move_speed, "玩家起步采用加速度过渡而非瞬间达到最高速度")
	player.mobile_move = Vector2.ZERO
	player.tick(0.02)
	_check(player.velocity.length() < moving_speed, "玩家松开输入后平滑减速而非瞬间停住")
	player.trigger_attack(Vector2.LEFT)
	_check(player.attack_pulse > 0.0 and player.facing.x < 0.0, "自动攻击触发短促转向/挥击反馈")

	player.hp = 100.0
	player.invuln_time = 0.0
	player.take_damage(20.0)
	_check(is_equal_approx(player.hp, 80.0), "玩家受伤正确扣除生命")
	player.take_damage(20.0)
	_check(is_equal_approx(player.hp, 80.0), "受击无敌窗口阻止连续伤害")
	player.heal(50.0)
	_check(is_equal_approx(player.hp, 100.0), "治疗不会超过最大生命")
	player.queue_free()


func _test_player_animation_frames() -> void:
	var player: Variant = PLAYER_SCRIPT.new()
	root.add_child(player)
	var frames: SpriteFrames = player.PLAYER_SPRITE_FRAMES
	var all_directional_frames_valid := true
	for direction in [Vector2.DOWN, Vector2.LEFT, Vector2.UP, Vector2.RIGHT]:
		player.facing = direction
		for state in ["idle", "walk", "cast", "hit", "attack"]:
			player.animation_state = state
			player.animation_frame_index = 0
			var name: String = player._sprite_animation_name()
			var expected: int = {"idle": 4, "walk": 8, "cast": 6, "hit": 3, "attack": 4}[state]
			_check(frames.has_animation(name) and frames.get_frame_count(name) == expected, "主角四向独立动画 " + name)
			var first_frame: Texture2D = player._current_animation_texture()
			player.animation_frame_index = expected - 1
			var last_frame: Texture2D = player._current_animation_texture()
			_check(first_frame != last_frame and first_frame == frames.get_frame_texture(name, 0) and last_frame == frames.get_frame_texture(name, expected - 1), "主角动作选择实际对应帧：" + name)
			for frame_index in range(expected):
				if frames.get_frame_texture(name, frame_index).get_size() != Vector2(192.0, 192.0):
					all_directional_frames_valid = false
	_check(all_directional_frames_valid, "主角所有方向动作采用统一192×192透明帧")
	player.animation_state = "death"
	_check(frames.get_frame_count("death") == 6 and not frames.get_animation_loop("death"), "主角新六帧真实倒地动画非循环")
	var walker_size: Vector2 = ENEMY_SCRIPT.WALKER_DRAW_SIZE
	_check(player.PLAYER_DRAW_SIZE.x < walker_size.x and player.PLAYER_DRAW_SIZE.y < walker_size.y, "主角绘制尺寸略小于普通行尸")
	_check(player.PLAYER_WALK_DRAW_SIZE == player.PLAYER_DRAW_SIZE, "待机与行走尺寸完全一致，切换时不缩放跳变")
	_check(player.PLAYER_ATTACK_FRAMES.size() == 4, "主角旧攻击节奏槽保留兼容")
	_check(player.PLAYER_CAST_FRAMES.size() == 6 and player.CAST_DURATION >= 0.38, "主角技能施放状态具有独立六段动作节奏")
	_check(player.CAST_TALISMAN_REACH <= 8.0, "施法符纸限制在手部附近，不再绘制从身体伸出的长臂火把")
	_check(player.PLAYER_HIT_FRAMES.size() == 3, "主角受击状态保持 3 帧节奏")
	_check(player.PLAYER_DEATH_FRAMES.size() == 6, "主角倒地状态保留 6 帧节奏")
	var all_frames_load := true
	for legacy_frames in [player.PLAYER_IDLE_FRAMES, player.PLAYER_ATTACK_FRAMES, player.PLAYER_HIT_FRAMES, player.PLAYER_DEATH_FRAMES]:
		for texture in legacy_frames:
			if texture == null or texture.get_width() <= 0 or texture.get_height() <= 0:
				all_frames_load = false
	_check(all_frames_load and all_directional_frames_valid, "主角旧回退资源与新四向动作均可加载")
	player.facing = Vector2.DOWN
	player.animation_state = "idle"
	player.animation_frame_index = 0
	player.animation_frame_elapsed = 0.0
	player.is_moving = true
	player.velocity = Vector2.RIGHT * player.move_speed
	var fast_walk_frame_duration: float = player._animation_frame_duration("walk")
	player.velocity = Vector2.RIGHT * player.move_speed * 0.5
	var slow_walk_frame_duration: float = player._animation_frame_duration("walk")
	_check(fast_walk_frame_duration < slow_walk_frame_duration, "行走帧播放速度随移动速度变化")
	player.velocity = Vector2.RIGHT * player.move_speed
	player._update_animation(0.01)
	_check(player.animation_state == "walk", "移动输入切换到四向逐帧行走动画")
	player._update_animation(0.08)
	_check(player.animation_frame_index == 1, "八帧行走动画在最高移动速度下与步态周期同步")
	player.trigger_attack(Vector2.RIGHT)
	player._update_animation(0.01)
	_check(player.animation_state == "cast" and player.cast_animation_timer > 0.0, "自动攻击触发独立施法动作状态")
	_check(player.facing == Vector2.RIGHT, "施法动作锁定释放方向，避免移动中朝向跳变")
	player.invuln_time = 0.0
	player.take_damage(1.0)
	player._update_animation(0.01)
	_check(player.animation_state == "hit", "受到伤害后播放独立受击动画")
	player.hp = 0.0
	player._update_animation(0.01)
	_check(player.animation_state == "death", "生命归零后切换到一次性倒地动画")
	player._update_animation(1.0)
	_check(player.animation_frame_index == player.PLAYER_DEATH_FRAMES.size() - 1, "倒地动画结束后停留在最后一帧")
	player.queue_free()


func _test_enemy_variants() -> void:
	var walker: Variant = ENEMY_SCRIPT.new()
	root.add_child(walker)
	walker.setup("walker")
	_check(is_equal_approx(walker.max_hp, 34.0), "行尸基础属性正确")
	var old_x: float = walker.position.x
	walker.tick(0.05, Vector2(100.0, 0.0), Vector2.ZERO)
	_check(walker.position.x > old_x, "普通敌人会追踪玩家")
	_check(walker.velocity.length() < walker.move_speed, "普通敌人起步采用加速度过渡")
	walker.tick(0.45, Vector2(100.0, 0.0), Vector2.ZERO)
	_check(walker.gait_phase > 0.0, "普通敌人追踪时更新连续步态动画")
	_check(walker.footstep_flash > 0.0, "普通敌人移动时产生交替步态反馈")
	walker.queue_free()

	var jumper: Variant = ENEMY_SCRIPT.new()
	root.add_child(jumper)
	jumper.setup("jumper")
	_check(jumper.move_speed > 100.0 and jumper.contact_damage == 10.0, "跳僵具备独立速度和伤害")
	jumper.queue_free()

	var armored: Variant = ENEMY_SCRIPT.new()
	root.add_child(armored)
	armored.setup("armored")
	_check(armored.max_hp > 2.0 * 34.0, "铁甲尸具有更高生命值")
	armored.queue_free()

	var boss: Variant = ENEMY_SCRIPT.new()
	root.add_child(boss)
	boss.setup("boss")
	boss.apply_slow(2.0, 0.35)
	_check(boss.is_boss and boss.max_hp >= 1000.0, "尸王具备 Boss 标识和独立生命值")
	_check(is_equal_approx(boss.slow_multiplier, 0.72), "Boss 对减速效果具有抗性")
	_check(is_equal_approx(boss.slow_timer, 0.7), "Boss 减速持续时间受到抗性缩短")
	boss.hp = boss.max_hp * 0.5
	boss.tick(0.016, Vector2(180.0, 0.0), Vector2.ZERO)
	_check(boss.boss_phase == 2 and boss.boss_action == "phase_shift", "尸王生命降至一半后进入暴走转阶段")
	boss.boss_phase = 1
	boss.hp = boss.max_hp
	boss.boss_action = "slam_windup"
	boss.boss_action_timer = 0.01
	boss.tick(0.02, Vector2(180.0, 0.0), Vector2.ZERO)
	_check(boss.boss_attack_event == "slam", "尸王震地预警结束后触发攻击事件")
	boss.queue_free()


func _test_xp_orb() -> void:
	var orb: Variant = XP_ORB_SCRIPT.new()
	root.add_child(orb)
	orb.setup(1)
	orb.position = Vector2.ZERO
	_check(orb.tick(0.016, Vector2.ZERO, 92.0), "玩家接触灵气球时可拾取")
	orb.queue_free()


func _has_skill_effect(main: Variant, effect_kind: String) -> bool:
	for effect in main.skill_effects:
		if str(effect.get("kind", "")) == effect_kind:
			return true
	return false



func _test_combat_visuals(main: Variant) -> void:
	var projectile_visual: Variant = PROJECTILE_SCRIPT.new()
	root.add_child(projectile_visual)
	projectile_visual.setup(null, 1.0, "fire_talisman")
	projectile_visual._record_trail_point(Vector2.ZERO)
	projectile_visual._record_trail_point(Vector2(12.0, 0.0))
	_check(projectile_visual.trail_history.size() == 2, "投射物飞行时采样并保留连续轨迹点")
	_check(projectile_visual.PROJECTILE_VISUAL_SCALE < 1.0 and projectile_visual.PROJECTILE_VISUAL_SCALE > 0.8 and projectile_visual.MAX_TRAIL_POINTS >= 4, "投射物主体缩至角色尺寸的克制比例并保留多帧拖尾")
	_check(projectile_visual.DEFAULT_MAX_TRAVEL_DISTANCE > 0.0, "所有投射物具有默认最大飞行距离")
	var sword_image: Image = PROJECTILE_SCRIPT.METAL_SWORD_TEXTURE.get_image()
	var slash_image: Image = main.METAL_VFX_SCRIPT.IMPACT_TEXTURE.get_image()
	_check(sword_image.get_pixel(0, 0).a < 0.05 and sword_image.get_pixel(48, 15).a > 0.8, "金系飞剑贴图透明背景且铜钱剑实体可见")
	_check(slash_image.get_pixel(0, 0).a < 0.05, "金系斩击贴图无不透明边缘背景")
	main._spawn_skill_effect("metal_impact", Vector2(320.0, 260.0), 25.0, 0.18, 0.47)
	var sampled_slash: Dictionary = main.skill_effects[main.skill_effects.size() - 1]
	_check(is_equal_approx(float(sampled_slash.get("angle", -99.0)), 0.47), "金系斩击方向作为纯视觉属性保留，不影响伤害判定")
	main.skill_effects.pop_back()
	projectile_visual.queue_free()

	var range_projectile: Variant = PROJECTILE_SCRIPT.new()
	root.add_child(range_projectile)
	range_projectile.setup(null, 1.0, "copper_coin_sword")
	range_projectile.behavior = "pierce"
	range_projectile.travel_direction = Vector2.RIGHT
	range_projectile.position = Vector2.ZERO
	range_projectile.max_travel_distance = 32.0
	range_projectile.speed = 1000.0
	range_projectile.tick(0.1, [])
	_check(not range_projectile.alive and is_equal_approx(range_projectile.position.x, 32.0), "贯穿投射物达到最大飞行距离后停止，不会无限向外飞行")
	range_projectile.queue_free()
	var temp_enemy: Variant = ENEMY_SCRIPT.new()
	temp_enemy.setup("walker")
	temp_enemy.position = main.player.position + Vector2(50.0, 0.0)
	main.add_child(temp_enemy)
	main.enemies.append(temp_enemy)
	var splash_enemy: Variant = ENEMY_SCRIPT.new()
	splash_enemy.setup("walker")
	splash_enemy.position = main.player.position + Vector2(80.0, 0.0)
	main.add_child(splash_enemy)
	main.enemies.append(splash_enemy)
	_test_combat_ranges(main, temp_enemy, splash_enemy)
	main.skills.clear()
	main.skills["fire_talisman"] = {"level": 1, "branch": "", "evolved": ""}
	main.fire_zone_timer = 0.01
	main.fire_zones.clear()
	main._tick_fire_zones(0.02)
	_check(main.fire_zones.size() == 1, "火符按固定间隔自动生成持续火焰区域")
	_check(main.has_method("_draw_fire_zones") and is_instance_valid(main.fire_water_ground_vfx_layer), "火场与寒潮水域拥有独立的持续效果绘制层")
	var fire_cells: PackedVector2Array = main._ground_effect_cells("fire")
	var field_vfx = main.FIRE_FIELD_VFX_SCRIPT
	_check(fire_cells.is_empty() and field_vfx.EVOLVED_FLOW.get_size()==Vector2(1560,1300),"八符火海30帧图集，不再加载旧双层火场")
	var evolved_pixels: Image=field_vfx.EVOLVED_FLOW.get_image()
	var evolved_prev: Image=null
	for i in range(30):
		var region: Rect2=field_vfx.evolved_frame_region(i)
		var im: Image=evolved_pixels.get_region(Rect2i(region))
		_check(Rect2(Vector2.ZERO,field_vfx.EVOLVED_FLOW.get_size()).encloses(region) and im.get_used_rect().has_area() and im.get_pixel(0,0).a<0.025,"八符帧%d合法透明"%i)
		if evolved_prev!=null:
			_check(im.get_data()!=evolved_prev.get_data(),"八符帧%d非静态重复"%i)
		evolved_prev=im
		if i>=10:
			var inside:=0
			var covered:=0
			var core:=0
			var core_covered:=0
			var outside:=0
			var blue:=0
			for y in range(1,256,4):
				for x in range(1,256,4):
					var px:=im.get_pixel(x,y)
					var r:=Vector2(x-127.5,y-127.5).length()*2.44/256.0
					if r<=1.0:
						inside+=1
						if px.a>0.1: covered+=1
					if r<=0.85:
						core+=1
						if px.a>0.45: core_covered+=1
					if r>1.24 and px.a>0.05: outside+=1
					if px.a>0.12 and px.b>px.r+0.05: blue+=1
			_check(float(covered)/float(inside)>=0.84 and float(core_covered)/float(core)>=0.95 and outside==0 and blue==0,"八符循环帧%d覆盖伤害范围、核心充分燃烧且无蓝幕"%i)
	var evolved_timeline:=true
	for i in range(10):
		evolved_timeline=evolved_timeline and field_vfx.evolved_frame_index((float(i)+0.1)/12.0)==i
	for i in range(41):
		evolved_timeline=evolved_timeline and field_vfx.evolved_frame_index(field_vfx.EVOLVED_INTRO_DURATION+(float(i)+0.1)/12.0)==10+i%20
	_check(evolved_timeline,"八符起阵0.833秒完整引火，随后20帧稳定循环")
	_check(field_vfx.BASIC_FLOW.get_size()==Vector2(1560,1040),"Flow基础火海24帧有限图集")
	var basic_pixels: Image=field_vfx.BASIC_FLOW.get_image()
	var basic_prev: Image=null
	for i in range(24):
		var region: Rect2=field_vfx.basic_frame_region(i)
		var im: Image=basic_pixels.get_region(Rect2i(region))
		_check(Rect2(Vector2.ZERO,field_vfx.BASIC_FLOW.get_size()).encloses(region) and im.get_used_rect().has_area() and im.get_pixel(0,0).a<0.025,"Flow基础火海帧%d合法透明"%i)
		if basic_prev!=null:
			_check(im.get_data()!=basic_prev.get_data(),"Flow基础火海帧%d非静态重复"%i)
		basic_prev=im
		if i>=4:
			var inside:=0
			var covered:=0
			var outside:=0
			var blue:=0
			for y in range(1,256,4):
				for x in range(1,256,4):
					var px:=im.get_pixel(x,y)
					var r:=Vector2(x-127.5,y-127.5).length()*2.44/256.0
					if r<=1.0:
						inside+=1
						if px.a>0.1: covered+=1
					if r>1.24 and px.a>0.05: outside+=1
					if px.a>0.12 and px.b>px.r+0.05: blue+=1
			_check(float(covered)/float(inside)>=0.90 and outside==0 and blue==0,"Flow循环帧%d覆盖有效范围且无蓝幕残留"%i)
	var timeline_ok:=true
	for i in range(4):
		timeline_ok=timeline_ok and field_vfx.basic_frame_index((float(i)+0.1)/16.0,-13)==i
	for i in range(41):
		timeline_ok=timeline_ok and field_vfx.basic_frame_index(0.25+(float(i)+0.1)/12.0,-13)==4+posmod(i-13,20)
	_check(timeline_ok and field_vfx.basic_frame_index(0.25,0)==4,"Flow点燃0.25秒后稳定错相循环，不改变伤害时间轴")
	_check(not main.fire_zones[0]["evolved_visual"] and not main.fire_zones[0].has("visual_clusters"), "普通火场只绘制连片火海")
	var base_rect: Rect2 = field_vfx.field_rect(Vector2(100.0, 200.0), 78.0)
	_check(base_rect.get_center().is_equal_approx(Vector2(100.0, 200.0)) and is_equal_approx(base_rect.size.x,78.0*2.44),"两种火海保持真实伤害中心")
	var water_cells: PackedVector2Array = main._ground_effect_cells("water")
	var earth_cells: PackedVector2Array = main._ground_effect_cells("earth")
	var water_vfx = main.FIRE_WATER_VFX_SCRIPT
	_check(water_cells.is_empty() and water_vfx.BASIC_WATER_FLOW.get_size() == Vector2(1952, 976) and water_vfx.WATER_FIELD.get_size() == Vector2(512, 512), "寒潮Flow图集与进阶独立旋涡素材均可加载")
	var water_rect: Rect2 = water_vfx.water_field_rect(Vector2(102.0, 211.0), 85.0)
	var ice_rect: Rect2 = water_vfx.water_field_rect(water_rect.get_center(), 85.0, true)
	_check(water_rect.get_center().is_equal_approx(Vector2(102.0, 211.0)) and ice_rect.get_center().is_equal_approx(water_rect.get_center()) and ice_rect.size.x < water_rect.size.x, "旋涡和冰晶共用真实伤害中心")
	_check(water_vfx.water_flow_spin(0.5, 0.2) > water_vfx.water_flow_spin(0.5, 0.8) and water_vfx.water_flow_spin(0.0, 0.2) == 0.0, "旋涡内圈速度比外圈快而非整图刚体旋转")
	var flow: Image = water_vfx.WATER_FIELD.get_image()
	var clear := 0
	var visible := 0
	var translucent := 0
	var outer := 0
	var sectors := {}
	for y in range(1, 512, 4):
		for x in range(1, 512, 4):
			var position := Vector2(x - 255.5, y - 255.5)
			var r: float = position.length() * water_vfx.WATER_FIELD_DIAMETER / 512.0
			var a := flow.get_pixel(x, y).a
			if r < 0.95:
				if a < 0.10:
					clear += 1
				else:
					visible += 1
					if a < 0.67:
						translucent += 1
					if r > 0.55:
						sectors[int(floor(fposmod(position.angle(), TAU) / (TAU / 8.0)))] = true
			elif r > 1.23 and a > 0.04:
				outer += 1
	_check(visible > clear and clear > 100 and sectors.size() == 8, "旋涡全方向有流体及自然断开的水纹间隙")
	_check(float(translucent) / maxf(float(visible), 1.0) > 0.80 and outer == 0 and flow.get_pixel(0, 0).a < 0.02, "水谷透明、外围无规则底板")
	var spray_a: Dictionary = water_vfx.spray_sample(Vector2(10, 20), 85.0, 0.35, 2)
	var spray_b: Dictionary = water_vfx.spray_sample(Vector2(10, 20), 85.0, 0.45, 2)
	_check(Vector2(spray_a["point"]) != Vector2(spray_b["point"]) and Vector2(spray_a["point"]).y <= Vector2(spray_a["ground"]).y and Vector2(spray_a["ground"]).distance_to(Vector2(10, 20)) < 85.0, "水滴沿旋流轨迹移动并有离地高度")
	var ice_texture: Texture2D = water_vfx.ICE_FIELD
	var ice_coverage: Array[float] = []
	var ice_pixels := ice_texture.get_image()
	for index in range(8):
		var current := ice_pixels.get_region(Rect2i(water_vfx.frame_region(index)))
		var inside := 0
		var covered := 0
		for y in range(1, 192, 3):
			for x in range(1, 192, 3):
				if Vector2(x - 95.5, y - 95.5).length() * water_vfx.ICE_OVERLAY_DIAMETER / 192.0 < 1.0:
					inside += 1
					if current.get_pixel(x, y).a > 0.1:
						covered += 1
		var coverage := float(covered) / float(inside)
		ice_coverage.append(coverage)
		_check(coverage > 0.005 and coverage < 0.25, "冰晶第%d帧仅局部晶簇及霜纹" % index)
	_check(ice_coverage[4] > ice_coverage[0] * 3.0 and ice_coverage[7] < ice_coverage[4], "冰晶经历凝结、增强与消散的独立动画")
	# Exercise real pooled material/sprite lifecycle with two simultaneous fields.
	var ground = main.fire_water_ground_vfx_layer
	var effects_before: Array[Dictionary] = main.skill_effects.duplicate(true)
	main.skill_effects.clear()
	main._spawn_skill_effect("water_field", Vector2(90, 100), 85.0, 1.15)
	main._spawn_skill_effect("ice_field", Vector2(240, 200), 133.0, 1.15)
	main._tick_skill_effects(0.3)
	var slot_a: Sprite2D = ground._water_slots[0]
	var slot_b: Sprite2D = ground._water_slots[1]
	var ice_a: Sprite2D = slot_a.get_meta("ice")
	var ice_b: Sprite2D = slot_b.get_meta("ice")
	_check(slot_a.visible and slot_b.visible and not ice_a.visible and ice_b.visible and slot_a.position == Vector2(90, 100) and slot_b.position == Vector2(240, 200), "普通Flow和冰魄旋涡可同时显示且冰晶仅进阶分支可见")
	_check(slot_a.material == main.manor.ground_mask_material and slot_a.texture == water_vfx.BASIC_WATER_FLOW and slot_a.region_enabled and slot_a.region_rect == water_vfx.basic_flow_region(water_vfx.basic_flow_frame_index(0.3/1.15)) and not slot_b.region_enabled and slot_b.texture == water_vfx.WATER_FIELD and is_equal_approx(float(slot_b.material.get_shader_parameter("age")), 0.3) and float(slot_b.material.get_shader_parameter("frozen")) == 1.0, "基础Flow正确帧及建筑遮罩，进阶保留独立流速和色调")
	main._tick_skill_effects(1.2)
	_check(not slot_a.visible and not slot_b.visible and not ice_b.visible, "持续水系过期后隐藏所有水流与冰晶")
	main._spawn_skill_effect("water_field", Vector2(330, 420), 85.0, 1.15)
	_check(ground._water_slots[0] == slot_a and slot_a.position == Vector2(330, 420) and not ice_a.visible, "水域池复用且无旧特效残留")
	# Reuse the same slot for ice, then basic again: no stale region, mask or opacity.
	main.skill_effects.clear()
	main._spawn_skill_effect("ice_field", Vector2(330, 420), 85.0, 1.15)
	_check(ground._water_slots[0] == slot_a and not slot_a.region_enabled and ice_a.visible and slot_a.texture == water_vfx.WATER_FIELD and slot_a.material == slot_a.get_meta("vortex_material"), "基础槽切回冰魄时无Flow区域或材质残留")
	main.skill_effects.clear()
	main._spawn_skill_effect("water_field", Vector2(330, 420), 85.0, 1.15)
	main._tick_skill_effects(1.08)
	_check(slot_a.region_enabled and not ice_a.visible and slot_a.modulate.a < 0.3 and slot_a.material == main.manor.ground_mask_material, "复用基础槽渐隐只影响视觉，冰晶关闭")
	_check(water_vfx.basic_flow_frame_index(0.0) == 0 and water_vfx.basic_flow_frame_index(1.0) == 31 and water_vfx.basic_flow_alpha(0.5) == 1.0 and water_vfx.basic_flow_alpha(1.0) == 0.0, "基础Flow单次顺播0至31帧，末段自然渐隐")
	var water_atlas: Image = water_vfx.BASIC_WATER_FLOW.get_image()
	for i in range(32):
		var region: Rect2 = water_vfx.basic_flow_region(i)
		var frame: Image = water_atlas.get_region(Rect2i(region))
		var safe := Rect2(Vector2.ZERO, water_vfx.BASIC_WATER_FLOW.get_size()).encloses(region)
		var opaque := 0
		for y in range(0, 240, 4):
			for x in range(0, 240, 4):
				var px := frame.get_pixel(x,y)
				var r := Vector2(x-119.5,y-119.5).length()*2.48/240.0
				if px.a > 0.06:
					opaque += 1
					safe = safe and r <= 1.24 and px.r <= px.g + 0.10 and not (px.r > px.g + 0.07 and px.b > px.g + 0.10)
		_check(safe and opaque > 10, "基础Flow帧%d有效、无明显品红残留及越界像素" % i)
	main.skill_effects = effects_before
	main._queue_element_vfx_redraw()
	var terrain = main.EARTH_THUNDER_VFX_SCRIPT
	var earth_points: PackedVector2Array = terrain.earth_clusters(Vector2(90, 100), 100.0)
	_check(earth_points.size() == 5 and earth_points == terrain.earth_clusters(Vector2(90, 100), 100.0), "地裂预警和岩刺爆发采用一致的五处自然分布点")
	var cluster_radius_ok := true
	for point in earth_points:
		cluster_radius_ok = cluster_radius_ok and point.distance_to(Vector2(90, 100)) < 100.0
	_check(cluster_radius_ok, "土系所有岩刺的接地点位于原判定范围内")
	_check(earth_cells.is_empty(), "土系地刺改用自然多裂纹与岩刺贴图，不使用平铺格子")
	_check(main.AUTO_SKILL_DEFS.has("earth_formation") and main.AUTO_SKILL_DEFS["earth_formation"].get("name", "") == "地刺", "土系保留内部技能 ID 并将显示名称调整为地刺")
	_check(main.has_method("_draw_support_array"), "通用辅助阵拥有独立的金色几何阵纹绘制器")
	var hp_before_zone: float = temp_enemy.hp
	main._tick_fire_zones(0.3)
	_check(temp_enemy.hp < hp_before_zone, "持续火焰区域周期性灼烧范围内敌人")
	for old_projectile in main.projectiles:
		old_projectile.queue_free()
	main.projectiles.clear()
	main.skills.clear()
	main.skills["fire_talisman"] = {"level": 1, "branch": "", "evolved": ""}
	temp_enemy.hp = temp_enemy.max_hp
	splash_enemy.hp = splash_enemy.max_hp
	main._cast_auto_skill("fire_talisman", temp_enemy)
	_check(main.projectiles.size() == 1, "火符释放独立火球弹体")
	_check(main.player.cast_element == "fire", "火符触发主角通用施法动作并使用火系聚气表现")
	if not main.projectiles.is_empty():
		main.projectiles[0].speed = 10000.0
		main._tick_projectiles(0.1)
	_check(temp_enemy.hp < temp_enemy.max_hp, "火球命中主目标并结算直击伤害")
	_check(splash_enemy.hp < splash_enemy.max_hp, "火球爆炸会对范围内其他敌人造成溅射伤害")
	_check(main.skill_effects.size() > 0, "火球命中后生成爆燃/蒸汽特效")
	for old_projectile in main.projectiles:
		old_projectile.queue_free()
	main.projectiles.clear()
	main.skills.clear()
	main.skills["water_array"] = {"level": 1, "branch": "", "evolved": ""}
	temp_enemy.hp = temp_enemy.max_hp
	splash_enemy.hp = splash_enemy.max_hp
	temp_enemy.wet_timer = 0.0
	splash_enemy.wet_timer = 0.0
	main._cast_auto_skill("water_array", temp_enemy)
	_check(main.projectiles.size() == 1, "寒潮阵先发射水球而非瞬间结算范围伤害")
	_check(main.player.cast_element == "water", "寒潮阵触发主角通用施法动作并使用水系聚气表现")
	_check(is_equal_approx(temp_enemy.hp, temp_enemy.max_hp), "水球飞行时不会提前造成伤害")
	if not main.projectiles.is_empty():
		main.projectiles[0].speed = 10000.0
		main._tick_projectiles(0.1)
	_check(temp_enemy.hp < temp_enemy.max_hp and splash_enemy.hp < splash_enemy.max_hp, "水球命中后对周围敌人造成范围伤害")
	_check(temp_enemy.wet_timer > 0.0 and splash_enemy.wet_timer > 0.0, "水花溅射对范围内敌人施加湿润状态")
	var saw_water_splash := false
	for effect in main.skill_effects:
		if str(effect.get("kind", "")) == "water_splash":
			saw_water_splash = true
	_check(not saw_water_splash, "水球命中后Flow包含起手爆发，不叠加旧基础水花")
	var saw_water_field := false
	var water_field_duration := 0.0
	for effect in main.skill_effects:
		if str(effect.get("kind", "")) == "water_field":
			saw_water_field = true
			water_field_duration = float(effect.get("duration", 0.0))
	_check(saw_water_field, "寒潮命中后留下独立的Flow爆发及消散视觉")
	_check(is_equal_approx(water_field_duration, main.WATER_FIELD_VISUAL_DURATION), "水域残留时长由独立视觉参数控制")
	var hp_after_water_impact: float = temp_enemy.hp
	main._tick_skill_effects(main.WATER_FIELD_VISUAL_DURATION)
	_check(is_equal_approx(temp_enemy.hp, hp_after_water_impact), "持续水域残留只负责视觉，不追加伤害结算")
	for old_projectile in main.projectiles:
		old_projectile.queue_free()
	main.projectiles.clear()
	main.skills.clear()
	main.skill_effects.clear()
	main.skills["thunder_talisman"] = {"level": 1, "branch": "chain", "evolved": ""}
	temp_enemy.hp = temp_enemy.max_hp
	splash_enemy.hp = splash_enemy.max_hp
	var projectiles_before_thunder: int = main.projectiles.size()
	main._cast_auto_skill("thunder_talisman", temp_enemy)
	_check(main.projectiles.size() == projectiles_before_thunder, "雷符采用瞬时雷击，不生成普通飞行弹体")
	_check(main.player.cast_element == "lightning", "雷系瞬时攻击也触发通用施法动作")
	_check(temp_enemy.hp < temp_enemy.max_hp, "瞬时主雷击命中首个目标并造成伤害")
	var sky_count := 0
	var saw_primary_sky := false
	var saw_delayed_chain := false
	var saw_hand_arc := false
	var expected_hand_origin: Vector2 = main.player.cast_hand_world_position((temp_enemy.position - main.player.position).normalized())
	for effect in main.skill_effects:
		if bool(effect.get("sky_strike", false)):
			sky_count += 1
			var sky_origin: Vector2 = effect["from"]
			var sky_target: Vector2 = effect["to"]
			saw_primary_sky = sky_origin.y < sky_target.y - 170.0 and absf(sky_origin.x - sky_target.x) < 0.1 and sky_target.distance_to(temp_enemy.position) < 0.1 and effect.has("ground_position")
		if str(effect.get("kind", "")) != "lightning_chain":
			continue
		var arc_origin: Vector2 = effect.get("from", Vector2.ZERO)
		var arc_target: Vector2 = effect.get("to", Vector2.ZERO)
		if arc_origin.distance_to(expected_hand_origin) < 0.1:
			saw_hand_arc = true
		if arc_origin.distance_to(temp_enemy.position) < 0.1 and arc_target.distance_to(splash_enemy.position) < 0.1 and float(effect.get("delay", 0.0)) > 0.0:
			saw_delayed_chain = true
	_check(sky_count == 1 and saw_primary_sky and not saw_hand_arc, "普通雷符仅主雷从空中劈向实际命中目标，不从玩家手部发射")
	_check(saw_delayed_chain and splash_enemy.hp < splash_enemy.max_hp, "连锁雷击立即结算实际伤害，仅显示错峰电弧")
	_check(main.player.cast_element == "lightning", "雷符触发主角通用施法动作并使用雷系聚气表现")

	# Metal's pierce branch must physically pass through a second enemy, not jump to a nearby target.
	for old_projectile in main.projectiles:
		old_projectile.queue_free()
	main.projectiles.clear()
	main.skills.clear()
	main.skills["copper_coin_sword"] = {"level": 3, "branch": "pierce", "evolved": ""}
	temp_enemy.position = main.player.position + Vector2(50.0, 0.0)
	splash_enemy.position = main.player.position + Vector2(80.0, 0.0)
	temp_enemy.hp = temp_enemy.max_hp
	splash_enemy.hp = splash_enemy.max_hp
	main._cast_auto_skill("copper_coin_sword", temp_enemy)
	_check(main.player.cast_element == "metal", "铜钱剑触发主角通用施法动作并使用金系聚气表现")
	_check(main.projectiles.size() == 1 and main.projectiles[0].behavior == "pierce", "铜钱剑贯穿分支启用直线穿透行为")
	if not main.projectiles.is_empty():
		main._tick_projectiles(0.1)
		_check(temp_enemy.hp < temp_enemy.max_hp, "铜钱剑贯穿首个目标")
		main._tick_projectiles(0.1)
	_check(splash_enemy.hp < splash_enemy.max_hp, "铜钱剑沿原始直线穿透并命中第二个目标")

	# Returning sword follows a shallow arc back to the player and can strike a different enemy.
	for old_projectile in main.projectiles:
		old_projectile.queue_free()
	main.projectiles.clear()
	main.skills.clear()
	main.skills["copper_coin_sword"] = {"level": 3, "branch": "return", "evolved": ""}
	temp_enemy.position = main.player.position + Vector2(50.0, 0.0)
	splash_enemy.position = main.player.position + Vector2(25.0, -25.0)
	temp_enemy.hp = temp_enemy.max_hp
	splash_enemy.hp = splash_enemy.max_hp
	main._cast_auto_skill("copper_coin_sword", temp_enemy)
	if not main.projectiles.is_empty():
		main._tick_projectiles(0.1)
		_check(main.projectiles.size() == 1 and main.projectiles[0].is_returning, "铜钱剑命中后进入回旋返程")
		main._tick_projectiles(0.1)
	_check(splash_enemy.hp < splash_enemy.max_hp, "回旋返程沿弧线命中另一名敌人")

	# Wood uses delayed physical vines, not projectiles.
	for old_projectile in main.projectiles:
		old_projectile.queue_free()
	main.projectiles.clear()
	main.wood_vines.clear()
	main.skills.clear()
	main.skills["peachwood_sword"] = {"level": 3, "branch": "chase", "evolved": ""}
	temp_enemy.position = main.player.position + Vector2(50.0, 0.0)
	splash_enemy.position = main.player.position + Vector2(80.0, 0.0)
	temp_enemy.hp = temp_enemy.max_hp
	splash_enemy.hp = splash_enemy.max_hp
	main._cast_auto_skill("peachwood_sword", temp_enemy)
	_check(main.wood_vines.size() == 2 and main.projectiles.is_empty(), "蔓生只生成两条独立追踪藤蔓，不生成飞剑")
	_check(temp_enemy.hp == temp_enemy.max_hp and splash_enemy.hp == splash_enemy.max_hp, "青藤生长期间不提前结算伤害")
	var cast_origin: Vector2 = main.wood_vines[0]["cast_origin"]
	var old_foot: Vector2 = main.wood_vines[0]["foot"]
	temp_enemy.position += Vector2(12, 15)
	main._tick_wood_vines(0.05)
	_check(main.wood_vines[0]["cast_origin"] == cast_origin and main.wood_vines[0]["foot"].is_equal_approx(old_foot + Vector2(12, 15)), "目标脚下根点追踪移动目标，施法原点仅用于范围检查")
	main._tick_wood_vines(0.35)
	_check(temp_enemy.hp == temp_enemy.max_hp and splash_enemy.hp == splash_enemy.max_hp, "枝条成熟前不结算伤害")
	main._tick_wood_vines(0.12)
	_check(temp_enemy.hp < temp_enemy.max_hp and splash_enemy.hp < splash_enemy.max_hp, "蔓生触达两名不同敌人后分别伤害")
	_check(temp_enemy.wood_bind_timer > 0.0 and temp_enemy.freeze_timer == 0.0, "青藤施加独立缚足状态，不借用冰冻状态")
	var after_contact: float = temp_enemy.hp
	main._tick_wood_vines(0.35)
	_check(temp_enemy.hp < after_contact, "收紧后的第二段伤害确实执行")
	main._tick_wood_vines(1.0)
	main._tick_wood_vines(0.3)
	_check(main.wood_vines.is_empty(), "青藤结束后清理，避免永久残留")
	temp_enemy.wood_bind_timer = 0.0
	splash_enemy.wood_bind_timer = 0.0
	var boss = ENEMY_SCRIPT.new()
	boss.setup("boss")
	boss.boss_action = "charge"
	boss.apply_wood_bind(0.85)
	_check(boss.wood_bind_timer == 0.0 and boss.slow_timer > 0.0 and boss.boss_action == "charge", "尸王抗缚足且冲撞状态不中断")
	boss.free()

	# Earth first shows a ground warning; damage is applied only after the short wind-up.
	for old_projectile in main.projectiles:
		old_projectile.queue_free()
	main.projectiles.clear()
	main.skills.clear()
	main.skills["earth_formation"] = {"level": 1, "branch": "", "evolved": ""}
	temp_enemy.position = main.player.position + Vector2(50.0, 0.0)
	splash_enemy.position = main.player.position + Vector2(80.0, 0.0)
	temp_enemy.hp = temp_enemy.max_hp
	splash_enemy.hp = splash_enemy.max_hp
	main.pending_area_attacks.clear()
	main.skill_effects.clear()
	main._cast_auto_skill("earth_formation", temp_enemy)
	_check(main.pending_area_attacks.size() == 1 and is_equal_approx(temp_enemy.hp, temp_enemy.max_hp), "土系地刺先显示目标脚下自然裂纹预兆，不立即扣血")
	var saw_earth_telegraph := false
	for effect in main.skill_effects:
		if str(effect.get("kind", "")) == "earth_telegraph":
			saw_earth_telegraph = is_equal_approx(float(effect.get("duration", 0.0)), float(main.pending_area_attacks[0]["timer"])) and Vector2(effect["position"]).is_equal_approx(main.pending_area_attacks[0]["position"]) and is_equal_approx(float(effect["radius"]), float(main.pending_area_attacks[0]["radius"]))
	_check(saw_earth_telegraph, "土系地裂预兆时长、中心、半径与实际攻击一致")
	main._tick_pending_area_attacks(0.22)
	_check(temp_enemy.hp < temp_enemy.max_hp, "地刺预兆结束后岩刺爆发并结算伤害")
	var saw_earth_spike := false
	for effect in main.skill_effects:
		if str(effect.get("kind", "")) == "earth_spike":
			saw_earth_spike = true
	_check(saw_earth_spike, "地刺爆发时显示独立岩刺与碎石特效")
	var actual_earth_contacts := false
	for effect in main.skill_effects:
		if effect.get("kind", "") == "earth_hits":
			var points: PackedVector2Array = effect.get("points", PackedVector2Array())
			actual_earth_contacts = points.has(temp_enemy.position) and points.has(splash_enemy.position) and points.size() <= main.EARTH_THUNDER_VFX_SCRIPT.MAX_EARTH_HIT_SPRITES
	_check(actual_earth_contacts, "土系受击碎石仅在实际受损目标位置生成，且批次有上限")

	# Verify that every final evolution has its own visible signature and matching artifact feedback.
	for old_projectile in main.projectiles:
		old_projectile.queue_free()
	main.projectiles.clear()
	main.skills.clear()
	main.artifacts.clear()
	main.fire_zones.clear()
	main.pending_area_attacks.clear()
	main.skill_effects.clear()
	temp_enemy.position = main.player.position + Vector2(50.0, 0.0)
	splash_enemy.position = main.player.position + Vector2(80.0, 0.0)
	temp_enemy.hp = temp_enemy.max_hp
	temp_enemy.wet_timer = 0.0
	temp_enemy.burn_timer = 0.0
	main.skills["fire_talisman"] = {"level": 5, "branch": "flame", "evolved": "heavenfire_array"}
	main.artifacts["talisman_scroll"] = {"level": 1}
	main._cast_auto_skill("fire_talisman", temp_enemy)
	if not main.projectiles.is_empty():
		main.projectiles[0].speed = 10000.0
		main._tick_projectiles(0.1)
	_check(main.fire_zones.size() > 0 and _has_skill_effect(main, "heavenfire_impact") and _has_skill_effect(main, "talisman_seal"), "焚天符阵具有独立爆燃与符箓法器反馈")
	var saw_evolved_fire := false
	for zone in main.fire_zones:
		if bool(zone.get("evolved_visual", false)):
			saw_evolved_fire = zone.has("visual_seed") and not zone.has("visual_clusters")
	_check(saw_evolved_fire, "焚天符阵命中生成独立进化火场")

	for old_projectile in main.projectiles:
		old_projectile.queue_free()
	main.projectiles.clear()
	main.skills.clear()
	main.artifacts.clear()
	main.skills["thunder_talisman"] = {"level": 5, "branch": "chain", "evolved": "five_thunder"}
	main.artifacts["thunder_seal"] = {"level": 1}
	temp_enemy.hp = temp_enemy.max_hp
	main._cast_auto_skill("thunder_talisman", temp_enemy)
	_check(_has_skill_effect(main, "five_thunder") and _has_skill_effect(main, "thunder_seal"), "五雷敕令具有五雷主效与天雷法印反馈")
	# Isolate the target set so each staggered bolt corresponds to a real damage recipient.
	var saved_enemies: Array = main.enemies.duplicate()
	var saved_target_position: Vector2 = temp_enemy.position
	var saved_target_wet: float = temp_enemy.wet_timer
	var extra_targets: Array = []
	main.enemies.clear()
	temp_enemy.position = main.player.position + Vector2(100.0, 0.0)
	temp_enemy.hp = temp_enemy.max_hp
	temp_enemy.wet_timer = 0.0
	main.enemies.append(temp_enemy)
	for i in range(6):
		var candidate = ENEMY_SCRIPT.new()
		candidate.setup("walker")
		candidate.position = temp_enemy.position + Vector2(25.0 + float(i) * 9.0, 30.0)
		main.add_child(candidate)
		main.enemies.append(candidate)
		extra_targets.append(candidate)
	for wet in [false, true]:
		main.skill_effects.clear()
		temp_enemy.hp = temp_enemy.max_hp
		temp_enemy.wet_timer = 1.0 if wet else 0.0
		for candidate in extra_targets:
			candidate.hp = candidate.max_hp
		main._cast_thunder_strike(temp_enemy, 10.0, "chain", "five_thunder")
		var struck: Array = []
		var actual_hits := 0
		var sky_delays: Array = []
		var arc_count := 0
		for effect in main.skill_effects:
			if bool(effect.get("sky_strike", false)):
				var target_ref: WeakRef = effect["target_ref"]
				struck.append(target_ref.get_ref())
				sky_delays.append(effect["delay"])
			elif effect.get("kind", "") == "lightning_chain":
				arc_count += 1
		for candidate in extra_targets:
			if candidate.hp < candidate.max_hp:
				actual_hits += 1
				_check(struck.has(candidate) and is_equal_approx(candidate.max_hp - candidate.hp, 5.8), "进化落雷仅显示给实际受伤目标且不重复结算")
		var chain_limit := 5 if wet else 4
		_check(actual_hits == chain_limit and struck.size() == chain_limit + 1 and arc_count == chain_limit, "五雷敕令天雷次数与实际连锁目标上限一致（湿润:%s）" % wet)
		_check(sky_delays[0] == 0.0 and is_equal_approx(float(sky_delays[-1]), chain_limit * main.EARTH_THUNDER_VFX_SCRIPT.EVOLVED_STAGGER), "五雷逐目标错峰从天而降")
		_check(is_equal_approx(temp_enemy.max_hp - temp_enemy.hp, 13.5 if wet else 10.0) and temp_enemy.wet_timer == 0.0, "主雷击保留湿润增伤与消耗规则")
	for candidate in extra_targets:
		candidate.queue_free()
	main.enemies.assign(saved_enemies)
	temp_enemy.position = saved_target_position
	temp_enemy.wet_timer = saved_target_wet
	main.skill_effects.clear()

	for old_projectile in main.projectiles:
		old_projectile.queue_free()
	main.projectiles.clear()
	main.skills.clear()
	main.artifacts.clear()
	main.skills["copper_coin_sword"] = {"level": 5, "branch": "pierce", "evolved": "golden_sword_array"}
	main.artifacts["sword_manual"] = {"level": 1}
	temp_enemy.hp = temp_enemy.max_hp
	main._cast_auto_skill("copper_coin_sword", temp_enemy)
	if not main.projectiles.is_empty():
		main._tick_projectiles(0.1)
	_check(_has_skill_effect(main, "golden_sword_array") and _has_skill_effect(main, "sword_manual"), "金锋剑阵具有双剑气斩击与御剑诀反馈")

	for old_projectile in main.projectiles:
		old_projectile.queue_free()
	main.projectiles.clear()
	main.skills.clear()
	main.artifacts.clear()
	main.skills["peachwood_sword"] = {"level": 5, "branch": "guardian", "evolved": "greenwood_guardian"}
	main.artifacts["body_jade"] = {"level": 1}
	temp_enemy.hp = temp_enemy.max_hp
	main._cast_auto_skill("peachwood_sword", temp_enemy)
	_check(not main.wood_vines.is_empty() and bool(main.wood_vines[0]["evolved"]) and _has_skill_effect(main, "body_jade"), "万藤锁魂具有进阶动态藤蔓与护身玉反馈")
	_check(main.wood_vines.size() <= 4, "噬灵进化捕获目标数受限")
	main.wood_vines.clear()

	for old_projectile in main.projectiles:
		old_projectile.queue_free()
	main.projectiles.clear()
	main.skills.clear()
	main.artifacts.clear()
	main.skills["water_array"] = {"level": 5, "branch": "cold", "evolved": "ice_array"}
	main.artifacts["cold_relic"] = {"level": 1}
	temp_enemy.hp = temp_enemy.max_hp
	temp_enemy.freeze_timer = 0.0
	main._cast_auto_skill("water_array", temp_enemy)
	if not main.projectiles.is_empty():
		main.projectiles[0].speed = 10000.0
		main._tick_projectiles(0.1)
	_check(temp_enemy.freeze_timer > 0.0 and _has_skill_effect(main, "ice_splash") and _has_skill_effect(main, "ice_field") and _has_skill_effect(main, "cold_relic"), "冰魄阵实际冻结普通敌人并显示冰晶水域与寒魄法器反馈")

	for old_projectile in main.projectiles:
		old_projectile.queue_free()
	main.projectiles.clear()
	main.skills.clear()
	main.artifacts.clear()
	main.skills["earth_formation"] = {"level": 5, "branch": "mountain", "evolved": "earth_seal"}
	main.artifacts["formation_manual"] = {"level": 1}
	temp_enemy.hp = temp_enemy.max_hp
	main._cast_auto_skill("earth_formation", temp_enemy)
	main._tick_pending_area_attacks(0.22)
	_check(_has_skill_effect(main, "earth_seal") and _has_skill_effect(main, "formation_seal"), "镇岳神印具有地脉印记与阵法真解反馈")

	main.element_cultivation_levels = {"metal": 1, "wood": 1, "water": 1, "fire": 1, "earth": 1, "thunder": 1}
	for element_id in ["metal", "wood", "water", "fire", "earth", "thunder"]:
		main._spawn_cultivation_feedback(element_id, main.player.position, 24.0)
	var all_cultivation_feedback := true
	for element_id in ["metal", "wood", "water", "fire", "earth", "thunder"]:
		if not _has_skill_effect(main, "cultivation_" + element_id):
			all_cultivation_feedback = false
	_check(all_cultivation_feedback, "六系元素修炼均有独立的战斗内反馈")
	main.element_cultivation_levels = {"metal": 0, "wood": 0, "water": 0, "fire": 0, "earth": 0, "thunder": 0}


	main._spawn_chain_effect(Vector2.ZERO, Vector2(80.0, 0.0), 0.24)
	_check(str(main.skill_effects.back().get("kind", "")) == "lightning_chain", "雷符连锁伤害会生成可见的连接闪电")
	for old_projectile in main.projectiles:
		old_projectile.queue_free()
	main.projectiles.clear()
	main.fire_zones.clear()
	main.pending_area_attacks.clear()
	main.skill_effects.clear()
	main.skills.clear()
	main.artifacts.clear()
	main.enemies.erase(temp_enemy)
	main.enemies.erase(splash_enemy)
	temp_enemy.queue_free()
	splash_enemy.queue_free()

func _test_round_area_boundaries(main: Variant) -> void:
	var center := Vector2(810.0, 560.0)
	var radius := 97.0
	var helper = main.GROUND_AREA_VFX_SCRIPT
	var footprint: Rect2 = helper.diameter_rect(center, radius)
	_check(footprint.get_center() == center and footprint.size == Vector2.ONE * radius * 2.0, "共享圆形范围使用非零世界中心及真实直径")
	var scaled_footprint: Rect2 = helper.diameter_rect(center, radius + 34.0)
	_check(scaled_footprint.get_center() == center and scaled_footprint.size == Vector2.ONE * (radius + 34.0) * 2.0, "技能升级扩大圆形范围而不移动中心")
	var saved_enemies: Array = main.enemies
	var saved_skills: Dictionary = main.skills
	var saved_zones: Array[Dictionary] = main.fire_zones
	var saved_effects: Array[Dictionary] = main.skill_effects
	main.enemies = []
	main.skills = {}
	main.fire_zones = [] as Array[Dictionary]
	main.skill_effects = [] as Array[Dictionary]
	for i in range(8):
		var direction := Vector2.from_angle(TAU * i / 8.0)
		for offset in [-2.0, 2.0]:
			var dummy: Variant = ENEMY_SCRIPT.new()
			dummy.setup("walker")
			main.add_child(dummy)
			dummy.position = center + direction * (radius + offset)
			main.enemies.append(dummy)
	for kind in ["water_splash", "earth", "steam", "wood", "fire_zone"]:
		for dummy in main.enemies:
			dummy.hp = dummy.max_hp
		if kind == "fire_zone":
			main.fire_zones.append({"position": center, "radius": radius, "time": 3.0, "duration": 3.0, "tick_timer": 0.0, "damage": 1.0})
			main._tick_fire_zones(0.01)
		else:
			main._apply_area_damage(center, radius, 1.0, kind)
		var boundary_correct := true
		for i in range(main.enemies.size()):
			var dummy: Variant = main.enemies[i]
			boundary_correct = boundary_correct and ((dummy.hp < dummy.max_hp) == (i % 2 == 0))
		_check(boundary_correct, "%s 八个方向半径内受伤、半径外不受伤" % kind)
	for dummy in main.enemies:
		dummy.queue_free()
	main.enemies = saved_enemies
	main.skills = saved_skills
	main.fire_zones = saved_zones
	main.skill_effects = saved_effects


func _test_combat_ranges(main: Variant, temp_enemy: Variant, splash_enemy: Variant) -> void:
	var saved_enemies: Array = main.enemies.duplicate()
	var saved_target_position: Vector2 = temp_enemy.position
	var saved_target_wet: float = temp_enemy.wet_timer
	var saved_projectiles: Array = main.projectiles.duplicate()
	var saved_skills: Dictionary = main.skills.duplicate(true)
	var saved_cooldowns: Dictionary = main.skill_cooldowns.duplicate(true)
	var saved_temp_position: Vector2 = temp_enemy.position
	var saved_splash_position: Vector2 = splash_enemy.position
	var saved_facing: Vector2 = main.player.facing
	main.projectiles.clear()
	main.enemies = [temp_enemy]

	temp_enemy.position = main.player.position + Vector2(main.BASIC_ATTACK_RANGE + 40.0, 0.0)
	main._auto_attack()
	_check(main.projectiles.is_empty(), "基础符箓不会攻击 420 世界像素以外的敌人")
	temp_enemy.position = main.player.position + Vector2(main.BASIC_ATTACK_RANGE - 40.0, 0.0)
	main._auto_attack()
	_check(main.projectiles.size() == 1, "基础符箓仍可攻击有限射程内的敌人")
	if not main.projectiles.is_empty():
		_check(is_equal_approx(main.projectiles[0].max_travel_distance, main.BASIC_PROJECTILE_MAX_RANGE), "基础符箓弹体具有独立最大飞行距离")
	for projectile in main.projectiles:
		projectile.queue_free()
	main.projectiles.clear()

	main.skills.clear()
	main.skills["fire_talisman"] = {"level": 1, "branch": "", "evolved": ""}
	main.skill_cooldowns.clear()
	temp_enemy.position = main.player.position + Vector2(main.AUTO_SKILL_RANGE + 40.0, 0.0)
	main._tick_combat_skills(0.016)
	_check(main.projectiles.is_empty(), "自动技能不会索敌 460 世界像素以外的敌人")
	main._cast_auto_skill("fire_talisman", temp_enemy)
	_check(main.projectiles.is_empty(), "直接调用技能也不能绕过索敌距离限制")
	temp_enemy.position = main.player.position + Vector2(main.AUTO_SKILL_RANGE - 40.0, 0.0)
	main._cast_auto_skill("fire_talisman", temp_enemy)
	_check(main.projectiles.size() == 1, "自动技能仍可攻击有限射程内的敌人")
	if not main.projectiles.is_empty():
		_check(is_equal_approx(main.projectiles[0].max_travel_distance, main.AUTO_SKILL_PROJECTILE_MAX_RANGE), "技能弹体具有独立最大飞行距离")
	for projectile in main.projectiles:
		projectile.queue_free()
	main.projectiles.clear()

	main.enemies = [temp_enemy, splash_enemy]
	temp_enemy.position = main.player.position + Vector2(420.0, 0.0)
	splash_enemy.position = main.player.position + Vector2(main.MAX_CHAIN_DISTANCE_FROM_PLAYER + 40.0, 0.0)
	_check(main._find_nearest_chain_target(temp_enemy.position, 200.0, [temp_enemy]) == null, "雷电/剑气/追击的二次连锁不会越过玩家最大战斗距离")

	main.enemies = saved_enemies
	main.projectiles = saved_projectiles
	main.skills = saved_skills
	main.skill_cooldowns = saved_cooldowns
	temp_enemy.position = saved_temp_position
	splash_enemy.position = saved_splash_position
	main.player.facing = saved_facing
	main.player.queue_redraw()


func _test_combat_and_progression(main: Variant) -> void:
	var player: Variant = main.player
	var target: Variant = main.enemies[0]
	target.position = player.position + Vector2(100.0, 0.0)
	target.hp = target.max_hp

	main._auto_attack()
	_check(main.projectiles.size() == 1, "基础符箓会自动锁定射程内敌人")
	if not main.projectiles.is_empty():
		var projectile: Variant = main.projectiles[0]
		projectile.speed = 10000.0
		main._tick_projectiles(0.1)
		_check(target.hp < target.max_hp, "符箓命中后正确造成伤害")
	else:
		_check(false, "符箓命中后正确造成伤害（未生成投射物）")

	target.hp = target.max_hp
	target.position = player.position + Vector2(100.0, 0.0)
	main.active_skill_cooldown = 0.0
	main.cast_active_skill()
	_check(target.hp < target.max_hp, "镇尸诀对范围内敌人造成伤害")
	_check(main.active_skill_cooldown > 0.0, "镇尸诀施放后进入冷却")
	_check(main.active_skill_effect_time > 0.0, "镇尸诀施放后触发范围视觉反馈")

	player.hp = 100.0
	player.invuln_time = 0.0
	target.position = player.position + Vector2(1.0, 0.0)
	target.move_speed = 0.0
	main.enemies.clear()
	main.enemies.append(target)
	var hp_before_contact: float = player.hp
	main._tick_enemies(0.016)
	_check(player.hp < hp_before_contact, "敌人接触玩家时实际造成伤害")
	_check(player.invuln_time > 0.0, "接触伤害触发受击无敌窗口")

	var kills_before: int = main.kills
	target.hp = 0.0
	main._remove_dead_enemies()
	_check(main.kills == kills_before + 1, "普通敌人死亡后击杀数增加")
	_check(main.xp_orbs.size() == 1, "普通敌人死亡后掉落灵气球")

	player.xp = 0
	player.xp_to_next = 100
	main._tick_xp_orbs(0.016)
	var expected_xp := 1 if target.kind == "walker" else (2 if target.kind == "jumper" else 3)
	_check(player.xp == expected_xp and main.xp_orbs.is_empty(), "不同敌人按威胁等级提供对应经验")

	player.hp = 50.0
	main.heal_charges = 2
	main.use_heal()
	_check(is_equal_approx(player.hp, 80.0), "治疗恢复最大生命的 30%")
	_check(main.heal_charges == 1, "治疗消耗一次库存")

	player.xp = player.xp_to_next
	main.state = "playing"
	main._maybe_level_up()
	_check(main.state == "level_up" and main.level_cards.size() == 3, "经验达到阈值后进入三选一升级")
	if main.state == "level_up":
		main.level_cards.clear()
		main.level_cards.append({"id": "acquire_fire_talisman", "kind": "skill_acquire", "skill_id": "fire_talisman", "name": "火符", "desc": "测试技能"})
		main._select_upgrade(0)
		_check(main.skills.has("fire_talisman"), "选择正式技能后写入局内技能构筑")
		_check(main.state == "playing", "选择升级后恢复战斗")

	var pause_event := InputEventKey.new()
	pause_event.pressed = true
	pause_event.keycode = KEY_ESCAPE
	main._input(pause_event)
	_check(main.state == "paused", "Esc 可暂停游戏")
	main._input(pause_event)
	_check(main.state == "playing", "再次按 Esc 可继续游戏")

	main.elapsed_seconds = 479.99
	main.boss_spawned = false
	main._process(0.02)
	_check(main.get_boss() != null, "达到约 8 分钟后生成尸王")
	_check(main.state == "playing", "Boss 出场后游戏仍处于战斗状态")
	var boss_objective: Dictionary = main.hud.objective_data()
	_check(boss_objective.get("title", "").contains("击败尸王"), "尸王出现后当前目标切换为击败尸王")
	var boss: Variant = main.get_boss()
	boss.position = player.position + Vector2(250.0, 0.0)
	var nearby_mob: Variant = ENEMY_SCRIPT.new()
	nearby_mob.setup("walker")
	nearby_mob.position = player.position + Vector2(80.0, 0.0)
	main.add_child(nearby_mob)
	main.enemies.append(nearby_mob)
	_check(main._find_combat_target(player.position, 620.0) == boss, "尸王进入攻击范围后优先成为自动攻击目标")

	# Boss targeting remains, but a projectile must stop at the first enemy on its path.
	var saved_enemy_refs: Array = []
	var saved_enemy_positions: Array[Vector2] = []
	for enemy in main.enemies:
		if enemy == boss or enemy == nearby_mob:
			continue
		saved_enemy_refs.append(enemy)
		saved_enemy_positions.append(enemy.position)
		enemy.position = player.position + Vector2(0.0, 500.0 + float(saved_enemy_positions.size()) * 70.0)
	for old_projectile in main.projectiles:
		old_projectile.queue_free()
	main.projectiles.clear()
	boss.hp = boss.max_hp
	nearby_mob.hp = nearby_mob.max_hp
	var boss_hp_before_blocked_shot: float = boss.hp
	var mob_hp_before_blocked_shot: float = nearby_mob.hp
	main._auto_attack()
	_check(main.projectiles.size() == 1 and main.projectiles[0].target == boss, "尸王仍可作为基础攻击的优先锁定目标")
	if not main.projectiles.is_empty():
		main.projectiles[0].speed = 10000.0
		main._tick_projectiles(0.1)
	_check(nearby_mob.hp < mob_hp_before_blocked_shot, "尸王前方的小怪会优先承受弹道伤害")
	_check(is_equal_approx(boss.hp, boss_hp_before_blocked_shot), "弹道命中挡路小怪时不会同时伤害尸王")
	_check(main.projectiles.is_empty(), "弹道命中第一个碰撞目标后销毁")
	for i in range(saved_enemy_refs.size()):
		saved_enemy_refs[i].position = saved_enemy_positions[i]

	main.enemies.erase(nearby_mob)
	nearby_mob.queue_free()
	boss.hp = 0.0
	main._remove_dead_enemies()
	_check(main.state == "victory", "尸王死亡后进入胜利结算")
	var victory_objective: Dictionary = main.hud.objective_data()
	_check(victory_objective.get("title", "").contains("任务完成"), "胜利后任务提示切换为已完成")
	for i in range(100):
		main._spawn_skill_effect("fire", Vector2.ZERO, 22.0, 0.2)
	_check(main.skill_effects.size() <= 80, "密集战斗的短时特效数量保持有界")
	main.skill_effects.clear()


func _check(condition: bool, description: String) -> void:
	if condition:
		passed += 1
		print("PASS: " + description)
	else:
		failed += 1
		push_error("FAIL: " + description)

func _test_ink_ui_runtime() -> void:
	var main: Variant = MAIN_SCENE.instantiate()
	root.add_child(main)
	main.set_process(false)
	main.skills = {
		"fire_talisman":{"level":2,"branch":"","evolved":""},
		"thunder_talisman":{"level":3,"branch":"chain","evolved":""},
		"copper_coin_sword":{"level":3,"branch":"pierce","evolved":""},
		"water_array":{"level":5,"branch":"cold","evolved":"ice_array"}
	}
	main.primary_element = "water"
	main.element_cultivation_levels["water"] = 3
	main.element_cultivation_levels["metal"] = 1
	main.artifacts = {"cold_relic":{"level":2},"body_jade":{"level":1},"sword_manual":{"level":1}}
	main.general_upgrade_levels["vitality"] = 2
	main.active_skill_cooldown = 3.2
	main.player.hp = 82.0
	main.elapsed_seconds = 443.0
	main.kills = 126
	var hud: Variant = main.hud
	var view: Vector2 = main.get_viewport_rect().size
	await process_frame
	var ids: Array = hud._equipped_skill_ids()
	for i in range(4):
		var cell: Rect2 = hud._reference_hud_layout(view)["slot_cells"][i]
		_check(hud.reference_tooltip_at(cell.get_center())=="skill:"+ids[i],"实际第%d槽数值与说明热区一致"%(i+1))
	_check(main.MAX_AUTO_SKILL_SLOTS==4,"玩法真实最多四个自动技能")
	var candidates: Array = main._collect_core_candidates()
	var new_auto := false
	for card in candidates:
		new_auto = new_auto or card.get("kind","")=="skill_acquire"
	_check(not new_auto,"四技能满槽时不再生成新自动技能候选")
	main._apply_upgrade({"kind":"skill_acquire","skill_id":"earth_formation"})
	_check(main.skills.size()==4 and not main.skills.has("earth_formation"),"第五个自动技能不能通过升级逻辑绕过上限")
	var general_cells: Array = hud._reference_hud_layout(view)["general_cells"]
	_check(general_cells.size()==1 and hud.reference_tooltip_at(general_cells[0].get_center())=="general:vitality","通用强化仅已习得项显示，说明热区正确")
	_check(hud.tooltip_details("general:vitality")["level"]=="Lv2","通用强化说明使用真实级别")
	hud._advance_vital_feedback(0.0)
	var old_hp: float = main.player.hp
	main.player.hp = 50.0
	hud._advance_vital_feedback(0.0)
	_check(hud.player_health_fx["trail"]>hud.player_health_fx["value"] and hud.player_health_fx["hit"]>0,"真实扣血产生伤害残影")
	hud._advance_vital_feedback(2.0)
	_check(is_equal_approx(hud.player_health_fx["trail"],hud.player_health_fx["value"]),"残影自然消失")
	main.player.hp = old_hp
	hud._advance_vital_feedback(0.0)
	_check(hud.player_health_fx["heal"]>0 and hud.player_health_fx["trail"]==hud.player_health_fx["value"],"回血立即同步生命值并反馈")
	_check(hud.player_health_fx["display"]<hud.player_health_fx["value"],"回血填充呈平滑增长而真实生命即时更新")
	hud._advance_vital_feedback(0.5)
	_check(is_equal_approx(hud.player_health_fx["display"],hud.player_health_fx["value"]),"回血动画达到真实值")
	main.general_upgrade_levels["vitality"] = 3
	hud._advance_vital_feedback(0.0)
	_check(float(hud.hud_skill_flashes.get("general:vitality",0)) > 0,"真实技能升级触发图标反馈")
	main.general_upgrade_levels["vitality"] = 2
	hud._advance_vital_feedback(1.0)
	_check(hud.hud_skill_flashes.is_empty(),"技能升级效果自然结束")
	var track: Dictionary = hud._track_health({},0.8,0.0,true)
	track = hud._track_health(track,0.35,0.0,false)
	_check(track["hit"]>0 and track["trail"]==0.8,"Boss共用扣血反馈")
	track = hud._track_health(track,1.0,0.0,true)
	_check(track["hit"]==0 and track["trail"]==1.0,"更换Boss重置反馈而非虚构回血")
	var old_xp: int = main.player.xp
	main.player.xp = mini(main.player.xp_to_next-1,old_xp+2)
	hud._advance_vital_feedback(0.0)
	var target_xp: float = float(main.player.xp)/main.player.xp_to_next
	_check(hud.xp_fx<=target_xp,"经验动画不超越真实进度")
	hud._advance_vital_feedback(1.0)
	_check(is_equal_approx(hud.xp_fx,target_xp),"经验动画自然达到目标")
	main.player.xp = old_xp
	hud._advance_vital_feedback(0.0)
	var saved_skills: Dictionary = main.skills.duplicate(true)
	main.skills.erase("water_array")
	_check(hud._reference_hud_layout(view)["slot_cells"].size()==3,"三个已习得技能不绘制第四空槽")
	var three_ids: Array = hud._equipped_skill_ids()
	for i in range(3):
		var rect: Rect2 = hud._reference_hud_layout(view)["slot_cells"][i]
		_check(hud.reference_tooltip_at(rect.get_center())=="skill:"+three_ids[i],"紧凑技能栏点击热区跟随实际图标")
	main.skills.clear()
	_check(hud._reference_hud_layout(view)["slot_cells"].is_empty(),"未习得术法时不显示空槽，保留状态栏及通用技能")
	main.skills = saved_skills
	hud.kill_last_count = -1
	main.kills = 49
	hud._advance_kill_feedback(0.0)
	_check(hud.kill_feedback_delta==0 and hud.kill_feedback_age==hud.KILL_FEEDBACK_DURATION,"首次同步击杀数不虚构动效")
	main.kills = 50
	hud._advance_kill_feedback(0.0)
	_check(hud.kill_feedback_delta==1 and hud.kill_feedback_milestone and hud.kill_feedback_age==0.0,"跨越50击杀真实触发里程碑反馈")
	hud._advance_kill_feedback(0.1)
	main.kills = 53
	hud._advance_kill_feedback(0.0)
	_check(hud.kill_feedback_delta==4 and hud.kill_feedback_milestone,"短时间连续击杀合并增量")
	hud._advance_kill_feedback(hud.KILL_FEEDBACK_DURATION)
	_check(hud.kill_feedback_delta==0 and not hud.kill_feedback_milestone,"反馈自然结束，不持续闪烁")
	main.kills = 54
	hud._advance_kill_feedback(0.0)
	_check(hud.kill_feedback_delta==1 and not hud.kill_feedback_milestone,"普通单次击杀不触发里程碑")
	main.state = "paused"
	main.kills = 80
	hud._advance_kill_feedback(0.0)
	_check(hud.kill_feedback_delta==0 and hud.kill_last_count==80,"暂停及快照增量不触发战斗动效")
	main.state = "playing"
	main.kills = 0
	hud._advance_kill_feedback(0.0)
	_check(hud.kill_feedback_delta==0 and hud.kill_last_count==0,"重开计数不会错误显示负增量")
	main.kills = 126
	hud.kill_last_count = -1
	hud._advance_kill_feedback(0.0)
	_check(hud._shown_skill("copper_coin_sword",main.skills["copper_coin_sword"])=="copper_coin_sword_pierce","底栏分支图使用真实ID")
	_check(hud._shown_skill("water_array",main.skills["water_array"])=="ice_array","底栏终极进化图使用真实ID")
	_check(hud.tooltip_details("skill:water_array")["name"]=="冰魄阵","进化说明显示实际进化名称")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = hud._reference_hud_layout(view)["pause_center"]
	main._input(click)
	_check(main.state=="paused","点击暂停按钮进入暂停账册")
	await process_frame
	var keys: Array = []
	for entry in hud._ledger_entries(view):
		keys.append(entry["key"])
		_check(hud.end_panel_rect(view).encloses(entry["rect"]),"账册每个实际槽位完整可见")
	_check(keys.has("skill:water_array") and keys.has("element:metal") and keys.has("element:water") and keys.has("general:vitality") and keys.has("artifact:cold_relic"),"暂停账册展示四技能、兼修主修、通用及法宝的真实数据")
	_check(hud._ledger_detail("artifact:cold_relic")["level"]=="Lv2","法宝级别来自实值而非占位")
	_check(hud._ledger_detail("general:vitality")["level"]=="Lv2","通用强化级别来自实值")
	click.position = hud._ledger_entries(view)[0]["rect"].get_center()
	main._input(click)
	_check(main.state=="paused" and hud.summary_selected=="skill:"+ids[0],"点击暂停技能只查看详情不恢复战斗")
	click.position = Vector2(3,3)
	main._input(click)
	_check(main.state=="paused","点击账册之外不误恢复")
	click.position = hud._ledger_layout(view)["button"].get_center()
	main._input(click)
	_check(main.state=="playing","点击继续按钮正确恢复")
	var touch := InputEventScreenTouch.new()
	touch.index=99
	touch.pressed=true
	touch.position=hud._touch_layout(view)["heal_center"]
	var charges: int = main.heal_charges
	main._handle_screen_touch(touch)
	_check(main.heal_charges==charges and hud.touch_mode,"触屏按下不立刻扣药并显示摇杆")
	touch.pressed=false
	main._handle_screen_touch(touch)
	_check(main.heal_charges==charges-1,"触屏松手只扣一次治疗")
	for state in ["victory","game_over"]:
		main.state=state
		await process_frame
		click.position=hud._ledger_entries(view)[0]["rect"].get_center()
		main._input(click)
		_check(main.state==state,"结算点击图标不会重开："+state)
		_check(hud.overlay_button_at(hud._ledger_layout(view)["button"].get_center()),"结算重开按钮热区正确："+state)
		await process_frame
	main.queue_free()
	await process_frame
