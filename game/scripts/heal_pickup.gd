extends Node2D
const LIFE := 65.0
const PICKUP_RADIUS := 48.0
const NOTICE_RADIUS := 110.0
const FLASK: Texture2D = preload("res://assets/sprites/heal_celadon_flask.svg")
const FONT: Font = preload("res://assets/sprites/ui_ink/zhenmo_ink_ui.otf")
var age := 0.0
var near_player := false
var inventory_full := false

func update_notice(player_position: Vector2, full: bool) -> void:
	near_player=position.distance_to(player_position)<=NOTICE_RADIUS
	inventory_full=full
	queue_redraw()

func notice_text() -> String:
	if not near_player:
		return ""
	return "回春丹 · 已满" if inventory_full else "回春丹"

func _draw() -> void:
	var alpha:=1.0 if age<LIFE-5.0 else 0.6+0.4*sin(age*5)
	var at:=Vector2(0,-14+sin(age*2)*2)
	draw_set_transform(Vector2(0,1),0,Vector2(1,0.43))
	draw_circle(Vector2.ZERO,13,Color("#100e09",alpha*0.55))
	draw_set_transform(Vector2.ZERO)
	# Reuse the actual jade flask artwork, never an XP-like yellow sphere.
	draw_texture_rect(FLASK,Rect2(at-Vector2(22,22),Vector2(44,44)),false,Color(1,1,1,alpha))
	var label:=notice_text()
	if not label.is_empty():
		var size:=14
		var baseline:=at+Vector2(-FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*0.5,-23)
		draw_string_outline(FONT,baseline,label,HORIZONTAL_ALIGNMENT_LEFT,-1,size,3,Color("#12140d",alpha))
		draw_string(FONT,baseline,label,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color("#e8c478" if inventory_full else "#caefcf",alpha))
