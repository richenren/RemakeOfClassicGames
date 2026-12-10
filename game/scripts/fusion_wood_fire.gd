extends RefCounted
## Flow-derived ground animation and fixed, authored fire-front masks.
## One atlas, one sprite, one 32x18 reachability texture per unlocked strategy.
const ART := "res://assets/sprites/ultimate/fusion_wood_fire_"
const HEAT = preload("res://scripts/fusion_wood_fire_heat.gd")
const MASK_SHADER = preload("res://shaders/fusion_wood_fire_mask.gdshader")
const FIELD_SIZE := Vector2(580,326)
const GRID := Vector2i(32,18)
const CELL := Vector2i(384,216)
const PITCH := Vector2i(388,220)
const FRAME_COUNT := 48
const FPS := 12.0
const EVENTS := [1.25,23.0/12.0,32.0/12.0]
const DUR := 4.0
var atlas: Texture2D
var visual: Node2D
var sprite: Sprite2D
var material: ShaderMaterial
var reach_texture: ImageTexture

func runtime() -> Dictionary:
	# Load only on legal wood/fire qualification, before the first cast.
	atlas=load(ART+"atlas.png")
	if atlas==null or atlas.get_size()!=Vector2(3104,1320):
		return {}
	return {"icon":load(ART+"icon.webp"),"duration":DUR,"events":EVENTS,
		"prepare":prepare,"execute":execute,"cleanup":cleanup,"sync":sync}

func prepare(c) -> bool:
	var manor=c.main_ref.manor
	var wanted: Vector2=c.origin+c.direction*240.0
	var center: Vector2=c.legal_point(c.origin,wanted)
	# Keep the ignition core away from a clipped wall instead of slicing it in half.
	if center.distance_to(wanted)>1.0:
		center=center.move_toward(c.origin,44.0)
	if center.distance_to(c.origin)<35.0 or not manor.is_free(center,0.0):
		return false
	var rect:=Rect2(center-FIELD_SIZE*0.5,FIELD_SIZE)
	var reach:=PackedByteArray()
	reach.resize(GRID.x*GRID.y)
	var legal_hot:=false
	# Fixed grid budget; no per-frame geometry updates or unbounded propagation.
	for y in range(GRID.y):
		for x in range(GRID.x):
			var p:=rect.position+(Vector2(x,y)+Vector2.ONE*0.5)*rect.size/Vector2(GRID)
			if p.x<0 or p.y<0 or p.x>=manor.WORLD_SIZE.x or p.y>=manor.WORLD_SIZE.y:
				continue
			if manor.is_free(p,0.0) and manor.clear_path(center,p,0.0):
				reach[y*GRID.x+x]=255
				if (int(HEAT.ROWS[0][y])&(1<<x))!=0:
					legal_hot=true
	if not legal_hot:
		return false
	c.context={"recipe":"wood_fire","center":center,"rect":rect,"reach":reach}
	return true

static func hot_at(ctx: Dictionary,index: int,point: Vector2) -> bool:
	var rect: Rect2=ctx["rect"]
	if not rect.has_point(point) or index<0 or index>=HEAT.ROWS.size():
		return false
	var tile:=Vector2i((point-rect.position)/rect.size*Vector2(GRID)).clamp(Vector2i.ZERO,GRID-Vector2i.ONE)
	var reach: PackedByteArray=ctx["reach"]
	return reach[tile.y*GRID.x+tile.x]!=0 and (int(HEAT.ROWS[index][tile.y])&(1<<tile.x))!=0

func execute(c,index: int) -> void:
	if not c.visit_reaction(index,index+1):
		return
	var center: Vector2=c.context["center"]
	for enemy in c.candidates(center,FIELD_SIZE.length()*0.5):
		var p: Vector2=enemy.position
		if hot_at(c.context,index,p) and c.main_ref.manor.is_free(p,0.0) and c.main_ref.manor.clear_path(center,p,0.0):
			c.hurt(enemy,[100.0,120.0,150.0][index])

func sync(c) -> void:
	if not c.active:
		return
	if not is_instance_valid(visual):
		visual=Node2D.new()
		c.add_child(visual)
		sprite=Sprite2D.new()
		sprite.texture=atlas
		sprite.region_enabled=true
		sprite.region_filter_clip_enabled=true
		sprite.z_as_relative=false
		sprite.z_index=14
		sprite.scale=FIELD_SIZE/Vector2(CELL)
		material=ShaderMaterial.new()
		material.shader=MASK_SHADER
		material.set_shader_parameter("walkable_mask",c.main_ref.manor.walkable_mask)
		sprite.material=material
		visual.add_child(sprite)
	if not sprite.visible or reach_texture==null:
		var reach: PackedByteArray=c.context["reach"]
		var image:=Image.create_from_data(GRID.x,GRID.y,false,Image.FORMAT_R8,reach)
		if reach_texture==null:
			reach_texture=ImageTexture.create_from_image(image)
		else:
			reach_texture.update(image)
		material.set_shader_parameter("reach_mask",reach_texture)
		material.set_shader_parameter("field_top_left",c.context["rect"].position)
		material.set_shader_parameter("field_size",FIELD_SIZE)
		sprite.position=c.context["center"]
	var frame:=clampi(floori(c.age*FPS),0,FRAME_COUNT-1)
	sprite.region_rect=Rect2(Vector2(frame%8*PITCH.x+2,(frame/8)*PITCH.y+2),Vector2(CELL))
	sprite.modulate=Color(1,1,1,smoothstep(0.0,0.24,c.age)*(1.0-smoothstep(3.33,DUR,c.age)))
	sprite.show()

func cleanup(_c) -> void:
	if is_instance_valid(sprite):
		sprite.hide()
