extends Node2D
## Approved five-entrance layout. Source coordinates are the concept image pixels.
const SCALE := 1.5625
const WORLD_SIZE := Vector2(2400,1600)
const MIN_POS := Vector2(30,30)
const MAX_POS := Vector2(2370,1570)
const GROUND: Texture2D = preload("res://assets/sprites/ruined_manor/ground.webp")
const PIECES := [
	{"id":"coffin_shed", "texture":preload("res://assets/sprites/ruined_manor/coffin_shed.webp"), "origin":Vector2(0,36), "anchor":280.0, "footprints":[Rect2(5,145,212,135)]},
	{"id":"mortuary", "texture":preload("res://assets/sprites/ruined_manor/mortuary.webp"), "origin":Vector2(346,20), "anchor":303.0, "footprints":[Rect2(382,110,715,183)]},
	{"id":"keeper_shed", "texture":preload("res://assets/sprites/ruined_manor/keeper_shed.webp"), "origin":Vector2(1262,60), "anchor":295.0, "footprints":[Rect2(1294,137,232,155)]},
	{"id":"north_tree", "texture":preload("res://assets/sprites/ruined_manor/north_tree.webp"), "origin":Vector2(1040,0), "anchor":237.0, "footprints":[Rect2(1108,212,24,25)]},
	{"id":"west_station", "texture":preload("res://assets/sprites/ruined_manor/west_station.webp"), "origin":Vector2(64,276), "anchor":367.0, "footprints":[Rect2(76,327,103,46), Rect2(139,304,151,47)]},
	{"id":"east_station", "texture":preload("res://assets/sprites/ruined_manor/east_station.webp"), "origin":Vector2(1150,368), "anchor":503.0, "footprints":[Rect2(1158,415,46,46), Rect2(1177,390,52,43), Rect2(1199,370,43,47), Rect2(1232,369,80,31), Rect2(1215,393,108,39), Rect2(1183,430,180,65), Rect2(1380,419,41,34), Rect2(1395,441,48,35), Rect2(1408,465,42,36)]},
	{"id":"west_wall_upper", "texture":preload("res://assets/sprites/ruined_manor/west_wall_upper.webp"), "origin":Vector2(0,227), "anchor":500.0, "footprints":[Rect2(14,270,29,125), Rect2(20,391,32,72), Rect2(43,447,50,31), Rect2(84,476,42,35)]},
	{"id":"east_wall_upper", "texture":preload("res://assets/sprites/ruined_manor/east_wall_upper.webp"), "origin":Vector2(1384,240), "anchor":520.0, "footprints":[Rect2(1500,280,32,153), Rect2(1484,426,43,66), Rect2(1447,476,55,40), Rect2(1409,502,52,23)]},
	{"id":"west_wall_lower", "texture":preload("res://assets/sprites/ruined_manor/west_wall_lower.webp"), "origin":Vector2(0,596), "anchor":836.0, "footprints":[Rect2(24,637,54,38), Rect2(22,668,30,83), Rect2(43,748,45,63), Rect2(80,795,64,41), Rect2(132,823,45,29)]},
	{"id":"south_wall_left", "texture":preload("res://assets/sprites/ruined_manor/south_wall_left.webp"), "origin":Vector2(136,818), "anchor":938.0, "footprints":[Rect2(158,853,105,23), Rect2(254,877,102,32), Rect2(349,886,104,33), Rect2(453,907,96,39), Rect2(525,872,43,77)]},
	{"id":"east_wall_lower", "texture":preload("res://assets/sprites/ruined_manor/east_wall_lower.webp"), "origin":Vector2(1352,599), "anchor":841.0, "footprints":[Rect2(1452,635,56,38), Rect2(1481,672,33,77), Rect2(1451,748,53,50), Rect2(1412,789,56,38), Rect2(1372,816,48,33)]},
	{"id":"south_wall_right", "texture":preload("res://assets/sprites/ruined_manor/south_wall_right.webp"), "origin":Vector2(937,816), "anchor":938.0, "footprints":[Rect2(1340,849,37,25), Rect2(1255,866,95,27), Rect2(1160,885,96,27), Rect2(1059,901,105,28), Rect2(974,874,77,74)]},
]
const ENTRANCES := [Vector2(294,38),Vector2(1200,38),Vector2(50,565),Vector2(1486,572),Vector2(768,985)]
const BOSS_EXIT := Vector2(768,325)*SCALE
const ALTAR_SITES := [Vector2(225,400)*SCALE,Vector2(1280,535)*SCALE]
const CELL := 40.0
const COLS := 60
const ROWS := 40
const DIRS := [Vector2i(-1,0),Vector2i(1,0),Vector2i(0,-1),Vector2i(0,1)]
const NAV_RADIUS := 39.0
const GROUND_MASK_SHADER = preload("res://shaders/world_ground_mask.gdshader")
const PROP_OCCLUSION_SHADER = preload("res://shaders/manor_prop_occlusion.gdshader")
const MASK_SCALE := 4
var footprints: Array[Rect2] = []
var walkable_mask: ImageTexture
var prop_material: ShaderMaterial
var ground_mask_material: ShaderMaterial
var elevated_mask_material: ShaderMaterial

