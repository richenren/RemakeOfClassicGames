extends Node2D
## Distinct visual timelines. Ground FX stay below all actors; airborne FX and
## root/rock sprites use their own appropriate layers. No gameplay in draw.
const ART_PATH := "res://assets/sprites/ultimate/ultimate_vfx.webp"
const CELL := 256
const WATER_FROST: Texture2D = preload("res://assets/sprites/ultimate/water_ultimate_residual.png")
const WATER_SHADER = preload("res://shaders/ultimate_forward_frost.gdshader")
const WATER_FIELD_SIZE := Vector2(360,260)
const WATER_TILE := Vector2(320,232)
const WATER_PITCH := Vector2(324,236)
const WATER_ANCHOR := Vector2(8,130)
const WATER_FLOW_FRAMES := 24
# Local Cartesian roots (longitudinal, transverse, size); no dense crystal carpet.
const FROST_CRYSTALS := [
	Vector3(42,-70,31),Vector3(70,46,40),Vector3(105,-18,35),
	Vector3(132,88,43),Vector3(165,-83,48),Vector3(194,20,38),
	Vector3(231,-37,44),Vector3(254,77,47),Vector3(285,-88,43),
	Vector3(309,14,50)
]
const IDS := ["metal","wood","water","fire","earth","thunder"]
# Five fixed pages: 190 contiguous frames, 38/page, 2px gutters.
# Lazy-loaded only for a fire slot and shared by Godot's resource cache.
const FIRE_CELL := 192
const FIRE_STRIDE := 196
const FIRE_PAGE_FRAMES := 38
const FIRE_FRAME_COUNT := 190
const FIRE_PAGE_COUNT := 5
const FIRE_SPLIT := 138
const FIRE_SIZE := Vector2(396,396)
const FIRE_ANCHOR := Vector2(0.49,0.81)
const FIRE_ICON: Texture2D = preload("res://assets/sprites/ultimate/fire_tornado_icon.webp")
var fire_pages: Array[Texture2D]=[]
var fire_ground: Sprite2D
var fire_body: Sprite2D
var fire_frame := -1
var controller
var ground: Node2D
var aerial: Node2D
var props: Array[Sprite2D]=[]
var atlas: Texture2D
var frost: Sprite2D
var frost_material: ShaderMaterial
var water_flow: Sprite2D
var water_flow_material: ShaderMaterial
var water_flow_frame := -1

func _ready() -> void:
	atlas=load(ART_PATH) as Texture2D
	ground=Node2D.new()
	ground.z_as_relative=false
	ground.z_index=14
	ground.material=controller.main_ref.manor.ground_mask_material
	add_child(ground)
	ground.draw.connect(_draw_ground)
	# Two fixed, reused ground quads crossfade; shader uses world coordinates,
	# so atlas UVs cannot move the cast footprint.
	frost=_new_water_sprite()
	frost.texture=WATER_FROST
	frost_material=frost.material
	frost_material.set_shader_parameter("frozen_layer",true)
	water_flow=_new_water_sprite()
	water_flow.region_enabled=true
	water_flow.region_filter_clip_enabled=true
	water_flow_material=water_flow.material
	aerial=Node2D.new()
	aerial.z_as_relative=false
	aerial.z_index=507
	add_child(aerial)
	aerial.draw.connect(_draw_aerial)
	for i in range(32):
		var s:=Sprite2D.new()
		s.texture=atlas
		s.region_enabled=true
		s.region_filter_clip_enabled=true
		s.z_as_relative=false
		s.hide()
		add_child(s)
		props.append(s)

	# The foot ring stays on the masked ground, the column uses world foot depth.
	fire_ground=_new_fire_sprite()
	fire_ground.z_index=14
	fire_ground.material=controller.main_ref.manor.ground_mask_material
	fire_body=_new_fire_sprite()

func _new_water_sprite() -> Sprite2D:
	var sprite:=Sprite2D.new()
	sprite.centered=false
	sprite.offset=-WATER_ANCHOR*WATER_TILE/WATER_FIELD_SIZE
	sprite.scale=WATER_FIELD_SIZE/WATER_TILE
	sprite.z_as_relative=false
	sprite.z_index=14
	var mat:=ShaderMaterial.new()
	mat.shader=WATER_SHADER
	mat.set_shader_parameter("walkable_mask",controller.main_ref.manor.walkable_mask)
	mat.set_shader_parameter("half_width",controller.WATER_HALF_WIDTH)
	mat.set_shader_parameter("max_reach",controller.WATER_REACH)
	sprite.material=mat
	sprite.hide()
	add_child(sprite)
	return sprite

