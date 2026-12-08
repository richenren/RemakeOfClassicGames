extends Node2D
## Single-element ultimate controller. Explicit event timeline, no automatic casts.
## Keep the public interface separate from automatic skills and future fusion recipes.
const VFX = preload("res://scripts/ultimate_vfx.gd")
const RECHARGE := 60.0
const KILL_ENERGY := 0.4
const BOSS_DAMAGE_CAP := 0.10
const MAX_TARGETS := 16
# Preserve old forward-most reach (75 + 260), but no rearward footprint.
# One shared authoritative front drives both contacts and the shader.
const WATER_REACH := 335.0
const WATER_HALF_ANGLE := deg_to_rad(46.0)
const WATER_GATHER_END := 0.18
const WATER_FULL_TIME := 1.2
const WATER_CONTACT_END := 1.25
const WATER_SHATTER_LIMIT := 32
const DEFINITIONS := {
	"metal":{"name":"万剑归宗","detail":"万剑聚合，沿前方贯穿斩击。","duration":2.1,"radius":300.0,"events":[0.72,1.05,1.42],"color":Color("#e4bf70")},
	"wood":{"name":"万木镇邪","detail":"古木破土，根系囚禁邪祟。","duration":3.6,"radius":245.0,"events":[0.65,1.65,2.65],"color":Color("#8fb77a")},
	"water":{"name":"沧海冰封","detail":"寒潮推进，冻结后碎冰爆发。","duration":3.1,"radius":260.0,"events":[0.72,1.25,2.1],"color":Color("#91cde2")},
	"fire":{"name":"九阳焚天","detail":"九阳凌空，炙烤并释放耀斑。","duration":3.8,"radius":260.0,"events":[0.9,1.6,2.3,3.0],"color":Color("#f5b354")},
	"earth":{"name":"山河崩裂","detail":"岩层依次隆起，地脉震荡。","duration":2.9,"radius":285.0,"events":[0.7,1.35,2.0],"color":Color("#bd9b6b")},
	"thunder":{"name":"九霄天劫","detail":"天雷接连直击，巨雷终结。","duration":3.5,"radius":275.0,"events":[0.6,1.15,1.7,2.25,2.9],"color":Color("#d9e6ff")}
}
var main_ref
# Secondary instance has its own timeline and charge; visual pool allocated only on unlock.
var secondary_slot := false
var element := ""
var energy := 0.0
var active := false
var age := 0.0
var event_index := 0
var origin := Vector2.ZERO
var center := Vector2.ZERO
var direction := Vector2.RIGHT
var anchors: Array[Dictionary] = []
var strikes: Array[Dictionary] = []
var damage_paid: Dictionary = {}
var affected: Dictionary = {}
var water_shatters: Array[Vector2] = []
var vfx: Node2D

func _ready() -> void:
	if not secondary_slot:
		_ensure_vfx()

func _ensure_vfx() -> void:
	if is_instance_valid(vfx):
		return
	vfx=VFX.new()
	vfx.controller=self
	add_child(vfx)

func eligible_element() -> String:
	var id: String=main_ref.secondary_element if secondary_slot else main_ref.primary_element
	if not DEFINITIONS.has(id) or (secondary_slot and (id==main_ref.primary_element or not main_ref._has_complete_evolution(main_ref.primary_element))):
		return ""
	return id if main_ref._has_complete_evolution(id) else ""

func sync_unlock() -> void:
	var id:=eligible_element()
	if element==id:
		return
	cancel()
	element=id
	energy=0.0 if id.is_empty() else RECHARGE
	if not id.is_empty():
		_ensure_vfx()

func ready_to_cast() -> bool:
	var other: Node2D=main_ref.ultimate if secondary_slot else main_ref.secondary_ultimate
	return not element.is_empty() and energy>=RECHARGE and not active and (not is_instance_valid(other) or not other.active) and main_ref.state=="playing" and main_ref.player.hp>0.0

func definition() -> Dictionary:
	return DEFINITIONS.get(element,{})

