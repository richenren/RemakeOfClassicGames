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
				_prop(i,"sword",anchors[i],Vector2(29,113),show_phase*fade)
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
				s.scale=Vector2(v.length()+19,float(e["width"])*1.48)/s.texture.get_size()
				s.modulate=Color(0.85,0.95,1.0,progress*(1.0-smoothstep(2.85,3.65,t)))
				s.show()
		"fire_earth":
			for i in range(anchors.size()):
				var age: float=t-[1.18,1.86,2.54,3.22][i]
				var alpha:=smoothstep(-0.06,0.10,age)*(1.0-smoothstep(0.48,1.12,age))
				var height:=lerpf(67,174,smoothstep(-0.05,0.22,age))
				_prop(i,"geyser",anchors[i],Vector2(118,height),alpha)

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
	var n:=clampi(int(v.length()/8),5,34)
	var p:=PackedVector2Array([a])
	for i in range(1,n):
		var q:=float(i)/n
		var wiggle:=(sin(float(i*17+seed*29))*0.65+sin(float(i*7+seed*11))*0.35)*sin(q*PI)*minf(15,v.length()*0.10)
		p.append(a+v*q+v.normalized().orthogonal()*wiggle)
	p.append(b)
	c.draw_polyline(p,Color(0.34,0.65,1.0,alpha*0.22),width*5,true)
	c.draw_polyline(p,Color(0.6,0.82,1.0,alpha*0.65),width*2,true)
	c.draw_polyline(p,Color(0.91,0.97,1.0,alpha),width*0.9,true)
	if n>4:
		for k in [n/3,n*2/3]:
			var end:=p[k]+v.normalized()*18+v.normalized().orthogonal()*sin(float(seed+k))*22
			c.draw_polyline(PackedVector2Array([p[k],p[k].lerp(end,0.35)+Vector2(3,-4),p[k].lerp(end,0.72)+Vector2(-4,3),end]),Color(0.72,0.9,1.0,alpha*0.74),0.95,true)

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
				_art(ground,"spark",anchors[i]-Vector2(0,15),Vector2(51,42),smoothstep(0.38,0.85,t)*f)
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
				_strip(ground,"fault",start,start.lerp(stop,reveal),float(e["width"])*2.1,reveal*end_fade)
				var heat:=smoothstep(0.65,1.13,t)*(1.0-smoothstep(3.3,4.3,t))
				_strip(ground,"lava",start,start.lerp(stop,reveal),float(e["width"])*2.35,heat*(0.84+0.16*sin(t*12+e["level"])))
			for i in range(anchors.size()):
				var since: float=t-[1.18,1.86,2.54,3.22][i]
				var alpha:=smoothstep(-0.17,0.13,since)*(1.0-smoothstep(0.5,1.08,since))
				_art(ground,"lava",anchors[i],Vector2(94,72),alpha,0.35+float(i)*0.7)
				for j in range(7):
					var p: Vector2=anchors[i]+Vector2(cos(float(j)*2.4),sin(float(j)*2.4))*clampf(since,0,1)*46.0
					ground.draw_circle(p,1.2,Color(1,0.48,0.12,alpha*0.8))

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
				var a: Vector2=e["a"]-Vector2(0,64)
				var b: Vector2=e["b"]-Vector2(0,64)
				var v:=b-a
				var pulse:=envelope*(0.72+0.28*sin(t*28+i))
				# The generated forked filament remains the main visual, with a fine animated core.
				_art(aerial,"bolt",(a+b)*0.5,Vector2(44,v.length()+16),pulse*0.82,v.angle()-PI*0.5)
				_arc(aerial,a,b,pulse*0.85,int(t*22)+i,0.72)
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