func prepare_water(enabled: bool) -> void:
	if enabled and water_flow.texture==null:
		water_flow.texture=load("res://assets/sprites/ultimate/water_ultimate_flow.png") as Texture2D
	elif not enabled:
		water_flow.hide()
		water_flow.texture=null
		water_flow_frame=-1

static func water_frame_at(t: float) -> int:
	return clampi(floori((t-0.18)/1.02*WATER_FLOW_FRAMES),0,WATER_FLOW_FRAMES-1)

func _water_layer(sprite: Sprite2D, mat: ShaderMaterial, reach: float, t: float, alpha: float) -> void:
	sprite.position=controller.origin
	sprite.rotation=controller.direction.angle()
	mat.set_shader_parameter("cast_origin",controller.origin)
	mat.set_shader_parameter("cast_direction",controller.direction)
	mat.set_shader_parameter("front",reach)
	mat.set_shader_parameter("age",t)
	mat.set_shader_parameter("layer_alpha",alpha)
	sprite.visible=alpha>0.001 and reach>0.0

func _new_fire_sprite() -> Sprite2D:
	var sprite:=Sprite2D.new()
	sprite.centered=false
	sprite.region_enabled=true
	sprite.region_filter_clip_enabled=true
	sprite.z_as_relative=false
	sprite.scale=FIRE_SIZE/float(FIRE_CELL)
	sprite.hide()
	add_child(sprite)
	return sprite

func prepare_fire(enabled: bool) -> void:
	if enabled:
		if fire_pages.is_empty():
			for i in range(FIRE_PAGE_COUNT):
				fire_pages.append(load("res://assets/sprites/ultimate/fire_tornado_%d.webp"%i) as Texture2D)
	else:
		fire_ground.hide()
		fire_body.hide()
		fire_ground.texture=null
		fire_body.texture=null
		fire_pages.clear()
		fire_frame=-1

static func fire_frame_at(t: float) -> int:
	return clampi(floori(t*FIRE_FRAME_COUNT/6.0),0,FIRE_FRAME_COUNT-1)

func _sync_fire(t: float) -> void:
	if fire_pages.size()!=FIRE_PAGE_COUNT:
		return
	var frame:=fire_frame_at(t)
	if fire_frame!=frame:
		fire_frame=frame
		var page:=frame/FIRE_PAGE_FRAMES
		var local:=frame%FIRE_PAGE_FRAMES
		var src:=Vector2((local%8)*FIRE_STRIDE+2,(local/8)*FIRE_STRIDE+2)
		fire_body.texture=fire_pages[page]
		fire_ground.texture=fire_pages[page]
		fire_body.region_rect=Rect2(src,Vector2(FIRE_CELL,FIRE_SPLIT))
		fire_ground.region_rect=Rect2(src+Vector2(0,FIRE_SPLIT),Vector2(FIRE_CELL,FIRE_CELL-FIRE_SPLIT))
	var anchor: Vector2=controller.center-FIRE_SIZE*FIRE_ANCHOR
	fire_body.position=anchor
	fire_ground.position=anchor+Vector2(0,FIRE_SPLIT*FIRE_SIZE.y/FIRE_CELL)
	fire_body.z_index=controller.main_ref.manor.depth(controller.center.y+30.0)
	var opacity:=smoothstep(0.0,0.08,t)*(1.0-smoothstep(5.84,6.0,t))
	fire_body.modulate.a=opacity
	fire_ground.modulate.a=opacity
	fire_body.show()
	fire_ground.show()

static func region(element: String, secondary: bool=false) -> Rect2:
	var i:=IDS.find(element)
	return Rect2(Vector2((i%3)*CELL,(i/3+ (2 if secondary else 0))*CELL),Vector2.ONE*CELL)

func _art(c: CanvasItem, id: String, at: Vector2, size: Vector2, alpha: float, angle: float=0.0, secondary: bool=false) -> void:
	if atlas==null or alpha<=0.001:
		return
	c.draw_set_transform(at,angle,Vector2.ONE)
	c.draw_texture_rect_region(atlas,Rect2(-size*0.5,size),region(id,secondary),Color(1,1,1,clampf(alpha,0,1)),false,true)
	c.draw_set_transform(Vector2.ZERO)