func cast() -> bool:
	if main_ref.state!="playing" or main_ref.player.hp<=0:
		return false
	sync_unlock()
	if not ready_to_cast():
		return false
	energy=0.0
	active=true
	age=0.0
	event_index=0
	anchors.clear()
	strikes.clear()
	damage_paid.clear()
	affected.clear()
	water_shatters.clear()
	origin=main_ref.player.position
	var target=main_ref._find_combat_target(origin,definition()["radius"])
	direction=main_ref.player.facing.normalized()
	if target!=null and origin.distance_squared_to(target.position)>1.0:
		direction=(target.position-origin).normalized()
	if direction.length_squared()<0.01:
		direction=Vector2.RIGHT
	center=origin
	if element in ["fire","thunder"]:
		center=main_ref.manor.clip_segment(origin,(origin+direction*75).clamp(main_ref.manor.MIN_POS,main_ref.manor.MAX_POS),0.0)
	if element=="wood":
		var victims:=_candidates(origin,float(definition()["radius"]))
		for i in range(mini(MAX_TARGETS,victims.size())):
			var enemy=victims[i]
			anchors.append({"target":weakref(enemy),"position":enemy.position})
	if element=="thunder":
		var victims:=_candidates(center,float(definition()["radius"]))
		for i in range(4):
			var pos: Vector2=center+Vector2.from_angle(direction.angle()+i*TAU/4)*105
			if i<victims.size():
				pos=victims[i].position
			strikes.append({"position":_legal_point(center,pos),"time":float(definition()["events"][i]),"radius":92.0})
		var final_pos: Vector2=center
		# Boss is a legitimate priority target, never relocate an existing strike.
		var boss=main_ref.get_boss()
		if boss!=null and boss.position.distance_to(center)<=float(definition()["radius"]):
			final_pos=boss.position
		elif not victims.is_empty():
			final_pos=victims[0].position
		strikes.append({"position":_legal_point(center,final_pos),"time":2.9,"radius":150.0})
	main_ref.player.trigger_cast(direction,0.65,"lightning" if element=="thunder" else element)
	vfx.sync()
	return true

func _legal_point(from: Vector2, to: Vector2) -> Vector2:
	return main_ref.manor.clip_segment(from,to.clamp(main_ref.manor.MIN_POS,main_ref.manor.MAX_POS),0.0)

func on_kill() -> void:
	if not element.is_empty() and not active and main_ref.state=="playing":
		energy=minf(RECHARGE,energy+KILL_ENERGY)

func tick(delta: float) -> void:
	if main_ref.state!="playing" or main_ref.player.hp<=0:
		if main_ref.state in ["victory","game_over"] or main_ref.player.hp<=0:
			cancel()
		return
	sync_unlock()
	if element.is_empty():
		return
	if not active:
		energy=minf(RECHARGE,energy+maxf(0,delta))
		return
	age=minf(float(definition()["duration"]),age+maxf(0,delta))
	# Water reaches targets continuously, once, as the fixed-origin front expands.
	# Large frame deltas still process the full contact phase before shattering.
	if element=="water" and event_index<2:
		_water_contact(minf(age,WATER_CONTACT_END))
	var events: Array=definition()["events"]
	while event_index<events.size() and age>=float(events[event_index]):
		_hit_event(event_index)
		event_index+=1
	if age>=float(definition()["duration"]):
		cancel()
	else:
		vfx.sync()

func cancel() -> void:
	active=false
	age=0.0
	event_index=0
	anchors.clear()
	strikes.clear()
	damage_paid.clear()
	affected.clear()
	water_shatters.clear()
	if is_instance_valid(vfx):
		vfx.sync()

func _candidates(at: Vector2, radius: float) -> Array:
	var list: Array=[]
	for enemy in main_ref.enemies:
		if is_instance_valid(enemy) and enemy.hp>0 and enemy.position.distance_to(at)<=radius:
			list.append(enemy)
	list.sort_custom(func(a,b): return a.position.distance_squared_to(at)<b.position.distance_squared_to(at))
	return list

