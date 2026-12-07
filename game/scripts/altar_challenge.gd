extends Node2D
## The existing two map stations; no new geometry or fusion unlocks.
const OPEN_TIMES := [120.0, 330.0]
const DURATIONS := [30.0, 45.0]
const RADII := [145.0, 165.0]
const MERIT := [20, 35]
const XP := [12, 24]
const MATERIALS := ["合道残印", "两仪合道符"]
const FONT: Font = preload("res://assets/sprites/ui_ink/zhenmo_ink_ui.otf")
const COMBAT_DISPLAY = preload("res://scripts/combat_display.gd")
var main_ref
var progress := [0.0, 0.0]
var completed := [false, false]
var active := -1
var reward_pending := -1
var materials: Dictionary = {}
var clock := 0.0

func available(index: int) -> bool:
	return index>=0 and index<2 and not completed[index] and main_ref.elapsed_seconds>=OPEN_TIMES[index] and (index==0 or completed[0])

func startable() -> int:
	if main_ref.state!="playing" or main_ref.player.hp<=0 or active>=0 or reward_pending>=0:
		return -1
	for i in range(2):
		if available(i) and main_ref.player.position.distance_to(main_ref.manor.ALTAR_SITES[i])<=RADII[i] and main_ref.manor.clear_path(main_ref.player.position,main_ref.manor.ALTAR_SITES[i],main_ref.player.collision_radius):
			return i
	return -1

func start() -> bool:
	var i:=startable()
	if i<0:
		return false
	active=i
	queue_redraw()
	return true

func inside() -> bool:
	return active>=0 and main_ref.player.position.distance_to(main_ref.manor.ALTAR_SITES[active])<=RADII[active]

func tick(delta: float) -> void:
	if main_ref.state!="playing" or main_ref.player.hp<=0:
		return
	clock+=delta
	if active>=0:
		var i:=active
		progress[i]=clampf(progress[i]+delta*(1.0 if inside() else -0.45),0.0,DURATIONS[i])
		if progress[i]>=DURATIONS[i]:
			_complete(i)
		elif progress[i]<=0.0 and not inside():
			active=-1
	queue_redraw()

func _complete(i: int) -> void:
	if completed[i] or main_ref.state!="playing" or main_ref.player.hp<=0 or (main_ref.boss_spawned and main_ref.get_boss()==null):
		return
	completed[i]=true
	active=-1
	reward_pending=i
	materials[MATERIALS[i]]=1
	main_ref.award_merit(MERIT[i])
	main_ref.player.gain_xp(XP[i])
	# Independent pool, not build-weighted. Full-stock healing is delivered as
	# a nearby collectible, not wasted or granted beyond capacity.
	var cards: Array[Dictionary]=[
		{"id":"altar_heal_%d"%i,"kind":"altar_reward","reward":"heal","name":"回春灵丹","desc":"获得%d枚回春丹，满库存时留在地面。"% (i+1),"icon":"heal"},
		{"id":"altar_xp_%d"%i,"kind":"altar_reward","reward":"xp","name":"凝神精华","desc":"额外获得%d点灵气。"% (18+12*i),"icon":"spirit_gain"},
		{"id":"altar_hp_%d"%i,"kind":"altar_reward","reward":"hp","name":"固元精华","desc":"本局生命上限增加%d，并恢复等量生命。"% COMBAT_DISPLAY.amount(12+8*i),"icon":"vitality"},
		{"id":"altar_damage_%d"%i,"kind":"altar_reward","reward":"damage","name":"镇邪精华","desc":"本局铜钱普攻伤害增加%d。"% COMBAT_DISPLAY.amount(3+2*i),"icon":"copper_coin_sword"}
	]
	cards.shuffle()
	main_ref.level_cards.assign(cards.slice(0,3))
	main_ref.state="level_up"
	main_ref.joystick_touch_id=-1
	main_ref.player.mobile_move=Vector2.ZERO

func claim(card: Dictionary) -> bool:
	if reward_pending<0 or main_ref.state!="level_up" or card.get("kind")!="altar_reward" or not main_ref.level_cards.has(card):
		return false
	var i:=reward_pending
	match str(card.get("reward","")):
		"heal":
			for j in range(i+1):
				main_ref.spawn_heal_pickup(main_ref.manor.ALTAR_SITES[i]+Vector2(0,18+j*20))
		"xp": main_ref.player.gain_xp(18+12*i)
		"hp":
			main_ref.player.max_hp+=12+8*i
			main_ref.player.heal(12+8*i)
		"damage": main_ref.player.damage+=3+2*i
		_: return false
	reward_pending=-1
	return true

func cancel() -> void:
	active=-1
	reward_pending=-1
	queue_redraw()

func status_text() -> String:
	if active>=0:
		return "法坛%d · %d%% %s"%[active+1, floori(progress[active]/DURATIONS[active]*100), "净化中" if inside() else "离坛衰减"]
	if completed[1]:
		return "净化完成 · 2/2"
	var i:=1 if completed[0] else 0
	if available(i):
		return "法坛%d · %s"%[i+1,"可开启" if startable()==i else "前往"+("东" if i==1 else "西")+"侧"]
	return "法坛%d · %s"%[i+1, "%02d:%02d"%[ceili(maxf(0,OPEN_TIMES[i]-main_ref.elapsed_seconds))/60,ceili(maxf(0,OPEN_TIMES[i]-main_ref.elapsed_seconds))%60]]

func _draw() -> void:
	if main_ref==null:
		return
	for i in range(2):
		var at: Vector2=main_ref.manor.ALTAR_SITES[i]
		var radius: float=RADII[i]
		var ready:=available(i)
		var color:=Color("#b99a61") if ready else Color("#6b766a")
		if completed[i]: color=Color("#72bc9e")
		if active==i:
			var ratio: float=progress[i]/DURATIONS[i]
			draw_circle(at,radius,Color("#8bd4a2",0.035))
			draw_arc(at,radius,0,TAU,92,Color("#d4c38c",0.45),2,true)
			if ratio>0:
				draw_arc(at,radius,-PI/2,-PI/2+TAU*ratio,92,Color("#99e3bd",0.95),4,true)
			for j in range(12):
				var a:=j*TAU/12+clock*0.12
				draw_line(at+Vector2.from_angle(a)*(radius-13),at+Vector2.from_angle(a)*(radius-5),Color("#e7d8a1",0.55),1.5,true)
		elif ready:
			draw_arc(at,radius,0,TAU,80,Color(color,0.30),1.6,true)
		# Existing stone prop above this ground seal, simple jade/bronze indicators.
		draw_circle(at,22,Color(color,0.13))
		draw_arc(at,24,0,TAU,32,Color(color,0.8),2,true)
		for j in range(4):
			var d:=Vector2.from_angle(j*PI/2+PI/4)
			draw_line(at+d*12,at+d*21,Color(color,0.95),2,true)
		draw_circle(at,4+sin(clock*2.5)*1.2,Color(color,0.85))