func _prop(i: int, id: String, at: Vector2, size: float, alpha: float, secondary: bool=false) -> void:
	if i>=props.size() or alpha<=0.001 or not controller.main_ref.manor.is_free(at,0):
		return
	var s:=props[i]
	s.region_rect=region(id,secondary)
	s.position=at-Vector2(0,size*0.40)
	s.scale=Vector2.ONE*size/CELL
	s.z_index=controller.main_ref.manor.depth(at.y)
	s.modulate=Color(1,1,1,alpha)
	s.show()

func sync() -> void:
	for prop in props:
		prop.hide()
	frost.hide()
	water_flow.hide()
	if not controller.active or controller.element!="fire":
		fire_ground.hide()
		fire_body.hide()
		fire_frame=-1
	if controller.active:
		var t: float=controller.age
		match controller.element:
			"fire":
				_sync_fire(t)
			"water":
				var reach: float=controller.water_front_reach(t)
				var handoff:=smoothstep(0.73,1.55,t)
				var melt:=1.0-smoothstep(2.13,3.10,t)
				if reach>0.0:
					_water_layer(frost,frost_material,reach,t,smoothstep(0.22,0.72,t)*(0.38+0.62*handoff)*melt)
					if water_flow.texture!=null and handoff<1.0:
						var frame:=water_frame_at(t)
						if frame!=water_flow_frame:
							water_flow_frame=frame
							water_flow.region_rect=Rect2(Vector2(frame%6,frame/6)*WATER_PITCH+Vector2(2,2),WATER_TILE)
						_water_layer(water_flow,water_flow_material,reach,t,(1.0-handoff)*smoothstep(0.18,0.32,t))
				for i in range(FROST_CRYSTALS.size()):
					var seed: Vector3=FROST_CRYSTALS[i]
					var at: Vector2=controller.origin+controller.direction*seed.x+controller.direction.orthogonal()*seed.y
					var onset: float=controller.WATER_GATHER_END+(controller.WATER_FULL_TIME-controller.WATER_GATHER_END)*seed.x/controller.WATER_REACH+0.13
					var grow:=smoothstep(onset,onset+0.22,t)
					var breakage:=smoothstep(2.10,2.56,t)
					_prop(i,"water",at,seed.z*maxf(0.1,grow)*(1.0-0.45*breakage),grow*melt*0.84,true)
			"wood":
				for i in range(controller.anchors.size()):
					var item: Dictionary=controller.anchors[i]
					var enemy=item["target"].get_ref()
					if not is_instance_valid(enemy) or enemy.hp<=0:
						continue
					var point: Vector2=enemy.position
					var grow:=smoothstep(0.15,0.7,t)
					_prop(i,"wood",point+Vector2(0,24),132.0*maxf(0.1,grow),grow*(1-smoothstep(3.05,3.6,t)))
			"earth":
				for i in range(18):
					var ring:=i/6
					var start: float=[0.45,1.1,1.75][ring]
					var growth:=smoothstep(start,start+0.25,t)
					var a: float=float(i%6)*TAU/6.0+float(ring)*0.51+controller.direction.angle()
					var at: Vector2=controller.origin+Vector2.from_angle(a)*[78.0,163.0,250.0][ring]
					_prop(i,"earth",at,115.0*maxf(0.12,growth),growth*(1-smoothstep(2.35,2.9,t)))
	ground.queue_redraw()
	aerial.queue_redraw()

