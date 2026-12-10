extends Node2D
## Bounded execution contract with lazily registered production reactions.
const PRODUCTION = preload("res://scripts/fusion_reactions.gd")
const WOOD_FIRE = preload("res://scripts/fusion_wood_fire.gd")
const RECIPES = preload("res://scripts/fusion_recipes.gd")
const RECHARGE := 90.0
const KILL_ENERGY := 0.2
const BOSS_DAMAGE_CAP := 0.15
const MAX_EVENTS := 5
const MAX_TARGETS := 64
const MAX_ANCHORS := 32
const MAX_REACTION_NODES := 64
const MAX_REACTION_DEPTH := 4
const MAX_VISUAL_SLOTS := 64
var main_ref
var recipe_id := ""
var energy := 0.0
var active := false
var age := 0.0
var event_index := 0
var origin := Vector2.ZERO
var direction := Vector2.RIGHT
var context: Dictionary = {}
var damage_paid: Dictionary = {}
var reaction_nodes: Dictionary = {}
var _runtime: Dictionary = {}
var _strategies: Dictionary = {}
var _production: RefCounted

func ensure_production_runtime(id: String) -> bool:
	if available(id): return true
	if id=="wood_fire":
		_production=WOOD_FIRE.new()
	elif id in PRODUCTION.IDS:
		_production=PRODUCTION.new(id)
	else:
		return false
	return register_runtime(id,_production.runtime())

# Formal assets must explicitly register a complete, finite strategy.
func register_runtime(id: String, runtime: Dictionary) -> bool:
	if not RECIPES.RECIPES.has(id) or _strategies.has(id) or not recipe_id.is_empty():
		return false
	var icon=runtime.get("icon")
	var events=runtime.get("events")
	var raw_duration=runtime.get("duration",0)
	if not raw_duration is float and not raw_duration is int:
		return false
	var duration:=float(raw_duration)
	if not icon is Texture2D or not events is Array or events.is_empty() or events.size()>MAX_EVENTS or not is_finite(duration) or duration<=0 or duration>5.0:
		return false
	var previous:=0.0
	for value in events:
		if not value is float and not value is int:
			return false
		var time:=float(value)
		if not is_finite(time) or time<=previous or time>duration:
			return false
		previous=time
	for key in ["prepare","execute","cleanup"]:
		var callback=runtime.get(key)
		if not callback is Callable or not callback.is_valid():
			return false
	_strategies[id]=runtime.duplicate(true)
	return true

func available(id: String) -> bool:
	if not _strategies.has(id):
		return false
	for key in ["prepare","execute","cleanup"]:
		if not _strategies[id][key].is_valid():
			return false
	return true

func commit_unlock(id: String, token: int) -> bool:
	if main_ref.state!="fusion_confirm" or main_ref.fusion_confirmation_token!=token or main_ref.fusion_confirmation_id!=id or main_ref.fusion_eligible_id()!=id or not recipe_id.is_empty() or not available(id) or main_ref.altar.reward_pending>=0 or main_ref.ultimate_coordinator.blocked(null):
		return false
	recipe_id=id
	_runtime=_strategies[id]
	energy=RECHARGE
	# Commit capability and item together; there is no independently callable free unlock.
	var materials: Dictionary=main_ref.altar.materials
	var key: String=main_ref.FUSION_MATERIAL
	materials[key]=int(materials[key])-1
	if int(materials[key])<=0:
		materials.erase(key)
	return true

func definition() -> Dictionary:
	return RECIPES.definition(recipe_id)

func icon() -> Texture2D:
	return _runtime.get("icon")

func ready_to_cast() -> bool:
	return not recipe_id.is_empty() and available(recipe_id) and energy>=RECHARGE and not active and not main_ref.ultimate_coordinator.blocked(self) and main_ref.state=="playing" and main_ref.player.hp>0

