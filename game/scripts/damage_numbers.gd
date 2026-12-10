extends Node2D
## A single bounded draw batch; aggregate frequent damage on each target.
const FONT: Font = preload("res://assets/sprites/ui_ink/zhenmo_ink_ui.otf")
const COMBAT_DISPLAY = preload("res://scripts/combat_display.gd")
const NORMAL_SIZE := 26
const STRONG_SIZE := 30
const NORMAL_COLOR := Color("#ff5148")
const STRONG_COLOR := Color("#ff6951")
var bold_font: FontVariation
const LIMIT := 96
const LIFE := 0.82
const MERGE := 0.25
var entries: Array[Dictionary] = []

func _ready() -> void:
	bold_font=FontVariation.new()
	bold_font.base_font=FONT
	bold_font.variation_embolden=1.0

static func display_label(amount: float) -> String:
	var value:=COMBAT_DISPLAY.amount(amount)
	return str(value) if value>0 else ""

func record(enemy, amount: float) -> void:
	if amount<=0.0:
		return
	var id: int=enemy.get_instance_id()
	var lane:=float((id%3)-1)*7.0
	for j in range(entries.size()-1,-1,-1):
		var e: Dictionary=entries[j]
		if e["id"]!=id:
			continue
		if float(e["age"])<MERGE:
			e["amount"]+=amount
			e["pos"]=enemy.position+Vector2(0,-(94 if enemy.is_boss else (82 if enemy.is_elite else 53)))
			queue_redraw()
			return
		# Consecutive ticks use alternating lanes so large integer text does
		# not pile up vertically at exactly the same point.
		lane=-15.0 if float(e["offset"])>=0.0 else 15.0
		break
	if entries.size()>=LIMIT:
		entries.pop_front()
	entries.append({"id":id,"amount":amount,"pos":enemy.position+Vector2(0,-(94 if enemy.is_boss else (82 if enemy.is_elite else 53))),"age":0.0,"strong":enemy.is_boss or enemy.is_elite,"offset":lane})
	queue_redraw()

func tick(delta: float) -> void:
	for j in range(entries.size()-1,-1,-1):
		entries[j]["age"]+=delta
		if float(entries[j]["age"])>=LIFE:
			entries.remove_at(j)
	queue_redraw()

func _draw() -> void:
	for e in entries:
		var age: float=e["age"]
		var amount: float=e["amount"]
		var label:=display_label(amount)
		if label.is_empty():
			continue
		var size:=STRONG_SIZE if e["strong"] else NORMAL_SIZE
		var at: Vector2=e["pos"]+Vector2(e["offset"],-age*76.0)
		at.x-=bold_font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*0.5
		var alpha:=1.0-smoothstep(0.42,LIFE,age)
		draw_string_outline(bold_font,at,label,HORIZONTAL_ALIGNMENT_LEFT,-1,size,4,Color("#290b0b",alpha*0.98))
		draw_string(bold_font,at,label,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color(STRONG_COLOR if e["strong"] else NORMAL_COLOR,alpha))
