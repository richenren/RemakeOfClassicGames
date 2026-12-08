extends Node2D
## All geometry is supplied by the production strategy, not independently invented.
const ART := "res://assets/sprites/ultimate/fusion_"
const KEYS := {"metal_thunder":["sword","spark","bolt"],"water_thunder":["stream","splash","arc"],"fire_earth":["fault","lava","geyser"]}
const WATER_SHADER=preload("res://shaders/fusion_water_flow.gdshader")
var controller
var recipe: String
var ground: Node2D
var aerial: Node2D
var textures: Dictionary={}
var props: Array[Sprite2D]=[]
var streams: Array[Sprite2D]=[]
var flow_material: ShaderMaterial

func _ready() -> void:
	for key in KEYS[recipe]:
		textures[key]=load(ART+recipe+"_"+key+".webp")
	ground=Node2D.new()
	ground.z_as_relative=false
	ground.z_index=14
	ground.material=controller.main_ref.manor.ground_mask_material
	add_child(ground)
	ground.draw.connect(_draw_ground)
	aerial=Node2D.new()
	aerial.z_as_relative=false
	aerial.z_index=507
	add_child(aerial)
	aerial.draw.connect(_draw_aerial)
	for i in range(5):
		var s:=Sprite2D.new()
		s.z_as_relative=false
		s.hide()
		add_child(s)
		props.append(s)
	if recipe=="water_thunder":
		flow_material=ShaderMaterial.new()
		flow_material.shader=WATER_SHADER
		flow_material.set_shader_parameter("walkable_mask",controller.main_ref.manor.walkable_mask)
		for i in range(12):
			var s:=Sprite2D.new()
			s.texture=textures["stream"]
			s.z_as_relative=false
			s.z_index=13
			s.material=flow_material
			s.hide()
			add_child(s)
			streams.append(s)

func clear() -> void:
	for s in props: s.hide()
	for s in streams: s.hide()
	ground.queue_redraw()
	aerial.queue_redraw()

func _prop(i: int,key: String,at: Vector2,size: Vector2,alpha: float) -> void:
	if i>=props.size() or alpha<=0.01: return
	var s:=props[i]
	s.texture=textures[key]
	s.scale=size/s.texture.get_size()
	s.position=at-Vector2(0,size.y*0.43)
	s.z_index=controller.main_ref.manor.depth(at.y)
	s.modulate=Color(1,1,1,alpha)
	s.show()

func sync() -> void:
	clear()
	if not controller.active: return
	var t: float=controller.age
	var anchors: Array=controller.context["anchors"]
	match recipe:
		"metal_thunder":
			for i in range(anchors.size()):
				var show_phase:=clampf((t-i*0.08)/0.26,0,1)
				var fade:=1.0-smoothstep(2.95,3.65,t)
				_prop(i,"sword",anchors[i],Vector2(26,104),show_phase*fade)
		"water_thunder":
			var edges: Array=controller.context["edges"]
			flow_material.set_shader_parameter("age",t)
			for i in range(mini(edges.size(),streams.size())):
				var e: Dictionary=edges[i]
				var start: Vector2=e["a"]
				var end: Vector2=e["b"]
				var progress:=smoothstep(float(e["level"]-1)*0.15,float(e["level"]-1)*0.15+0.42,t)
				var s:=streams[i]
				var v: Vector2=(end-start)*progress
				if v.length()<1: continue
				s.position=start+v*0.5
				s.rotation=v.angle()
				s.scale=Vector2(v.length()+13,float(e["width"])*1.22)/s.texture.get_size()
				s.modulate=Color(0.72,0.88,1.0,progress*(1.0-smoothstep(2.85,3.65,t)))
				s.show()
		"fire_earth":
			for i in range(anchors.size()):
				var age: float=t-[1.18,1.86,2.54,3.22][i]
				var alpha:=smoothstep(-0.06,0.10,age)*(1.0-smoothstep(0.32,0.85,age))
				var height:=lerpf(55,142,smoothstep(-0.05,0.22,age))
				_prop(i,"geyser",anchors[i],Vector2(77,height),alpha)

func _art(c: CanvasItem,key: String,at: Vector2,size: Vector2,alpha: float,rot: float=0.0) -> void:
	if alpha<=0.01: return
	c.draw_set_transform(at,rot)
	c.draw_texture_rect(textures[key],Rect2(-size*0.5,size),false,Color(1,1,1,clampf(alpha,0,1)))
	c.draw_set_transform(Vector2.ZERO)

func _strip(c: CanvasItem,key: String,a: Vector2,b: Vector2,width: float,alpha: float) -> void:
	var v:=b-a
	if v.length()<1: return
	_art(c,key,(a+b)*0.5,Vector2(v.length()+12,width),alpha,v.angle())

