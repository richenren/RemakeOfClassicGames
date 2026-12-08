extends Node2D

const WOOD_SKILL_ICON: Texture2D = preload("res://assets/sprites/wood_vine_icon.png")
const WOOD_EVOLVED_ICON: Texture2D = preload("res://assets/sprites/wood_vine_evolved_icon.png")
const SKILL_ART_ATLAS: Texture2D = preload("res://assets/sprites/skill_art_atlas.svg")
# Skill selection only; compact battle icons and non-skill cards keep their existing art.
const SKILL_SELECTION_PAINTED_ATLAS: Texture2D = preload("res://assets/sprites/skill_selection_painted.webp")
const SKILL_SELECTION_CELL := Vector2(320, 208)
const SKILL_SELECTION_STRIDE := Vector2(324, 212)
const SKILL_SELECTION_IDS := [
	["copper_coin_sword", "peachwood_sword", "water_array", "fire_talisman", "earth_formation", "thunder_talisman"],
	["copper_coin_sword_pierce", "peachwood_sword_guardian", "water_array_cold", "fire_talisman_flame", "earth_formation_mountain", "thunder_talisman_chain"],
	["copper_coin_sword_return", "peachwood_sword_chase", "water_array_tide", "fire_talisman_spread", "earth_formation_earthspike", "thunder_talisman_heaven"],
	["golden_sword_array", "greenwood_guardian", "ice_array", "heavenfire_array", "earth_seal", "five_thunder"]
]
const SKILL_SELECTION_COLORS := ["#c9a66a", "#80b98a", "#69b9d0", "#d9784d", "#b2a071", "#dcefff"]
const SKILL_CARD_ART_ATLAS: Texture2D = preload("res://assets/sprites/skill_card_art_atlas.svg")
const WATER_COLD_TIDE_CARD_TEXTURE: Texture2D = preload("res://assets/sprites/water_cold_tide_card.svg")
const ELEMENT_CULTIVATION_ATLAS: Texture2D = preload("res://assets/sprites/element_cultivation_atlas.svg")
const PLAYER_PORTRAIT_TEXTURE: Texture2D = preload("res://assets/sprites/hud_portrait_player.webp")
const BOSS_UI_PORTRAIT_DEFAULT: Texture2D = preload("res://assets/sprites/hud_portrait_boss.webp")
const HUD_ACTION_ATLAS: Texture2D = preload("res://assets/sprites/hud_skill_buttons.webp")
const HEAL_CELADON_TEXTURE: Texture2D = preload("res://assets/sprites/heal_celadon_flask.svg")
const HUD_SCREEN_FRAME: Texture2D = preload("res://assets/sprites/hud_reference/screen_frame.svg")
const HUD_PLAYER_CARD_FRAME: Texture2D = preload("res://assets/sprites/hud_reference/player_card_ornate.svg")
const HUD_BOSS_CARD_FRAME: Texture2D = preload("res://assets/sprites/hud_reference/boss_card_ornate.svg")
const HUD_KILL_CARD_FRAME: Texture2D = preload("res://assets/sprites/hud_reference/kill_card.svg")
const HUD_AUTO_RAIL_FRAME: Texture2D = preload("res://assets/sprites/hud_reference/auto_rail.svg")
const HUD_JOYSTICK_FRAME: Texture2D = preload("res://assets/sprites/hud_reference/joystick.svg")
const HUD_SKILL_CLUSTER_FRAME: Texture2D = preload("res://assets/sprites/hud_reference/skill_cluster.svg")
const HUD_XP_FOOTER_FRAME: Texture2D = preload("res://assets/sprites/hud_reference/xp_footer.svg")
const HUD_PAUSE_FRAME: Texture2D = preload("res://assets/sprites/hud_reference/pause_button.svg")

const ULTIMATE_VFX = preload("res://scripts/ultimate_vfx.gd")
const COMBAT_DISPLAY = preload("res://scripts/combat_display.gd")
const PROJECTILE_ART = preload("res://scripts/projectile.gd")
const INK_FONT: Font = preload("res://assets/sprites/ui_ink/zhenmo_ink_ui.otf")
const ARTIFACT_CULTIVATION_ICON_ATLAS: Texture2D = preload("res://assets/sprites/ui_ink/artifact_cultivation_icons.webp")
const ARTIFACT_CULTIVATION_ICON_IDS := [
	["sword_manual","body_jade","cold_relic","talisman_scroll","formation_manual","thunder_seal"],
	["cultivation_metal","cultivation_wood","cultivation_water","cultivation_fire","cultivation_earth","cultivation_thunder"]
]
const INK_ICONS: Texture2D = preload("res://assets/sprites/ui_ink/general_icons.webp")
const INK_GRAIN: Texture2D = preload("res://assets/sprites/ui_ink/ink_grain.webp")
const INK_JADE := Color("#82a99b")
const INK_RED := Color("#c35d4f")
const BRONZE_HOURGLASS: Texture2D = preload("res://assets/sprites/ui_ink/bronze_hourglass.webp")
const BOSS_BLOOD_CALLIGRAPHY: Texture2D = preload("res://assets/sprites/ui_ink/boss_blood_calligraphy.png")
const ALTAR_NAV_MEDALLION: Texture2D = preload("res://assets/sprites/ui_ink/altar_nav_b3_medallion.png")
const ALTAR_NAV_POINTER: Texture2D = preload("res://assets/sprites/ui_ink/altar_nav_b3_pointer.png")
var altar_nav_target := -1
var altar_nav_angle := 0.0
const BOSS_WARNING_SECONDS := 30.0
const BOSS_WARNING_PERIOD := 1.25
const BOSS_WARNING_MAX_ALPHA := 0.15
const INK_BONE := Color("#e6e2d5")
const INK_ICON_IDS := ["swift_step", "spirit_gain", "spirit_sense", "vitality", "control_art", "heal"]
var touch_mode := false
var ui_clock := 0.0
var state_age := 0.0
var previous_state := ""
var summary_selected := ""
const KILL_FEEDBACK_DURATION := 0.64
const KILL_BURST_WINDOW := 0.36
const KILL_MILESTONE_STEP := 50
var kill_last_count := -1
var kill_feedback_age := KILL_FEEDBACK_DURATION
var kill_feedback_delta := 0
var kill_feedback_milestone := false
var main_ref
# Presentation-only tracks; authoritative HP/XP values always come from gameplay.
var player_health_fx: Dictionary = {}
var boss_health_fx: Dictionary = {}
var xp_fx := -1.0
var xp_level := -1
var feedback_player_id := -1
var feedback_boss_id := -1
var hud_skill_levels: Dictionary = {}
var hud_skill_flashes: Dictionary = {}
# A short, presentation-only transaction. Gameplay remains paused until the
# confirmed action commits; the order signature protects against stale cards.
const CARD_ENTER_TIME := 0.20
const CARD_STAGGER := 0.045
const CARD_SELECT_TIME := 0.24
const CARD_REFRESH_TIME := 0.13
var card_age := 0.0
var card_signature := ""
var card_hover: Array[float] = [0.0,0.0,0.0]
var card_action := ""
var card_action_age := 0.0
var card_pending_index := -1
var card_pending_signature := ""
const MOUSE_TOOLTIP_DELAY := 0.40
const TOUCH_TOOLTIP_DELAY := 0.52
var hovered_tooltip_key: String = ""
var hover_tooltip_elapsed: float = 0.0
var pressed_tooltip_key: String = ""
var pressed_touch_index: int = -1
var pressed_touch_position: Vector2 = Vector2.ZERO
var touch_tooltip_elapsed: float = 0.0
var touch_tooltip_long: bool = false
var pressed_touch_action: String = ""
const TEXT_COLOR := Color("#efe6d2")
const MUTED_COLOR := Color("#b8ad99")
const PANEL_COLOR := Color(0.08, 0.075, 0.065, 0.92)
const PANEL_EDGE := Color("#8b7758")


func _process(delta: float) -> void:
	ui_clock += delta
	if main_ref != null:
		if previous_state != main_ref.state:
			previous_state = main_ref.state
			state_age = 0.0
			summary_selected = ""
		else:
			state_age += delta
	_advance_card_animation(delta)
	_advance_kill_feedback(delta)
	_advance_vital_feedback(delta)
	_advance_tooltips(delta)
	_advance_altar_navigation(delta)
	queue_redraw()


func _draw() -> void:
	if main_ref == null:
		return
	var view := get_viewport_rect().size
	# Dim the world, not the status HUD: owned skills and health remain readable.
	if main_ref.state in ["level_up","fusion_confirm"]:
		draw_rect(Rect2(Vector2.ZERO, view), Color(0.006, 0.009, 0.014, 0.42))
	_draw_boss_arrival_warning(view)
	_draw_altar_navigation(view)
	_draw_reference_hud(view)
	_draw_altar_status(view)
	if main_ref.state == "playing":
		_draw_reference_tooltip(view)
	if main_ref.state == "level_up":
		_draw_level_up(view)
	elif main_ref.state == "fusion_confirm":
		_draw_fusion_confirmation(view)
	elif main_ref.state == "paused":
		_draw_pause(view)
	elif main_ref.state == "game_over" or main_ref.state == "victory":
		_draw_end_screen(view)
	# The reference HUD owns action/joystick visuals for keyboard and touch alike.


# The approved 1672x941 reference defines the full ornamental gameplay HUD.
# Only layout and presentation change: all combat, upgrade and fire effects remain intact.

func _reference_hud_layout(view: Vector2, owned_count: int = -1, general_count: int = -1) -> Dictionary:
	var u := minf(view.x / 1280.0, view.y / 720.0)
	var edge := 18.0 * u
	var cap := 4 if main_ref == null else int(main_ref.MAX_AUTO_SKILL_SLOTS)
	# Render all owned skills; the gameplay cap is independent from presentation.
	var count := maxi(0, owned_count if owned_count >= 0 else (cap if main_ref == null else _equipped_skill_ids().size()))
	var passive_count := maxi(0, general_count if general_count >= 0 else (0 if main_ref == null else _equipped_general_ids().size()))
	var size := 44.0
	var gap := 5.0
	var passive_size := 27.0
	var passive_gap := 4.0
	var skill_width := count * size + maxi(0, count-1) * gap
	var passive_width := passive_count * passive_size + maxi(0, passive_count-1) * passive_gap
	var separator := 16.0 if count > 0 and passive_count > 0 else 0.0
	var width := skill_width + passive_width + separator
	# Respect joystick and right-side action buttons even on narrow displays.
	var row_scale := minf(u, (view.x-440.0*u)/maxf(1.0,width))
	var origin := Vector2(view.x * 0.5 - width * row_scale * 0.5, view.y - 114*u)
	var slots := Rect2(origin, Vector2(skill_width*row_scale,size*row_scale))
	var cells: Array[Rect2] = []
	for i in range(count):
		cells.append(Rect2(origin + Vector2(i*(size+gap),0)*row_scale,Vector2.ONE*size*row_scale))
	var passive_origin := origin + Vector2(skill_width+separator,size-passive_size)*row_scale
	var passive_cells: Array[Rect2] = []
	for i in range(passive_count):
		passive_cells.append(Rect2(passive_origin+Vector2(i*(passive_size+passive_gap),0)*row_scale,Vector2.ONE*passive_size*row_scale))
	var health := Rect2(view.x*0.5-200*u,view.y-61*u,400*u,24*u)
	var level := Rect2(health.position.x-47*u,health.position.y-2*u,40*u,28*u)
	var status := level.merge(health)
	return {
		"scale":u, "offset":Vector2.ZERO, "row_scale":row_scale,
		"status":status, "level":level, "health":health,
		"kills":Rect2(view.x-edge-176*u, edge+78*u, 176*u, 108*u),
		"time":Rect2(view.x*0.5-105*u, edge-6*u, 210*u, 48*u),
		"boss":Rect2(view.x*0.5-245*u, edge+44*u, 490*u, 44*u),
		"boss_health":Rect2(view.x*0.5-235*u,edge+70*u,470*u,16*u),
		"objective":Rect2(view.x-edge-310*u, edge-6*u, 260*u, 76*u),
		"pause_center":Vector2(view.x-edge-20*u, edge+20*u),
		"slots":slots, "slot_cells":cells, "general_cells":passive_cells,
		"skill_row":Rect2(origin,Vector2(width*row_scale,size*row_scale)),
		"xp":Rect2(0,view.y-5*u,view.x,5*u),
		"xp_label":Rect2(view.x*0.5-40*u,view.y-25*u,80*u,20*u)
	}


func reference_action_at(screen_position: Vector2) -> String:
	var view := get_viewport_rect().size
	var layout := _reference_hud_layout(view)
	var unit: float = layout["scale"]
	if main_ref!=null and main_ref.altar!=null and main_ref.altar.startable()>=0 and _altar_rect(view).has_point(screen_position):
		return "altar"
	var pause_center: Vector2 = layout["pause_center"]
	if screen_position.distance_to(pause_center) <= 20.0 * unit:
		return "pause"
	var touch := _touch_layout(view)
	if screen_position.distance_to(touch["skill_center"]) <= float(touch["skill_hit_radius"]):
		return "cast"
	if screen_position.distance_to(touch["heal_center"]) <= float(touch["heal_hit_radius"]):
		return "heal"
	if screen_position.distance_to(touch["blink_center"]) <= float(touch["blink_hit_radius"]):
		return "blink"
	if main_ref!=null and is_instance_valid(main_ref.ultimate) and not main_ref.ultimate.element.is_empty() and screen_position.distance_to(touch["ultimate_center"])<=float(touch["ultimate_hit_radius"]):
		return "ultimate"
	if main_ref!=null and is_instance_valid(main_ref.secondary_ultimate) and not main_ref.secondary_ultimate.element.is_empty() and screen_position.distance_to(touch["ultimate_secondary_center"])<=float(touch["ultimate_hit_radius"]):
		return "ultimate_secondary"
	if main_ref!=null and is_instance_valid(main_ref.fusion_ultimate) and not main_ref.fusion_ultimate.recipe_id.is_empty() and screen_position.distance_to(touch["ultimate_fusion_center"])<=float(touch["ultimate_hit_radius"]):
		return "ultimate_fusion"
	return ""


func _altar_rect(view: Vector2) -> Rect2:
	var u:=minf(view.x/1280.0,view.y/720.0)
	return Rect2(Vector2(18,18)*u,Vector2(294,100)*u)

func _draw_hud_diamond(at: Vector2, size: float, color: Color, u: float) -> void:
	var r:=size*u
	var points:=PackedVector2Array([at+Vector2(0,-r),at+Vector2(r,0),at+Vector2(0,r),at+Vector2(-r,0),at+Vector2(0,-r)])
	draw_polyline(points,color,maxf(0.6,u),true)
	draw_circle(at,maxf(0.6,0.85*u),color)


func _draw_altar_progress(rect: Rect2, ratio: float, active_color: Color, u: float) -> void:
	var bronze:=Color("#b39860")
	_card_plate(rect.grow(u),4*u,Color("#171915",0.91),Color(bronze,0.92),u)
	_card_plate(rect.grow(-u),2*u,Color("#182722",0.94),Color(bronze,0.48),u)
	var inner:=rect.grow(-2.5*u)
	var width:=inner.size.x*clampf(ratio,0.0,1.0)
	if width>0.0:
		var fill:=Rect2(inner.position,Vector2(width,inner.size.y))
		_card_gradient(fill,active_color.lightened(0.27),active_color.darkened(0.35))
		draw_line(fill.position+Vector2(0,u),Vector2(fill.end.x,fill.position.y+u),Color("#dcf0c6",0.72),maxf(0.7,u),true)
	for i in range(1,4):
		var x:=inner.position.x+inner.size.x*i/4.0
		draw_line(Vector2(x,rect.position.y-2*u),Vector2(x,rect.end.y+2*u),Color(bronze,0.83),maxf(0.6,u),true)
	for side: float in [-1.0,1.0]:
		var at:=rect.get_center()+Vector2(side*(rect.size.x*0.5+5*u),0)
		_draw_hud_diamond(at,4,bronze,u)
		_draw_hud_diamond(at+Vector2(side*6*u,0),2.5,Color(bronze,0.7),u)


func _draw_altar_badge(emblem: Vector2, u: float) -> void:
	var bronze:=Color("#c5a36b")
	# An open, engraved medallion, not the corner of a rectangular panel.
	draw_circle(emblem,25*u,Color("#111b18",0.91))
	draw_arc(emblem,25*u,0,TAU,72,Color("#59472d"),2.5*u,true)
	draw_arc(emblem,23*u,0,TAU,72,bronze,maxf(0.8,1.3*u),true)
	draw_arc(emblem,20*u,0,TAU,64,Color(bronze,0.66),maxf(0.6,u),true)
	for j in range(8):
		var d:=Vector2.from_angle(PI*0.25*j)
		var side:=d.orthogonal()
		var at:=emblem+d*25*u
		draw_polyline(PackedVector2Array([at-d*2*u+side*4*u,at+d*3*u,at-d*2*u-side*4*u]),bronze,maxf(0.6,u),true)
		if j%2==0:
			_draw_hud_diamond(at+d*3*u,3.4,bronze,u)
	_center_text_outline(Rect2(emblem-Vector2.ONE*22*u,Vector2.ONE*44*u),"净",maxi(12,roundi(29*u)),Color("#f1d7a0"),maxi(1,roundi(u)))


func _altar_status_parts(view: Vector2) -> Dictionary:
	var u:=minf(view.x/1280.0,view.y/720.0)
	var b:=_altar_rect(view).position
	return {
		"badge":Rect2(b,Vector2(60,60)*u),
		"title":Rect2(b+Vector2(64,0)*u,Vector2(132,32)*u),
		"count":Rect2(b+Vector2(236,6)*u,Vector2(51,22)*u),
		"status":Rect2(b+Vector2(64,37)*u,Vector2(166,23)*u),
		"detail":Rect2(b+Vector2(230,37)*u,Vector2(57,23)*u),
		"progress":Rect2(b+Vector2(32,69)*u,Vector2(196,11)*u),
		"percent":Rect2(b+Vector2(243,62)*u,Vector2(44,25)*u),
		"hint":Rect2(b+Vector2(32,83)*u,Vector2(255,17)*u)
	}


# Player-relative B3 navigation. Only the detached metal pointer rotates.
func _altar_navigation_target() -> int:
	if main_ref == null or main_ref.state != "playing" or main_ref.altar == null or main_ref.player == null or main_ref.player.hp <= 0:
		return -1
	var altar = main_ref.altar
	if altar.active >= 0 or altar.reward_pending >= 0 or altar.startable() >= 0:
		return -1
	for i in range(2):
		if altar.available(i):
			return i
	return -1


func _altar_navigation_angle(index: int) -> float:
	var player_screen: Vector2 = main_ref.player.get_global_transform_with_canvas().origin
	var target_screen: Vector2 = main_ref.player.get_canvas_transform() * main_ref.manor.ALTAR_SITES[index]
	return (target_screen-player_screen).angle()


func _advance_altar_navigation(delta: float) -> void:
	var index := _altar_navigation_target()
	if index >= 0:
		var desired := _altar_navigation_angle(index)
		altar_nav_angle = desired if index != altar_nav_target else lerp_angle(altar_nav_angle,desired,1.0-exp(-12.0*delta))
	altar_nav_target = index


func _altar_navigation_layout(view: Vector2, player_screen: Vector2, angle: float) -> Dictionary:
	var u := minf(view.x/1280.0,view.y/720.0)
	var direction := Vector2.from_angle(angle)
	var center := player_screen+direction*100.0*u+Vector2(0,sin(ui_clock*2.6)*2.0*u)
	center = center.clamp(Vector2(55,150)*u,view-Vector2(55,150)*u)
	# If a camera boundary squeezes the marker onto the player, offset sideways.
	if center.distance_to(player_screen)<60*u:
		var a := (player_screen+direction.orthogonal()*100*u).clamp(Vector2(55,150)*u,view-Vector2(55,150)*u)
		var b := (player_screen-direction.orthogonal()*100*u).clamp(Vector2(55,150)*u,view-Vector2(55,150)*u)
		center = a if a.distance_to(player_screen)>b.distance_to(player_screen) else b
	return {"center":center,"body":Rect2(center-Vector2(23,23)*u,Vector2(46,46)*u),"pointer_center":center+direction*35.0*u,"pointer_size":Vector2(22,22)*u,"angle":angle}


func _draw_altar_navigation(view: Vector2) -> void:
	var index := _altar_navigation_target()
	if index < 0:
		return
	var angle := altar_nav_angle if index==altar_nav_target else _altar_navigation_angle(index)
	var layout := _altar_navigation_layout(view,main_ref.player.get_global_transform_with_canvas().origin,angle)
	var size: Vector2 = layout["pointer_size"]
	var body: Rect2 = layout["body"]
	draw_texture_rect(ALTAR_NAV_MEDALLION,body,false,Color(1,1,1,0.98))
	draw_set_transform(layout["pointer_center"],angle,Vector2.ONE)
	draw_texture_rect(ALTAR_NAV_POINTER,Rect2(-size*0.5,size),false,Color(1,1,1,0.92+0.08*sin(ui_clock*2.6)))
	draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)


func _draw_altar_status(view: Vector2) -> void:
	if main_ref.altar==null:
		return
	var altar=main_ref.altar
	var u:=minf(view.x/1280.0,view.y/720.0)
	var parts:=_altar_status_parts(view)
	var ready: bool=altar.startable()>=0
	var active: int=altar.active
	var count:=int(altar.completed[0])+int(altar.completed[1])
	var inside: bool=active>=0 and altar.inside()
	var bronze:=Color("#bfa16a")
	var jade:=Color("#81c5a5") if inside or active<0 else Color("#c18c57")
	var outline:=maxi(1,roundi(2*u))
	var title: Rect2=parts["title"]
	var count_rect: Rect2=parts["count"]
	var status_rect: Rect2=parts["status"]
	var detail: Rect2=parts["detail"]
	var badge: Rect2=parts["badge"]
	_draw_altar_badge(badge.get_center(),u)
	# No surrounding rectangular backplate: the artwork remains visible.
	_center_text_outline(title,"净化法坛",maxi(12,roundi(24*u)),Color("#f1d7a0"),outline)
	_card_plate(count_rect,6*u,Color("#14241e",0.84),bronze,u)
	_center_text_outline(count_rect,"%d/2"%count,maxi(9,roundi(15*u)),Color("#f1dbb3"),1)
	draw_line(Vector2(title.position.x,title.end.y+2*u),Vector2(count_rect.end.x,title.end.y+2*u),Color(bronze,0.72),maxf(0.6,u),true)
	_draw_hud_diamond(Vector2(count_rect.end.x,title.end.y+2*u),2,bronze,u)
	var ratio:=0.0
	var hint:=""
	var status: String=altar.status_text()
	if active>=0:
		ratio=clampf(float(altar.progress[active])/float(altar.DURATIONS[active]),0.0,1.0)
		status="法坛%d · %s"%[active+1,"净化中" if inside else "离坛衰减"]
		_center_text_outline(detail,"%d秒"%ceili(maxf(0.0,float(altar.DURATIONS[active])-float(altar.progress[active]))),maxi(9,roundi(16*u)),Color("#f5deb3"),outline)
	elif count==2:
		ratio=1.0
	elif ready:
		hint="按 T / 点击启动"
	else:
		var i:=1 if altar.completed[0] else 0
		if altar.available(i):
			hint="距离 %d"%roundi(main_ref.player.position.distance_to(main_ref.manor.ALTAR_SITES[i]))
		else:
			hint="守护净化 · 获取稀有材料"
	_center_text_outline(status_rect,status,_fit_font_size(status,status_rect.size.x,maxi(9,roundi(17*u)),8),Color("#e8b580") if active>=0 and not inside else Color("#eadfc6"),outline)
	_draw_altar_progress(parts["progress"],ratio,jade,u)
	_center_text_outline(parts["percent"],"%d%%"%floori(ratio*100.0),maxi(9,roundi(16*u)),Color("#f3dcb0"),outline)
	if not hint.is_empty():
		_center_text_outline(parts["hint"],hint,maxi(8,roundi(12*u)),Color("#f6d99a") if ready else Color("#d6d0bb"),1)


