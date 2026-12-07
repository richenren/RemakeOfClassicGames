extends Node2D
## Distinct visual timelines. Ground FX stay below all actors; airborne FX and
## root/rock sprites use their own appropriate layers. No gameplay in draw.
const ART_PATH := "res://assets/sprites/ultimate/ultimate_vfx.webp"
const CELL := 256
const WATER_FROST: Texture2D = preload("res://assets/sprites/ultimate/water_forward_frost.webp")
const WATER_SHADER = preload("res://shaders/ultimate_forward_frost.gdshader")
const WATER_FIELD_SIZE := Vector2(350,500)
const WATER_ANCHOR_UV := Vector2(0.017,0.522)
# Fixed polar roots: differing radii, angles and heights, never a moving wave.
const FROST_CRYSTALS := [
	Vector3(58,-11,29),Vector3(93,23,36),Vector3(119,-34,42),
	Vector3(141,8,32),Vector3(173,35,46),Vector3(186,-17,39),
	Vector3(222,-37,54),Vector3(235,14,43),Vector3(258,32,53),
	Vector3(285,-6,44),Vector3(310,-28,54),Vector3(316,21,56)
]
const IDS := ["metal","wood","water","fire","earth","thunder"]
# Eight lesser suns surround one high central sun, with intentionally uneven
# footprints. Visual only: the controller owns the circular damage region.
const SUN_OFFSETS := [Vector2(0,-18),Vector2(-142,-82),Vector2(-42,-137),Vector2(99,-112),Vector2(178,-25),Vector2(125,103),Vector2(15,139),Vector2(-116,105),Vector2(-180,26)]
const SUN_HEIGHTS := [184.0,110.0,128.0,120.0,103.0,126.0,90.0,98.0,115.0]
const SUN_SIZES := [112.0,64.0,51.0,70.0,57.0,73.0,50.0,63.0,54.0]
var controller
var ground: Node2D
var aerial: Node2D
var props: Array[Sprite2D]=[]
var atlas: Texture2D
var frost: Sprite2D
var frost_material: ShaderMaterial

func _ready() -> void:
	atlas=load(ART_PATH) as Texture2D
	ground=Node2D.new()
	ground.z_as_relative=false
	ground.z_index=14
	ground.material=controller.main_ref.manor.ground_mask_material
	add_child(ground)
	ground.draw.connect(_draw_ground)
	# A single reusable quad, with a shader-owned radial reveal. The ice texture
	# never translates or scales during the cast.
	frost=Sprite2D.new()
	frost.texture=WATER_FROST
	frost.centered=false
	frost.offset=-WATER_FROST.get_size()*WATER_ANCHOR_UV
	frost.scale=WATER_FIELD_SIZE/WATER_FROST.get_size()
	frost.z_as_relative=false
	frost.z_index=14
	frost_material=ShaderMaterial.new()
	frost_material.shader=WATER_SHADER
	frost_material.set_shader_parameter("walkable_mask",controller.main_ref.manor.walkable_mask)
	frost_material.set_shader_parameter("field_size",WATER_FIELD_SIZE)
	frost_material.set_shader_parameter("anchor_uv",WATER_ANCHOR_UV)
	frost_material.set_shader_parameter("sector_cos",cos(controller.WATER_HALF_ANGLE))
	frost_material.set_shader_parameter("max_reach",controller.WATER_REACH)
	frost.material=frost_material
	frost.hide()
	add_child(frost)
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
	if controller.active:
		var t: float=controller.age
		match controller.element:
			"water":
				var reach: float=controller.water_front_reach(t)
				if reach>0.0:
					frost.position=controller.origin
					frost.rotation=controller.direction.angle()
					frost_material.set_shader_parameter("front",reach)
					frost_material.set_shader_parameter("age",t)
					frost.show()
				for i in range(FROST_CRYSTALS.size()):
					var seed: Vector3=FROST_CRYSTALS[i]
					var at: Vector2=controller.origin+controller.direction.rotated(deg_to_rad(seed.y))*seed.x
					var onset: float=controller.WATER_GATHER_END+(controller.WATER_FULL_TIME-controller.WATER_GATHER_END)*seed.x/controller.WATER_REACH
					var grow:=smoothstep(onset,onset+0.14,t)
					var fade:=1-smoothstep(2.12,3.10,t)
					_prop(i,"water",at,seed.z*maxf(0.1,grow),grow*fade*0.88,true)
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
				for at in controller.water_shatters:
					_art(ground,"water",at,Vector2.ONE*(64+55*shatter),(1-smoothstep(2.12,3.04,t))*0.8,0,true)
		"fire":
			# Radiant light and tiny transient flares only. No persistent ground fire.
			for i in range(9):
				var p:=_sun_point(i)
				var phase:=0.5+0.5*sin(t*9.0+float(i)*0.7)
				_art(ground,"fire",p,Vector2.ONE*(78+38*phase),smoothstep(0.55,0.9,t)*(1-smoothstep(3.0,3.8,t))*(0.15+phase*0.22),0,true)
			if t>=3.0:
				_art(ground,"fire",center,Vector2.ONE*(210+350*smoothstep(3.0,3.65,t)),1-smoothstep(3.05,3.8,t),0,true)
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

func _sun_point(i: int) -> Vector2:
	return controller.center+SUN_OFFSETS[i]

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
					_art(aerial,"water",at-Vector2(0,10+20*p),Vector2.ONE*(46+28*p),sin(p*PI)*0.38,0,true)
		"fire":
			var rise:=smoothstep(0.05,0.75,t)
			var fade:=1-smoothstep(3.12,3.8,t)
			for i in range(9):
				var p:=_sun_point(i)
				var at:=p-Vector2(0,float(SUN_HEIGHTS[i])*rise+5*sin(t*2.0+i))
				var pulse:=0.5+0.5*sin(t*8.0+float(i)*0.65)
				var intensity:=rise*fade
				# Soft translucent cones of golden sunlight, never a falling projectile.
				var size: float=SUN_SIZES[i]+10*pulse+18*smoothstep(2.65,3.0,t)
				for ray in range(3):
					var end:=p+Vector2.from_angle(float(ray)*TAU/3+float(i))*42
					var side:=(end-at).orthogonal().normalized()
					aerial.draw_colored_polygon(PackedVector2Array([at-side*size*0.10,at+side*size*0.10,end+side*12,end-side*12]),Color(1.0,0.75,0.32,intensity*(0.025+pulse*0.035)))
				_art(aerial,"fire",at,Vector2.ONE*size,intensity,0)
				if t>=3.0:
					var flare:=clampf((t-3.0)/0.65,0,1)
					_art(aerial,"fire",at,Vector2(1.0,0.85)*(size+100*flare),sin(flare*PI)*0.67,0,true)
		"thunder":
			for strike in controller.strikes:
				var p: float=(t-float(strike["time"]))/0.37
				if p>=-0.12 and p<1.0:
					var at: Vector2=strike["position"]
					var height:=330.0 if float(strike["radius"])>100 else 245.0
					var alpha:=clampf(1-absf(p),0,1)
					_art(aerial,"thunder",at-Vector2(0,height*0.43),Vector2(height*0.72,height),alpha)