func _arc(c: CanvasItem,a: Vector2,b: Vector2,alpha: float,seed: int,width: float=1.0) -> void:
	if alpha<=0.02: return
	var v:=b-a
	var n:=clampi(int(v.length()/17),3,18)
	var p:=PackedVector2Array([a])
	for i in range(1,n):
		var q:=float(i)/n
		var wiggle:=sin(float(i*17+seed*29))*sin(q*PI)*minf(12,v.length()*0.10)
		p.append(a+v*q+v.normalized().orthogonal()*wiggle)
	p.append(b)
	c.draw_polyline(p,Color(0.34,0.65,1.0,alpha*0.22),width*7,true)
	c.draw_polyline(p,Color(0.6,0.82,1.0,alpha*0.65),width*3,true)
	c.draw_polyline(p,Color(0.91,0.97,1.0,alpha),width*1.35,true)
	if n>4:
		var k:=n/2
		var end:=p[k]+v.normalized()*12+v.normalized().orthogonal()*sin(float(seed+3))*22
		c.draw_polyline(PackedVector2Array([p[k],p[k].lerp(end,0.5)+Vector2(3,-4),end]),Color(0.62,0.85,1.0,alpha*0.68),1.2,true)

func _draw_ground() -> void:
	if not controller.active: return
	var t: float=controller.age
	var ctx: Dictionary=controller.context
	var edges: Array=ctx["edges"]
	var anchors: Array=ctx["anchors"]
	match recipe:
		"metal_thunder":
			var f:=1.0-smoothstep(2.9,3.65,t)
			for i in range(anchors.size()):
				_art(ground,"spark",anchors[i]-Vector2(0,9),Vector2(48,30),smoothstep(0.38,0.85,t)*f)
		"water_thunder":
			var alpha:=smoothstep(0.98,1.25,t)*(1.0-smoothstep(2.75,3.5,t))
			for i in range(edges.size()):
				var e: Dictionary=edges[i]
				var a: Vector2=e["a"]
				var b: Vector2=e["b"]
				var reveal:=smoothstep(0.98+float(e["level"])*0.025,1.13+float(e["level"])*0.025,t)
				var q:=fposmod(t*2.8+float(i)*0.21,1.0)
				_strip(ground,"arc",a,a.lerp(b,reveal),float(e["width"])*0.75,alpha*(0.5+0.5*sin(t*22+i)))
				_arc(ground,a,a.lerp(b,reveal),alpha*0.86,int(t*18)+i,0.72)
				_art(ground,"splash",a.lerp(b,q),Vector2(22,16),0.62*alpha)
		"fire_earth":
			var end_fade:=1.0-smoothstep(3.7,4.45,t)
			for e in edges:
				var start: Vector2=e["a"]
				var stop: Vector2=e["b"]
				var reveal:=smoothstep(float(e["level"]-1)*0.12,float(e["level"]-1)*0.12+0.37,t)
				_strip(ground,"fault",start,start.lerp(stop,reveal),float(e["width"])*1.3,reveal*end_fade)
				var heat:=smoothstep(0.65,1.13,t)*(1.0-smoothstep(3.3,4.3,t))
				_strip(ground,"lava",start,start.lerp(stop,reveal),float(e["width"])*1.53,heat*(0.84+0.16*sin(t*12+e["level"])))

func _draw_aerial() -> void:
	if not controller.active: return
	var t: float=controller.age
	var ctx: Dictionary=controller.context
	match recipe:
		"metal_thunder":
			var lead: Vector2=ctx["lead"]
			var strike:=smoothstep(0.45,0.65,t)*(1.0-smoothstep(0.86,1.18,t))
			_art(aerial,"bolt",lead-Vector2(0,175),Vector2(94,340),strike)
			var envelope:=smoothstep(0.72,1.05,t)*(1.0-smoothstep(2.66,3.22,t))
			for i in range(ctx["edges"].size()):
				var e: Dictionary=ctx["edges"][i]
				_arc(aerial,e["a"]-Vector2(0,59),e["b"]-Vector2(0,59),envelope*(0.62+0.38*sin(t*28+i)),int(t*22)+i)
		"water_thunder":
			var lead: Vector2=ctx["lead"]
			var strike:=smoothstep(0.88,1.05,t)*(1.0-smoothstep(1.2,1.48,t))
			_arc(aerial,lead-Vector2(36,330),lead,strike,int(t*25),2.4)
			_art(aerial,"splash",lead-Vector2(0,26),Vector2(77,68),strike)
	# Short contact sparks aligned with genuinely hit targets, never a second damage area.
	if recipe=="metal_thunder":
		var alpha:=1.0-smoothstep(0.03,0.32,t-float(ctx.get("contact_time",-5)))
		for p in ctx["contacts"]:
			_art(aerial,"spark",p-Vector2(0,23),Vector2(30,42),alpha)