func _reference_panel(rect: Rect2, accent: Color, unit: float) -> void:
	draw_rect(rect, Color(0.024, 0.030, 0.032, 0.88))
	draw_rect(rect, Color(accent.r, accent.g, accent.b, 0.72), false, maxf(0.7, unit))
	var corner := 12.0 * unit
	for i in range(4):
		var x := rect.position.x if i % 2 == 0 else rect.end.x
		var y := rect.position.y if i < 2 else rect.end.y
		var x_sign := 1.0 if i % 2 == 0 else -1.0
		var y_sign := 1.0 if i < 2 else -1.0
		draw_line(Vector2(x + x_sign * 3.0 * unit, y), Vector2(x + x_sign * corner, y), accent, maxf(0.8, 1.5 * unit))
		draw_line(Vector2(x, y + y_sign * 3.0 * unit), Vector2(x, y + y_sign * corner), accent, maxf(0.8, 1.5 * unit))



func _draw_ornate_game_card(rect: Rect2, accent: Color, unit: float, red_trim: bool = true) -> void:
	var x := rect.position.x
	var y := rect.position.y
	var right := rect.end.x
	var bottom := rect.end.y
	var cut_x := minf(18.0 * unit, rect.size.x * 0.18)
	var cut_y := minf(13.0 * unit, rect.size.y * 0.18)
	var shape := PackedVector2Array([
		Vector2(x + cut_x, y), Vector2(right - cut_x, y),
		Vector2(right, y + cut_y), Vector2(right, bottom - cut_y),
		Vector2(right - cut_x, bottom), Vector2(x + cut_x, bottom),
		Vector2(x, bottom - cut_y), Vector2(x, y + cut_y)
	])
	draw_colored_polygon(shape, Color("#080a0d", 0.95))
	var outline := shape.duplicate()
	outline.append(shape[0])
	draw_polyline(outline, Color(accent.r, accent.g, accent.b, 0.96), maxf(0.9, 1.7 * unit), true)
	var inset := PackedVector2Array([
		Vector2(x + cut_x + 4.0 * unit, y + 4.0 * unit),
		Vector2(right - cut_x - 4.0 * unit, y + 4.0 * unit),
		Vector2(right - 4.0 * unit, y + cut_y + 3.0 * unit),
		Vector2(right - 4.0 * unit, bottom - cut_y - 3.0 * unit),
		Vector2(right - cut_x - 4.0 * unit, bottom - 4.0 * unit),
		Vector2(x + cut_x + 4.0 * unit, bottom - 4.0 * unit),
		Vector2(x + 4.0 * unit, bottom - cut_y - 3.0 * unit),
		Vector2(x + 4.0 * unit, y + cut_y + 3.0 * unit)
	])
	var inner_outline := inset.duplicate()
	inner_outline.append(inset[0])
	draw_polyline(inner_outline, Color(accent.r, accent.g, accent.b, 0.34), maxf(0.5, 0.75 * unit), true)
	for side in [1.0, -1.0]:
		var cx := x + 5.0 * unit if side > 0.0 else right - 5.0 * unit
		var dx := 1.0 if side > 0.0 else -1.0
		draw_line(Vector2(cx, y + cut_y + 2.0 * unit), Vector2(cx + dx * 13.0 * unit, y + 5.0 * unit), accent, maxf(0.8, 1.4 * unit), true)
		draw_line(Vector2(cx + dx * 13.0 * unit, y + 5.0 * unit), Vector2(cx + dx * 29.0 * unit, y + 5.0 * unit), Color(accent.r, accent.g, accent.b, 0.76), maxf(0.7, 1.0 * unit), true)
		draw_line(Vector2(cx, bottom - cut_y - 2.0 * unit), Vector2(cx + dx * 13.0 * unit, bottom - 5.0 * unit), accent, maxf(0.8, 1.4 * unit), true)
		draw_line(Vector2(cx + dx * 13.0 * unit, bottom - 5.0 * unit), Vector2(cx + dx * 29.0 * unit, bottom - 5.0 * unit), Color(accent.r, accent.g, accent.b, 0.76), maxf(0.7, 1.0 * unit), true)
	var top_diamond := rect.position + Vector2(rect.size.x * 0.5, 2.0 * unit)
	var bottom_diamond := Vector2(rect.get_center().x, rect.end.y - 2.0 * unit)
	for center in [top_diamond, bottom_diamond]:
		var diamond := PackedVector2Array([
			center + Vector2(0.0, -5.0 * unit), center + Vector2(6.0 * unit, 0.0),
			center + Vector2(0.0, 5.0 * unit), center + Vector2(-6.0 * unit, 0.0),
			center + Vector2(0.0, -5.0 * unit)
		])
		draw_colored_polygon(diamond, Color(accent.r, accent.g, accent.b, 0.9))
	if red_trim:
		var red := Color("#b23a32", 0.86)
		draw_arc(rect.position + Vector2(39.0, rect.size.y - 4.0) * unit, 34.0 * unit, PI * 1.10, PI * 1.78, 28, red, 2.4 * unit, true)
		draw_arc(Vector2(rect.end.x - 39.0 * unit, rect.position.y + 4.0 * unit), 34.0 * unit, PI * 0.10, PI * 0.82, 28, red, 2.4 * unit, true)
		draw_arc(rect.position + Vector2(24.0, rect.size.y * 0.5) * unit, 72.0 * unit, PI * 0.72, PI * 1.20, 28, Color("#8f2928", 0.52), 1.4 * unit, true)

func _center_text_outline(rect: Rect2, value: String, size: int, color: Color, outline_size: int = 1) -> void:
	var font: Font = INK_FONT
	var origin := _center_text_origin(rect, value, size)
	draw_string_outline(font, origin, value, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, outline_size, Color(0.015, 0.012, 0.01, 0.94))
	draw_string(font, origin, value, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, color)


func _fit_font_size(value: String, max_width: float, desired: int, minimum: int) -> int:
	var font: Font = INK_FONT
	var size := maxi(minimum, desired)
	while size > minimum and font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x > max_width:
		size -= 1
	return size


func _format_kill_count(value: int) -> String:
	var count := maxi(0, value)
	if count < 10000:
		return str(count)
	if count < 100000:
		return "%.1f万" % (float(count) / 10000.0)
	if count < 100000000:
		return "%.0f万" % (float(count) / 10000.0)
	return "%.1f亿" % (float(count) / 100000000.0)


func _reference_frame_rect(view: Vector2) -> Rect2:
	return Rect2(Vector2.ZERO, view)


func _draw_reference_frame(view: Vector2, layout: Dictionary) -> void:
	# Full-bleed ornamental frame: deliberately independent from the centered design-artboard offset.
	# This keeps the border flush with every viewport edge, including non-16:9 windows.
	draw_texture_rect(HUD_SCREEN_FRAME, _reference_frame_rect(view), false)


func _draw_circular_texture(texture: Texture2D, center: Vector2, radius: float, source_rect: Rect2 = Rect2()) -> void:
	if texture == null:
		return
	var source := source_rect
	if source.size.x <= 0.0 or source.size.y <= 0.0:
		source = Rect2(Vector2.ZERO, texture.get_size())
	var texture_size := texture.get_size()
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	for i in range(72):
		var angle := TAU * float(i) / 72.0
		var direction := Vector2(cos(angle), sin(angle))
		points.append(center + direction * radius)
		var pixel := source.position + Vector2((direction.x + 1.0) * 0.5 * source.size.x, (direction.y + 1.0) * 0.5 * source.size.y)
		uvs.append(pixel / texture_size)
		colors.append(Color.WHITE)
	draw_polygon(points, colors, uvs, texture)


func _draw_player_card(player, rect: Rect2, unit: float) -> void:
	draw_texture_rect(HUD_PLAYER_CARD_FRAME, rect, false)
	var portrait_center := rect.position + Vector2(101.5, 118.5) * unit
	var portrait: Texture2D = player.character_portrait if player.character_portrait != null else PLAYER_PORTRAIT_TEXTURE
	draw_circle(portrait_center, 75.0 * unit, Color("#08090a", 0.98))
	_draw_circular_texture(portrait, portrait_center, 75.0 * unit)
	var name_text := str(player.character_display_name)
	var name_rect := Rect2(rect.position + Vector2(197.0, 78.0) * unit, Vector2(270.0, 56.0) * unit)
	var name_size := _fit_font_size(name_text, name_rect.size.x - 12.0 * unit, maxi(18, roundi(43.0 * unit)), maxi(14, roundi(24.0 * unit)))
	_center_text_outline(name_rect, name_text, name_size, Color("#ffe4a0"), 1)
	var hp_rect := Rect2(rect.position + Vector2(197.0, 145.0) * unit, Vector2(264.0, 32.0) * unit)
	_draw_health_pill(hp_rect, player.hp / maxf(1.0, player.max_hp), Color("#d34b43"), true)
	_center_text_outline(hp_rect.grow(1.5 * unit), "%d / %d" % [COMBAT_DISPLAY.health(player.hp), COMBAT_DISPLAY.amount(player.max_hp)], maxi(12, roundi(20.0 * unit)), Color("#fff4df"), 1)


func _draw_kill_card(rect: Rect2, unit: float) -> void:
	draw_texture_rect(HUD_KILL_CARD_FRAME, rect, false)
	var label_rect := Rect2(rect.position + Vector2(25.0, 12.0) * unit, Vector2(100.0, 48.0) * unit)
	var count_rect := Rect2(rect.position + Vector2(138.0, 9.0) * unit, Vector2(112.0, 54.0) * unit)
	var count_text := _format_kill_count(main_ref.kills)
	var count_size := _fit_font_size(count_text, count_rect.size.x - 8.0 * unit, maxi(16, roundi(54.0 * unit)), maxi(13, roundi(22.0 * unit)))
	_center_text_outline(label_rect, "击杀", maxi(16, roundi(30.0 * unit)), Color("#ffe0a0"), 1)
	_center_text_outline(count_rect, count_text, count_size, Color("#ffd889"), 1)


func _draw_boss_card(rect: Rect2, unit: float) -> void:
	draw_texture_rect(HUD_BOSS_CARD_FRAME, rect, false)
	var portrait_center := rect.position + Vector2(99.0, 108.0) * unit
	draw_circle(portrait_center, 78.0 * unit, Color("#120d0d", 0.98))
	var portrait := _boss_profile_portrait()
	if portrait == BOSS_UI_PORTRAIT_DEFAULT:
		_draw_circular_texture(portrait, portrait_center, 69.0 * unit)
	else:
		_draw_circular_texture(portrait, portrait_center, 69.0 * unit, Rect2(54.0, 9.0, 84.0, 90.0))
	var objective := objective_data()
	var boss_title := str(objective.get("boss_name", main_ref.get_boss_ui_profile().get("name", "尸王")))
	var title_text := "镇邪令·" + boss_title
	var title_rect := Rect2(rect.position + Vector2(185.0, 70.0) * unit, Vector2(320.0, 52.0) * unit)
	_center_text_outline(title_rect, title_text, _fit_font_size(title_text, title_rect.size.x - 8.0 * unit, maxi(18, roundi(38.0 * unit)), maxi(14, roundi(23.0 * unit))), Color("#ffe0a0"), 1)
	var spawning := str(objective.get("kind", "")) == "survival"
	var countdown_label := "现身倒计时" if spawning else "尸王已降临"
	var countdown_rect := Rect2(rect.position + Vector2(192.0, 132.0) * unit, Vector2(145.0, 30.0) * unit)
	_center_text_outline(countdown_rect, countdown_label, maxi(12, roundi(21.0 * unit)), Color("#f4d18a"), 1)
	if spawning:
		var remaining := int(objective.get("remaining_seconds", 0))
		var countdown := "%02d:%02d" % [remaining / 60, remaining % 60]
		var pulse := 1.0 if remaining > 10 else 0.74 + 0.26 * sin(main_ref.elapsed_seconds * 13.0)
		var time_rect := Rect2(rect.position + Vector2(348.0, 125.0) * unit, Vector2(150.0, 52.0) * unit)
		_center_text_outline(time_rect, countdown, maxi(18, roundi(43.0 * unit)), Color("#ffd17c", pulse), 1)
	else:
		var boss = main_ref.get_boss()
		var status_text := "正在交战" if boss != null else "战场清理中"
		var status_rect := Rect2(rect.position + Vector2(390.0, 150.0) * unit, Vector2(150.0, 34.0) * unit)
		_center_text_outline(status_rect, status_text, maxi(13, roundi(22.0 * unit)), Color("#ffd17c"), 1)
		var progress := float(objective.get("progress", 0.0))
		_bar(Rect2(rect.position + Vector2(220.0, 205.0) * unit, Vector2(330.0, 7.0) * unit), progress, Color("#c85b46"))


func _draw_boss_health_lane(rect: Rect2, unit: float) -> void:
	var boss = main_ref.get_boss()
	if boss == null:
		return
	_draw_ornate_game_card(rect, Color("#bd7657"), unit, false)
	var title := str(main_ref.get_boss_ui_profile().get("name", "尸王"))
	_center_text_outline(Rect2(rect.position + Vector2(8.0, 0.0) * unit, Vector2(rect.size.x - 16.0 * unit, 18.0 * unit)), title, maxi(9, roundi(12.0 * unit)), Color("#f0d49a"), 1)
	_draw_metal_progress_bar(Rect2(rect.position + Vector2(16.0, 25.0) * unit, Vector2(rect.size.x / unit - 32.0, 7.0) * unit), boss.hp / maxf(1.0, boss.max_hp), Color("#c34a3e"), unit)




func _draw_xp_footer(rect: Rect2, player, unit: float) -> void:
	draw_texture_rect(HUD_XP_FOOTER_FRAME, rect, false)
	var level_center := rect.position + Vector2(64.0, 42.0) * unit
	_center_text_outline(Rect2(level_center - Vector2(38.0, 22.0) * unit, Vector2(76.0, 44.0) * unit), "Lv%d" % player.level, maxi(13, roundi(29.0 * unit)), Color("#ffe3a0"), 1)
	var xp_bar := Rect2(rect.position + Vector2(116.0, 37.0) * unit, Vector2(540.0, 20.0) * unit)
	_draw_metal_progress_bar(xp_bar, float(player.xp) / maxf(1.0, float(player.xp_to_next)), Color("#f0b94d"), unit)
	_center_text_outline(Rect2(rect.position + Vector2(660.0, 34.0) * unit, Vector2(56.0, 30.0) * unit), "%d/%d" % [player.xp, player.xp_to_next], maxi(10, roundi(20.0 * unit)), Color("#fff0c7"), 1)


func _draw_metal_progress_bar(rect: Rect2, ratio: float, fill_color: Color, unit: float) -> void:
	var amount := clampf(ratio, 0.0, 1.0)
	draw_rect(rect, Color("#100b09", 0.98))
	if amount > 0.0:
		var fill_width := rect.size.x * amount
		var fill_rect := Rect2(rect.position, Vector2(fill_width, rect.size.y))
		var shadow_color := Color(fill_color.r * 0.58, fill_color.g * 0.48, fill_color.b * 0.38, 1.0)
		var mid_color := Color(fill_color.r, fill_color.g, fill_color.b, 1.0)
		var shine_color := Color(minf(1.0, fill_color.r * 1.25 + 0.08), minf(1.0, fill_color.g * 1.18 + 0.08), minf(1.0, fill_color.b * 1.08 + 0.06), 0.76)
		draw_rect(fill_rect, shadow_color)
		draw_rect(Rect2(rect.position + Vector2(0.0, rect.size.y * 0.22), Vector2(fill_width, rect.size.y * 0.58)), mid_color)
		draw_rect(Rect2(rect.position + Vector2(0.0, rect.size.y * 0.18), Vector2(fill_width, rect.size.y * 0.20)), shine_color)
		draw_line(rect.position + Vector2(0.0, 1.0 * unit), Vector2(rect.position.x + fill_width, rect.position.y + 1.0 * unit), Color("#fff0bf", 0.58), maxf(0.65, 0.8 * unit), true)
		draw_line(Vector2(rect.position.x, rect.end.y - 1.0 * unit), Vector2(rect.position.x + fill_width, rect.end.y - 1.0 * unit), Color("#5a2d11", 0.72), maxf(0.65, 0.8 * unit), true)
		if fill_width > 4.0 * unit:
			var tip := Vector2(rect.position.x + fill_width, rect.get_center().y)
			draw_circle(tip, 2.2 * unit, Color("#ffe6a0", 0.88))
			draw_circle(tip, 4.2 * unit, Color("#e7aa43", 0.20))


func _draw_auto_skill_rail(rect: Rect2, unit: float) -> void:
	draw_texture_rect(HUD_AUTO_RAIL_FRAME, rect, false)
	_center_text_outline(Rect2(rect.position + Vector2(24.0, 74.0) * unit, Vector2(64.0, 26.0) * unit), "自动", maxi(12, roundi(21.0 * unit)), Color("#f4d18a"), 1)
	var owned := _equipped_skill_ids()
	var offsets := [50.0, 142.0, 234.0, 326.0]
	for slot_index in range(1, 4):
		var owned_index := slot_index - 1
		if owned_index >= owned.size():
			continue
		var center := rect.position + Vector2(rect.size.x / (2.0 * unit), float(offsets[slot_index])) * unit
		var skill_id := owned[owned_index]
		var data: Dictionary = main_ref.skills[skill_id]
		var evolved := str(data.get("evolved", ""))
		var icon := skill_id if evolved.is_empty() else evolved
		draw_circle(center, 29.0 * unit, Color("#090807", 0.98))
		draw_arc(center, 29.0 * unit, 0.0, TAU, 48, Color("#e2bb70", 0.96), 1.8 * unit, true)
		_draw_card_art(center, icon, _upgrade_color(icon), 23.5 * unit)
		var level_rect := Rect2(center.x - 27.0 * unit, center.y + 22.0 * unit, 54.0 * unit, 19.0 * unit)
		draw_rect(level_rect, Color("#090807", 0.96))
		draw_rect(level_rect, Color("#d2a45c", 0.88), false, maxf(0.9, 1.0 * unit))
		_center_text_outline(level_rect, "Lv%d" % int(data.get("level", 1)), maxi(11, roundi(15.0 * unit)), Color("#fff0c7"), 1)

func _boss_countdown_color(remaining: int) -> Color:
	return Color("#ff1018") if remaining <= 60 else Color("#f50912")


# Uses gameplay time, not the UI clock: a pause or card selection never advances the pulse.
static func _boss_warning_alpha(remaining: float, state: String, spawned: bool) -> float:
	if state != "playing" or spawned or remaining <= 0.0 or remaining > BOSS_WARNING_SECONDS:
		return 0.0
	var phase := fposmod(BOSS_WARNING_SECONDS-remaining,BOSS_WARNING_PERIOD)/BOSS_WARNING_PERIOD
	return BOSS_WARNING_MAX_ALPHA*(0.5-0.5*cos(TAU*phase))


func _draw_boss_arrival_warning(view: Vector2) -> void:
	var profile: Dictionary = main_ref.get_boss_ui_profile()
	var remaining := float(profile.get("spawn_time",480.0))-float(main_ref.elapsed_seconds)
	var alpha := _boss_warning_alpha(remaining,main_ref.state,main_ref.boss_spawned)
	if alpha <= 0.001:
		return
	# Full-screen translucent blood tint, with a soft perimeter; HUD is drawn above it.
	draw_rect(Rect2(Vector2.ZERO,view),Color("#df001a",alpha))
	var inset := minf(view.x,view.y)*0.15
	var outer := PackedVector2Array([Vector2.ZERO,Vector2(view.x,0),view,Vector2(0,view.y)])
	var inner := PackedVector2Array([Vector2(inset,inset),Vector2(view.x-inset,inset),view-Vector2.ONE*inset,Vector2(inset,view.y-inset)])
	var edge := Color("#b80018",alpha*1.25)
	var clear := Color("#b80018",0.0)
	for i in range(4):
		var j := (i+1)%4
		draw_polygon(PackedVector2Array([outer[i],outer[j],inner[j],inner[i]]),PackedColorArray([edge,edge,clear,clear]))


func _boss_countdown_parts(rect: Rect2, remaining: int, u: float) -> Dictionary:
	var label := "尸王现身"
	var digits := "%02d:%02d" % [remaining/60,remaining%60]
	var label_size := maxi(12,roundi(42*u))
	var digit_size := maxi(16,roundi(34*u))
	var label_width := 150*u
	var digit_width := INK_FONT.get_string_size(digits,HORIZONTAL_ALIGNMENT_LEFT,-1,digit_size).x
	var gap := 5*u
	var start := rect.get_center().x-(label_width+digit_width+gap)*0.5
	return {"label":label,"digits":digits,"label_size":label_size,"digit_size":digit_size,"label_rect":Rect2(start,rect.position.y,label_width,rect.size.y),"digit_rect":Rect2(start+label_width+gap,rect.position.y,digit_width,rect.size.y)}


# The CJK ink font has very fine strokes; a one-pixel red inner
# outline reinforces blood-red readability instead of a hollow dark outline.
func _draw_boss_blood_text(rect: Rect2, value: String, size: int, blood: Color, u: float) -> void:
	var origin := _center_text_origin(rect,value,size)
	var edge := maxi(2,roundi(3*u))
	var inner := maxi(1,roundi(u))
	draw_string_outline(INK_FONT,origin,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,edge,Color("#350608",0.95))
	draw_string_outline(INK_FONT,origin,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,inner,blood)
	draw_string(INK_FONT,origin,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,blood.lightened(0.06))


func _draw_battle_clock(rect: Rect2, u: float) -> void:
	var center:=rect.get_center()
	var bronze:=Color("#bda171")
	var title_rect:=Rect2(center+Vector2(-45,-23)*u,Vector2(110,18)*u)
	_center_text_outline(title_rect,"镇 邪 时 长",maxi(10,roundi(15*u)),Color("#f5deb3"),1)
	var number_rect:=Rect2(center+Vector2(-45,-4)*u,Vector2(110,29)*u)
	_center_text_outline(number_rect,_format_time(main_ref.elapsed_seconds),maxi(14,roundi(29*u)),Color("#fff0c9"),2)
	var icon_rect:=Rect2(center+Vector2(-91,-23)*u,Vector2(44,46)*u)
	_draw_clock_ornament(icon_rect,u)
	for side: float in [-1.0,1.0]:
		var at:=center+Vector2(104*side,0)*u
		draw_line(at-Vector2(12*side,0)*u,at,Color(bronze,0.8),maxf(0.6,u),true)
		_draw_hud_diamond(at,2.2,bronze,u)


func _draw_clock_ornament(rect: Rect2, _u: float) -> void:
	var size:=BRONZE_HOURGLASS.get_size()
	var scale:=minf(rect.size.x/size.x,rect.size.y/size.y)
	var fitted:=size*scale
	draw_texture_rect(BRONZE_HOURGLASS,Rect2(rect.get_center()-fitted*0.5,fitted),false)


