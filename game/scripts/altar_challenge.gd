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
	var cards:=_reward_cards(i)
	cards.shuffle()
	main_ref.level_cards.assign(cards.slice(0,3))
	main_ref.state="level_up"
	main_ref.joystick_touch_id=-1
	main_ref.player.mobile_move=Vector2.ZERO

func _reward_cards(i: int) -> Array[Dictionary]:
	return [
		{"id":"altar_heal_%d"%i,"kind":"altar_reward","reward":"heal","name":"回春灵丹","desc":"获得%d枚回春丹，满库存时留在地面。"% (i+1),"icon":"heal"},
		{"id":"altar_xp_%d"%i,"kind":"altar_reward","reward":"xp","name":"凝神精华","desc":"额外获得%d点灵气。"% (18+12*i),"icon":"spirit_gain"},
		{"id":"altar_hp_%d"%i,"kind":"altar_reward","reward":"hp","name":"固元精华","desc":"本局生命上限增加%d，并恢复等量生命。"% COMBAT_DISPLAY.amount(12+8*i),"icon":"vitality"},
		{"id":"altar_damage_%d"%i,"kind":"altar_reward","reward":"damage","name":"镇邪精华","desc":"本局基础符箓普攻伤害增加%d，所有构筑通用。"% COMBAT_DISPLAY.amount(3+2*i),"icon":"basic_talisman"}
	]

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

# Geometry is decorative only; the outer ring always follows the authoritative radius.
func _draw_ritual_ring(at: Vector2, radius: float, ratio: float, accent: Color, opacity: float) -> void:
	var bronze:=Color("#b79a63",opacity*0.72)
	draw_arc(at,radius,0,TAU,120,bronze,1.5,true)
	draw_arc(at,radius-8,0,TAU,120,Color(bronze,opacity*0.42),1.0,true)
	# Sparse engraved segments, eight compass graduations, no solid floor fill.
	for j in range(32):
		var angle:=j*TAU/32
		draw_arc(at,radius-4.5,angle-0.015,angle+0.015,3,Color(bronze,opacity*0.55),2.0,true)
	for j in range(8):
		var d:=Vector2.from_angle(j*TAU/8-PI/2)
		var side:=d.orthogonal()
		var end:=at+d*(radius-1.0)
		draw_line(end-d*13,end,Color(bronze,opacity*0.95),2.0,true)
		if j%2==0:
			var mid:=end-d*6.0
			draw_polyline(PackedVector2Array([mid-side*4,mid+d*4,mid+side*4,mid-d*4,mid-side*4]),Color(bronze,opacity*0.9),1.3,true)
	if ratio>0.0:
		var end_angle:=-PI/2+TAU*clampf(ratio,0.0,1.0)
		draw_arc(at,radius-2.5,-PI/2,end_angle,120,Color(accent,opacity*0.17),9.0,true)
		draw_arc(at,radius-2.5,-PI/2,end_angle,120,Color(accent,opacity*0.95),3.2,true)
		draw_arc(at,radius-4.5,-PI/2,end_angle,120,Color(accent.lightened(0.32),opacity*0.68),1.0,true)
		var tip:=at+Vector2.from_angle(end_angle)*(radius-2.5)
		draw_circle(tip,3.0,Color(accent.lightened(0.3),opacity*0.9))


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
			var jade:=Color("#89dfba") if inside() else Color("#d1a060")
			_draw_ritual_ring(at,radius,ratio,jade,1.0)
		elif ready:
			_draw_ritual_ring(at,radius,0.0,color,0.48)
		# Modest ground seal remains on the existing altar station.
		draw_arc(at,24,0,TAU,40,Color(color,0.8),1.7,true)
		draw_arc(at,18,0,TAU,40,Color(color,0.45),1.0,true)
		for j in range(4):
			var d:=Vector2.from_angle(j*PI/2+PI/4)
			draw_line(at+d*12,at+d*22,Color(color,0.95),1.8,true)
		draw_circle(at,4+sin(clock*2.5)*1.2,Color(color,0.85))