var sprites: Array[Sprite2D] = []
var blocked := PackedByteArray()
var flow := PackedInt32Array()
var flow_goal := -1

static func depth(y: float) -> int:
	return 20+clampi(roundi(y/4.0),0,400)


func _ready() -> void:
	# Ground is separate from every prop; actors, roofs and walls use foot-depth.
	for piece in PIECES:
		var sprite := Sprite2D.new()
		sprite.name = piece["id"]
		sprite.texture = piece["texture"]
		sprite.centered = false
		sprite.position = Vector2(piece["origin"])*SCALE
		sprite.scale = Vector2.ONE*SCALE
		sprite.z_as_relative = false
		sprite.z_index = depth(float(piece["anchor"])*SCALE)
		add_child(sprite)
		sprites.append(sprite)
		for r: Rect2 in piece["footprints"]:
			footprints.append(Rect2(r.position*SCALE,r.size*SCALE))
	_build_grid()
	_build_visual_mask()


func _build_visual_mask() -> void:
	var image := Image.create(int(WORLD_SIZE.x)/MASK_SCALE,int(WORLD_SIZE.y)/MASK_SCALE,false,Image.FORMAT_L8)
	image.fill(Color.WHITE)
	for footprint in footprints:
		var start := Vector2i((footprint.position/MASK_SCALE).floor())
		var stop := Vector2i((footprint.end/MASK_SCALE).ceil())
		image.fill_rect(Rect2i(start,stop-start),Color.BLACK)
	walkable_mask = ImageTexture.create_from_image(image)
	ground_mask_material = ShaderMaterial.new()
	ground_mask_material.shader = GROUND_MASK_SHADER
	ground_mask_material.set_shader_parameter("walkable_mask",walkable_mask)
	elevated_mask_material = ground_mask_material.duplicate() as ShaderMaterial
	elevated_mask_material.set_shader_parameter("foot_offset",12.0)
	prop_material = ShaderMaterial.new()
	prop_material.shader = PROP_OCCLUSION_SHADER
	prop_material.set_shader_parameter("walkable_mask",walkable_mask)
	sync_skill_occlusion(PackedVector3Array())
	for sprite in sprites:
		sprite.material = prop_material


func sync_skill_occlusion(fields: PackedVector3Array) -> void:
	if prop_material == null:
		return
	var count := mini(fields.size(),16)
	var padded := PackedVector3Array()
	padded.resize(16)
	for i in range(count):
		padded[i] = fields[i]
	prop_material.set_shader_parameter("fields",padded)
	prop_material.set_shader_parameter("field_count",count)


func _draw() -> void:
	draw_texture_rect(GROUND,Rect2(Vector2.ZERO,WORLD_SIZE),false)


func is_free(point: Vector2, radius: float) -> bool:
	for r in footprints:
		if r.grow(radius).has_point(point):
			return false
	return true


static func _entry_fraction(start: Vector2, stop: Vector2, r: Rect2) -> float:
	var delta := stop-start
	var near := 0.0
	var far := 1.0
	for axis in range(2):
		if absf(delta[axis]) < 0.00001:
			if start[axis] < r.position[axis] or start[axis] > r.end[axis]:
				return 1.0
			continue
		var a := (r.position[axis]-start[axis])/delta[axis]
		var b := (r.end[axis]-start[axis])/delta[axis]
		near = maxf(near,minf(a,b))
		far = minf(far,maxf(a,b))
		if near>far:
			return 1.0
	# Production movement/spawn starts outside. Permit a displaced fixture or
	# future loaded actor inside a shape to escape, but never deepen penetration.
	if r.has_point(start):
		return 0.0 if r.has_point(stop) else 1.0
	return clampf(near,0.0,1.0)


func clip_segment(start: Vector2, stop: Vector2, radius: float) -> Vector2:
	if start.is_equal_approx(stop):
		return start
	var fraction := 1.0
	var delta := stop-start
	var bounds := Rect2(start,Vector2.ZERO).expand(stop).grow(radius+1.0)
	for rect in footprints:
		if not rect.intersects(bounds,true):
			continue
		fraction = minf(fraction,_entry_fraction(start,stop,rect.grow(radius)))
	if fraction < 1.0:
		fraction = maxf(0.0,fraction-0.3/maxf(delta.length(),0.3))
	return start+delta*fraction