func _draw_reference_hud(view: Vector2) -> void:
	var player = main_ref.player
	if player == null:
		return
	var l := _reference_hud_layout(view)
	var u: float = l["scale"]
	var health: Rect2 = l["health"]
	var level: Rect2 = l["level"]
	_draw_blood_rail(health,player.hp/maxf(1,player.max_hp),player_health_fx,u,true)
	_draw_player_level_seal(level,player.level,u)
	_center_text_outline(health,"%d/%d" % [COMBAT_DISPLAY.health(player.hp),COMBAT_DISPLAY.amount(player.max_hp)],maxi(10,roundi(19*u)),Color("#fff5e3"),maxi(1,roundi(1.5*u)))
	_draw_kill_feedback(l["kills"],u)
	_draw_battle_clock(l["time"],u)
	var goal: Dictionary = objective_data()
	var objective: Rect2 = l["objective"]
	var title_rect:=Rect2(objective.position,Vector2(objective.size.x,28*u))
	var goal_title:=str(goal["title"]).replace("当前目标 · ","")
	var title_c:=title_rect.get_center()
	var survival:=str(goal["kind"])=="survival"
	var title_size:=_fit_font_size(goal_title,(144 if survival else 250)*u,maxi(10,roundi(22*u)),8)
	_center_text_outline(title_rect,goal_title,title_size,Color("#f0d7a5"),maxi(1,roundi(2*u)))
	if survival:
		var bronze:=Color("#b19a67")
		var at:=title_c+Vector2(-78,0)*u
		draw_line(at-Vector2(28,0)*u,at,Color(bronze,0.85),maxf(0.6,u),true)
		_draw_hud_diamond(at,2.5,bronze,u)
		# Small vermilion seal, beside (not over) the mission title.
		var seal:=Rect2(title_c+Vector2(72,-11)*u,Vector2(13,23)*u)
		draw_rect(seal,Color("#521816",0.87))
		draw_rect(seal,Color("#d36b59"),false,maxf(0.7,u))
		_center_text_outline(Rect2(seal.position,Vector2(seal.size.x,seal.size.y*0.5)),"镇",maxi(6,roundi(8*u)),Color("#e98572"),1)
		_center_text_outline(Rect2(seal.position+Vector2(0,seal.size.y*0.5),Vector2(seal.size.x,seal.size.y*0.5)),"邪",maxi(6,roundi(8*u)),Color("#e98572"),1)
	var detail_rect := Rect2(objective.position+Vector2(0,28*u),Vector2(objective.size.x,46*u))
	if str(goal["kind"]) == "survival":
		var parts := _boss_countdown_parts(detail_rect,int(goal["remaining_seconds"]),u)
		var blood := _boss_countdown_color(int(goal["remaining_seconds"]))
		var label_bounds: Rect2=parts["label_rect"]
		var label_size := BOSS_BLOOD_CALLIGRAPHY.get_size()
		var label_scale := minf(label_bounds.size.x/label_size.x,label_bounds.size.y/label_size.y)
		var ink_rect:=Rect2(label_bounds.get_center()-label_size*label_scale*0.5,label_size*label_scale)
		draw_texture_rect(BOSS_BLOOD_CALLIGRAPHY,ink_rect.grow(1.3*u),false,Color("#200004",0.92))
		draw_texture_rect(BOSS_BLOOD_CALLIGRAPHY,ink_rect,false,blood)
		_draw_boss_blood_text(parts["digit_rect"],parts["digits"],parts["digit_size"],blood,u)
	else:
		_center_text(detail_rect,str(goal["detail"]),maxi(8,roundi(12*u)),INK_JADE)
	var boss = main_ref.get_boss()
	if boss != null:
		var b: Rect2 = l["boss"]
		_center_text_outline(Rect2(b.position,Vector2(b.size.x,22*u)), "%s · %s阶段  %d%%" % [goal["boss_name"],"二" if boss.boss_phase==2 else "一",ceili(100*boss.hp/maxf(1,boss.max_hp))],maxi(9,roundi(15*u)),INK_BONE,1)
		var boss_rail: Rect2 = l["boss_health"]
		_draw_blood_rail(boss_rail,boss.hp/maxf(1,boss.max_hp),boss_health_fx,u,false)
		var midpoint := Vector2(boss_rail.get_center().x,boss_rail.position.y)
		draw_line(midpoint,midpoint+Vector2(0,boss_rail.size.y),Color(INK_BONE,0.58),maxf(0.7,u))

	var pause: Vector2 = l["pause_center"]
	for x in [-5,5]:
		draw_rect(Rect2(pause+Vector2(x-2,-9)*u,Vector2(4,18)*u),INK_BONE)
	var ids := _equipped_skill_ids()
	var cells: Array = l["slot_cells"]
	var row_u: float = l["row_scale"]
	for i in range(cells.size()):
		var sid: String = ids[i]
		var data: Dictionary = main_ref.skills[sid]
		_draw_compact_skill_cell(cells[i],_shown_skill(sid,data),int(data.get("level",1)),not str(data.get("evolved","")).is_empty(),row_u,float(hud_skill_flashes.get("skill:"+sid,0.0)))
		_draw_skill_flash(cells[i], "skill:"+sid, row_u)
	var general_ids := _equipped_general_ids()
	var general_cells: Array = l["general_cells"]
	if not cells.is_empty() and not general_cells.is_empty():
		var x: float = (cells.back().end.x + general_cells[0].position.x)*0.5
		draw_line(Vector2(x,cells[0].position.y+5*u),Vector2(x,cells[0].end.y),Color(INK_JADE,0.48),maxf(0.6,u))
	for i in range(general_cells.size()):
		var id: String = general_ids[i]
		var rect: Rect2 = general_cells[i]
		draw_rect(rect,Color("#101a18",0.90))
		draw_texture_rect_region(INK_ICONS,rect.grow(-1.5*row_u),_ink_icon_region(id))
		draw_rect(rect,Color(INK_JADE,0.85),false,maxf(0.65,row_u))
		_draw_skill_flash(rect, "general:"+id, row_u)
	_draw_reference_controls(view,u)
	var xp: Rect2 = l["xp"]
	var ratio := clampf(float(player.xp)/maxf(1,player.xp_to_next),0.0,1.0)
	var shown := ratio if xp_fx < 0 else xp_fx
	draw_rect(xp,Color("#18192d",0.98))
	if shown > 0:
		var fill := Rect2(xp.position,Vector2(xp.size.x*shown,xp.size.y))
		draw_rect(fill,Color("#5954b8"))
		draw_rect(Rect2(fill.position,Vector2(fill.size.x,fill.size.y*0.40)),Color("#a4a1ff"))
		draw_line(Vector2(fill.end.x,fill.position.y),fill.end,Color("#d5d0ff"),maxf(1.0,u))
	_center_text_outline(l["xp_label"],"%d%%"%floori(ratio*100.0),maxi(9,roundi(14*u)),INK_BONE,1)


func _compact_skill_badge_rect(rect: Rect2, u: float) -> Rect2:
	# Badge stays entirely inside the image frame, including at compact resolutions.
	return Rect2(rect.end-Vector2(29,17)*u,Vector2(26,14)*u)


func _draw_compact_skill_cell(rect: Rect2, id: String, level: int, evolved: bool, u: float, flash: float = 0.0) -> void:
	draw_rect(rect,Color("#101a18",0.94))
	var region := _skill_selection_art_region(id)
	var art := rect.grow(-2*u)
	if region.has_area():
		region = Rect2(region.get_center()-Vector2.ONE*104,Vector2.ONE*208)
		draw_texture_rect_region(SKILL_SELECTION_PAINTED_ATLAS,art,region,Color.WHITE,false,true)
	else:
		_draw_card_art(art.get_center(),id,INK_JADE,art.size.x*0.45)
	var accent := Color("#d3aa70") if evolved else INK_JADE
	var badge := _compact_skill_badge_rect(rect,u)
	# A restrained dark fade behind the number instead of a box over the frame.
	draw_rect(badge,Color("#080e0d",0.80))
	var label := "Lv%d"%level
	var font_size := _fit_font_size(label,badge.size.x-2*u,maxi(7,roundi((12+clampf(flash/0.65,0,1))*u)),6)
	_center_text_outline(badge,label,font_size,Color("#fff4de"),1)
	if evolved:
		var seal := Rect2(rect.position+Vector2(3,3)*u,Vector2.ONE*13*u)
		draw_rect(seal,Color("#874237",0.95))
		_center_text_outline(seal,"化",maxi(7,roundi(10*u)),Color("#fff4de"),1)
	# Always draw the complete border last. Small jade corner highlights echo the original concept.
	draw_rect(rect,Color("#182321"),false,maxf(0.65,2*u))
	draw_rect(rect.grow(-0.8*u),Color(accent,0.92),false,maxf(0.6,u))
	for corner in [Vector2(1,1),Vector2(-1,1),Vector2(1,-1),Vector2(-1,-1)]:
		var p := Vector2(rect.position.x+1.4*u if corner.x>0 else rect.end.x-1.4*u,rect.position.y+1.4*u if corner.y>0 else rect.end.y-1.4*u)
		var c := accent.lightened(0.25)
		draw_line(p,p+Vector2(corner.x*5*u,0),c,maxf(0.7,1.2*u),true)
		draw_line(p,p+Vector2(0,corner.y*5*u),c,maxf(0.7,1.2*u),true)


func _draw_player_level_seal(rect: Rect2, level: int, u: float) -> void:
	# A single clean ink-jade plaque, with a slim bronze rim and restrained inner bevel.
	var corners := PackedVector2Array([
		rect.position+Vector2(4,0)*u,Vector2(rect.end.x-4*u,rect.position.y),
		Vector2(rect.end.x,rect.position.y+4*u),Vector2(rect.end.x,rect.end.y-4*u),
		rect.end-Vector2(4,0)*u,Vector2(rect.position.x+4*u,rect.end.y),
		Vector2(rect.position.x,rect.end.y-4*u),Vector2(rect.position.x,rect.position.y+4*u)])
	draw_colored_polygon(corners,Color("#172522"))
	var outline := corners.duplicate()
	outline.append(corners[0])
	draw_polyline(outline,Color("#b69a70"),maxf(0.8,1.35*u),true)
	draw_line(rect.position+Vector2(5,3)*u,Vector2(rect.end.x-5*u,rect.position.y+3*u),Color("#738d77",0.62),maxf(0.6,u),true)
	var label := "Lv%d"%level
	var size := _fit_font_size(label,rect.size.x-6*u,maxi(9,roundi(15*u)),7)
	_center_text_outline(rect,label,size,Color("#fff0d5"),1)


func _track_health(track: Dictionary, ratio: float, delta: float, reset: bool) -> Dictionary:
	ratio = clampf(ratio,0.0,1.0)
	if reset or track.is_empty():
		return {"value":ratio,"display":ratio,"trail":ratio,"hit":0.0,"heal":0.0,"delay":0.0}
	var old: float = track["value"]
	if ratio < old-0.00001:
		track["trail"] = maxf(float(track["trail"]),old)
		track["value"] = ratio
		track["display"] = ratio
		track["delay"] = 0.22
		track["hit"] = 1.0
		track["heal"] = 0.0
	elif ratio > old+0.00001:
		track["value"] = ratio
		track["heal"] = 1.0
		track["hit"] = 0.0
		track["trail"] = ratio
		track["delay"] = 0.0
	track["display"] = move_toward(float(track.get("display",ratio)),ratio,delta*3.0)
	track["hit"] = move_toward(float(track["hit"]),0.0,delta*3.5)
	track["heal"] = move_toward(float(track["heal"]),0.0,delta*2.5)
	track["delay"] = maxf(0.0,float(track["delay"])-delta)
	if float(track["delay"]) <= 0.0:
		track["trail"] = move_toward(float(track["trail"]),ratio,delta*0.8)
	return track


func _advance_vital_feedback(delta: float) -> void:
	if main_ref == null or main_ref.player == null:
		return
	var player = main_ref.player
	var id: int = player.get_instance_id()
	var reset: bool = id != feedback_player_id or main_ref.state != "playing" or xp_level > int(player.level)
	feedback_player_id = id
	player_health_fx = _track_health(player_health_fx,player.hp/maxf(1,player.max_hp),delta,reset)
	var boss = main_ref.get_boss()
	if boss == null:
		boss_health_fx.clear()
		feedback_boss_id = -1
	else:
		var bid: int = boss.get_instance_id()
		boss_health_fx = _track_health(boss_health_fx,boss.hp/maxf(1,boss.max_hp),delta,reset or bid!=feedback_boss_id)
		feedback_boss_id = bid
	var xp := clampf(float(player.xp)/maxf(1,player.xp_to_next),0.0,1.0)
	if reset or xp_level != int(player.level) or xp_fx < 0 or xp < xp_fx:
		xp_fx = xp
	else:
		xp_fx = move_toward(xp_fx,xp,delta*2.5)
	xp_level = player.level
	var levels: Dictionary = {}
	for sid in _equipped_skill_ids():
		levels["skill:"+sid] = int(main_ref.skills[sid].get("level",1))
	for gid in _equipped_general_ids():
		levels["general:"+gid] = int(main_ref.general_upgrade_levels[gid])
	if reset or hud_skill_levels.is_empty():
		hud_skill_flashes.clear()
	for key in levels:
		if not reset and hud_skill_levels.has(key) and int(levels[key]) > int(hud_skill_levels[key]):
			hud_skill_flashes[key] = 0.65
	for key in hud_skill_flashes.keys():
		hud_skill_flashes[key] = maxf(0.0,float(hud_skill_flashes[key])-delta)
		if float(hud_skill_flashes[key]) <= 0 or not levels.has(key):
			hud_skill_flashes.erase(key)
	hud_skill_levels = levels


func _draw_skill_flash(rect: Rect2, key: String, u: float) -> void:
	var strength := clampf(float(hud_skill_flashes.get(key,0.0))/0.65,0.0,1.0)
	if strength > 0:
		draw_rect(rect.grow(-0.6*u),Color("#ffdc94",strength),false,maxf(0.8,1.5*u))


func _draw_blood_rail(rect: Rect2, ratio: float, track: Dictionary, u: float, is_player: bool) -> void:
	if is_player:
		_draw_player_blood_pill(rect,ratio,track,u)
		return
	# Preserve the approved boss bar placement and geometry.
	ratio = clampf(ratio,0.0,1.0)
	var frame := rect.grow(3*u)
	var bronze := Color("#a78b60")
	draw_rect(frame,Color("#090807",0.95))
	draw_rect(frame,bronze,false,maxf(0.8,1.2*u))
	draw_rect(rect,Color("#160d0e"))
	for side in [-1.0,1.0]:
		var tip := Vector2(rect.get_center().x+side*(rect.size.x*0.5+3*u),rect.get_center().y)
		var diamond := PackedVector2Array([tip+Vector2(0,-6)*u,tip+Vector2(side*7,0)*u,tip+Vector2(0,6)*u,tip-Vector2(side*3,0)*u,tip+Vector2(0,-6)*u])
		draw_colored_polygon(diamond,Color("#221a13"))
		draw_polyline(diamond,bronze,maxf(0.8,u),true)
	var trail := maxf(ratio,clampf(float(track.get("trail",ratio)),0,1))
	if trail > ratio:
		draw_rect(Rect2(rect.position+Vector2(rect.size.x*ratio,0),Vector2(rect.size.x*(trail-ratio),rect.size.y)),Color("#d67c6b",0.85))
	var display := clampf(float(track.get("display",ratio)),0.0,ratio) if is_equal_approx(float(track.get("value",ratio)),ratio) else ratio
	var width := rect.size.x*display
	if width <= 0.0:
		return
	var pulse := 0.0
	var hit := float(track.get("hit",0.0))*0.18
	var tint := Color("#ff6750")
	for i in range(8):
		var t := float(i)/7.0
		var color := Color("#710d16").lerp(Color("#cf312b"),sin(t*PI)*0.85+0.13)
		color = color.lerp(tint,clampf(pulse+hit,0,1))
		draw_rect(Rect2(rect.position+Vector2(0,rect.size.y*i/8.0),Vector2(width,rect.size.y/8.0+0.2)),color)
	# Draw a few low-amplitude animated veins entirely inside the filled area.
	for i in range(3):
		var points := PackedVector2Array()
		var samples := clampi(ceili(width/maxf(1.0,10*u)),2,64)
		for j in range(samples+1):
			var x := width*float(j)/samples
			var y := rect.size.y*(0.28+0.20*i+0.10*sin(x/maxf(u,0.001)*0.055+ui_clock*(0.8+i*0.25)+i*2.2)+0.045*sin(x/maxf(u,0.001)*0.16-ui_clock))
			points.append(rect.position+Vector2(x,y))
		draw_polyline(points,Color("#ff694c",0.20+hit),maxf(0.6,u*0.8),true)
	draw_line(rect.position,rect.position+Vector2(width,0),Color("#f7775b",0.7),maxf(0.65,u),true)
	draw_line(rect.position+Vector2(width,0),rect.position+Vector2(width,rect.size.y),Color("#ffb18a",0.92),maxf(1.0,1.3*u),true)


func _hud_capsule(rect: Rect2) -> PackedVector2Array:
	var r := rect.size.y*0.5
	var points := PackedVector2Array()
	var right := Vector2(rect.end.x-r,rect.get_center().y)
	var left := Vector2(rect.position.x+r,rect.get_center().y)
	for i in range(17):
		var angle := -PI*0.5+PI*float(i)/16.0
		points.append(right+Vector2(cos(angle),sin(angle))*r)
	for i in range(17):
		var angle := PI*0.5+PI*float(i)/16.0
		points.append(left+Vector2(cos(angle),sin(angle))*r)
	return points


func _hud_clip_axis(points: PackedVector2Array, axis: int, limit: float, greater: bool) -> PackedVector2Array:
	# Sutherland-Hodgman half-plane clip: no fake minimum fill or spill outside round ends.
	var result := PackedVector2Array()
	if points.is_empty():
		return result
	var previous := points[-1]
	var prev_inside := previous[axis]>=limit if greater else previous[axis]<=limit
	for point in points:
		var inside := point[axis]>=limit if greater else point[axis]<=limit
		if inside != prev_inside:
			var t := (limit-previous[axis])/(point[axis]-previous[axis])
			var crossing := previous.lerp(point,t)
			crossing[axis] = limit
			if result.is_empty() or result[-1].distance_squared_to(crossing)>0.00000001:
				result.append(crossing)
		if inside and (result.is_empty() or result[-1].distance_squared_to(point)>0.00000001):
			result.append(point)
		previous = point
		prev_inside = inside
	if result.size()>1 and result[0].distance_squared_to(result[-1])<=0.00000001:
		result.resize(result.size()-1)
	return result


func _hud_capsule_fill(rect: Rect2, from_ratio: float, to_ratio: float) -> PackedVector2Array:
	if to_ratio<=from_ratio:
		return PackedVector2Array()
	var shape := _hud_capsule(rect)
	shape = _hud_clip_axis(shape,0,rect.position.x+rect.size.x*clampf(from_ratio,0,1),true)
	return _hud_clip_axis(shape,0,rect.position.x+rect.size.x*clampf(to_ratio,0,1),false)


func _hud_capsule_y_range(rect: Rect2, x: float) -> Vector2:
	var r := rect.size.y*0.5
	var dx := maxf(0.0,absf(x-rect.get_center().x)-(rect.size.x*0.5-r))
	var dy := sqrt(maxf(0.0,r*r-dx*dx))
	return Vector2(rect.get_center().y-dy,rect.get_center().y+dy)


func _draw_player_blood_pill(rect: Rect2, ratio: float, track: Dictionary, u: float) -> void:
	ratio = clampf(ratio,0.0,1.0)
	var outer := _hud_capsule(rect.grow(2.5*u))
	draw_colored_polygon(outer,Color("#40352a"))
	var outline := outer.duplicate()
	outline.append(outer[0])
	draw_polyline(outline,Color("#b39a70"),maxf(0.8,1.1*u),true)
	draw_colored_polygon(_hud_capsule(rect.grow(1.0*u)),Color("#0b100e"))
	draw_colored_polygon(_hud_capsule(rect),Color("#190f10"))
	var trail := maxf(ratio,clampf(float(track.get("trail",ratio)),0,1))
	var residue := _hud_capsule_fill(rect,ratio,trail)
	if residue.size()>=3 and not Geometry2D.triangulate_polygon(residue).is_empty():
		draw_colored_polygon(residue,Color("#d67c6b",0.85))
	var display := clampf(float(track.get("display",ratio)),0.0,ratio) if is_equal_approx(float(track.get("value",ratio)),ratio) else ratio
	var fill := _hud_capsule_fill(rect,0.0,display)
	if fill.size()<3 or Geometry2D.triangulate_polygon(fill).is_empty():
		return
	var pulse := (0.06+0.05*sin(ui_clock*5.0)) if ratio<=0.25 and main_ref.state=="playing" else 0.0
	var hit := float(track.get("hit",0.0))*0.18
	# One convex, clipped polygon with per-vertex tint. Avoid micro-sliver bands
	# in Godot 4.5.1 when the bar has only a few pixels of HP remaining.
	var colors := PackedColorArray()
	for point in fill:
		var t := clampf((point.y-rect.position.y)/rect.size.y,0,1)
		var color := Color("#d94137").lerp(Color("#81121b"),t)
		colors.append(color.lerp(Color("#ff6750"),clampf(pulse+hit,0,1)))
	draw_polygon(fill,colors)
	var width := rect.size.x*display
	if width>3*u:
		for i in range(3):
			var points := PackedVector2Array()
			var samples := clampi(ceili(width/maxf(1.0,8*u)),2,64)
			for j in range(samples+1):
				var x := lerpf(rect.position.x+minf(2*u,width*0.5),rect.position.x+width-minf(1*u,width*0.25),float(j)/samples)
				var y := rect.position.y+rect.size.y*(0.30+0.18*i+0.09*sin((x-rect.position.x)/maxf(u,0.001)*0.055+ui_clock*(0.8+i*0.25)+i*2.2))
				var bounds := _hud_capsule_y_range(rect.grow(-0.8*u),x)
				points.append(Vector2(x,clampf(y,bounds.x,bounds.y)))
			draw_polyline(points,Color("#ff7656",0.18+hit),maxf(0.5,0.65*u),true)
	if display<0.999:
		var tip_x := rect.position.x+width
		var tip := _hud_capsule_y_range(rect,tip_x)
		if tip.y-tip.x>2*u:
			draw_line(Vector2(tip_x,tip.x+0.65*u),Vector2(tip_x,tip.y-0.65*u),Color("#ffbd9a",0.82),maxf(0.7,u),true)
	var heal := float(track.get("heal",0.0))
	if heal>0:
		draw_colored_polygon(fill,Color("#83e5ab",heal*0.18))


func _advance_kill_feedback(delta: float) -> void:
	if main_ref == null:
		return
	var count := maxi(0,int(main_ref.kills))
	# Initial snapshots, paused/overlay states and restarts are not kills.
	if kill_last_count < 0 or main_ref.state != "playing" or count < kill_last_count:
		kill_last_count = count
		kill_feedback_age = KILL_FEEDBACK_DURATION
		kill_feedback_delta = 0
		kill_feedback_milestone = false
		return
	if count > kill_last_count:
		var chained := kill_feedback_age < KILL_BURST_WINDOW
		kill_feedback_delta = (kill_feedback_delta if chained else 0) + count - kill_last_count
		kill_feedback_milestone = (kill_feedback_milestone and chained) or floori(float(count)/KILL_MILESTONE_STEP) > floori(float(kill_last_count)/KILL_MILESTONE_STEP)
		kill_last_count = count
		kill_feedback_age = 0.0
	else:
		kill_feedback_age = minf(KILL_FEEDBACK_DURATION,kill_feedback_age+maxf(0.0,delta))
		if kill_feedback_age >= KILL_FEEDBACK_DURATION:
			kill_feedback_delta = 0
			kill_feedback_milestone = false


func _draw_kill_feedback(rect: Rect2, u: float) -> void:
	var playing: bool = main_ref.state == "playing"
	var t := clampf(kill_feedback_age/KILL_FEEDBACK_DURATION,0.0,1.0) if playing else 1.0
	var pulse := sin(PI*minf(1.0,t*2.4)) if t < 1.0 else 0.0
	var fade := 1.0-t
	var center := rect.get_center()
	var label := Rect2(rect.position+Vector2(0,2)*u,Vector2(rect.size.x,23*u))
	_center_text_outline(label,"斩 邪",maxi(10,roundi(20*u)),Color("#f0d7a5"),1)
	for side: float in [-1.0,1.0]:
		_draw_hud_diamond(label.get_center()+Vector2(side*43,0)*u,3,Color("#bda171"),u)
	var number := _format_kill_count(main_ref.kills)
	var number_rect := Rect2(rect.position+Vector2(0,25)*u,Vector2(rect.size.x,52*u))
	var size := _fit_font_size(number,rect.size.x-8*u,maxi(15,roundi((47.0+7.0*pulse)*u)),8)
	var tint := Color("#fff0c9").lerp(Color("#ffd5b1"),pulse)
	_center_text_outline(number_rect,number,size,tint,maxi(1,roundi(2*u)))
	# Dry vermilion brush underline; no frame or permanent pulsing glow.
	var y := rect.position.y+80*u
	var half := (53.0+12.0*pulse)*u
	draw_colored_polygon(PackedVector2Array([Vector2(center.x-half,y+6*u),Vector2(center.x-half+20*u,y+1*u),Vector2(center.x+half,y-6*u),Vector2(center.x+half-8*u,y-1*u),Vector2(center.x-9*u,y+4*u)]),Color("#cb5147",0.96))
	if t < 1.0 and kill_feedback_delta>0:
		var plus := Rect2(rect.position+Vector2(0,87-5*t)*u,Vector2(rect.size.x,20*u))
		_center_text_outline(plus,"+"+_format_kill_count(kill_feedback_delta),maxi(9,roundi(17*u)),Color("#f8b08a",fade),1)
		var strength := 1.0 if kill_feedback_milestone else 0.55
		for side: float in [-1.0,1.0]:
			var origin := Vector2(center.x+side*(44+19*t)*u,y-23*u)
			draw_line(origin+Vector2(-side*12,-12)*u,origin+Vector2(side*10,7)*u,Color(INK_RED,fade*strength),maxf(0.7,2.2*u),true)
			if kill_feedback_milestone:
				draw_line(origin+Vector2(-side*4,-20)*u,origin+Vector2(side*15,-4)*u,Color("#f8b08a",fade*0.85),maxf(0.7,u),true)


