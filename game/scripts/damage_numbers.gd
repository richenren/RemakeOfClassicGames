extends Node2D
## A single bounded draw batch; aggregate frequent damage on each target.
const FONT: Font = preload("res://assets/sprites/ui_ink/zhenmo_ink_ui.otf")
const LIMIT := 96
const LIFE := 0.82
const MERGE := 0.20
var entries: Array[Dictionary] = []

func record(enemy, amount: float) -> void:
	if amount<=0.0:
		return
	var id: int=enemy.get_instance_id()
	for j in range(entries.size()-1,-1,-1):
		var e: Dictionary=entries[j]
		if e["id"]==id and float(e["age"])<MERGE:
			e["amount"]+=amount
			e["pos"]=enemy.position+Vector2(0,-(94 if enemy.is_boss else (82 if enemy.is_elite else 53)))
			return
	if entries.size()>=LIMIT:
		entries.pop_front()
	entries.append({"id":id,"amount":amount,"pos":enemy.position+Vector2(0,-(94 if enemy.is_boss else (82 if enemy.is_elite else 53))),"age":0.0,"strong":enemy.is_boss or enemy.is_elite,"offset":float((id%5)-2)*5.0})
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
		var label: String=str(roundi(amount)) if amount>=1.0 else ("%.1f"%amount)
		if amount<0.1:
			continue
		var size:=22 if e["strong"] else 18
		var at: Vector2=e["pos"]+Vector2(e["offset"],-age*43)
		at.x-=FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*0.5
		var alpha:=1.0-smoothstep(0.40,LIFE,age)
		draw_string_outline(FONT,at,label,HORIZONTAL_ALIGNMENT_LEFT,-1,size,3,Color("#251812",alpha*0.95))
		draw_string(FONT,at,label,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color("#ffd37c" if e["strong"] else "#f9edcc",alpha))