func slide(start: Vector2, stop: Vector2, radius: float) -> Vector2:
	var at := clip_segment(start,stop,radius)
	if at.is_equal_approx(stop):
		return at
	var remaining := stop-at
	if absf(remaining.x)>=absf(remaining.y):
		at = clip_segment(at,at+Vector2(remaining.x,0),radius)
		at = clip_segment(at,at+Vector2(0,remaining.y),radius)
	else:
		at = clip_segment(at,at+Vector2(0,remaining.y),radius)
		at = clip_segment(at,at+Vector2(remaining.x,0),radius)
	return at


func clear_path(start: Vector2, stop: Vector2, radius: float) -> bool:
	return clip_segment(start,stop,radius).distance_squared_to(stop)<0.01


func _cell(point: Vector2) -> Vector2i:
	return Vector2i(clampi(floori(point.x/CELL),0,COLS-1),clampi(floori(point.y/CELL),0,ROWS-1))


func _index(cell: Vector2i) -> int:
	return cell.y*COLS+cell.x


func _center(cell: Vector2i) -> Vector2:
	return (Vector2(cell)+Vector2.ONE*0.5)*CELL


func _valid(cell: Vector2i) -> bool:
	return cell.x>=0 and cell.x<COLS and cell.y>=0 and cell.y<ROWS


func _build_grid() -> void:
	blocked.resize(COLS*ROWS)
	flow.resize(COLS*ROWS)
	for y in range(ROWS):
		for x in range(COLS):
			var cell := Vector2i(x,y)
			blocked[_index(cell)] = 0 if is_free(_center(cell),NAV_RADIUS) else 1
	flow.fill(-1)


func _nearest_nav_cell(point: Vector2) -> int:
	var cell := _cell(point)
	var best := -1
	var dist := INF
	for y in range(-3,4):
		for x in range(-3,4):
			var candidate := cell+Vector2i(x,y)
			if not _valid(candidate):
				continue
			var idx := _index(candidate)
			if blocked[idx]!=0:
				continue
			var d := point.distance_squared_to(_center(candidate))
			if d<dist:
				dist=d
				best=idx
	return best


func update_flow(player_position: Vector2) -> void:
	var goal := _nearest_nav_cell(player_position)
	if goal<0 or goal==flow_goal:
		return
	flow_goal=goal
	flow.fill(-1)
	flow[goal]=0
	var queue := PackedInt32Array([goal])
	var head := 0
	while head<queue.size():
		var idx := queue[head]
		head+=1
		var current := Vector2i(idx%COLS,idx/COLS)
		for dir: Vector2i in DIRS:
			var next := current+dir
			if not _valid(next):
				continue
			var ni := _index(next)
			if blocked[ni]!=0 or flow[ni]>=0:
				continue
			# Expanded cell clearance already covers the full adjacent 40px step.
			flow[ni]=flow[idx]+1
			queue.append(ni)


func chase_target(origin: Vector2, target: Vector2, radius: float) -> Vector2:
	if clear_path(origin,target,radius):
		return target
	var cell := _cell(origin)
	var best := origin
	var score := INF
	# The common flow field avoids a separate path search for every zombie.
	for y in range(-2,3):
		for x in range(-2,3):
			var next := cell+Vector2i(x,y)
			if not _valid(next):
				continue
			var idx := _index(next)
			if flow[idx]<0:
				continue
			var point := _center(next).clamp(MIN_POS,MAX_POS)
			if origin.distance_squared_to(point)<4.0 or not clear_path(origin,point,radius):
				continue
			var candidate_score := float(flow[idx])*CELL+origin.distance_to(point)*0.25
			if candidate_score<score:
				score=candidate_score
				best=point
	return best


func spawn_point(player_position: Vector2, visible_rect: Rect2, radius: float) -> Vector2:
	# Rotate through all five valid world-edge gateways; jitter only within the
	# actual open corridor. Never clamp a random point into a solid wall.
	var indexes := [0,1,2,3,4]
	indexes.shuffle()
	for i: int in indexes:
		var base: Vector2 = ENTRANCES[i]*SCALE
		for attempt in range(5):
			var offset := Vector2(randf_range(-35,35),randf_range(-16,16))
			if i==2 or i==3:
				offset=Vector2(randf_range(-16,16),randf_range(-35,35))
			var candidate := (base+offset).clamp(MIN_POS,MAX_POS)
			var nav := _nearest_nav_cell(candidate)
			if candidate.distance_to(player_position)>=300.0 and not visible_rect.grow(40).has_point(candidate) and is_free(candidate,radius) and nav>=0 and flow[nav]>=0 and clear_path(candidate,_center(Vector2i(nav%COLS,nav/COLS)).clamp(MIN_POS,MAX_POS),radius):
				return candidate
	return Vector2.INF
