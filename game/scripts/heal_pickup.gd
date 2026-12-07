extends Node2D
const LIFE := 65.0
var age := 0.0

func _draw() -> void:
	var alpha:=1.0 if age<LIFE-5.0 else 0.6+0.4*sin(age*5)
	var at:=Vector2(0,-7+sin(age*2)*2)
	draw_circle(at+Vector2(0,7),12,Color("#a9d78d",alpha*0.14))
	draw_circle(at,8,Color("#402d20",alpha))
	draw_circle(at,6,Color("#c58a3b",alpha))
	draw_circle(at+Vector2(-2,-2),2.5,Color("#ffe7a6",alpha))
	draw_arc(at,8,0,TAU,24,Color("#a7d099",alpha),1.4,true)
