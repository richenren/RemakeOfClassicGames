extends RefCounted
## Test-only reaction. Never referenced by the playable scene.
## A neutral functional icon is deliberately NOT formal fusion art.
var events: Array[int]=[]
var cleanup_count:=0
var prepare_ok:=true
var target: Node2D
var icon: GradientTexture2D

func _init() -> void:
	icon=GradientTexture2D.new()
	var gradient:=Gradient.new()
	gradient.colors=PackedColorArray([Color("#15241f"),Color("#b49b60")])
	icon.gradient=gradient
	icon.width=64
	icon.height=64

func runtime() -> Dictionary:
	return {"icon":icon,"duration":3.0,"events":[0.5,1.2,2.4],"prepare":prepare,"execute":execute,"cleanup":cleanup}

func prepare(ctl) -> bool:
	events.clear()
	ctl.context["fixture"]=true
	return prepare_ok

func execute(ctl,index: int) -> void:
	events.append(index)
	if is_instance_valid(target):
		ctl.hurt(target,100000.0)

func cleanup(_ctl) -> void:
	cleanup_count+=1

static func build(main,a: String,b: String) -> void:
	main.primary_element=a
	main.secondary_element=b
	main.skills={}
	main.artifacts={}
	for id in [a,b]:
		var def: Dictionary=main.ELEMENT_DEFS[id]
		var sid: String=def["skill_id"]
		main.skills[sid]={"level":5,"branch":main.SKILL_BRANCHES[sid][0]["id"],"evolved":def["evolution_id"]}
		main.artifacts[def["artifact_id"]]={"level":1}
	main.ultimate.sync_unlock()
	main.secondary_ultimate.sync_unlock()