func _draw_reference_controls(view: Vector2, unit: float) -> void:
	var l := _touch_layout(view)
	if _is_mobile() or touch_mode:
		var joy: Vector2 = l["joystick_center"]
		var radius: float = l["joystick_radius"]
		draw_circle(joy,radius,Color("#152320",0.72))
		draw_arc(joy,radius,0,TAU,64,INK_JADE,1.5*unit,true)
		draw_circle(joy+main_ref.player.mobile_move*radius*0.6,20*unit,Color("#82a99b",0.65))
	var heal_available: bool = main_ref.heal_charges > 0 and main_ref.player.hp < main_ref.player.max_hp
	_ink_action(l["heal_center"],l["heal_radius"],"heal","%d/2"%main_ref.heal_charges,"E",heal_available,0.0,unit)
	var cd: float = main_ref.active_skill_cooldown
	_ink_action(l["skill_center"],l["skill_radius"],"control_art","%.1f秒"%cd if cd>0 else "就绪","Q / 空格",cd<=0,cd/maxf(0.1,main_ref.active_skill_base_cooldown),unit)

	var blink_cd: float = main_ref.player.blink_cooldown
	_ink_blink_action(l["blink_center"],l["blink_radius"],blink_cd,main_ref.player.BLINK_COOLDOWN,unit)
	if is_instance_valid(main_ref.ultimate) and not main_ref.ultimate.element.is_empty():
		_draw_ultimate_action(l["ultimate_center"],l["ultimate_radius"],unit)
	if is_instance_valid(main_ref.secondary_ultimate) and not main_ref.secondary_ultimate.element.is_empty():
		var second=main_ref.secondary_ultimate
		_draw_ultimate_slot(l["ultimate_secondary_center"],l["ultimate_radius"],unit,second.element,clampf(float(second.energy)/second.RECHARGE,0,1),second.active,"2",main_ref.ultimate_coordinator.blocked(second))
	var fusion=main_ref.fusion_ultimate
	if is_instance_valid(fusion) and not fusion.recipe_id.is_empty():
		_draw_ultimate_visual(l["ultimate_fusion_center"],l["ultimate_radius"],unit,fusion.definition(),fusion.icon(),Rect2(),clampf(float(fusion.energy)/fusion.RECHARGE,0,1),fusion.active,"3",main_ref.ultimate_coordinator.blocked(fusion))


func _draw_ultimate_action(center: Vector2, radius: float, u: float) -> void:
	var ult=main_ref.ultimate
	_draw_ultimate_slot(center,radius,u,ult.element,clampf(float(ult.energy)/ult.RECHARGE,0,1),ult.active,"1",main_ref.ultimate_coordinator.blocked(ult))


# Art comes from the approved single-element ultimate atlas, not a generated HUD mockup.
# A key label is a parameter so 1/2/3 can be mapped without changing slot placement later.
func _draw_ultimate_slot(center: Vector2, radius: float, u: float, element: String, ratio: float, casting: bool, key: String, blocked: bool=false) -> void:
	var ult=main_ref.ultimate
	var definition: Dictionary=ult.DEFINITIONS[element]
	_draw_ultimate_visual(center,radius,u,definition,ULTIMATE_VFX.FIRE_ICON if element=="fire" else ult.vfx.atlas,Rect2() if element=="fire" else ULTIMATE_VFX.region(element),ratio,casting,key,blocked)


func _draw_ultimate_visual(center: Vector2,radius: float,u: float,definition: Dictionary,texture: Texture2D,source: Rect2,ratio: float,casting: bool,key: String,blocked: bool) -> void:
	var color: Color=definition["color"]
	var ready: bool=ratio>=1 and not casting and not blocked
	draw_circle(center,radius,Color("#14201d"))
	if texture!=null:
		_draw_circular_texture(texture,center,radius-4*u,source)
	if not ready:
		draw_circle(center,radius-3*u,Color("#07100f",0.50))
	draw_arc(center,radius,0,TAU,64,Color(color,0.42),2*u,true)
	draw_arc(center,radius,-PI/2,-PI/2+TAU*ratio,64,color,3*u,true)
	if ready:
		draw_arc(center,radius+3*u,0,TAU,64,Color(color,0.3+0.16*sin(ui_clock*4)),1.5*u,true)
	var label: String="释放中" if casting else ("就绪" if ready else ("待释放" if blocked and ratio>=1 else "%d%%"%floori(ratio*100)))
	var status:=Rect2(center+Vector2(-radius,radius-20*u),Vector2(radius*2,20*u))
	draw_rect(status,Color("#091210",0.77))
	_center_text_outline(status,label,maxi(9,roundi(12*u)),INK_BONE,1)
	var key_rect:=Rect2(center+Vector2(-radius+1*u,-radius+1*u),Vector2(18,18)*u)
	_card_plate(key_rect,3*u,Color("#14241e",0.94),Color(color,0.90),u)
	_center_text_outline(key_rect,key,maxi(9,roundi(12*u)),Color("#f4dfad"),1)
	var name_rect:=Rect2(center.x-43*u,center.y+radius+2*u,86*u,19*u)
	_center_text_outline(name_rect,str(definition["name"]),maxi(10,roundi(13*u)),Color("#f5e8c9").lerp(color,0.20),maxi(1,roundi(2*u)))


func _ink_blink_action(center: Vector2, radius: float, cd: float, total: float, u: float) -> void:
	# Compact neutral control icon; existing skill artwork stays untouched.
	var ready := cd <= 0.0
	var tint := INK_JADE if ready else Color("#62746e")
	draw_circle(center,radius,Color("#101a18"))
	draw_arc(center,radius,0,TAU,48,tint,1.6*u,true)
	for i in range(2):
		var x := (-11.0 + i*11.0)*u
		var points := PackedVector2Array([center+Vector2(x-4*u,-12*u),center+Vector2(x+4*u,-5*u),center+Vector2(x-4*u,2*u)])
		draw_polyline(points,tint,2.5*u,true)
	if not ready:
		draw_arc(center,radius,-PI/2,-PI/2+TAU*clampf(cd/total,0,1),48,INK_RED,2.5*u,true)
	var status := "闪身" if ready else "%.1f秒"%cd
	_center_text_outline(Rect2(center+Vector2(-radius,5*u),Vector2(radius*2,19*u)),status,maxi(8,roundi(12*u)),INK_BONE,1)
	_center_text(Rect2(center+Vector2(-radius,radius+2*u),Vector2(radius*2,16*u)),"Shift",maxi(8,roundi(10*u)),INK_BONE)


func _draw_action_keycap(center: Vector2, radius: float, key: String, unit: float) -> void:
	var rect := Rect2(Vector2(center.x - 23.0 * unit, center.y + radius * 0.66), Vector2(46.0, 26.0) * unit)
	var tab := PackedVector2Array([
		rect.position + Vector2(6.0, 0.0) * unit,
		rect.position + Vector2(rect.size.x - 6.0 * unit, 0.0),
		rect.position + Vector2(rect.size.x, 8.0 * unit),
		rect.position + Vector2(rect.size.x - 6.0 * unit, rect.size.y),
		rect.position + Vector2(6.0 * unit, rect.size.y),
		rect.position + Vector2(0.0, 8.0 * unit)
	])
	draw_colored_polygon(tab, Color("#100e0b", 0.98))
	var outline := tab.duplicate()
	outline.append(tab[0])
	draw_polyline(outline, Color("#d5ad70", 0.98), 1.25 * unit, true)
	_center_text_outline(rect, key, maxi(8, roundi(17.0 * unit)), Color("#f5d99a"), 1)

func _boss_profile_portrait() -> Texture2D:
	var profile: Dictionary = main_ref.get_boss_ui_profile()
	var path := str(profile.get("portrait_path", ""))
	# When future chapters define their own portrait, load once through the engine's
	# resource cache rather than hard-coding a new boss face in the HUD.
	if path.is_empty() or path == "res://assets/sprites/enemy_boss.svg":
		return BOSS_UI_PORTRAIT_DEFAULT
	var resource := load(path) as Texture2D
	return resource if resource != null else BOSS_UI_PORTRAIT_DEFAULT


func _equipped_skill_ids() -> Array[String]:
	var ids: Array[String] = []
	for skill_variant in main_ref.AUTO_SKILL_DEFS.keys():
		var sid := str(skill_variant)
		if main_ref.skills.has(sid):
			ids.append(sid)
	return ids


func _equipped_general_ids() -> Array[String]:
	var ids: Array[String] = []
	if main_ref != null:
		for id in main_ref.GENERAL_UPGRADE_DEFS:
			if int(main_ref.general_upgrade_levels.get(id,0)) > 0:
				ids.append(str(id))
	return ids



func reference_tooltip_at(position: Vector2) -> String:
	if main_ref == null or main_ref.state != "playing":
		return ""
	var action := reference_action_at(position)
	if action == "heal":
		return "heal"
	if action == "cast":
		return "active"
	if action == "blink":
		return "blink"
	if action in ["ultimate","ultimate_secondary","ultimate_fusion"]:
		return action
	var layout := _reference_hud_layout(get_viewport_rect().size)
	var cells: Array = layout["slot_cells"]
	var ids := _equipped_skill_ids()
	for i in range(mini(cells.size(),ids.size())):
		if cells[i].has_point(position):
			return "skill:"+ids[i]
	var general_ids := _equipped_general_ids()
	var general_cells: Array = layout["general_cells"]
	for i in range(general_cells.size()):
		if general_cells[i].has_point(position):
			return "general:"+general_ids[i]
	return ""


func begin_touch_inspect(index: int, position: Vector2) -> bool:
	var key := reference_tooltip_at(position)
	if key.is_empty() or pressed_touch_index >= 0:
		return false
	pressed_touch_index = index
	pressed_touch_position = position
	pressed_tooltip_key = key
	pressed_touch_action = reference_action_at(position)
	touch_tooltip_elapsed = 0.0
	touch_tooltip_long = false
	return true


func end_touch_inspect(index: int, position: Vector2) -> String:
	if index != pressed_touch_index:
		return ""
	var action := pressed_touch_action
	var was_long := touch_tooltip_long
	var travelled := position.distance_to(pressed_touch_position)
	pressed_touch_index = -1
	pressed_tooltip_key = ""
	pressed_touch_action = ""
	touch_tooltip_elapsed = 0.0
	touch_tooltip_long = false
	if main_ref.state != "playing" or reference_action_at(position) != action or was_long or travelled > 30.0 * _reference_hud_layout(get_viewport_rect().size)["scale"]:
		return ""
	return action


func cancel_touch_inspect() -> void:
	pressed_touch_index=-1
	pressed_tooltip_key=""
	pressed_touch_action=""
	touch_tooltip_elapsed=0.0
	touch_tooltip_long=false
	hovered_tooltip_key=""
	hover_tooltip_elapsed=0.0


func _advance_tooltips(delta: float) -> void:
	if main_ref == null or main_ref.state != "playing":
		hovered_tooltip_key = ""
		hover_tooltip_elapsed = 0.0
		pressed_touch_index = -1
		pressed_tooltip_key = ""
		return
	if pressed_touch_index >= 0:
		touch_tooltip_elapsed += maxf(0.0, delta)
		if touch_tooltip_elapsed >= TOUCH_TOOLTIP_DELAY:
			touch_tooltip_long = true
		return
	if _is_mobile():
		return
	var key := reference_tooltip_at(get_viewport().get_mouse_position())
	if key != hovered_tooltip_key:
		hovered_tooltip_key = key
		hover_tooltip_elapsed = 0.0
	else:
		hover_tooltip_elapsed += maxf(0.0, delta)


func tooltip_details(key: String) -> Dictionary:
	if key.begins_with("general:") and key.trim_prefix("general:") in _equipped_general_ids():
		return _ledger_detail(key)
	if key == "heal":
		return {"name":"回春丹", "level":"治疗道具", "detail":"恢复最大生命值的 30%，满血时无法使用。库存已满时无法拾取。", "stat":"剩余 %d 次 · E 使用" % main_ref.heal_charges}
	if key == "blink":
		var cd: float = main_ref.player.blink_cooldown
		return {"name":"闪身", "level":"通用道术", "detail":"向当前移动方向闪身，短时无敌。", "stat":"%s · Shift 使用" % ("就绪" if cd <= 0.0 else "冷却剩余 %.1f 秒" % cd)}
	if key=="ultimate_fusion" and not main_ref.fusion_ultimate.recipe_id.is_empty():
		var fusion=main_ref.fusion_ultimate
		return {"name":fusion.definition()["name"],"level":"融合奥义","detail":fusion.definition()["detail"],"stat":"蓄能 %d%% · 3 使用"%floori(fusion.energy/fusion.RECHARGE*100)}
	if key in ["ultimate","ultimate_secondary"]:
		var ult=main_ref.secondary_ultimate if key=="ultimate_secondary" else main_ref.ultimate
		if is_instance_valid(ult) and not ult.element.is_empty():
			return {"name":ult.definition()["name"],"level":"辅修独立奥义" if key=="ultimate_secondary" else "主修独立奥义","detail":ult.definition()["detail"],"stat":"蓄能 %d%% · %s 使用"%[floori(ult.energy/ult.RECHARGE*100),"2" if key=="ultimate_secondary" else "1"]}
	if key == "active":
		var lvl: int = main_ref.active_skill_level
		var ready_text := "就绪" if main_ref.active_skill_cooldown <= 0.0 else "冷却剩余 %.1f 秒" % main_ref.active_skill_cooldown
		return {"name":"镇尸诀", "level":"Lv%d · 主动道术" % lvl, "detail":"对周围邪祟造成伤害和减速，等级越高作用范围越大。", "stat":"%s · Q / Space 使用" % ready_text}
	if key == "basic":
		return {"name":"基础符箓", "level":"自动攻击", "detail":"自动攻击附近邪祟，伤害和攻击间隔受角色属性影响。", "stat":"伤害 %d · 间隔 %.2f 秒" % [COMBAT_DISPLAY.amount(main_ref.player.damage), main_ref.player.attack_interval]}
	if key.begins_with("skill:"):
		var skill_id := key.trim_prefix("skill:")
		if not main_ref.skills.has(skill_id) or not main_ref.AUTO_SKILL_DEFS.has(skill_id):
			return {}
		var data: Dictionary = main_ref.skills[skill_id]
		var def: Dictionary = main_ref.AUTO_SKILL_DEFS[skill_id]
		var name := str(def.get("name", skill_id))
		var description := str(def.get("desc",""))
		var evolved := str(data.get("evolved", ""))
		if not evolved.is_empty():
			for element in main_ref.ELEMENT_DEFS.values():
				if element.get("evolution_id","")==evolved:
					name = str(element["evolution_name"])
					description = str(element["evolution_desc"])
		var branch := str(data.get("branch", ""))
		var branch_name := ""
		for item in main_ref.SKILL_BRANCHES.get(skill_id, []):
			if str(item.get("id", "")) == branch:
				branch_name = str(item.get("name", ""))
		var stat := "基础冷却 %.2f 秒" % float(def.get("cooldown", 0.0))
		if not branch_name.is_empty():
			stat += " · " + branch_name
		var element: String=main_ref._element_for_skill(skill_id)
		var role: String=" · 主修" if element==main_ref.primary_element else (" · 辅修" if element==main_ref.secondary_element else "")
		return {"name":name, "level":"Lv%d · 自动技能%s" % [int(data.get("level", 1)),role], "detail":description, "stat":stat}
	return {}


func _draw_reference_tooltip(view: Vector2) -> void:
	var key := ""
	var unit: float = _reference_hud_layout(view)["scale"]
	if pressed_touch_index >= 0:
		if touch_tooltip_long:
			key = pressed_tooltip_key
	elif hover_tooltip_elapsed >= MOUSE_TOOLTIP_DELAY:
		key = hovered_tooltip_key
	if key.is_empty():
		return
	var detail := tooltip_details(key)
	if detail.is_empty():
		return
	var size := Vector2(302.0, 137.0) * unit
	var anchor := Vector2.ZERO
	if key.begins_with("skill:") or key.begins_with("general:") or key == "basic":
		var layout := _reference_hud_layout(view)
		var slots: Rect2 = layout["skill_row"]
		anchor = Vector2(slots.get_center().x - size.x * 0.5, slots.position.y - size.y - 8.0 * unit)
	else:
		var touch := _touch_layout(view)
		var center: Vector2 = touch["skill_center"] if key == "active" else (touch["blink_center"] if key == "blink" else (touch["ultimate_center"] if key == "ultimate" else (touch["ultimate_secondary_center"] if key=="ultimate_secondary" else (touch["ultimate_fusion_center"] if key=="ultimate_fusion" else touch["heal_center"]))))
		anchor = Vector2(center.x - size.x * 0.5, center.y - size.y - 57.0 * unit)
	anchor.x = clampf(anchor.x, 5.0 * unit, maxf(5.0 * unit, view.x - size.x - 5.0 * unit))
	anchor.y = clampf(anchor.y, 5.0 * unit, maxf(5.0 * unit, view.y - size.y - 5.0 * unit))
	var panel := Rect2(anchor, size)
	_ink_panel(panel, INK_JADE, unit)
	_text(panel.position + Vector2(13.0, 26.0) * unit, str(detail["name"]), maxi(9, roundi(17.0 * unit)), Color("#f6d99e"))
	_text(panel.position + Vector2(13.0, 47.0) * unit, str(detail["level"]), maxi(8, roundi(12.0 * unit)), Color("#b9e1cf"))
	_draw_wrapped_text(Rect2(panel.position + Vector2(13.0, 53.0) * unit, Vector2(size.x - 26.0 * unit, 52.0 * unit)), str(detail["detail"]), maxi(8, roundi(11.0 * unit)), TEXT_COLOR, 2)
	draw_line(panel.position + Vector2(12.0, 113.0) * unit, panel.position + Vector2(290.0, 113.0) * unit, Color("#9b7746", 0.72), unit)
	_text(panel.position + Vector2(13.0, 129.0) * unit, str(detail["stat"]), maxi(8, roundi(10.0 * unit)), Color("#f2cb85"))


func _draw_hud(view: Vector2) -> void:
	var player = main_ref.player
	if player == null:
		return

	var layout := _hud_layout(view)
	if bool(layout.get("compact", false)):
		_draw_compact_hud(view, layout)
		return
	var scale: float = layout["scale"]
	var status_rect: Rect2 = layout["status"]
	_draw_ornate_panel(status_rect, Color("#c6a566"))

	# Character portrait anchors the HUD and makes the actual player identity visible.
	var portrait_size := clampf(54.0 * scale, 38.0, 54.0)
	var portrait_center := status_rect.position + Vector2(12.0 * scale + portrait_size * 0.5, status_rect.size.y * 0.5)
	draw_circle(portrait_center, portrait_size * 0.54, Color("#0b0e10"))
	draw_arc(portrait_center, portrait_size * 0.55, 0.0, TAU, 48, Color("#d5ad61"), 2.0 * scale)
	draw_texture_rect(PLAYER_PORTRAIT_TEXTURE, Rect2(portrait_center - Vector2(portrait_size, portrait_size) * 0.5, Vector2(portrait_size, portrait_size)), false)
	var info_x := status_rect.position.x + portrait_size + 22.0 * scale
	_text(Vector2(info_x, status_rect.position.y + 22.0 * scale), str(player.character_display_name), maxi(11, roundi(16.0 * scale)), Color("#e7cf98"))
	_draw_seal(Vector2(status_rect.end.x - 15.0 * scale, status_rect.position.y + 19.0 * scale), "令", Color("#b34a3d"))
	_text(Vector2(info_x, status_rect.position.y + 43.0 * scale), "生命  %d / %d" % [COMBAT_DISPLAY.health(player.hp), COMBAT_DISPLAY.amount(player.max_hp)], maxi(10, roundi(13.0 * scale)), TEXT_COLOR)
	var hp_bar_width := maxf(50.0, status_rect.end.x - info_x - 12.0 * scale)
	_bar(Rect2(info_x, status_rect.position.y + 51.0 * scale, hp_bar_width, 7.0 * scale), player.hp / maxf(1.0, player.max_hp), Color("#c54e42"), true)
	_text(Vector2(info_x, status_rect.position.y + 76.0 * scale), "等级 %d   ·   击杀 %d" % [player.level, main_ref.kills], maxi(9, roundi(12.0 * scale)), MUTED_COLOR)

	var time_rect: Rect2 = layout["time"]
	_draw_ornate_panel(time_rect, Color("#b69a62"))
	_text(Vector2(time_rect.position.x + 12.0 * scale, time_rect.position.y + 21.0 * scale), "生存时间  %s" % _format_time(main_ref.elapsed_seconds), maxi(10, roundi(16.0 * scale)), TEXT_COLOR)
	if _is_mobile():
		_text(Vector2(time_rect.end.x - 20.0 * scale, time_rect.position.y + 21.0 * scale), "Ⅱ", maxi(12, roundi(18.0 * scale)), Color("#e8c86c"))
	_text(Vector2(time_rect.position.x + 12.0 * scale, time_rect.position.y + 41.0 * scale), "灵气 %d / %d" % [player.xp, player.xp_to_next], maxi(9, roundi(12.0 * scale)), MUTED_COLOR)
	var xp_bar_x := time_rect.position.x + time_rect.size.x * 0.48
	_bar(Rect2(xp_bar_x, time_rect.position.y + 31.0 * scale, maxf(28.0, time_rect.end.x - xp_bar_x - 12.0 * scale), 6.0 * scale), float(player.xp) / maxf(1.0, float(player.xp_to_next)), Color("#6ebba0"))

	var skill_panel: Rect2 = layout["skill"]
	_draw_ornate_panel(skill_panel, Color("#c6a566"))
	_text(skill_panel.position + Vector2(12.0 * scale, 19.0 * scale), "基础符箓", maxi(10, roundi(15.0 * scale)), TEXT_COLOR)
	_text(skill_panel.position + Vector2(12.0 * scale, 39.0 * scale), "伤害  %d" % COMBAT_DISPLAY.amount(player.damage), maxi(9, roundi(12.5 * scale)), MUTED_COLOR)
	_text(skill_panel.position + Vector2(12.0 * scale, 57.0 * scale), "攻击间隔  %.2fs" % player.attack_interval, maxi(9, roundi(12.5 * scale)), MUTED_COLOR)
	var skill_ready: bool = main_ref.active_skill_cooldown <= 0.0
	var skill_color := Color("#e8c86c") if skill_ready else Color("#9e8b6a")
	_draw_skill_emblem(Vector2(skill_panel.end.x - 21.0 * scale, skill_panel.position.y + 80.0 * scale), skill_ready, skill_color)
	_text(skill_panel.position + Vector2(12.0 * scale, 78.0 * scale), "主动道术 · 镇尸诀 Lv%d" % main_ref.active_skill_level, maxi(9, roundi(12.0 * scale)), skill_color)
	_text(skill_panel.position + Vector2(12.0 * scale, 96.0 * scale), "就绪" if skill_ready else "冷却 %ds" % ceili(main_ref.active_skill_cooldown), maxi(9, roundi(11.0 * scale)), TEXT_COLOR)
	var skill_ratio := 1.0 if skill_ready else 1.0 - clampf(main_ref.active_skill_cooldown / maxf(0.1, main_ref.active_skill_base_cooldown), 0.0, 1.0)
	_bar(Rect2(skill_panel.position.x + 12.0 * scale, skill_panel.position.y + 103.0 * scale, skill_panel.size.x * 0.58, 5.0 * scale), skill_ratio, Color("#d1a84e"))
	_text(skill_panel.position + Vector2(12.0 * scale, 121.0 * scale), "治疗次数  %d/2" % main_ref.heal_charges, maxi(9, roundi(11.0 * scale)), MUTED_COLOR)

	if main_ref.state != "game_over" and main_ref.state != "victory":
		_draw_objective_panel(view)
	_draw_build_strip(view)

	var boss = main_ref.get_boss()
	if boss != null:
		var boss_rect: Rect2 = layout["boss"]
		_draw_ornate_panel(boss_rect, Color("#a84b3c"))
		_text(boss_rect.position + Vector2(12.0 * scale, 16.0 * scale), "尸王" + (" · 暴走" if boss.hp / boss.max_hp <= 0.5 else ""), maxi(10, roundi(13.0 * scale)), Color("#e7c88a"))
		_bar(Rect2(boss_rect.position.x + 12.0 * scale, boss_rect.position.y + 23.0 * scale, boss_rect.size.x - 24.0 * scale, 6.0 * scale), boss.hp / maxf(1.0, boss.max_hp), Color("#a44439"), true)

	var controls_rect: Rect2 = layout["controls"]
	_draw_ornate_panel(controls_rect, Color("#8f805d"))
	if not _is_mobile():
		_center_text(controls_rect, "WASD / 方向键 移动   ·   SPACE 镇尸诀   ·   E 治疗   ·   ESC 暂停", maxi(8, roundi(11.0 * scale)), MUTED_COLOR)
	else:
		_center_text(controls_rect, "左侧移动   ·   右侧道术 / 治疗", maxi(8, roundi(11.0 * scale)), MUTED_COLOR)