func _draw_ground() -> void:
	if not controller.active:
		return
	var t: float=controller.age
	var center: Vector2=controller.center
	var origin: Vector2=controller.origin
	var dir: Vector2=controller.direction
	match controller.element:
		"metal":
			for i in range(3):
				var p: float=(t-[0.72,1.05,1.42][i])/0.45
				if p>=0 and p<1:
					_art(ground,"metal",origin+dir*(70+150*p),Vector2(280,155),sin(p*PI)*0.85,dir.angle(),true)
		"wood":
			for item in controller.anchors:
				var at: Vector2=item["position"]
				_art(ground,"wood",at,Vector2.ONE*94,smoothstep(0.2,0.8,t)*(1-smoothstep(2.7,3.6,t))*0.65,0,true)
		"water":
			# Source condensation only, followed by the fixed-origin shader reveal.
			var gather:=sin(clampf(t/0.32,0.0,1.0)*PI)
			if gather>0.0:
				var source:=origin+Vector2(0,17)+dir*9
				_art(ground,"water",source,Vector2(48,38),gather*0.53,dir.angle(),true)
				# Small, broken rings of condensation at the source, not a damage border.
				ground.draw_set_transform(source,0.0,Vector2(1,0.52))
				for i in range(3):
					var a:=t*10.0+float(i)*TAU/3.0
					ground.draw_arc(Vector2.ZERO,16.0+float(i)*4.0,a,a+1.7,16,Color("#b3d8e4",gather*0.62),1.6,true)
				ground.draw_set_transform(Vector2.ZERO)
			if t>=2.1:
				var shatter:=smoothstep(2.1,2.65,t)
				var burst_alpha:=sin(clampf((t-2.1)/0.55,0.0,1.0)*PI)*0.65
				for i in range(FROST_CRYSTALS.size()):
					var seed: Vector3=FROST_CRYSTALS[i]
					var root_at:=origin+dir*seed.x+dir.orthogonal()*seed.y
					if not controller.main_ref.manor.is_free(root_at,0):
						continue
					for j in range(2):
						var heading:=Vector2.from_angle(float(i)*1.7+float(j)*PI)
						var at:=root_at+heading*(6.0+shatter*17.0)
						_art(ground,"water",at,Vector2.ONE*(seed.z*0.42),burst_alpha,heading.angle(),true)
				for at in controller.water_shatters:
					_art(ground,"water",at,Vector2.ONE*(38+22*shatter),(1-smoothstep(2.12,2.78,t))*0.66,0,true)
		"earth":
			for i in range(3):
				var p: float=(t-[0.45,1.1,1.75][i])/0.95
				if p>=0 and p<1:
					var r: float=[105.0,195.0,285.0][i]
					for j in range(6):
						var ang:=float(j)*TAU/6+float(i)*0.51
						_art(ground,"earth",origin+Vector2.from_angle(ang)*r*0.72,Vector2(160,115),sin(p*PI)*0.95,ang,true)
		"thunder":
			for strike in controller.strikes:
				var p: float=(t-float(strike["time"]))/0.55
				if p>=0 and p<1:
					_art(ground,"thunder",strike["position"],Vector2.ONE*float(strike["radius"])*1.5,1-p,0,true)

func _draw_aerial() -> void:
	if not controller.active:
		return
	var t: float=controller.age
	var origin: Vector2=controller.origin
	var dir: Vector2=controller.direction
	var color: Color=controller.definition()["color"]
	match controller.element:
		"metal":
			for i in range(21):
				var group:=i/7
				var launch: float=[0.55,0.88,1.25][group]
				var offset:=float(i%7-3)*26.0
				var p:=clampf((t-launch)/0.33,0,1)
				var at:=origin+dir*(-65+390*p)+dir.orthogonal()*offset*(1-0.55*p)-Vector2(0,34*(1-p))
				var alpha:=smoothstep(0.02,0.30,t)*(1-smoothstep(0.75,1.0,p))
				var heading:= (dir*390-dir.orthogonal()*offset*0.55+Vector2(0,34)).normalized()
				_art(aerial,"metal",at,Vector2.ONE*(85+group*7),alpha,heading.angle())
				if p>0 and p<1:
					aerial.draw_line(at-heading*55,at-heading*14,Color(color,alpha*0.55),2.0,true)
			if t>1.42:
				var p:=smoothstep(1.42,1.95,t)
				_art(aerial,"metal",origin+dir*(105+190*p)-Vector2(0,16),Vector2(225,180),1-p,dir.angle(),true)
		"water":
			# Restrained lower-body crystallization follows a truly frozen enemy.
			# Bosses have no new hard-freeze art; never paint over the upper body.
			if t<2.1:
				var shown:=0
				for enemy in controller.main_ref.enemies:
					if shown>=32:
						break
					if not is_instance_valid(enemy) or enemy.hp<=0 or enemy.freeze_timer<=0.0 or not controller.affected.has(enemy.get_instance_id()):
						continue
					var opacity:=minf(0.42,enemy.freeze_timer*0.8)
					_art(aerial,"water",enemy.position+Vector2(0,15),Vector2(48,39),opacity,0,true)
					shown+=1
			if t>=2.1 and t<2.52:
				var p:=clampf((t-2.1)/0.42,0,1)
				for at in controller.water_shatters:
					_art(aerial,"water",at-Vector2(0,10+20*p),Vector2.ONE*(32+15*p),sin(p*PI)*0.34,0,true)
		"thunder":
			for strike in controller.strikes:
				var p: float=(t-float(strike["time"]))/0.37
				if p>=-0.12 and p<1.0:
					var at: Vector2=strike["position"]
					var height:=330.0 if float(strike["radius"])>100 else 245.0
					var alpha:=clampf(1-absf(p),0,1)
					_art(aerial,"thunder",at-Vector2(0,height*0.43),Vector2(height*0.72,height),alpha)
