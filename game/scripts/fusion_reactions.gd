extends RefCounted
## Production strategies: shared bounded execution contract, distinct spatial reactions.
const VFX = preload("res://scripts/fusion_reaction_vfx.gd")
const ART := "res://assets/sprites/ultimate/fusion_"
const IDS := ["metal_thunder","water_thunder","fire_earth"]
const EVENTS := {"metal_thunder":[1.05,1.75,2.45],"water_thunder":[1.25,1.95,2.65],"fire_earth":[1.18,1.86,2.54,3.22]}
const DURATIONS := {"metal_thunder":3.65,"water_thunder":3.65,"fire_earth":4.45}
var recipe: String
var visual: Node2D

func _init(id: String) -> void:
	recipe=id

func runtime() -> Dictionary:
	return {"icon":load(ART+recipe+"_icon.webp"),"duration":DURATIONS[recipe],"events":EVENTS[recipe],
		"prepare":prepare,"execute":execute,"cleanup":cleanup,"sync":sync}

func _point(c, local: Vector2) -> Vector2:
	return c.origin+c.direction*local.x+c.direction.orthogonal()*local.y

func _add_edge(c, start: Vector2, end: Vector2, width: float, level: int) -> bool:
	var edges: Array=c.context["edges"]
	if edges.size()>=24 or start.distance_to(end)<18.0 or not c.main_ref.manor.clear_path(start,end,0.0):
		return false
	edges.append({"a":start,"b":end,"width":width,"level":level})
	return true

func _branch(c, offsets: Array, parents: Array, widths: Array) -> void:
	var points: Array=[c.origin]
	var levels: Array=[0]
	for i in range(offsets.size()):
		var parent: int=parents[i]
		var start: Vector2=points[parent]
		var level: int=levels[parent]+1
		var end: Vector2=c.legal_point(start,_point(c,offsets[i]))
		if not _add_edge(c,start,end,widths[i],mini(level,4)):
			end=start
		points.append(end)
		levels.append(level)
	c.context["points"]=points

func prepare(c) -> bool:
	c.context={"edges":[],"anchors":[],"points":[],"contacts":[],"recipe":recipe}
	var anchors: Array=c.context["anchors"]
	match recipe:
		"metal_thunder":
			for offset in [Vector2(82,-84),Vector2(145,77),Vector2(222,-108),Vector2(308,42),Vector2(330,-66)]:
				var p: Vector2=c.legal_point(c.origin,_point(c,offset))
				if p.distance_to(c.origin)<35 or not c.main_ref.manor.is_free(p,0):
					continue
				var distinct:=true
				for other in anchors:
					if p.distance_to(other)<45: distinct=false
				if distinct: anchors.append(p)
			if anchors.size()<2: return false
			# Edges join actual exposed sword electrodes; no through-wall chord.
			for i in range(anchors.size()):
				for j in range(i+1,anchors.size()):
					if j==i+1 or (i+j)%3==0:
						_add_edge(c,anchors[i],anchors[j],25.0,mini(i+1,4))
			if c.context["edges"].is_empty(): return false
			# Lead strike must be attached to a connected electrode.
			var connected: Array=[c.context["edges"][0]["a"]]
			for pass_index in range(anchors.size()):
				for edge in c.context["edges"]:
					if connected.has(edge["a"]) or connected.has(edge["b"]):
						for at in [edge["a"],edge["b"]]:
							if not connected.has(at): connected.append(at)
			c.context["edges"]=c.context["edges"].filter(func(e): return connected.has(e["a"]) and connected.has(e["b"]))
			c.context["anchors"]=connected
			c.context["lead"]=connected[0]
		"water_thunder":
			_branch(c,[Vector2(63,-5),Vector2(130,10),Vector2(190,-53),Vector2(263,-98),Vector2(320,-68),Vector2(215,5),Vector2(320,31),Vector2(182,67),Vector2(253,113),Vector2(310,89)],
				[0,1,2,3,4,2,6,2,8,9],[50.0,64.0,54.0,50.0,42.0,62.0,54.0,50.0,48.0,40.0])
			if c.context["edges"].size()<2: return false
			c.context["lead"]=c.context["points"][2]
		"fire_earth":
			_branch(c,[Vector2(71,-25),Vector2(153,7),Vector2(235,-39),Vector2(311,-9),Vector2(215,80),Vector2(298,116),Vector2(136,-91),Vector2(238,-121)],
				[0,1,2,3,2,5,2,7],[23.0,31.0,30.0,25.0,26.0,21.0,24.0,20.0])
			for i in [2,4,5,8]:
				var p: Vector2=c.context["points"][i]
				for edge in c.context["edges"]:
					if p.distance_to(edge["b"])<1.0 and p.distance_to(c.origin)>50:
						if not anchors.has(p): anchors.append(p)
						break
			if anchors.is_empty(): return false
			# Up to four separate eruptions; a clipped branch never spawns an imaginary vent.
	return not c.context["edges"].is_empty()

static func edge_contains(edges: Array, point: Vector2, margin: float=0.0) -> bool:
	for edge in edges:
		var foot:=Geometry2D.get_closest_point_to_segment(point,edge["a"],edge["b"])
		if foot.distance_to(point)<=float(edge["width"])*0.5+margin:
			return true
	return false

func execute(c,index: int) -> void:
	var edges: Array=c.context["edges"]
	var contacts: Array=[]
	var at: Vector2=c.origin
	var radius:=380.0
	if recipe=="fire_earth":
		var vents: Array=c.context["anchors"]
		if index>=vents.size(): return
		at=vents[index]
		radius=64.0
	for i in range(edges.size()):
		c.visit_reaction(index*24+i,int(edges[i]["level"]))
	for enemy in c.candidates(at,radius):
		var p: Vector2=enemy.position
		var hit:=false
		if recipe=="fire_earth":
			hit=c.main_ref.manor.clear_path(at,p,0)
		else:
			for e in edges:
				var foot:=Geometry2D.get_closest_point_to_segment(p,e["a"],e["b"])
				if foot.distance_to(p)<=float(e["width"])*0.5+enemy.collision_radius and c.main_ref.manor.clear_path(foot,p,0):
					hit=true
					break
		if not hit: continue
		var amount: float=([95.0,105.0,140.0][index] if recipe=="metal_thunder" else [85.0,100.0,135.0][index]) if recipe!="fire_earth" else 160.0
		c.hurt(enemy,amount)
		if recipe=="water_thunder" and enemy.hp>0:
			enemy.apply_slow(0.8,0.72)
		if contacts.size()<12: contacts.append(p)
	c.context["contacts"]=contacts
	c.context["contact_time"]=float(EVENTS[recipe][index])

func sync(c) -> void:
	if not is_instance_valid(visual):
		visual=VFX.new()
		visual.controller=c
		visual.recipe=recipe
		c.add_child(visual)
	visual.sync()

func cleanup(_c) -> void:
	if is_instance_valid(visual):
		visual.clear()