func _draw_compact_hud(view: Vector2, layout: Dictionary) -> void:
	var player = main_ref.player
	if player == null:
		return
	var status_rect: Rect2 = layout["status"]
	var time_rect: Rect2 = layout["time"]
	var skill_rect: Rect2 = layout["skill"]
	var objective_rect: Rect2 = layout["objective"]
	var build_rect: Rect2 = layout["build"]
	var controls_rect: Rect2 = layout["controls"]
	var ultra_compact := bool(layout.get("ultra_compact", false))

	_draw_ornate_panel(status_rect, Color("#c6a566"))
	var portrait_size := 29.0 if ultra_compact else 34.0
	var portrait_center := Vector2(status_rect.position.x + (22.0 if ultra_compact else 25.0), status_rect.position.y + status_rect.size.y * 0.5)
	draw_circle(portrait_center, portrait_size * 0.55, Color("#0b0e10"))
	draw_arc(portrait_center, portrait_size * 0.56, 0.0, TAU, 36, Color("#d5ad61"), 1.5)
	draw_texture_rect(PLAYER_PORTRAIT_TEXTURE, Rect2(portrait_center - Vector2.ONE * portrait_size * 0.5, Vector2.ONE * portrait_size), false)
	var info_x := status_rect.position.x + (42.0 if ultra_compact else 47.0)
	_text(Vector2(info_x, status_rect.position.y + (14.0 if ultra_compact else 17.0)), "镇邪录", 10 if ultra_compact else 11, Color("#e7cf98"))
	_text(Vector2(info_x, status_rect.position.y + (26.0 if ultra_compact else 31.0)), "生命 %d/%d" % [COMBAT_DISPLAY.health(player.hp), COMBAT_DISPLAY.amount(player.max_hp)], 8 if ultra_compact else 9, TEXT_COLOR)
	var hp_width := maxf(28.0, status_rect.end.x - info_x - 8.0)
	_bar(Rect2(info_x, status_rect.position.y + (30.0 if ultra_compact else 36.0), hp_width, 3.5 if ultra_compact else 4.0), player.hp / maxf(1.0, player.max_hp), Color("#c54e42"), true)
	_text(Vector2(info_x, status_rect.position.y + (43.0 if ultra_compact else 53.0)), "Lv%d · 击杀%d" % [player.level, main_ref.kills], 8 if ultra_compact else 9, MUTED_COLOR)

	_draw_ornate_panel(time_rect, Color("#b69a62"))
	_text(Vector2(time_rect.position.x + 9.0, time_rect.position.y + (14.0 if ultra_compact else 17.0)), "生存 " + _format_time(main_ref.elapsed_seconds), 10 if ultra_compact else 11, TEXT_COLOR)
	if _is_mobile():
		_text(Vector2(time_rect.end.x - 18.0, time_rect.position.y + (14.0 if ultra_compact else 17.0)), "Ⅱ", 11 if ultra_compact else 12, Color("#e8c86c"))
	_text(Vector2(time_rect.position.x + 9.0, time_rect.position.y + (26.0 if ultra_compact else 32.0)), "灵气 %d/%d" % [player.xp, player.xp_to_next], 8 if ultra_compact else 9, MUTED_COLOR)
	_bar(Rect2(time_rect.position.x + 8.0, time_rect.position.y + (31.0 if ultra_compact else 37.0), time_rect.size.x - 16.0, 2.5 if ultra_compact else 3.0), float(player.xp) / maxf(1.0, float(player.xp_to_next)), Color("#6ebba0"))

	_draw_ornate_panel(skill_rect, Color("#c6a566"))
	var skill_ready: bool = main_ref.active_skill_cooldown <= 0.0
	var skill_color := Color("#e8c86c") if skill_ready else Color("#9e8b6a")
	_text(Vector2(skill_rect.position.x + 8.0, skill_rect.position.y + (14.0 if ultra_compact else 17.0)), "镇尸诀 Lv%d" % main_ref.active_skill_level, 9 if ultra_compact else 10, skill_color)
	_text(Vector2(skill_rect.position.x + 8.0, skill_rect.position.y + (26.0 if ultra_compact else 31.0)), "就绪" if skill_ready else "冷却 %ds" % ceili(main_ref.active_skill_cooldown), 8 if ultra_compact else 9, TEXT_COLOR)
	var skill_ratio := 1.0 if skill_ready else 1.0 - clampf(main_ref.active_skill_cooldown / maxf(0.1, main_ref.active_skill_base_cooldown), 0.0, 1.0)
	_bar(Rect2(skill_rect.position.x + 8.0, skill_rect.position.y + (31.0 if ultra_compact else 36.0), skill_rect.size.x - 16.0, 2.5 if ultra_compact else 4.0), skill_ratio, Color("#d1a84e"))
	_text(Vector2(skill_rect.position.x + 8.0, skill_rect.position.y + (43.0 if ultra_compact else 52.0)), "治疗 %d/2 · 伤害%d" % [main_ref.heal_charges, COMBAT_DISPLAY.amount(player.damage)], 8 if ultra_compact else 9, MUTED_COLOR)

	if main_ref.state != "game_over" and main_ref.state != "victory":
		_draw_ornate_panel(objective_rect, Color("#c9a65b") if main_ref.boss_spawned else Color("#8fba9b"))
		var objective := objective_data()
		_text(Vector2(objective_rect.position.x + 8.0, objective_rect.position.y + (9.0 if ultra_compact else 12.0)), str(objective.get("title", "当前目标")), 8 if ultra_compact else 9, Color("#e7cf98"))
		_text(Vector2(objective_rect.position.x + 8.0, objective_rect.position.y + (19.0 if ultra_compact else 23.0)), str(objective.get("detail", "")), 8 if ultra_compact else 9, TEXT_COLOR)
		if not ultra_compact:
			_bar(Rect2(objective_rect.position.x + 8.0, objective_rect.end.y - 4.0, objective_rect.size.x - 16.0, 2.0), float(objective.get("progress", 0.0)), Color("#c9a65b"))

	var boss = main_ref.get_boss()
	if boss != null:
		var boss_rect: Rect2 = layout["boss"]
		_draw_ornate_panel(boss_rect, Color("#a84b3c"))
		_text(Vector2(boss_rect.position.x + 8.0, boss_rect.position.y + (14.0 if ultra_compact else 17.0)), "尸王" + (" · 暴走" if boss.hp / boss.max_hp <= 0.5 else ""), 9 if ultra_compact else 10, Color("#e7c88a"))
		_bar(Rect2(boss_rect.position.x + 72.0, boss_rect.position.y + (8.0 if ultra_compact else 11.0), boss_rect.size.x - 82.0, 4.0 if ultra_compact else 5.0), boss.hp / maxf(1.0, boss.max_hp), Color("#a44439"), true)

	# One-row build strip: four skill slots and three artifact slots, with no overlapping labels.
	_draw_ornate_panel(build_rect, Color("#8b7758"))
	var primary_text := "待立道" if main_ref.primary_element.is_empty() else "主修%s" % main_ref._element_name(main_ref.primary_element)
	_text(Vector2(build_rect.position.x + 8.0, build_rect.position.y + (10.0 if ultra_compact else 12.0)), "构筑 · " + primary_text, 8 if ultra_compact else 9, Color("#e7cf98"))
	var owned_skill_ids: Array = []
	for skill_variant in main_ref.AUTO_SKILL_DEFS.keys():
		var skill_id := str(skill_variant)
		if main_ref.skills.has(skill_id):
			owned_skill_ids.append(skill_id)
	var artifact_ids: Array = []
	for artifact_variant in main_ref.ARTIFACT_DEFS.keys():
		var artifact_id := str(artifact_variant)
		if main_ref.artifacts.has(artifact_id):
			artifact_ids.append(artifact_id)
	var slot_width := (build_rect.size.x - 20.0) / 7.0
	var icon_radius := minf(9.0 if ultra_compact else 10.0, slot_width * 0.22)
	var icon_y := build_rect.position.y + (23.0 if ultra_compact else 29.0)
	for i in range(7):
		var center := Vector2(build_rect.position.x + 10.0 + (float(i) + 0.5) * slot_width, icon_y)
		var has_item := false
		var shown_id := ""
		var item_level := 0
		if i < 4 and i < owned_skill_ids.size():
			var owned_skill_id := str(owned_skill_ids[i])
			var skill_data: Dictionary = main_ref.skills[owned_skill_id]
			shown_id = str(skill_data.get("evolved", "")) if not str(skill_data.get("evolved", "")).is_empty() else owned_skill_id
			item_level = int(skill_data.get("level", 1))
			has_item = true
		elif i >= 4 and i - 4 < artifact_ids.size():
			var owned_artifact_id := str(artifact_ids[i - 4])
			var artifact_data: Dictionary = main_ref.artifacts[owned_artifact_id]
			shown_id = owned_artifact_id
			item_level = int(artifact_data.get("level", 1))
			has_item = true
		if has_item:
			_draw_card_art(center, shown_id, _upgrade_color(shown_id), icon_radius)
			if not ultra_compact:
				_text(center + Vector2(icon_radius * 0.72, -icon_radius * 0.58), str(item_level), 7, TEXT_COLOR)
		else:
			draw_circle(center, icon_radius * 0.78, Color(0.08, 0.075, 0.065, 0.82))
			draw_arc(center, icon_radius * 0.78, 0.0, TAU, 20, Color(0.55, 0.49, 0.38, 0.35), 0.8)

	_draw_ornate_panel(controls_rect, Color("#8f805d"))
	if not _is_mobile():
		_center_text(controls_rect, "WASD 移动 · SPACE 镇尸诀 · E 治疗 · ESC 暂停", 7 if ultra_compact else 9, MUTED_COLOR)
	else:
		_center_text(controls_rect, "左侧移动 · 右侧道术 / 治疗", 7 if ultra_compact else 9, MUTED_COLOR)


func _compact_artifact_label(artifact_id: String) -> String:
	match artifact_id:
		"cold_relic":
			return "寒魄"
		"thunder_seal":
			return "天雷"
		"talisman_scroll":
			return "秘卷"
		"sword_manual":
			return "御剑"
		"formation_manual":
			return "镇岳"
		"body_jade":
			return "护身"
		_:
			return "法宝"

func _card_order_signature() -> String:
	var ids := PackedStringArray()
	for card in main_ref.level_cards:
		ids.append(str(card.get("id",""))+"|"+str(card.get("name","")))
	return ";".join(ids)


func _sync_card_animation() -> void:
	if main_ref == null or main_ref.state != "level_up":
		card_signature=""
		card_action=""
		card_pending_index=-1
		card_age=0.0
		card_hover.assign([0.0,0.0,0.0])
		return
	var signature := _card_order_signature()
	if signature != card_signature:
		card_signature=signature
		card_age=0.0
		card_action=""
		card_pending_index=-1
		card_hover.assign([0.0,0.0,0.0])


func request_card_selection(index: int) -> bool:
	_sync_card_animation()
	if main_ref == null or card_action != "" or not main_ref._can_select_upgrade(index) or _card_opacity(index)<0.2:
		return false
	card_action="select"
	card_action_age=0.0
	card_pending_index=index
	card_pending_signature=card_signature
	return true


func request_card_refresh() -> bool:
	_sync_card_animation()
	if main_ref == null or card_action != "" or card_age<CARD_ENTER_TIME+2.0*CARD_STAGGER or not main_ref.can_reroll_level_cards():
		return false
	card_action="refresh"
	card_action_age=0.0
	card_pending_index=-1
	card_pending_signature=card_signature
	return true


func _advance_card_animation(delta: float, pointer: Vector2 = Vector2.INF) -> void:
	_sync_card_animation()
	if main_ref == null or main_ref.state != "level_up":
		return
	card_age+=delta
	var layout := _level_up_layout(get_viewport_rect().size)
	var rects: Array=layout["cards"]
	var at := get_viewport().get_mouse_position() if not pointer.is_finite() else pointer
	for i in range(3):
		var eligible: bool = i<main_ref.level_cards.size() and main_ref._can_select_upgrade(i)
		var base: Rect2=rects[i]
		var hover_bounds := base.merge(_animated_card_rect(base,i,float(layout["scale"])))
		var target := 1.0 if eligible and card_action=="" and hover_bounds.has_point(at) else 0.0
		card_hover[i]=move_toward(card_hover[i],target,delta*10.0)
	if card_action=="":
		return
	card_action_age+=delta
	var duration := CARD_SELECT_TIME if card_action=="select" else CARD_REFRESH_TIME
	if card_action_age<duration:
		return
	var action := card_action
	var index := card_pending_index
	var still_valid := _card_order_signature()==card_pending_signature
	card_action=""
	card_pending_index=-1
	if still_valid:
		if action=="select":
			main_ref._select_upgrade(index)
		else:
			main_ref._reroll_level_cards()
	# Identical IDs can occur on consecutive levels or a failed refresh.
	card_signature=""
	_sync_card_animation()


func _card_enter_fraction(index: int) -> float:
	var t := clampf((card_age-float(index)*CARD_STAGGER)/CARD_ENTER_TIME,0.0,1.0)
	return 1.0-pow(1.0-t,3.0)


func _animated_card_rect(base: Rect2, index: int, u: float) -> Rect2:
	var shift := 12.0*(1.0-_card_enter_fraction(index))-5.0*card_hover[index]
	if card_action=="select" and index==card_pending_index:
		shift-=3.0*sin(clampf(card_action_age/CARD_SELECT_TIME,0.0,1.0)*PI)
	return Rect2(base.position+Vector2(0,shift*u),base.size)


func _card_opacity(index: int) -> float:
	var alpha := _card_enter_fraction(index)
	if card_action=="refresh":
		alpha*=1.0-smoothstep(0.0,CARD_REFRESH_TIME,card_action_age)
	elif card_action=="select":
		if index==card_pending_index:
			alpha*=1.0-smoothstep(0.10,CARD_SELECT_TIME,card_action_age)
		else:
			alpha*=1.0-smoothstep(0.0,0.18,card_action_age)
	return alpha


func _card_outline(rect: Rect2, cut: float) -> PackedVector2Array:
	var x:=rect.position.x
	var y:=rect.position.y
	var r:=rect.end.x
	var b:=rect.end.y
	cut=minf(cut,minf(rect.size.x,rect.size.y)*0.25)
	return PackedVector2Array([Vector2(x+cut,y),Vector2(r-cut,y),Vector2(r,y+cut),Vector2(r,b-cut),Vector2(r-cut,b),Vector2(x+cut,b),Vector2(x,b-cut),Vector2(x,y+cut)])


func _card_plate(rect: Rect2, cut: float, base: Color, edge: Color, u: float) -> void:
	var poly:=_card_outline(rect,cut)
	draw_colored_polygon(poly,base)
	poly.append(poly[0])
	draw_polyline(poly,edge,maxf(0.65,0.9*u),true)


func _card_gradient(rect: Rect2, top: Color, bottom: Color) -> void:
	draw_polygon(PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)]),PackedColorArray([top,top,bottom,bottom]))


func _card_perimeter_sweep(poly: PackedVector2Array, phase: float, color: Color, u: float) -> void:
	var lengths:=PackedFloat32Array()
	var total:=0.0
	for i in range(poly.size()):
		var length:=poly[i].distance_to(poly[(i+1)%poly.size()])
		lengths.append(length)
		total+=length
	if total<=0.0:
		return
	var start:=fposmod(phase,1.0)*total
	var span:=total*0.16
	var distance:=0.0
	for i in range(poly.size()):
		var length:=lengths[i]
		for offset in [0.0,total]:
			var a:=maxf(distance,start-offset)
			var b:=minf(distance+length,start+span-offset)
			if b>a and length>0:
				var p:=poly[i].lerp(poly[(i+1)%poly.size()],(a-distance)/length)
				var q:=poly[i].lerp(poly[(i+1)%poly.size()],(b-distance)/length)
				draw_line(p,q,color,maxf(0.6,1.6*u),true)
		distance+=length


func _card_tag(card: Dictionary) -> String:
	match str(card.get("kind","")):
		"skill_acquire": return "新术法"
		"skill_level": return "立道突破" if str(card.get("name","")).begins_with("立道突破") else "术法精进"
		"skill_evolution": return "辅修进化" if str(card.get("element_id",""))==main_ref.secondary_element else "终极进化"
		"secondary_breakthrough": return "辅修突破"
		"skill_branch": return "关键分支"
		"branch_required_info": return "分支提示"
		"element_cultivation": return "元素修炼"
		"artifact_acquire", "artifact_level": return str(card.get("category", "被动法器"))
		"general_upgrade": return "通用强化"
		"active_skill_upgrade": return "主动道术"
		"altar_reward": return "稀有奖励"
		_: return "修为精进"


func _card_description_lines(value: String, width: float, size: int) -> Array[String]:
	var lines: Array[String]=[]
	var line:=""
	for character in value:
		if not line.is_empty() and INK_FONT.get_string_size(line+character,HORIZONTAL_ALIGNMENT_LEFT,-1.0,size).x>width:
			lines.append(line)
			line=character
		else:
			line+=character
	if not line.is_empty():
		lines.append(line)
	return lines


func _draw_card_description(rect: Rect2, value: String, u: float, alpha: float) -> void:
	var size:=maxi(6,roundi(12*u))
	var lines:=_card_description_lines(value,rect.size.x,size)
	var step:=float(size)+2.0*u
	while lines.size()*step>rect.size.y and size>5:
		size-=1
		lines=_card_description_lines(value,rect.size.x,size)
		step=float(size)+2.0*u
	var baseline:=rect.position.y+maxf(0.0,(rect.size.y-lines.size()*step)*0.5)
	for i in range(lines.size()):
		_center_text(Rect2(rect.position.x,baseline+i*step,rect.size.x,step),lines[i],size,Color("#d9cfba",alpha))


func _selection_art_rect(rect: Rect2,u: float) -> Rect2:
	return Rect2(rect.position+Vector2(5,7)*u,Vector2(rect.size.x-10*u,136*u))


func _draw_lingfu_card(rect: Rect2,card: Dictionary,index: int,u: float,alpha: float) -> void:
	if alpha<=0.001:
		return
	var card_id:=str(card.get("id",""))
	var kind:=str(card.get("kind",""))
	var icon_id:=str(card.get("icon",card_id))
	var locked:=kind=="branch_required_info"
	var evolved:=kind in ["skill_evolution","secondary_breakthrough"]
	var accent:=Color("#756d5e") if locked else _skill_selection_accent(icon_id,card_id)
	var glow:=card_hover[index]
	if card_action=="select" and index==card_pending_index:
		glow=maxf(glow,sin(clampf(card_action_age/CARD_SELECT_TIME,0,1)*PI))
	var bronze:=Color("#aa9368").lerp(accent,0.32)
	if evolved:
		bronze=Color("#d0a65b")
	var poly:=_card_outline(rect,10*u)
	var closed:=poly.duplicate()
	closed.append(poly[0])
	# Real external silhouette, one fine perimeter; no nested illustration frame.
	draw_colored_polygon(_card_outline(Rect2(rect.position+Vector2(0,5)*u,rect.size),10*u),Color("#050807",alpha*0.65))
	if glow>0.01:
		for width in [7.0,4.0]:
			draw_polyline(closed,Color(accent,alpha*glow*0.10),maxf(0.8,width*u),true)
	draw_colored_polygon(poly,Color("#101e1a",alpha*0.98))
	# Soft surface gradient and unobtrusive texture, kept inside the clipped corners.
	var body:=Rect2(rect.position+Vector2(3,11)*u,rect.size-Vector2(6,22)*u)
	draw_texture_rect(INK_GRAIN,body,false,Color(0.66,0.78,0.70,0.38*alpha))
	var art:=_selection_art_rect(rect,u)
	_draw_skill_card_illustration(art,icon_id,accent,alpha*(0.55 if locked else 1.0))
	_card_gradient(Rect2(Vector2(art.position.x,art.end.y-28*u),Vector2(art.size.x,28*u)),Color("#101e1a",0.0),Color("#101e1a",alpha))
	var tag_text:=_card_tag(card)
	var tag_size:=maxi(7,roundi(11*u))
	var tag_width:=maxf(74*u,INK_FONT.get_string_size(tag_text,HORIZONTAL_ALIGNMENT_LEFT,-1.0,tag_size).x+16*u)
	var tag:=Rect2(rect.get_center().x-tag_width*0.5,rect.position.y+5*u,tag_width,21*u)
	_card_plate(tag,6*u,Color("#172923",alpha*0.96),Color(bronze,alpha*0.75),u)
	_center_text(tag,tag_text,tag_size,Color("#e8d6b2",alpha))
	var title:=str(card.get("name","未知术法"))
	var title_rect:=Rect2(rect.position+Vector2(8,145)*u,Vector2(rect.size.x-16*u,26*u))
	_center_text(title_rect,title,_fit_font_size(title,title_rect.size.x,maxi(9,roundi(18*u)),6),Color("#f0dfbc",alpha))
	# A small taper, rather than a full-width horizontal divider.
	var center:=Vector2(rect.get_center().x,rect.position.y+173*u)
	draw_polygon(PackedVector2Array([center+Vector2(-28,0)*u,center+Vector2(0,-1)*u,center+Vector2(28,0)*u,center+Vector2(0,1)*u]),PackedColorArray([Color(INK_RED,0),Color(INK_RED,alpha*0.68),Color(INK_RED,0),Color(INK_RED,alpha*0.68)]))
	_draw_card_description(Rect2(rect.position+Vector2(12,179)*u,Vector2(rect.size.x-24*u,52*u)),str(card.get("desc","")),u,alpha)
	var footer:=Rect2(rect.get_center().x-13*u,rect.end.y-28*u,26*u,22*u)
	if locked:
		footer=Rect2(rect.get_center().x-51*u,rect.end.y-28*u,102*u,22*u)
	_card_plate(footer,4*u,Color("#14251f",alpha),Color(bronze,alpha*0.68),u)
	_center_text(footer,"先选前两项" if locked else str(index+1),maxi(7,roundi(13*u)),Color("#e5d5b6",alpha))
	# Quiet etched corner cloud-motifs, away from the description and keycap.
	for side in [-1.0,1.0]:
		var origin:=Vector2(rect.get_center().x+side*(rect.size.x*0.5-19*u),rect.end.y-15*u)
		for j in range(2):
			var points:=PackedVector2Array()
			for k in range(15):
				var t:=float(k)/14.0
				points.append(origin+Vector2(-side*t*(32+6*j),-sin(t*PI)*(7+3*j)-t*5*j)*u)
			draw_polyline(points,Color("#678b71",alpha*(0.20-0.05*j)),maxf(0.6,0.8*u),true)
	# Discrete gold corner fittings, fine element tint rather than thick neon borders.
	draw_polyline(closed,Color(bronze.lerp(accent,glow*0.75),alpha*(0.65+0.35*glow)),maxf(0.7,1.0*u),true)
	for point in [0,1,4,5]:
		var prev: Vector2=poly[(point+poly.size()-1)%poly.size()]
		var next: Vector2=poly[(point+1)%poly.size()]
		var p: Vector2=poly[point]
		draw_polyline(PackedVector2Array([p.move_toward(prev,7*u),p,p.move_toward(next,7*u)]),Color("#c3a36b",alpha*0.85),maxf(0.75,1.5*u),true)
	if evolved or glow>0.05:
		var trace_color:=Color("#f6d487") if evolved else accent.lightened(0.22)
		_card_perimeter_sweep(poly,ui_clock*(0.52 if evolved else 0.85)+float(index)*0.17,Color(trace_color,alpha*(0.48 if evolved else glow*0.88)),u)
	if card_action=="select" and index==card_pending_index:
		var pulse:=sin(clampf(card_action_age/CARD_SELECT_TIME,0,1)*PI)
		draw_polyline(closed,Color(accent.lightened(0.4),alpha*pulse),maxf(0.9,2.4*u),true)


