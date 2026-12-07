extends Node2D
## Distinct visual timelines. Ground FX stay below all actors; airborne FX and
## root/rock sprites use their own appropriate layers. No gameplay in draw.
const ART_PATH := "res://assets/sprites/ultimate/ultimate_vfx.webp"
const CELL := 256
const IDS := ["metal","wood","water","fire","earth","thunder"]
var controller
var ground: Node2D
var aerial: Node2D
var props: Array[Sprite2D]=[]
var atlas: Texture2D

func _ready() -> void:
	atlas=load(ART_PATH) as Texture2D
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

func _prop(i: int, id: String, at: Vector2, size: float, alpha: float) -> void:
	if i>=props.size() or alpha<=0.001 or not controller.main_ref.manor.is_free(at,0):
		return
	var s:=props[i]
	s.region_rect=region(id)
	s.position=at-Vector2(0,size*0.40)
	s.scale=Vector2.ONE*size/CELL
	s.z_index=controller.main_ref.manor.depth(at.y)
	s.modulate=Color(1,1,1,alpha)
	s.show()

func sync() -> void:
	for prop in props:
		prop.hide()
	if controller.active:
		var t: float=controller.age
		match controller.element:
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
			# A moving front, not a static disc: three wide overlapping foam crests.
			var p:=clampf((t-0.25)/1.5,0,1)
			var fade:=smoothstep(0.15,0.42,t)*(1-smoothstep(1.65,2.1,t))
			for i in range(3):
				var at:=center+dir*(-170+340*p)+dir.orthogonal()*float(i-1)*110
				_art(ground,"water",at,Vector2(205,225),fade,dir.angle())
			if t>=1.9:
				for enemy in controller.main_ref.enemies:
					if is_instance_valid(enemy) and controller.affected.has(enemy.get_instance_id()):
						_art(ground,"water",enemy.position,Vector2.ONE*(80+60*smoothstep(1.9,2.5,t)),1-smoothstep(2.15,3.1,t),0,true)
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
	# 3x3 distinct heated footprints in world space; exactly nine solar cores.
	var x:=float(i%3-1)
	var y:=float(i/3-1)
	return controller.center+Vector2(x*130.0,y*105.0)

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
				_art(aerial,"metal",at,Vector2.ONE*(85+group*7),alpha,dir.angle())
				if p>0 and p<1:
					aerial.draw_line(at-dir*55,at-dir*14,Color(color,alpha*0.55),2.0,true)
			if t>1.42:
				var p:=smoothstep(1.42,1.95,t)
				_art(aerial,"metal",origin+dir*(105+190*p)-Vector2(0,16),Vector2(225,180),1-p,dir.angle(),true)
		"water":
			if t>=0.72 and t<2.65:
				for enemy in controller.main_ref.enemies:
					if is_instance_valid(enemy) and enemy.hp>0 and controller.affected.has(enemy.get_instance_id()):
						var p:=smoothstep(0.72,1.25,t)
						_art(aerial,"water",enemy.position-Vector2(0,12),Vector2.ONE*(76+25*p),p*(1-smoothstep(1.95,2.65,t))*0.63,0,true)
		"fire":
			var rise:=smoothstep(0.05,0.75,t)
			var fade:=1-smoothstep(3.12,3.8,t)
			for i in range(9):
				var p:=_sun_point(i)
				var at:=p-Vector2(0,116*rise+7*sin(t*2.0+i))
				var pulse:=0.5+0.5*sin(t*8.0+float(i)*0.65)
				var intensity:=rise*fade
				# Fine radiating rays; not bolts and never a falling projectile.
				for ray in range(4):
					var end:=p+Vector2.from_angle(float(ray)*PI/2+float(i))*30
					aerial.draw_line(at,end,Color(1.0,0.67,0.22,intensity*(0.035+pulse*0.08)),1.5,true)
				_art(aerial,"fire",at,Vector2.ONE*(67+12*pulse+22*smoothstep(2.65,3.0,t)),intensity,0)
				if t>=3.0:
					var flare:=clampf((t-3.0)/0.65,0,1)
					_art(aerial,"fire",at,Vector2(110+100*flare,95+75*flare),sin(flare*PI)*0.75,0,true)
		"thunder":
			for strike in controller.strikes:
				var p: float=(t-float(strike["time"]))/0.37
				if p>=-0.12 and p<1.0:
					var at: Vector2=strike["position"]
					var height:=330.0 if float(strike["radius"])>100 else 245.0
					var alpha:=clampf(1-absf(p),0,1)
					_art(aerial,"thunder",at-Vector2(0,height*0.43),Vector2(height*0.72,height),alpha)