func _hurt(enemy, amount: float) -> void:
	if not is_instance_valid(enemy) or enemy.hp<=0 or amount<=0:
		return
	var id: int=enemy.get_instance_id()
	var prior:=float(damage_paid.get(id,0.0))
	var cap: float=enemy.max_hp*BOSS_DAMAGE_CAP if enemy.is_boss else 180.0
	var actual:=minf(amount,maxf(0,cap-prior))
	if actual<=0:
		return
	var before: float=enemy.hp
	enemy.take_damage(actual)
	damage_paid[id]=prior+maxf(0.0,before-enemy.hp)

static func water_front_reach(t: float) -> float:
	return WATER_REACH*clampf((t-WATER_GATHER_END)/(WATER_FULL_TIME-WATER_GATHER_END),0.0,1.0)

func water_contains(at: Vector2, reach: float) -> bool:
	if reach<=0.0:
		return false
	var relative:=at-origin
	var d2:=relative.length_squared()
	var along:=relative.dot(direction)
	# A finite 92-degree sector, not a translated disc or infinite cone.
	return along>0.0 and d2<=reach*reach and along*along>=d2*pow(cos(WATER_HALF_ANGLE),2.0)

func _water_contact(t: float) -> void:
	var reach:=water_front_reach(t)
	if reach<=0.0:
		return
	# No sort, allocation, or per-target scene nodes; enemies are already bounded.
	for enemy in main_ref.enemies:
		if not is_instance_valid(enemy) or enemy.hp<=0.0 or affected.has(enemy.get_instance_id()):
			continue
		if not water_contains(enemy.position,reach):
			continue
		affected[enemy.get_instance_id()]=true
		enemy.apply_wet(2.6)
		enemy.apply_freeze(1.8)
		_hurt(enemy,55.0)

func _hit_event(index: int) -> void:
	match element:
		"metal":
			for enemy in _candidates(origin,330.0):
				var relative: Vector2=enemy.position-origin
				var longitudinal:=relative.dot(direction)
				if longitudinal>=-25 and longitudinal<=300 and absf(relative.cross(direction))<=105.0+float(index)*14.0:
					_hurt(enemy,[45.0,45.0,85.0][index])
		"wood":
			for item in anchors:
				var enemy= item["target"].get_ref()
				if not is_instance_valid(enemy) or enemy.hp<=0 or enemy.position.distance_to(origin)>float(definition()["radius"])+45:
					continue
				item["position"]=enemy.position
				enemy.apply_wood_bind(2.1 if index==0 else 0.75)
				_hurt(enemy,[24.0,35.0,82.0][index])
		"water":
			if index==2:
				for enemy in main_ref.enemies:
					if not is_instance_valid(enemy) or enemy.hp<=0.0 or not affected.has(enemy.get_instance_id()):
						continue
					if not water_contains(enemy.position,WATER_REACH):
						continue
					if water_shatters.size()<WATER_SHATTER_LIMIT:
						water_shatters.append(enemy.position)
					_hurt(enemy,105.0)
					enemy.apply_slow(1.0,0.65)
		"fire":
			for enemy in _candidates(center,260.0):
				_hurt(enemy,65.0 if index==3 else 32.0)
		"earth":
			var outer: float=[105.0,195.0,285.0][index]
			var inner: float=[0.0,80.0,170.0][index]
			for enemy in _candidates(origin,outer):
				if enemy.position.distance_to(origin)<inner:
					continue
				_hurt(enemy,[85.0,98.0,125.0][index])
				enemy.apply_slow(0.85,0.62)
				if not enemy.is_boss:
					var push: Vector2=(enemy.position-origin).normalized()*22*enemy.knockback_multiplier
					enemy.position=main_ref.manor.clip_segment(enemy.position,(enemy.position+push).clamp(main_ref.manor.MIN_POS,main_ref.manor.MAX_POS),enemy.collision_radius)
		"thunder":
			var strike: Dictionary=strikes[index]
			for enemy in _candidates(strike["position"],strike["radius"]):
				if enemy.position.distance_to(center)<=float(definition()["radius"]):
					_hurt(enemy,110.0 if index==4 else 60.0)