func _draw_level_up(view: Vector2) -> void:
	var layout:=_level_up_layout(view)
	var panel: Rect2=layout["panel"]
	var u: float=layout["scale"]
	var alpha:=clampf(card_age*7.0,0.0,1.0)
	var title_rect:=Rect2(panel.position+Vector2(0,0)*u,Vector2(panel.size.x,33*u))
	var rare: bool=main_ref.altar!=null and main_ref.altar.reward_pending>=0
	_center_text_outline(title_rect,"法坛净化完成" if rare else "修为精进",maxi(14,roundi(27*u)),Color("#edd5a3",alpha),1)
	var subtitle: String=("获得"+main_ref.altar.MATERIALS[main_ref.altar.reward_pending]+" · 三选一") if rare else "择一道法 · 战斗暂停"
	if not rare and not main_ref.secondary_element.is_empty():
		subtitle="主修%s · 辅修%s · 战斗暂停"%[main_ref._element_name(main_ref.primary_element),main_ref._element_name(main_ref.secondary_element)]
	elif not rare and main_ref.level_cards.any(func(card): return card.get("kind")=="secondary_breakthrough"):
		subtitle="合道残印 ×1 · 可择辅修 · 战斗暂停"
	_center_text(Rect2(panel.position+Vector2(0,35)*u,Vector2(panel.size.x,22*u)),subtitle,maxi(8,roundi(12*u)),Color("#c1ad86",alpha))
	var reroll: Rect2=layout["reroll"]
	var available: bool=main_ref.can_reroll_level_cards() and card_action=="" and card_age>=CARD_ENTER_TIME+2.0*CARD_STAGGER
	var hover:=available and reroll.has_point(get_viewport().get_mouse_position())
	_card_plate(reroll,6*u,Color("#192b23",0.95),Color("#c6a26c" if hover else ("#8e7955" if available else "#59645b"),0.9),u)
	var text_value: String="刷新  %d/%d · F"%[main_ref.rerolls_remaining,main_ref.REROLLS_PER_STAGE] if available else ("刷新中…" if card_action=="refresh" else "刷新不可用 · 剩余%d"%main_ref.rerolls_remaining)
	_center_text(reroll,"稀有奖励 · 不可刷新" if rare else text_value,maxi(7,roundi(12*u)),Color("#ddc59d" if available else "#89958b"))
	var cards: Array=layout["cards"]
	for i in range(mini(3,main_ref.level_cards.size())):
		_draw_lingfu_card(_animated_card_rect(cards[i],i,u),main_ref.level_cards[i],i,u,_card_opacity(i))


func _draw_objective_panel(view: Vector2) -> void:
	var objective := objective_data()
	if objective.is_empty():
		return
	var layout := _hud_layout(view)
	var scale: float = layout["scale"]
	var rect: Rect2 = layout["objective"]
	var accent: Color = Color("#c9a65b") if objective["kind"] == "boss" else Color("#8fba9b")
	if objective["kind"] == "failed":
		accent = Color("#b45b4a")
	_draw_ornate_panel(rect, accent)
	_draw_seal(rect.position + Vector2(22.0 * scale, 23.0 * scale), "战" if objective["kind"] == "boss" else "令", accent)
	var text_x := rect.position.x + 42.0 * scale
	_text(Vector2(text_x, rect.position.y + 21.0 * scale), str(objective["title"]), maxi(9, roundi(13.0 * scale)), accent)
	_text(Vector2(text_x, rect.position.y + 40.0 * scale), str(objective["detail"]), maxi(8, roundi(11.0 * scale)), TEXT_COLOR)
	_bar(Rect2(rect.position.x + 13.0 * scale, rect.end.y - 13.0 * scale, rect.size.x - 26.0 * scale, 5.0 * scale), float(objective["progress"]), accent)

func _draw_build_strip(view: Vector2) -> void:
	var layout := _hud_layout(view)
	var scale: float = layout["scale"]
	var rect: Rect2 = layout["build"]
	_draw_ornate_panel(rect, Color("#8b7758"))
	var build_title := "当前构筑 · 待立道"
	if not main_ref.primary_element.is_empty():
		build_title = "当前构筑 · 主修%s" % main_ref._element_name(main_ref.primary_element)
	_text(rect.position + Vector2(11.0 * scale, 17.0 * scale), build_title, maxi(9, roundi(12.0 * scale)), Color("#e7cf98"))

	var owned_skill_ids: Array = []
	for skill_variant in main_ref.AUTO_SKILL_DEFS.keys():
		var skill_id := str(skill_variant)
		if main_ref.skills.has(skill_id):
			owned_skill_ids.append(skill_id)
	var skill_slot_count := 4
	var usable_width := rect.size.x - 44.0 * scale
	for i in range(skill_slot_count):
		var center := rect.position + Vector2(22.0 * scale + float(i) * usable_width / 3.0, 43.0 * scale)
		if i < owned_skill_ids.size():
			var skill_id := str(owned_skill_ids[i])
			var skill_data: Dictionary = main_ref.skills[skill_id]
			var shown_id := str(skill_data.get("evolved", "")) if not str(skill_data.get("evolved", "")).is_empty() else skill_id
			_draw_card_art(center, shown_id, _upgrade_color(shown_id), 14.0 * scale)
			_text(center + Vector2(10.0 * scale, 4.0 * scale), str(skill_data.get("level", 1)), maxi(7, roundi(9.0 * scale)), TEXT_COLOR)
			_center_text(Rect2(center.x - 26.0 * scale, center.y + 17.0 * scale, 52.0 * scale, 13.0 * scale), _short_skill_label(skill_id, shown_id), maxi(7, roundi(8.5 * scale)), MUTED_COLOR)
		else:
			draw_circle(center, 13.0 * scale, Color(0.08, 0.075, 0.065, 0.85))
			draw_arc(center, 13.0 * scale, 0.0, TAU, 24, Color(0.55, 0.49, 0.38, 0.35), 1.0 * scale)

	var artifact_ids: Array = []
	for artifact_variant in main_ref.ARTIFACT_DEFS.keys():
		var artifact_id := str(artifact_variant)
		if main_ref.artifacts.has(artifact_id):
			artifact_ids.append(artifact_id)
	for i in range(3):
		var center := rect.position + Vector2(32.0 * scale + float(i) * (rect.size.x - 64.0 * scale) / 2.0, 82.0 * scale)
		if i < artifact_ids.size():
			var artifact_id := str(artifact_ids[i])
			var artifact_data: Dictionary = main_ref.artifacts[artifact_id]
			_draw_card_art(center, artifact_id, _upgrade_color(artifact_id), 12.0 * scale)
			_text(center + Vector2(8.0 * scale, 4.0 * scale), str(artifact_data.get("level", 1)), maxi(7, roundi(8.0 * scale)), TEXT_COLOR)
		else:
			draw_circle(center, 11.0 * scale, Color(0.08, 0.075, 0.065, 0.65))
			draw_arc(center, 11.0 * scale, 0.0, TAU, 24, Color(0.55, 0.49, 0.38, 0.3), 1.0 * scale)

	var cultivation_text := "未立道" if main_ref.primary_element.is_empty() else "修炼 %d/3" % int(main_ref.element_cultivation_levels.get(main_ref.primary_element, 0))
	var artifact_text := "法器 %d/%d" % [main_ref.artifacts.size(), main_ref._artifact_slot_cap()]
	_text(rect.position + Vector2(11.0 * scale, 108.0 * scale), "%s  ·  %s" % [cultivation_text, artifact_text], maxi(7, roundi(8.5 * scale)), _upgrade_color("cultivation_" + main_ref.primary_element) if not main_ref.primary_element.is_empty() else MUTED_COLOR)
	var general_text := "身法 %d  纳气 %d  广纳 %d  强身 %d" % [
		int(main_ref.general_upgrade_levels.get("swift_step", 0)),
		int(main_ref.general_upgrade_levels.get("spirit_gain", 0)),
		int(main_ref.general_upgrade_levels.get("spirit_sense", 0)),
		int(main_ref.general_upgrade_levels.get("vitality", 0))
	]
	_text(rect.position + Vector2(11.0 * scale, 127.0 * scale), general_text, maxi(7, roundi(8.0 * scale)), MUTED_COLOR)

func _short_skill_label(skill_id: String, shown_id: String) -> String:
	if shown_id == "greenwood_guardian":
		return "万藤锁魂"
	if shown_id == "ice_array":
		return "冰魄阵"
	if shown_id == "five_thunder":
		return "五雷敕令"
	match skill_id:
		"fire_talisman":
			return "火符"
		"thunder_talisman":
			return "雷符"
		"copper_coin_sword":
			return "铜剑"
		"peachwood_sword":
			return "青藤"
		"water_array":
			return "寒潮"
		"earth_formation":
			return "地脉"
	return "术法"


func _hud_layout(view: Vector2) -> Dictionary:
	var compact := view.x <= 1120.0 or view.y <= 640.0
	if compact:
		var ultra_compact := view.y <= 400.0
		var scale := clampf(minf(view.x / 1280.0, view.y / 720.0), 0.56 if ultra_compact else 0.62, 0.85)
		var margin := 8.0
		var left_width := minf(184.0 if ultra_compact else 194.0, view.x * 0.30)
		var right_width := minf(148.0 if ultra_compact else 160.0, view.x * 0.25)
		var time_width := minf(150.0 if ultra_compact else 170.0, view.x * 0.28)
		var status_rect := Rect2(margin, margin, left_width, 50.0 if ultra_compact else 60.0)
		var skill_rect := Rect2(view.x - margin - right_width, margin, right_width, 50.0 if ultra_compact else 60.0)
		var time_rect := Rect2((view.x - time_width) * 0.5, margin, time_width, 38.0 if ultra_compact else 44.0)
		var objective_width := minf(220.0, maxf(165.0, view.x - left_width - right_width - margin * 2.0 - 16.0))
		var objective_rect := Rect2((view.x - objective_width) * 0.5, margin + (43.0 if ultra_compact else 52.0), objective_width, 24.0 if ultra_compact else 30.0)
		var boss_width := minf(300.0 if ultra_compact else 340.0, view.x * 0.56)
		var boss_rect := Rect2((view.x - boss_width) * 0.5, objective_rect.end.y + 3.0, boss_width, 22.0 if ultra_compact else 27.0)
		var controls_width := minf(320.0, minf(view.x - margin * 2.0, view.x * 0.52))
		var controls_height := 16.0 if ultra_compact else 20.0
		var controls_rect := Rect2((view.x - controls_width) * 0.5, view.y - (56.0 if ultra_compact else 76.0), controls_width, controls_height)
		var build_width := minf(380.0 if ultra_compact else 420.0, minf(view.x - margin * 2.0, view.x * (0.78 if ultra_compact else 0.58)))
		var build_height := 32.0 if ultra_compact else 42.0
		var build_rect := Rect2((view.x - build_width) * 0.5, view.y - (36.0 if ultra_compact else 48.0), build_width, build_height)
		return {"scale": scale, "compact": true, "ultra_compact": ultra_compact, "status": status_rect, "objective": objective_rect, "time": time_rect, "skill": skill_rect, "build": build_rect, "controls": controls_rect, "boss": boss_rect}
	var scale := clampf(minf(view.x / 1280.0, view.y / 720.0), 0.72, 1.0)
	var margin := maxf(10.0, 18.0 * scale)
	var left_width := minf(330.0 * scale, view.x * 0.285)
	var right_width := minf(250.0 * scale, view.x * 0.225)
	var time_width := minf(320.0 * scale, maxf(140.0, view.x - left_width - right_width - margin * 4.0 - 24.0 * scale))
	var status_rect := Rect2(margin, margin, left_width, 96.0 * scale)
	var objective_rect := Rect2(margin, status_rect.end.y + 8.0 * scale, left_width, 70.0 * scale)
	var skill_rect := Rect2(view.x - margin - right_width, margin, right_width, 142.0 * scale)
	var build_rect := Rect2(skill_rect.position.x, skill_rect.end.y + 8.0 * scale, right_width, 150.0 * scale)
	var left_limit := status_rect.end.x + 12.0 * scale
	var right_limit := skill_rect.position.x - 12.0 * scale
	time_width = minf(time_width, maxf(120.0 * scale, right_limit - left_limit))
	var time_x := clampf((view.x - time_width) * 0.5, left_limit, maxf(left_limit, right_limit - time_width))
	var time_rect := Rect2(time_x, margin, time_width, 56.0 * scale)
	var controls_width := minf(540.0 * scale, view.x - margin * 2.0)
	var controls_height := 28.0 * scale
	var controls_rect := Rect2((view.x - controls_width) * 0.5, view.y - margin - controls_height, controls_width, controls_height)
	var boss_width := minf(500.0 * scale, view.x * 0.48)
	var boss_rect := Rect2((view.x - boss_width) * 0.5, margin + 62.0 * scale, boss_width, 39.0 * scale)
	return {"scale": scale, "compact": false, "status": status_rect, "objective": objective_rect, "time": time_rect, "skill": skill_rect, "build": build_rect, "controls": controls_rect, "boss": boss_rect}

func _level_up_layout(view: Vector2) -> Dictionary:
	var hud_scale:=minf(view.x/1280.0,view.y/720.0)
	var hud:=_reference_hud_layout(view)
	var top: float=hud["boss_health"].end.y+20.0*hud_scale
	var bottom: float=hud["skill_row"].position.y-24.0*hud_scale
	var u:=minf(hud_scale,minf((bottom-top)/375.0,view.x*0.56/690.0))
	var panel_width:=690.0*u
	var panel_height:=340.0*u
	var panel:=Rect2((view.x-panel_width)*0.5,top+maxf(0.0,(bottom-top-375*u)*0.5),panel_width,panel_height)
	var header:=70.0*u
	var cards: Array=[]
	for i in range(3):
		cards.append(Rect2(panel.position+Vector2(12+i*228,70)*u,Vector2(210,265)*u))
	var reroll_size:=Vector2(176,28)*u
	var reroll:=Rect2(Vector2(panel.get_center().x-reroll_size.x*0.5,panel.end.y+7*u),reroll_size)
	return {"panel":panel,"cards":cards,"reroll":reroll,"header_height":header,"scale":u}


func _draw_cloud_motif(origin: Vector2, scale: float, color: Color) -> void:
	draw_arc(origin, 11.0 * scale, PI * 0.08, PI * 1.72, 24, color, 1.4 * scale)
	draw_arc(origin + Vector2(14.0 * scale, -5.0 * scale), 8.0 * scale, PI * 0.9, PI * 2.1, 20, color, 1.2 * scale)
	draw_arc(origin + Vector2(27.0 * scale, 1.0 * scale), 10.0 * scale, PI * 1.1, PI * 2.2, 20, color, 1.2 * scale)
	draw_line(origin + Vector2(-13.0 * scale, 8.0 * scale), origin + Vector2(34.0 * scale, 8.0 * scale), color, 1.0 * scale)


func _card_effect_line(card: Dictionary) -> String:
	match str(card.get("kind", "")):
		"skill_acquire":
			return "纳入构筑 · 后续可继续精进"
		"skill_level":
			return "术法威能提升"
		"skill_branch":
			return "关键分支 · 改变战斗方式"
		"branch_required_info":
			return "前两项为有效选择"
		"skill_evolution":
			return "终极进化 · 战斗表现质变"
		"element_cultivation":
			return "元素修炼 · 强化专属效果"
		"artifact_acquire":
			var artifact_id := str(card.get("artifact_id", ""))
			if main_ref.primary_element.is_empty():
				return "被动法器 · 不锁定主修"
			if main_ref._element_for_artifact(artifact_id) == main_ref.primary_element:
				return "主修法器 · 进化所需法器"
			return "兼修法器 · 强化已习得术法"
		"artifact_level":
			return "法器效果进一步强化"
		"active_skill_upgrade":
			return "主动道术 · 威力与冷却强化"
		"general_upgrade":
			return "修为强化 · 即时生效"
		_:
			return "选择后立即生效"

func _draw_ornate_panel(rect: Rect2, accent: Color) -> void:
	draw_rect(rect, Color(0.055, 0.052, 0.045, 0.94))
	draw_rect(rect, Color("#64563e"), false, 1.0)
	draw_rect(Rect2(rect.position + Vector2(3.0, 3.0), rect.size - Vector2(6.0, 6.0)), Color(0.72, 0.60, 0.39, 0.10), false, 1.0)
	draw_line(rect.position + Vector2(8.0, 1.0), rect.position + Vector2(29.0, 1.0), accent, 2.0)
	var x := rect.position.x
	var y := rect.position.y
	var right := rect.end.x
	var bottom := rect.end.y
	var corner := 9.0
	draw_line(Vector2(x + 4.0, y + corner), Vector2(x + 4.0, y + 4.0), accent, 1.0)
	draw_line(Vector2(x + 4.0, y + 4.0), Vector2(x + corner, y + 4.0), accent, 1.0)
	draw_line(Vector2(right - corner, y + 4.0), Vector2(right - 4.0, y + 4.0), accent, 1.0)
	draw_line(Vector2(right - 4.0, y + 4.0), Vector2(right - 4.0, y + corner), accent, 1.0)
	draw_line(Vector2(x + 4.0, bottom - corner), Vector2(x + 4.0, bottom - 4.0), accent, 1.0)
	draw_line(Vector2(x + 4.0, bottom - 4.0), Vector2(x + corner, bottom - 4.0), accent, 1.0)
	draw_line(Vector2(right - corner, bottom - 4.0), Vector2(right - 4.0, bottom - 4.0), accent, 1.0)
	draw_line(Vector2(right - 4.0, bottom - corner), Vector2(right - 4.0, bottom - 4.0), accent, 1.0)


func _draw_seal(center: Vector2, label: String, accent: Color) -> void:
	draw_circle(center, 11.0, Color("#211c16"))
	draw_arc(center, 11.0, 0.0, TAU, 32, accent, 1.3)
	draw_arc(center, 7.5, 0.0, TAU, 24, Color(accent.r, accent.g, accent.b, 0.45), 1.0)
	_text(center + Vector2(-5.0, 4.0), label, 10, accent)


func objective_data() -> Dictionary:
	if main_ref == null:
		return {}
	var profile: Dictionary = main_ref.get_boss_ui_profile()
	var boss_name := str(profile.get("name", "尸王"))
	var appearance := maxf(1.0, float(profile.get("spawn_time", 480.0)))
	if main_ref.state == "victory":
		return {"title":"任务完成 · " + boss_name + "伏诛", "detail":"本局目标已达成", "progress":1.0, "kind":"success", "boss_name":boss_name}
	if main_ref.state == "game_over":
		return {"title":"本局结束 · 阳寿已尽", "detail":"整备后可重新挑战", "progress":0.0, "kind":"failed", "boss_name":boss_name}
	if main_ref.boss_spawned:
		var boss = main_ref.get_boss()
		if boss != null:
			var progress := 1.0 - clampf(boss.hp / maxf(1.0, boss.max_hp), 0.0, 1.0)
			return {"title":"当前目标 · 击败尸王", "detail":"尸王降临 · 抓住输出时机", "progress":progress, "kind":"boss", "boss_name":boss_name}
		return {"title":"当前目标 · 清理战场", "detail":"尸王战斗正在收尾", "progress":0.9, "kind":"boss", "boss_name":boss_name}
	var remaining := maxi(0, ceili(appearance - main_ref.elapsed_seconds))
	return {
		"title":"当前目标 · 镇压尸潮",
		"detail":"尸王现身倒计时 %02d:%02d" % [remaining / 60, remaining % 60],
		"remaining_seconds":remaining,
		"boss_name":boss_name,
		"progress":clampf(main_ref.elapsed_seconds / appearance, 0.0, 1.0),
		"kind":"survival"
	}

func _draw_skill_emblem(center: Vector2, ready: bool, color: Color) -> void:
	draw_circle(center, 13.0, Color("#211c16"))
	draw_arc(center, 13.0, 0.0, TAU, 32, color, 2.0 if ready else 1.0)
	var talisman := PackedVector2Array([
		center + Vector2(-5.0, -8.0), center + Vector2(5.0, -8.0),
		center + Vector2(6.0, 7.0), center + Vector2(-6.0, 7.0)
	])
	draw_colored_polygon(talisman, Color("#d7b86c"))
	draw_line(center + Vector2(-3.0, -4.0), center + Vector2(3.0, -1.0), Color("#6b352b"), 1.0)
	draw_line(center + Vector2(-3.0, 1.0), center + Vector2(3.0, 4.0), Color("#6b352b"), 1.0)


func _skill_selection_art_region(icon_id: String) -> Rect2:
	for row in range(SKILL_SELECTION_IDS.size()):
		var col: int = SKILL_SELECTION_IDS[row].find(icon_id)
		if col >= 0:
			return Rect2(Vector2(col, row) * SKILL_SELECTION_STRIDE + Vector2(2, 2), SKILL_SELECTION_CELL)
	return Rect2()


func _skill_selection_fit_rect(bounds: Rect2) -> Rect2:
	var size := SKILL_SELECTION_CELL * minf(bounds.size.x / SKILL_SELECTION_CELL.x, bounds.size.y / SKILL_SELECTION_CELL.y)
	return Rect2(bounds.get_center() - size * 0.5, size)


func _skill_selection_accent(icon_id: String, card_id: String) -> Color:
	var region := _skill_selection_art_region(icon_id)
	if region.has_area():
		var col := floori(region.position.x / SKILL_SELECTION_STRIDE.x)
		return Color(SKILL_SELECTION_COLORS[col])
	return _upgrade_color(card_id)


func _artifact_cultivation_icon_region(id: String) -> Rect2:
	for row in range(ARTIFACT_CULTIVATION_ICON_IDS.size()):
		var column: int = ARTIFACT_CULTIVATION_ICON_IDS[row].find(id)
		if column >= 0:
			return Rect2(Vector2(column,row)*260+Vector2.ONE*2,Vector2.ONE*256)
	return Rect2()


func _draw_skill_card_illustration(art_rect: Rect2, icon_id: String, accent: Color, alpha: float = 1.0) -> void:
	var image_rect:=art_rect.grow(-1.0)
	var painted_region:=_skill_selection_art_region(icon_id)
	var wood_icon:=_wood_icon_for(icon_id)
	var modulate_art:=Color(1,1,1,alpha)
	var supplement := _artifact_cultivation_icon_region(icon_id)
	if icon_id=="basic_talisman":
		# Reuse the actual universal projectile silhouette, not an elemental skill icon.
		var profile:=PROJECTILE_ART.visual_profile_for_skill(icon_id)
		var scale_factor:=minf(image_rect.size.x,image_rect.size.y)*0.76/22.0
		draw_set_transform(image_rect.get_center(), -0.22, Vector2.ONE*scale_factor)
		PROJECTILE_ART.draw_basic_talisman(self, profile["primary"], profile["core"], alpha)
		draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)
	elif supplement.has_area():
		var side:=minf(image_rect.size.x,image_rect.size.y)
		draw_texture_rect_region(ARTIFACT_CULTIVATION_ICON_ATLAS,Rect2(image_rect.get_center()-Vector2.ONE*side*0.5,Vector2.ONE*side),supplement,modulate_art,false,true)
	elif _ink_icon_region(icon_id).has_area():
		var side:=minf(image_rect.size.x,image_rect.size.y)
		draw_texture_rect_region(INK_ICONS,Rect2(image_rect.get_center()-Vector2.ONE*side*0.5,Vector2.ONE*side),_ink_icon_region(icon_id),modulate_art)
	elif painted_region.has_area():
		draw_texture_rect_region(SKILL_SELECTION_PAINTED_ATLAS,_skill_selection_fit_rect(image_rect),painted_region,modulate_art,false,true)
	elif wood_icon!=null:
		var ratio:=minf(image_rect.size.x/wood_icon.get_width(),image_rect.size.y/wood_icon.get_height())
		var size:=wood_icon.get_size()*ratio
		draw_texture_rect(wood_icon,Rect2(image_rect.get_center()-size*0.5,size),false,modulate_art)
	elif _uses_water_formation_card_art(icon_id):
		draw_texture_rect(WATER_COLD_TIDE_CARD_TEXTURE,image_rect,false,modulate_art)
	else:
		var region:=_skill_card_art_region(icon_id)
		if region.has_area():
			draw_texture_rect_region(SKILL_CARD_ART_ATLAS,image_rect,region,modulate_art)
		else:
			draw_circle(art_rect.get_center(),minf(art_rect.size.y*0.30,art_rect.size.x*0.20),Color(accent,0.22*alpha))
			_center_text(art_rect,"道",maxi(8,roundi(art_rect.size.y*0.35)),Color(accent,alpha))


func _uses_water_formation_card_art(icon_id: String) -> bool:
	return icon_id in ["water_array", "ice_array", "cold_relic"]

func _center_text_origin(rect: Rect2, value: String, size: int) -> Vector2:
	var font: Font = INK_FONT
	var text_width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x
	var text_height := font.get_ascent(size) + font.get_descent(size)
	var x := rect.position.x + maxf(0.0, (rect.size.x - text_width) * 0.5)
	var baseline := rect.position.y + (rect.size.y - text_height) * 0.5 + font.get_ascent(size)
	return Vector2(x, baseline)