func cast() -> bool:
	if not ready_to_cast():
		return false
	origin=main_ref.player.position
	direction=main_ref.player.facing.normalized()
	if direction.length_squared()<0.01:
		direction=Vector2.RIGHT
	context.clear()
	damage_paid.clear()
	reaction_nodes.clear()
	# Prepare must be side-effect-free (except local context), before consuming energy.
	if not _runtime["prepare"].call(self) or not ready_to_cast():
		context.clear()
		return false
	energy=0.0
	active=true
	age=0.0
	event_index=0
	main_ref.player.trigger_cast(direction,0.65,"wood" if recipe_id=="wood_fire" else "metal")
	if _runtime.has("sync"): _runtime["sync"].call(self)
	return true

func tick(delta: float) -> void:
	if main_ref.state in ["victory","game_over"] or main_ref.player.hp<=0:
		cancel()
		return
	if main_ref.state!="playing" or recipe_id.is_empty():
		return
	if not active:
		energy=minf(RECHARGE,energy+maxf(0,delta))
		return
	if not available(recipe_id):
		cancel()
		return
	age=minf(float(_runtime["duration"]),age+maxf(0,delta))
	var events: Array=_runtime["events"]
	while active and event_index<events.size() and age>=float(events[event_index]):
		if main_ref.state!="playing" or main_ref.player.hp<=0 or (main_ref.boss_spawned and main_ref.get_boss()!=null and main_ref.get_boss().hp<=0):
			break
		var index:=event_index
		event_index+=1
		_runtime["execute"].call(self,index)
	if active and _runtime.has("sync"): _runtime["sync"].call(self)
	if active and age>=float(_runtime["duration"]):
		cancel()

func on_kill() -> void:
	if not recipe_id.is_empty() and not active and main_ref.state=="playing":
		energy=minf(RECHARGE,energy+KILL_ENERGY)

func cancel() -> void:
	var was_active:=active
	active=false
	if was_active and _runtime.get("cleanup",Callable()).is_valid():
		_runtime["cleanup"].call(self)
	age=0.0
	event_index=0
	context.clear()
	damage_paid.clear()
	reaction_nodes.clear()

func _exit_tree() -> void:
	cancel()

func legal_point(from: Vector2,to: Vector2) -> Vector2:
	return main_ref.manor.clip_segment(from,to.clamp(main_ref.manor.MIN_POS,main_ref.manor.MAX_POS),0.0)

func candidates(at: Vector2,radius: float) -> Array:
	var list: Array=[]
	for enemy in main_ref.enemies:
		if is_instance_valid(enemy) and enemy.hp>0 and enemy.position.distance_squared_to(at)<=radius*radius:
			list.append(enemy)
	list.sort_custom(func(a,b): return a.is_boss if a.is_boss!=b.is_boss else a.position.distance_squared_to(at)<b.position.distance_squared_to(at))
	return list.slice(0,MAX_TARGETS)

# Every propagation node is unique and depth/total are bounded per cast.
func visit_reaction(id: int,depth: int) -> bool:
	if not active or depth<0 or depth>MAX_REACTION_DEPTH or reaction_nodes.size()>=MAX_REACTION_NODES or reaction_nodes.has(id):
		return false
	reaction_nodes[id]=true
	return true

func hurt(enemy,amount: float) -> void:
	if not active or main_ref.state!="playing" or not is_instance_valid(enemy) or not main_ref.enemies.has(enemy) or enemy.hp<=0 or not is_finite(amount) or amount<=0:
		return
	var id: int=enemy.get_instance_id()
	var prior:=float(damage_paid.get(id,0.0))
	var cap: float=enemy.max_hp*BOSS_DAMAGE_CAP if enemy.is_boss else INF
	var actual:=minf(amount,maxf(0,cap-prior))
	if actual<=0:
		return
	var before: float=enemy.hp
	enemy.take_damage(actual)
	damage_paid[id]=prior+maxf(0,before-enemy.hp)