func _center_text(rect: Rect2, value: String, size: int, color: Color) -> void:
	# draw_string() receives a baseline, not a top-left point. Center by actual font metrics.
	draw_string(INK_FONT, _center_text_origin(rect, value, size), value, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, color)


func _draw_wrapped_text(rect: Rect2, value: String, size: int, color: Color, max_lines: int = 2) -> void:
	var lines: Array[String] = []
	var current := ""
	for character in value:
		var candidate := current + character
		if not current.is_empty() and INK_FONT.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x > rect.size.x:
			lines.append(current)
			current = character
			if lines.size() >= max_lines:
				break
		else:
			current = candidate
	if lines.size() < max_lines and not current.is_empty():
		lines.append(current)
	for i in range(lines.size()):
		draw_string(INK_FONT, Vector2(rect.position.x, rect.position.y + size + float(i) * (size + 3)), lines[i], HORIZONTAL_ALIGNMENT_LEFT, rect.size.x, size, color)


func _draw_card_art(center: Vector2, icon_id: String, accent: Color, radius: float = 24.0) -> void:
	var scale_factor := radius / 24.0
	draw_set_transform(center, 0.0, Vector2(scale_factor, scale_factor))
	draw_circle(Vector2.ZERO, 24.0, Color(0.055, 0.05, 0.042, 0.98))
	draw_circle(Vector2.ZERO, 20.5, Color(accent.r, accent.g, accent.b, 0.10))
	draw_arc(Vector2.ZERO, 22.0, 0.0, TAU, 40, Color(accent.r, accent.g, accent.b, 0.92), 1.7)
	var supplemental := _artifact_cultivation_icon_region(icon_id)
	var painted := _skill_selection_art_region(icon_id)
	var general := _ink_icon_region(icon_id)
	if supplemental.has_area() or painted.has_area() or general.has_area():
		var source := ARTIFACT_CULTIVATION_ICON_ATLAS if supplemental.has_area() else (SKILL_SELECTION_PAINTED_ATLAS if painted.has_area() else INK_ICONS)
		var region := supplemental if supplemental.has_area() else (Rect2(painted.get_center()-Vector2.ONE*104,Vector2.ONE*208) if painted.has_area() else general)
		draw_texture_rect_region(source,Rect2(-20,-20,40,40),region,Color.WHITE,false,true)
		draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)
		return
	var wood_icon := _wood_icon_for(icon_id)
	if wood_icon != null:
		var size := wood_icon.get_size() * minf(42.0 / wood_icon.get_width(), 42.0 / wood_icon.get_height())
		draw_texture_rect(wood_icon, Rect2(-size * 0.5, size), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var art_region := _skill_art_region(icon_id)
	if art_region.size.x > 0.0:
		draw_texture_rect_region(SKILL_ART_ATLAS, Rect2(-20.0, -20.0, 40.0, 40.0), art_region, Color.WHITE, false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return

	if icon_id.contains("fire"):
		draw_colored_polygon(PackedVector2Array([Vector2(0.0, -15.0), Vector2(9.0, -3.0), Vector2(7.0, 9.0), Vector2(0.0, 15.0), Vector2(-7.0, 8.0), Vector2(-8.0, -2.0)]), Color("#d9784d"))
		draw_colored_polygon(PackedVector2Array([Vector2(0.0, -6.0), Vector2(4.0, 2.0), Vector2(0.0, 9.0), Vector2(-3.0, 2.0)]), Color("#f2d18a"))
	elif icon_id.contains("thunder_seal"):
		draw_circle(Vector2.ZERO, 15.0, Color("#9c7947"))
		draw_arc(Vector2.ZERO, 15.0, 0.0, TAU, 32, Color("#e5ca77"), 1.5)
		draw_colored_polygon(PackedVector2Array([Vector2(3.0, -11.0), Vector2(-5.0, 1.0), Vector2(0.0, 1.0), Vector2(-2.0, 10.0), Vector2(6.0, -3.0), Vector2(2.0, -3.0)]), Color("#f5e19a"))
	elif icon_id.contains("thunder") or icon_id.contains("five_thunder"):
		draw_colored_polygon(PackedVector2Array([Vector2(4.0, -17.0), Vector2(-8.0, 1.0), Vector2(-2.0, 1.0), Vector2(-5.0, 16.0), Vector2(9.0, -4.0), Vector2(3.0, -4.0)]), Color("#e7cf69"))
		draw_line(Vector2(4.0, -17.0), Vector2(-8.0, 1.0), Color("#fff3b0"), 1.0)
	elif icon_id.contains("copper_coin") or icon_id.contains("coin"):
		draw_circle(Vector2.ZERO, 14.0, Color("#bd8b43"))
		draw_arc(Vector2.ZERO, 14.0, 0.0, TAU, 36, Color("#f1d18a"), 2.0)
		draw_rect(Rect2(-4.0, -4.0, 8.0, 8.0), Color("#3b3021"))
		draw_arc(Vector2.ZERO, 8.0, 0.0, TAU, 28, Color("#8d6736"), 1.0)
	elif icon_id.contains("sword_manual"):
		draw_colored_polygon(PackedVector2Array([Vector2(0.0, -17.0), Vector2(4.0, -5.0), Vector2(2.0, 10.0), Vector2(-2.0, 10.0), Vector2(-4.0, -5.0)]), Color("#d7c7a2"))
		draw_line(Vector2(-8.0, 3.0), Vector2(8.0, 3.0), Color("#a65d40"), 3.0)
		draw_line(Vector2(0.0, 10.0), Vector2(0.0, 16.0), Color("#a65d40"), 3.0)
	elif icon_id.contains("water_array") or icon_id.contains("ice_array") or icon_id.contains("cold_relic"):
		if icon_id.contains("ice") or icon_id.contains("cold"):
			for i in range(6):
				var angle := TAU * float(i) / 6.0
				draw_line(Vector2(cos(angle), sin(angle)) * 3.0, Vector2(cos(angle), sin(angle)) * 15.0, Color("#8fd4eb"), 2.0)
			draw_arc(Vector2.ZERO, 8.0, 0.0, TAU, 24, Color("#c6eff7"), 1.3)
		else:
			draw_arc(Vector2.ZERO, 15.0, 0.0, TAU, 36, Color("#62b7d1"), 2.0)
			draw_arc(Vector2.ZERO, 9.0, 0.0, TAU, 32, Color("#8ad8e6"), 1.7)
			draw_line(Vector2(-12.0, 4.0), Vector2(12.0, 4.0), Color("#8ad8e6"), 1.5)
	elif icon_id.contains("earth") or icon_id.contains("formation_manual"):
		draw_colored_polygon(PackedVector2Array([Vector2(-17.0, 11.0), Vector2(-8.0, -4.0), Vector2(-1.0, 4.0), Vector2(7.0, -12.0), Vector2(17.0, 11.0)]), Color("#93845a"))
		draw_line(Vector2(-17.0, 13.0), Vector2(17.0, 13.0), Color("#d0b979"), 2.0)
		draw_arc(Vector2.ZERO, 18.0, PI * 0.12, PI * 0.88, 28, Color("#c4ad70"), 1.2)
	elif icon_id.contains("talisman_scroll") or icon_id.contains("control_art") or icon_id.contains("active_skill"):
		draw_colored_polygon(PackedVector2Array([Vector2(-9.0, -16.0), Vector2(9.0, -16.0), Vector2(8.0, 15.0), Vector2(-8.0, 15.0)]), Color("#d6b968"))
		draw_line(Vector2(-4.0, -8.0), Vector2(4.0, -4.0), Color("#813d30"), 2.0)
		draw_line(Vector2(-4.0, 0.0), Vector2(4.0, 4.0), Color("#813d30"), 2.0)
		draw_line(Vector2(-3.0, 8.0), Vector2(3.0, 6.0), Color("#813d30"), 1.5)
	elif icon_id.contains("body_jade") or icon_id.contains("vitality"):
		draw_colored_polygon(PackedVector2Array([Vector2(0.0, -15.0), Vector2(12.0, -7.0), Vector2(10.0, 8.0), Vector2(0.0, 16.0), Vector2(-10.0, 8.0), Vector2(-12.0, -7.0)]), Color("#c17a65") if icon_id.contains("vitality") else Color("#6ebba0"))
		draw_polyline(PackedVector2Array([Vector2(0.0, -15.0), Vector2(12.0, -7.0), Vector2(10.0, 8.0), Vector2(0.0, 16.0), Vector2(-10.0, 8.0), Vector2(-12.0, -7.0), Vector2(0.0, -15.0)]), Color("#e3d4a0"), 1.0, true)
	elif icon_id.contains("swift_step"):
		draw_line(Vector2(-13.0, 8.0), Vector2(4.0, -5.0), Color("#c17a65"), 4.0)
		draw_line(Vector2(-4.0, 11.0), Vector2(13.0, -2.0), Color("#e7b48a"), 3.0)
		draw_line(Vector2(1.0, -11.0), Vector2(13.0, -2.0), Color("#e7b48a"), 2.0)
	elif icon_id.contains("spirit_gain"):
		draw_colored_polygon(PackedVector2Array([Vector2(0.0, -16.0), Vector2(10.0, -2.0), Vector2(8.0, 8.0), Vector2(0.0, 14.0), Vector2(-8.0, 8.0), Vector2(-10.0, -2.0)]), Color("#6ebba0"))
		draw_arc(Vector2(0.0, 3.0), 5.0, 0.0, TAU, 24, Color("#d3f3df"), 1.4)
	elif icon_id.contains("spirit_sense"):
		draw_arc(Vector2.ZERO, 7.0, 0.0, TAU, 28, Color("#6ebba0"), 2.0)
		draw_arc(Vector2.ZERO, 14.0, 0.0, TAU, 32, Color("#8dd4ba"), 1.5)
		draw_circle(Vector2.ZERO, 2.5, Color("#d3f3df"))
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(0.0, -14.0), Vector2(4.0, -5.0), Vector2(14.0, -4.0), Vector2(6.0, 3.0), Vector2(9.0, 13.0), Vector2(0.0, 7.0), Vector2(-9.0, 13.0), Vector2(-6.0, 3.0), Vector2(-14.0, -4.0), Vector2(-4.0, -5.0)]), accent)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _wood_icon_for(icon_id: String) -> Texture2D:
	if icon_id in ["greenwood_guardian", "peachwood_sword_chase"]:
		return WOOD_EVOLVED_ICON
	if icon_id.begins_with("peachwood_sword"):
		return WOOD_SKILL_ICON
	return null


func _skill_art_region(icon_id: String) -> Rect2:
	if icon_id.contains("fire"):
		return Rect2(0.0, 0.0, 128.0, 128.0)
	if icon_id.contains("thunder"):
		return Rect2(128.0, 0.0, 128.0, 128.0)
	if icon_id.contains("copper_coin") or icon_id.contains("coin"):
		return Rect2(256.0, 0.0, 128.0, 128.0)
	if icon_id.contains("sword_manual"):
		return Rect2(384.0, 0.0, 128.0, 128.0)
	if icon_id.contains("water") or icon_id.contains("ice") or icon_id.contains("cold_relic"):
		return Rect2(512.0, 0.0, 128.0, 128.0)
	if icon_id.contains("earth") or icon_id.contains("formation_manual"):
		return Rect2(640.0, 0.0, 128.0, 128.0)
	return Rect2()


func _skill_card_art_region(icon_id: String) -> Rect2:
	if icon_id.begins_with("cultivation_"):
		if icon_id.contains("metal"):
			return Rect2(1920.0, 0.0, 320.0, 208.0)
		if icon_id.contains("wood"):
			return Rect2(2240.0, 0.0, 320.0, 208.0)
		if icon_id.contains("water"):
			return Rect2(2560.0, 0.0, 320.0, 208.0)
		if icon_id.contains("fire"):
			return Rect2(2880.0, 0.0, 320.0, 208.0)
		if icon_id.contains("earth"):
			return Rect2(3200.0, 0.0, 320.0, 208.0)
		if icon_id.contains("thunder"):
			return Rect2(3520.0, 0.0, 320.0, 208.0)
	if icon_id.contains("body_jade"):
		return Rect2(2240.0, 0.0, 320.0, 208.0)
	if icon_id.contains("fire") or icon_id.contains("heavenfire") or icon_id.contains("talisman_scroll"):
		return Rect2(0.0, 0.0, 320.0, 208.0)
	if icon_id.contains("thunder"):
		return Rect2(320.0, 0.0, 320.0, 208.0)
	if icon_id.contains("copper_coin") or icon_id.contains("golden_sword") or icon_id.contains("sword_manual"):
		return Rect2(640.0, 0.0, 320.0, 208.0)
	if icon_id.contains("water") or icon_id.contains("ice") or icon_id.contains("cold_relic"):
		return Rect2(1280.0, 0.0, 320.0, 208.0)
	if icon_id.contains("earth") or icon_id.contains("formation_manual") or icon_id.contains("earth_seal"):
		return Rect2(1600.0, 0.0, 320.0, 208.0)
	return Rect2()


func _cultivation_art_region(icon_id: String) -> Rect2:
	if icon_id.contains("metal"):
		return Rect2(0.0, 0.0, 128.0, 128.0)
	if icon_id.contains("wood"):
		return Rect2(128.0, 0.0, 128.0, 128.0)
	if icon_id.contains("water"):
		return Rect2(256.0, 0.0, 128.0, 128.0)
	if icon_id.contains("fire"):
		return Rect2(384.0, 0.0, 128.0, 128.0)
	if icon_id.contains("earth"):
		return Rect2(512.0, 0.0, 128.0, 128.0)
	if icon_id.contains("thunder"):
		return Rect2(640.0, 0.0, 128.0, 128.0)
	return Rect2()

func _draw_upgrade_emblem(center: Vector2, upgrade_id: String, color: Color) -> void:
	draw_circle(center, 17.0, Color(0.08, 0.07, 0.05, 0.95))
	draw_arc(center, 17.0, 0.0, TAU, 32, color, 2.0)
	match upgrade_id:
		"talisman_power", "rapid_talisman":
			draw_line(center + Vector2(-7.0, -9.0), center + Vector2(5.0, 8.0), color, 3.0)
			draw_line(center + Vector2(5.0, -8.0), center + Vector2(-4.0, 8.0), color, 2.0)
		"swift_step":
			draw_line(center + Vector2(-9.0, 5.0), center + Vector2(7.0, -5.0), color, 3.0)
			draw_line(center + Vector2(-3.0, 8.0), center + Vector2(10.0, -3.0), color, 2.0)
		"vitality":
			draw_circle(center, 6.0, color)
		"spirit_sense":
			draw_arc(center, 8.0, PI, TAU, 20, color, 2.0)
			draw_circle(center, 3.0, color)
		"control_art":
			draw_line(center + Vector2(-7.0, -7.0), center + Vector2(7.0, 7.0), color, 2.5)
			draw_line(center + Vector2(-7.0, 7.0), center + Vector2(7.0, -7.0), color, 2.5)


func _upgrade_color(upgrade_id: String) -> Color:
	var normalized := upgrade_id
	normalized = normalized.trim_prefix("acquire_").trim_prefix("upgrade_").trim_prefix("general_")
	normalized = normalized.trim_prefix("branch_")
	if normalized.contains("fire"):
		return Color("#d9784d")
	if normalized.contains("metal"):
		return Color("#d7b76f")
	if normalized.contains("wood"):
		return Color("#80b98a")
	if normalized.contains("thunder") or normalized.contains("five_thunder"):
		return Color("#dcefff")
	if normalized.contains("copper_coin") or normalized.contains("peachwood") or normalized.contains("sword_manual"):
		return Color("#c9a66a")
	if normalized.contains("water") or normalized.contains("ice") or normalized.contains("cold_relic"):
		return Color("#69b9d0")
	if normalized.contains("earth") or normalized.contains("formation_manual"):
		return Color("#b2a071")
	if normalized.contains("body_jade") or normalized.contains("vitality"):
		return Color("#c17a65")
	if normalized.contains("swift_step"):
		return Color("#c17a65")
	if normalized.contains("spirit"):
		return Color("#6ebba0")
	if normalized.contains("control") or normalized.contains("active_skill"):
		return Color("#a995d0")
	if normalized.contains("talisman_scroll"):
		return Color("#d9b65f")
	return PANEL_EDGE


func _upgrade_category(upgrade_id: String) -> String:
	if upgrade_id.begins_with("cultivation_"):
		return "元素修炼"
	if upgrade_id.begins_with("branch_"):
		return "Lv3 关键分支"
	if upgrade_id.begins_with("evolve_"):
		return "技能进化"
	if upgrade_id.begins_with("active_skill"):
		return "主动道术"
	if upgrade_id.begins_with("general_") or upgrade_id in ["swift_step", "spirit_gain", "spirit_sense", "vitality"]:
		return "通用强化"
	if upgrade_id.contains("relic") or upgrade_id.contains("seal") or upgrade_id.contains("manual") or upgrade_id.contains("scroll") or upgrade_id.contains("body_jade"):
		return "被动法器"
	if upgrade_id.contains("fire") or upgrade_id.contains("thunder") or upgrade_id.contains("sword") or upgrade_id.contains("water") or upgrade_id.contains("earth") or upgrade_id.contains("peachwood") or upgrade_id.contains("copper_coin"):
		return "攻击技能"
	if upgrade_id == "control_art":
		return "主动道术"
	return "修行强化"


func _draw_pause(view: Vector2) -> void:
	_draw_ledger(view,false)


func _draw_end_screen(view: Vector2) -> void:
	_draw_ledger(view,true)


func end_panel_rect(view: Vector2) -> Rect2:
	var u := minf(view.x/1280.0,view.y/720.0)
	var size := Vector2(1000,560)*u
	return Rect2((view-size)*0.5,size)


# Slots 1/2 are drawn only after unlock; slot 3 stays reserved for fusion.
func _ultimate_slot_layout(view: Vector2) -> Array[Vector2]:
	var u:=minf(view.x/1280.0,view.y/720.0)
	return [Vector2(view.x-250*u,view.y-275*u),Vector2(view.x-160*u,view.y-275*u),Vector2(view.x-70*u,view.y-275*u)]


func _touch_layout(view: Vector2) -> Dictionary:
	var u: float = _reference_hud_layout(view)["scale"]
	var joy := Vector2(88*u, view.y-88*u)
	var heal := Vector2(view.x-164*u, view.y-84*u)
	var skill := Vector2(view.x-61*u, view.y-84*u)
	var ultimate_slots:=_ultimate_slot_layout(view)
	return {"scale":u, "offset":Vector2.ZERO, "joystick_center":joy, "joystick_radius":60*u,
		"joystick_rect":Rect2(joy-Vector2.ONE*64*u, Vector2.ONE*128*u),
		"joystick_move_radius":49*u, "heal_center":heal, "heal_radius":42*u, "heal_hit_radius":45*u,
		"skill_center":skill, "skill_radius":45*u, "skill_hit_radius":48*u,
		"blink_center":Vector2(view.x-61*u,view.y-186*u), "blink_radius":30*u, "blink_hit_radius":33*u,
		"ultimate_center":ultimate_slots[0], "ultimate_secondary_center":ultimate_slots[1], "ultimate_fusion_center":ultimate_slots[2], "ultimate_radius":36*u, "ultimate_hit_radius":39*u}


func _draw_touch_controls(view: Vector2) -> void:
	var touch := _touch_layout(view)
	var scale: float = touch["scale"]
	var joystick_center: Vector2 = touch["joystick_center"]
	var joystick_radius: float = touch["joystick_radius"]
	draw_circle(joystick_center, joystick_radius, Color(0.06, 0.06, 0.05, 0.34))
	draw_arc(joystick_center, joystick_radius, 0.0, TAU, 40, Color(0.85, 0.78, 0.62, 0.65), 2.0 * scale)
	var knob_offset: Vector2 = main_ref.player.mobile_move * 28.0 * scale
	draw_circle(joystick_center + knob_offset, 24.0 * scale, Color(0.78, 0.68, 0.48, 0.42))
	draw_arc(joystick_center + knob_offset, 24.0 * scale, 0.0, TAU, 32, Color("#e2c77f", 0.7), 1.2 * scale)
	var skill_center: Vector2 = touch["skill_center"]
	var skill_radius: float = touch["skill_radius"]
	var skill_ready: bool = main_ref.active_skill_cooldown <= 0.0
	var skill_color := Color("#e8c86c") if skill_ready else Color("#9e8b6a")
	draw_circle(skill_center, skill_radius, Color(0.055, 0.05, 0.04, 0.84))
	draw_arc(skill_center, skill_radius, 0.0, TAU, 40, skill_color, 2.4 * scale)
	_draw_skill_emblem(skill_center, skill_ready, skill_color)
	_center_text(Rect2(skill_center.x - 32.0 * scale, skill_center.y + skill_radius * 0.38, 64.0 * scale, 15.0 * scale), "镇尸诀", maxi(9, roundi(10.0 * scale)), TEXT_COLOR)
	var heal_center: Vector2 = touch["heal_center"]
	var heal_radius: float = touch["heal_radius"]
	draw_circle(heal_center, heal_radius, Color(0.055, 0.05, 0.04, 0.84))
	draw_arc(heal_center, heal_radius, 0.0, TAU, 32, Color("#c16b55"), 2.0 * scale)
	_center_text(Rect2(heal_center.x - 20.0 * scale, heal_center.y - 10.0 * scale, 40.0 * scale, 20.0 * scale), "疗 %d" % main_ref.heal_charges, maxi(9, roundi(10.0 * scale)), TEXT_COLOR)

func reroll_button_at(screen_position: Vector2) -> bool:
	var layout := _level_up_layout(get_viewport_rect().size)
	var rect: Rect2 = layout["reroll"]
	return rect.has_point(screen_position)


func card_index_at(screen_position: Vector2) -> int:
	_sync_card_animation()
	if main_ref == null or main_ref.state!="level_up":
		return -1
	var view := get_viewport_rect().size
	var layout := _level_up_layout(view)
	var card_rects: Array = layout["cards"]
	for i in range(mini(3, main_ref.level_cards.size())):
		var rect: Rect2=_animated_card_rect(card_rects[i],i,float(layout["scale"]))
		if card_action=="" and _card_opacity(i)>0.1 and rect.has_point(screen_position):
			return i
	return -1

func _bar(rect: Rect2, ratio: float, color: Color, outline: bool = false) -> void:
	draw_rect(rect, Color("#211f1a"))
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(ratio, 0.0, 1.0), rect.size.y)), color)
	if outline:
		draw_rect(rect, PANEL_EDGE, false, 1.0)



func _draw_health_pill(rect: Rect2, ratio: float, fill_color: Color, outline: bool = true) -> void:
	var background := Color("#170d0b", 0.96)
	var border := Color(0.72, 0.60, 0.42, 0.76)
	var radius := minf(rect.size.y * 0.5, rect.size.x * 0.5)
	var center_y := rect.get_center().y
	var left_center := Vector2(rect.position.x + radius, center_y)
	var right_center := Vector2(rect.end.x - radius, center_y)
	# Full pill-shaped dark track.
	draw_circle(left_center, radius, background)
	draw_circle(right_center, radius, background)
	if right_center.x > left_center.x:
		draw_rect(Rect2(left_center.x, rect.position.y, right_center.x - left_center.x, rect.size.y), background)
	# Keep the filled portion rounded at both ends, including when health is low.
	var fill_width := rect.size.x * clampf(ratio, 0.0, 1.0)
	if fill_width > 0.0:
		var pill_width := minf(rect.size.x, maxf(rect.size.y, fill_width))
		var fill_right := Vector2(rect.position.x + pill_width - radius, center_y)
		draw_circle(left_center, radius, fill_color)
		draw_circle(fill_right, radius, fill_color)
		if fill_right.x > left_center.x:
			draw_rect(Rect2(left_center.x, rect.position.y, fill_right.x - left_center.x, rect.size.y), fill_color)
	if outline:
		draw_line(Vector2(left_center.x, rect.position.y), Vector2(right_center.x, rect.position.y), border, 0.8, true)
		draw_line(Vector2(left_center.x, rect.end.y), Vector2(right_center.x, rect.end.y), border, 0.8, true)
		draw_arc(left_center, radius, PI * 0.5, PI * 1.5, 16, border, 0.8, true)
		draw_arc(right_center, radius, -PI * 0.5, PI * 0.5, 16, border, 0.8, true)


func _text(position: Vector2, value: String, size: int, color: Color) -> void:
	draw_string(INK_FONT, position, value, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, color)


func _format_time(seconds: float) -> String:
	var total := maxi(0, floori(seconds))
	return "%02d:%02d" % [total / 60, total % 60]


func _is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or DisplayServer.get_name() == "Android"

func _ink_panel(rect: Rect2, accent: Color, u: float) -> void:
	draw_rect(rect.grow(2*u),Color("#050a09",0.68))
	draw_texture_rect(INK_GRAIN,rect,false,Color(1,1,1,0.98))
	draw_rect(rect,Color(accent,0.58),false,maxf(0.6,u))
	for p in [rect.position,Vector2(rect.end.x,rect.position.y),Vector2(rect.position.x,rect.end.y),rect.end]:
		var sx := 1.0 if p.x < rect.get_center().x else -1.0
		var sy := 1.0 if p.y < rect.get_center().y else -1.0
		draw_line(p,p+Vector2(sx*10*u,0),accent,maxf(0.8,1.6*u),true)
		draw_line(p,p+Vector2(0,sy*10*u),accent,maxf(0.8,1.6*u),true)


func _ink_bar(rect: Rect2, ratio: float, accent: Color, u: float) -> void:
	draw_rect(rect,Color("#080e0d"))
	var fill := Rect2(rect.position,Vector2(rect.size.x*clampf(ratio,0,1),rect.size.y))
	if fill.has_area():
		draw_rect(fill,accent.darkened(0.22))
		draw_rect(Rect2(fill.position,Vector2(fill.size.x,fill.size.y*0.28)),accent)
	draw_rect(rect,Color("#729084",0.6),false,maxf(0.6,u))


func _ink_icon_region(id: String) -> Rect2:
	var i := INK_ICON_IDS.find(id)
	if i < 0:
		return Rect2()
	return Rect2(Vector2(i%3,i/3)*192,Vector2.ONE*192)


func _shown_skill(id: String, data: Dictionary) -> String:
	var evolved := str(data.get("evolved",""))
	var branch := str(data.get("branch",""))
	return evolved if not evolved.is_empty() else (id+"_"+branch if not branch.is_empty() else id)


func _ink_slot(rect: Rect2, id: String, label: String, evolved: bool, u: float) -> void:
	_ink_panel(rect,INK_RED if evolved else INK_JADE,u)
	var side := minf(rect.size.x-6*u,rect.size.y-19*u)
	var art := Rect2(Vector2(rect.get_center().x-side/2,rect.position.y+3*u),Vector2.ONE*side)
	var region := _skill_selection_art_region(id)
	if region.has_area():
		if rect.size.x >= rect.size.y*1.30:
			art = _skill_selection_fit_rect(Rect2(rect.position+Vector2(3,3)*u,rect.size-Vector2(6,22)*u))
		else:
			region = Rect2(region.get_center()-Vector2.ONE*104,Vector2.ONE*208)
		draw_texture_rect_region(SKILL_SELECTION_PAINTED_ATLAS,art,region,Color.WHITE,false,true)
	elif _artifact_cultivation_icon_region(id).has_area():
		draw_texture_rect_region(ARTIFACT_CULTIVATION_ICON_ATLAS,art,_artifact_cultivation_icon_region(id),Color.WHITE,false,true)
	elif _ink_icon_region(id).has_area():
		draw_texture_rect_region(INK_ICONS,art,_ink_icon_region(id))
	elif not id.is_empty():
		var card_region := _skill_card_art_region(id)
		if card_region.has_area():
			card_region = Rect2(card_region.get_center()-Vector2.ONE*104,Vector2.ONE*208)
			draw_texture_rect_region(SKILL_CARD_ART_ATLAS,art,card_region,Color.WHITE,false,true)
		else:
			_draw_card_art(art.get_center(),id,INK_JADE,side*0.40)
	else:
		_center_text(art,"·",maxi(12,roundi(22*u)),INK_JADE)
	_center_text(Rect2(rect.position.x,rect.end.y-16*u,rect.size.x,16*u),label,maxi(8,roundi(11*u)),INK_BONE)
	if evolved:
		var seal := Rect2(rect.end.x-17*u,rect.position.y-2*u,18*u,18*u)
		draw_rect(seal,INK_RED)
		_center_text(seal,"化",maxi(8,roundi(12*u)),INK_BONE)


func _ink_action(center: Vector2, radius: float, id: String, status: String, key: String, enabled: bool, cooldown: float, u: float) -> void:
	draw_circle(center,radius,Color("#101a18"))
	_draw_circular_texture(INK_ICONS,center,radius-4*u,_ink_icon_region(id))
	if not enabled:
		draw_circle(center,radius-3*u,Color("#07100f",0.60))
	var tint := INK_JADE if enabled else Color("#62746e")
	draw_arc(center,radius,0,TAU,64,tint,2*u,true)
	if cooldown>0:
		draw_arc(center,radius,-PI/2,-PI/2+TAU*clampf(cooldown,0,1),64,INK_RED,3*u,true)
	elif enabled:
		draw_arc(center,radius+3*u,0,TAU,64,Color(INK_JADE,0.24+0.14*sin(ui_clock*3)),1.5*u,true)
	var status_rect := Rect2(center+Vector2(-radius,radius-26*u),Vector2(radius*2,23*u))
	draw_rect(status_rect,Color("#091210",0.60))
	_center_text_outline(status_rect,status,maxi(9,roundi(14*u)),INK_BONE,2)
	_center_text(Rect2(center.x-radius,center.y+radius+3*u,radius*2,18*u),key,maxi(8,roundi(11*u)),INK_BONE)


func _ledger_layout(view: Vector2) -> Dictionary:
	var u := minf(view.x/1280,view.y/720)
	var panel := end_panel_rect(view)
	return {"scale":u,"panel":panel,"button":Rect2(panel.get_center().x-110*u,panel.end.y-54*u,220*u,38*u)}


func overlay_button_at(pos: Vector2) -> bool:
	return _ledger_layout(get_viewport_rect().size)["button"].has_point(pos)


# Results list acquired items only. Pause retains its full browsing layout.
func _result_ledger_sections(view: Vector2) -> Array[Dictionary]:
	var l := _ledger_layout(view)
	var u: float = l["scale"]
	var p: Rect2 = l["panel"]
	var sections: Array[Dictionary] = []
	var row := 186.0
	var skills: Array[Dictionary] = []
	for id in _equipped_skill_ids():
		var data: Dictionary = main_ref.skills[id]
		if int(data.get("level",0))<=0:
			continue
		skills.append({"rect":Rect2(p.position+Vector2(36+skills.size()*162,row)*u,Vector2(148,102)*u),"icon":_shown_skill(id,data),"label":"Lv%d"%data["level"],"key":"skill:"+id,"evolved":not str(data.get("evolved","")).is_empty()})
	if not skills.is_empty():
		sections.append({"label":"本局构筑","title":p.position+Vector2(36,row-10)*u,"entries":skills})
		row+=152
	var general: Array[Dictionary] = []
	for id in _equipped_general_ids():
		general.append({"rect":Rect2(p.position+Vector2(36+general.size()*84,row)*u,Vector2(76,64)*u),"icon":id,"label":"Lv%d"%main_ref.general_upgrade_levels[id],"key":"general:"+id})
	if not general.is_empty():
		sections.append({"label":"通用强化","title":p.position+Vector2(36,row-12)*u,"entries":general})
	var artifact_x := 36.0 if general.is_empty() else 36.0+general.size()*84+22.0
	var artifacts: Array[Dictionary] = []
	for id in main_ref.artifacts:
		var level: int = main_ref.artifacts[id].get("level",1)
		if level<=0:
			continue
		artifacts.append({"rect":Rect2(p.position+Vector2(artifact_x+artifacts.size()*86,row)*u,Vector2(76,64)*u),"icon":id,"label":"Lv%d"%level,"key":"artifact:"+id})
	if not artifacts.is_empty():
		sections.append({"label":"法宝","title":p.position+Vector2(artifact_x,row-12)*u,"entries":artifacts})
	if not general.is_empty() or not artifacts.is_empty():
		# Leave room for item captions and the next section heading.
		row+=108
	var elements: Array[Dictionary] = []
	for id in main_ref.ELEMENT_DEFS:
		var level: int = main_ref.element_cultivation_levels.get(id,0)
		if level<=0:
			continue
		elements.append({"rect":Rect2(p.position+Vector2(36+elements.size()*76,row)*u,Vector2(68,44)*u),"icon":"cultivation_"+id,"label":"%s Lv%d"%[main_ref.ELEMENT_DEFS[id]["name"],level],"key":"element:"+id})
	if not elements.is_empty():
		sections.append({"label":"元素修炼","title":p.position+Vector2(36,row-8)*u,"entries":elements})
	return sections


func _ledger_entries(view: Vector2) -> Array[Dictionary]:
	var l := _ledger_layout(view)
	var u: float = l["scale"]
	var p: Rect2 = l["panel"]
	var entries: Array[Dictionary] = []
	var ids := _equipped_skill_ids()
	var result: bool = main_ref.state in ["victory","game_over"]
	if result:
		for section in _result_ledger_sections(view):
			entries.append_array(section["entries"])
		return entries
	# Pause browsing retains the existing complete ledger.
	for i in range(4):
		var data: Dictionary = main_ref.skills.get(ids[i],{}) if i<ids.size() else {}
		var sid: String = ids[i] if i<ids.size() else ""
		var key := "skill:"+sid if not sid.is_empty() else ""
		var pos := Vector2(176+i*124,112)
		var size := Vector2(106,71)
		entries.append({"rect":Rect2(p.position+pos*u,size*u),"icon":_shown_skill(sid,data),"label":"Lv%d"%data.get("level",0) if not sid.is_empty() else "未习","key":key,"evolved":not str(data.get("evolved","")).is_empty()})
	var g := 0
	for id in main_ref.GENERAL_UPGRADE_DEFS:
		var pos := Vector2(176+g*124,282)
		entries.append({"rect":Rect2(p.position+pos*u,Vector2(76,64)*u),"icon":id,"label":"Lv%d"%main_ref.general_upgrade_levels.get(id,0),"key":"general:"+id})
		g+=1
	var artifacts: Array = main_ref.artifacts.keys()
	for i in range(3):
		var id: String = str(artifacts[i]) if i<artifacts.size() else ""
		var pos := Vector2(176+i*124,366)
		entries.append({"rect":Rect2(p.position+pos*u,Vector2(76,64)*u),"icon":id,"label":"Lv%d"%main_ref.artifacts[id].get("level",1) if not id.is_empty() else "空位","key":"artifact:"+id if not id.is_empty() else ""})
	if not result:
		entries.append({"rect":Rect2(p.position+Vector2(176,200)*u,Vector2(76,64)*u),"icon":"control_art","label":"Lv%d"%main_ref.active_skill_level,"key":"active"})
		entries.append({"rect":Rect2(p.position+Vector2(300,200)*u,Vector2(76,64)*u),"icon":"heal","label":"%d/2"%main_ref.heal_charges,"key":"heal"})
		entries.append({"rect":Rect2(p.position+Vector2(424,200)*u,Vector2(76,64)*u),"icon":"","label":"符箓","key":"basic"})
	var i := 0
	for id in main_ref.ELEMENT_DEFS:
		var level: int = main_ref.element_cultivation_levels.get(id,0)
		if level>0 or id==main_ref.primary_element or id==main_ref.secondary_element:
			var pos := Vector2(176+i*76,444)
			entries.append({"rect":Rect2(p.position+pos*u,Vector2(68,44)*u),"icon":"cultivation_"+id,"label":"%s Lv%d"%[main_ref.ELEMENT_DEFS[id]["name"],level],"key":"element:"+id})
			i+=1
	return entries


func overlay_inspect(pos: Vector2) -> void:
	if not main_ref.fusion_ultimate.recipe_id.is_empty() and _fusion_ledger_rect(get_viewport_rect().size,main_ref.state in ["victory","game_over"]).has_point(pos):
		summary_selected="ultimate_fusion"
		return
	for entry in _ledger_entries(get_viewport_rect().size):
		if entry["rect"].has_point(pos):
			summary_selected = entry["key"]
			return
	summary_selected = ""


func _ledger_detail(key: String) -> Dictionary:
	var id := key.get_slice(":",1)
	if key.begins_with("general:"):
		var item: Dictionary = main_ref.GENERAL_UPGRADE_DEFS[id]
		return {"name":item["name"],"level":"Lv%d"%main_ref.general_upgrade_levels.get(id,0),"detail":item["desc"],"stat":""}
	if key.begins_with("artifact:"):
		var item: Dictionary = main_ref.ARTIFACT_DEFS[id]
		return {"name":item["name"],"level":"Lv%d"%main_ref.artifacts[id].get("level",1),"detail":main_ref._artifact_description(id),"stat":main_ref._artifact_category(id)}
	if key.begins_with("element:"):
		var item: Dictionary = main_ref.ELEMENT_DEFS[id]
		return {"name":item["cultivation_name"],"level":"Lv%d"%main_ref.element_cultivation_levels[id],"detail":item["cultivation_desc"],"stat":"主修" if main_ref.primary_element==id else ("辅修" if main_ref.secondary_element==id else "")}
	return tooltip_details(key)


func _ledger_label(rect: Rect2, value: String, u: float) -> void:
	# Hand-cut plaque with irregular edges, not a full ornamental box.
	var points := PackedVector2Array([rect.position+Vector2(6,0)*u,Vector2(rect.end.x-7*u,rect.position.y),Vector2(rect.end.x,rect.position.y+6*u),rect.end-Vector2(5,2)*u,Vector2(rect.position.x+2*u,rect.end.y),rect.position+Vector2(0,8)*u])
	draw_colored_polygon(points,Color("#b4ad94"))
	_center_text(rect,value,maxi(9,roundi(15*u)),Color("#14201d"))


func _draw_ledger(view: Vector2, result: bool) -> void:
	var l := _ledger_layout(view)
	var u: float = l["scale"]
	var p: Rect2 = l["panel"]
	var won: bool = main_ref.state=="victory"
	var accent := INK_RED if result and not won else INK_JADE
	draw_rect(Rect2(Vector2.ZERO,view),Color("#050908",0.78))
	_ink_panel(p,accent,u)
	var title := "本局构筑" if not result else ("尸王伏诛" if won else "阳寿已尽")
	var title_color := Color("#f0e9d7") if won else INK_BONE
	if result:
		var seal_center := p.position+Vector2(500,42)*u
		draw_arc(seal_center,37*u,0,TAU,64,Color(INK_RED,0.35*clampf(state_age*5,0,1)),4*u,true)
		_center_text_outline(Rect2(p.position+Vector2(0,5)*u,Vector2(p.size.x,60*u)),title,maxi(22,roundi(42*u)),title_color,2)
		_center_text(Rect2(p.position+Vector2(0,65)*u,Vector2(p.size.x,24*u)),"本 局 胜 利" if won else "本 局 失 败",maxi(12,roundi(19*u)),accent)
		var values := [_format_time(main_ref.elapsed_seconds),_format_kill_count(main_ref.kills),"Lv%d"%main_ref.player.level]
		var labels := ["生存时间","击杀","最终等级"]
		for i in range(3):
			var r := Rect2(p.position+Vector2(34+i*222,94)*u,Vector2(210,58)*u)
			_center_text(Rect2(r.position,Vector2(r.size.x,20*u)),labels[i],maxi(9,roundi(14*u)),accent)
			_center_text(Rect2(r.position+Vector2(0,18)*u,Vector2(r.size.x,40*u)),values[i],maxi(15,roundi(30*u)),INK_BONE)
		_center_text(Rect2(p.position+Vector2(260,151)*u,Vector2(500,24)*u),"法坛 %d/2 · 精英 %d · 功德 %d"%[int(main_ref.altar.completed[0])+int(main_ref.altar.completed[1]),main_ref.elite_kills,main_ref.run_merit],maxi(9,roundi(13*u)),INK_JADE)
		for section in _result_ledger_sections(view):
			_text(section["title"],section["label"],maxi(9,roundi(15*u)),accent)
	else:
		_text(p.position+Vector2(36,56)*u,title,maxi(18,roundi(36*u)),INK_BONE)
		var seal := Rect2(p.position+Vector2(222,20)*u,Vector2(30,46)*u)
		draw_rect(seal,INK_RED)
		_center_text(seal,"镇魔",maxi(8,roundi(12*u)),INK_BONE)
		_center_text(Rect2(p.position+Vector2(620,22)*u,Vector2(340,45)*u),"游戏暂停  ·  "+_format_time(main_ref.elapsed_seconds),maxi(11,roundi(19*u)),INK_BONE)
		if not main_ref.secondary_element.is_empty():
			_center_text(Rect2(p.position+Vector2(290,22)*u,Vector2(320,45)*u),"主修%s · 辅修%s"%[main_ref._element_name(main_ref.primary_element),main_ref._element_name(main_ref.secondary_element)],maxi(9,roundi(16*u)),accent)
		var materials: Array[String]=[]
		for id in main_ref.altar.MATERIALS:
			if int(main_ref.altar.materials.get(id,0))>0:
				materials.append("%s ×%d"%[id,main_ref.altar.materials[id]])
		if not materials.is_empty():
			_text(p.position+Vector2(38,80)*u," · ".join(materials),maxi(9,roundi(13*u)),Color("#e6c77e"))
		for item in [["自动术法",130],["主动道术",214],["通用强化",296],["法宝",380],["元素修炼",445]]:
			_ledger_label(Rect2(p.position+Vector2(30,item[1])*u,Vector2(120,26)*u),item[0],u)
		for y in [90,196,276,360,438,490]:
			draw_line(p.position+Vector2(30,y)*u,p.position+Vector2(670,y)*u,Color(accent,0.4),maxf(0.6,u))
	var entries := _ledger_entries(view)
	if result:
		var valid_selection: bool = summary_selected=="ultimate_fusion" and not main_ref.fusion_ultimate.recipe_id.is_empty()
		for entry in entries:
			if entry["key"]==summary_selected:
				valid_selection = true
		if not valid_selection:
			summary_selected = ""
	for entry in entries:
		var rect: Rect2 = entry["rect"]
		var key: String = entry["key"]
		_ink_slot(rect,entry["icon"],entry["label"],entry.get("evolved",false),u)
		if rect.has_point(get_viewport().get_mouse_position()) and not touch_mode:
			summary_selected=key
		if not key.is_empty() and summary_selected==key:
			draw_rect(rect.grow(2*u),accent,false,2*u)
		if not key.is_empty() and not key.begins_with("element:") and not key.begins_with("skill:"):
			var name := str(_ledger_detail(key).get("name",""))
			# Names under the icon, leaving enough space before the next row.
			_center_text(Rect2(rect.position.x,rect.end.y,rect.size.x,12*u),name,_fit_font_size(name,rect.size.x,maxi(8,roundi(10*u)),6),INK_BONE)
		elif key.begins_with("skill:"):
			var name := str(_ledger_detail(key).get("name",""))
			_center_text(Rect2(rect.position.x,rect.end.y,rect.size.x,12*u),name,_fit_font_size(name,rect.size.x,maxi(8,roundi(11*u)),6),INK_BONE)
	if result and entries.is_empty():
		_center_text(Rect2(p.position+Vector2(36,195)*u,Vector2(928,110)*u),"本局未习得术法及强化",maxi(10,roundi(20*u)),accent)
	else:
		var drect := Rect2(p.position+Vector2(704,154)*u,Vector2(264,308)*u)
		_ink_panel(drect,accent,u)
		var detail := _ledger_detail(summary_selected) if not summary_selected.is_empty() else {}
		var dname := str(detail.get("name","查阅本局构筑"))
		_center_text(Rect2(drect.position+Vector2(6,10)*u,Vector2(252,32)*u),dname,_fit_font_size(dname,252*u,maxi(10,roundi(20*u)),8),INK_BONE)
		_center_text(Rect2(drect.position+Vector2(6,48)*u,Vector2(252,25)*u),str(detail.get("level","选择图标查看详情")),maxi(8,roundi(13*u)),accent)
		_draw_wrapped_text(Rect2(drect.position+Vector2(15,90)*u,Vector2(234,134)*u),str(detail.get("detail","此处展示已掌握的术法及强化。")),maxi(9,roundi(15*u)),INK_BONE,6)
		_draw_wrapped_text(Rect2(drect.position+Vector2(15,232)*u,Vector2(234,62)*u),str(detail.get("stat","")),maxi(8,roundi(12*u)),accent,3)
	if not main_ref.fusion_ultimate.recipe_id.is_empty():
		var fusion=main_ref.fusion_ultimate
		var detail_rect:=_fusion_ledger_rect(view,result)
		_ink_panel(detail_rect,Color("#e6c77e"),u)
		_center_text(detail_rect,"融合奥义 · "+str(fusion.definition()["name"]),maxi(9,roundi(15*u)),Color("#e6c77e"))
	elif not result and main_ref.state=="paused" and not main_ref.fusion_eligible_id().is_empty() and not main_ref.ultimate_coordinator.blocked(null):
		var reopen:=_fusion_reopen_rect(view)
		_ink_panel(reopen,Color("#e6c77e"),u)
		_center_text(reopen,"合道",maxi(9,roundi(16*u)),INK_BONE)
	var button: Rect2 = l["button"]
	_ink_panel(button,accent,u)
	draw_rect(button,Color(accent,0.18 if button.has_point(get_viewport().get_mouse_position()) else 0.08))
	_center_text(button,"再入战场 · R" if result else "继续镇魔 · ESC",maxi(10,roundi(18*u)),INK_BONE)


# Framework UI reuses existing ink panels. The production slot remains hidden until
# a complete recipe with confirmed artwork is explicitly registered.
func _fusion_confirm_layout(view: Vector2) -> Dictionary:
	var u:=minf(view.x/1280.0,view.y/720.0)
	var panel:=Rect2((view-Vector2(480,300)*u)*0.5,Vector2(480,300)*u)
	return {"panel":panel,"scale":u,"confirm":Rect2(panel.position+Vector2(54,230)*u,Vector2(170,42)*u),"defer":Rect2(panel.position+Vector2(256,230)*u,Vector2(170,42)*u)}

func fusion_button_at(at: Vector2) -> String:
	if main_ref.state!="fusion_confirm":
		return ""
	var layout:=_fusion_confirm_layout(get_viewport_rect().size)
	for key in ["confirm","defer"]:
		if layout[key].has_point(at):
			return key
	return ""

func _fusion_ledger_rect(view: Vector2,result: bool) -> Rect2:
	var l:=_ledger_layout(view)
	var p: Rect2=l["panel"]
	var u: float=l["scale"]
	return Rect2(p.position+Vector2(704,480 if result else 94)*u,Vector2(264,46)*u)

func _fusion_reopen_rect(view: Vector2) -> Rect2:
	var l:=_ledger_layout(view)
	var p: Rect2=l["panel"]
	var u: float=l["scale"]
	return Rect2(p.position+Vector2(760,96)*u,Vector2(152,42)*u)

func fusion_reopen_at(at: Vector2) -> bool:
	return main_ref.state=="paused" and not main_ref.fusion_eligible_id().is_empty() and not main_ref.ultimate_coordinator.blocked(null) and _fusion_reopen_rect(get_viewport_rect().size).has_point(at)

func _draw_fusion_confirmation(view: Vector2) -> void:
	var l:=_fusion_confirm_layout(view)
	var u: float=l["scale"]
	var p: Rect2=l["panel"]
	var def: Dictionary=main_ref.FUSION_RECIPES.definition(main_ref.fusion_confirmation_id)
	var gold:=Color("#e6c77e")
	_ink_panel(p,gold,u)
	_center_text_outline(Rect2(p.position+Vector2(0,18)*u,Vector2(480,42)*u),"双系合道",maxi(12,roundi(29*u)),INK_BONE,1)
	_center_text(Rect2(p.position+Vector2(0,64)*u,Vector2(480,36)*u),str(def.get("name","")),maxi(12,roundi(24*u)),gold)
	_center_text(Rect2(p.position+Vector2(0,105)*u,Vector2(480,24)*u),"主修%s · 辅修%s"%[main_ref._element_name(main_ref.primary_element),main_ref._element_name(main_ref.secondary_element)],maxi(9,roundi(15*u)),INK_JADE)
	_draw_wrapped_text(Rect2(p.position+Vector2(36,139)*u,Vector2(408,46)*u),str(def.get("detail","")),maxi(9,roundi(15*u)),INK_BONE,2)
	_center_text(Rect2(p.position+Vector2(0,190)*u,Vector2(480,25)*u),"消耗两仪合道符 ×1",maxi(9,roundi(15*u)),gold)
	for key in ["confirm","defer"]:
		var r: Rect2=l[key]
		_ink_panel(r,gold if key=="confirm" else INK_JADE,u)
		_center_text(r,"合道 · 1" if key=="confirm" else "暂缓 · 2",maxi(9,roundi(17*u)),INK_BONE)
