extends Node2D
## Pooled, foot-sorted elevated portions. Combat never consults this layer.
const FIRE = preload("res://scripts/fire_field_vfx.gd")
const EARTH = preload("res://scripts/earth_thunder_vfx.gd")
const WOOD = preload("res://scripts/wood_vfx.gd")
const FIRE_SLICES := 8
const MAX_SLOTS := 576
var main_ref
var slots: Array[Sprite2D] = []
var used := 0


func _piece(texture: Texture2D, source: Rect2, dest: Rect2, depth: int, tint: Color, mask: Material = null, mirror: bool = false) -> void:
	if used>=MAX_SLOTS or not source.has_area() or not dest.has_area():
		return
	var sprite: Sprite2D
	if used<slots.size():
		sprite=slots[used]
	else:
		sprite=Sprite2D.new()
		sprite.centered=false
		sprite.region_enabled=true
		sprite.region_filter_clip_enabled=true
		sprite.z_as_relative=false
		sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(sprite)
		slots.append(sprite)
	used+=1
	sprite.texture=texture
	# Fire atlas frames have transparent padding; sample neighboring rows across internal slices.
	sprite.region_filter_clip_enabled=texture!=FIRE.FLAMES and texture!=FIRE.FLOW
	sprite.region_rect=source
	sprite.position=dest.position
	sprite.scale=dest.size/source.size
	sprite.flip_h=mirror
	sprite.z_index=depth
	sprite.modulate=tint
	sprite.material=mask
	sprite.show()


func _fire_slices(source: Rect2, dest: Rect2, flow_source: Rect2, flow_dest: Rect2, alpha: float, mirror: bool, evolved: bool) -> void:
	# Both pictures share the same world-space depth bands. The inner wave
	# must never be sorted behind a neighboring band of its own flame base.
	var manor = main_ref.manor
	for i in range(FIRE_SLICES):
		var fraction := float(i)/FIRE_SLICES
		var source_slice := Rect2(source.position+Vector2(0,source.size.y*fraction),Vector2(source.size.x,source.size.y/FIRE_SLICES))
		var rect := Rect2(dest.position+Vector2(0,dest.size.y*fraction),Vector2(dest.size.x,dest.size.y/FIRE_SLICES))
		var z: int = manor.depth(rect.end.y+12.0)
		_piece(FIRE.FLAMES,source_slice,rect,z,Color(1,1,1,alpha),manor.elevated_mask_material,mirror)
		if not evolved:
			continue
		var inner := flow_dest.intersection(Rect2(Vector2(flow_dest.position.x,rect.position.y),Vector2(flow_dest.size.x,rect.size.y)))
		if not inner.has_area():
			continue
		var y_scale := flow_source.size.y/flow_dest.size.y
		var inner_source := Rect2(flow_source.position+Vector2(0,(inner.position.y-flow_dest.position.y)*y_scale),Vector2(flow_source.size.x,inner.size.y*y_scale))
		# The pool is visited in creation order; at equal z the wave follows its base.
		_piece(FIRE.FLOW,inner_source,inner,z,Color(1,1,1,alpha*0.94),manor.elevated_mask_material,mirror)


func sync() -> void:
	if not is_instance_valid(main_ref) or not is_instance_valid(main_ref.manor):
		return
	used=0
	var manor = main_ref.manor
	var fields := PackedVector3Array()
	for zone in main_ref.fire_zones:
		var center: Vector2=zone["position"]
		var radius:=float(zone["radius"])
		var remaining:=float(zone["time"])
		if remaining<=0.0:
			continue
		var age:=maxf(0.0,float(zone["duration"])-remaining)
		var phase:=posmod(int(zone["visual_seed"]),FIRE.LOOP_FRAMES)
		var mirror:=posmod(int(zone["visual_seed"]),2)==0
		var alpha:=clampf(remaining/0.15,0.0,1.0)
		fields.append(Vector3(center.x,center.y,radius))
		_fire_slices(FIRE.frame_region(FIRE.frame_index(age,phase)),FIRE.field_rect(center,radius),FIRE.frame_region(FIRE.frame_index(age,phase+3,1.15)),FIRE.field_rect(center,radius,true),alpha,mirror,bool(zone["evolved_visual"]))
	for effect in main_ref.skill_effects:
		var kind:=str(effect.get("kind",""))
		if kind not in ["water_field","ice_field","earth_telegraph","earth_spike","earth_seal"]:
			continue
		var center: Vector2=effect["position"]
		var radius:=float(effect["radius"])
		var total:=maxf(0.01,float(effect["duration"]))
		var delay:=float(effect.get("delay",0))
		var age:=total-float(effect["time"])-delay
		var duration:=maxf(0.01,total-delay)
		if age<0 or age>=duration:
			continue
		fields.append(Vector3(center.x,center.y,radius))
		if kind not in ["earth_spike","earth_seal"]:
			continue
		var progress:=clampf(age/duration,0.0,1.0)
		var evolved:=kind=="earth_seal"
		var branch:=str(effect.get("visual_branch",""))
		var texture: Texture2D=EARTH.EARTH_SEAL if evolved else EARTH.EARTH_SPIKE
		for point in EARTH.earth_clusters(center,radius):
			if not manor.is_free(point,0.0):
				continue
			var weight:=0.80+0.20*sin(point.x*0.083+point.y*0.071)
			var size:=Vector2.ONE*radius*(0.99 if evolved else 0.86)*weight
			if branch=="earthspike":
				size*=Vector2(0.94,1.15)
			elif branch=="mountain":
				size*=Vector2(1.04,0.93)
			_piece(texture,EARTH.frame_region(EARTH.frame_index(progress,8),4),Rect2(point-size*Vector2(0.5,0.73),size),manor.depth(point.y),Color(1,1,1,1.0-smoothstep(0.76,1.0,progress)))
	for vine in main_ref.wood_vines:
		var age:=float(vine["age"])
		if age<0:
			continue
		var foot: Vector2=vine["foot"]
		# Actor anchors include feet offset; the underlying target center is
		# the actual walkable point rather than the painted foot.
		var body_size: Vector2=vine["size"]
		var target: Vector2=foot-Vector2(0,body_size.y*0.4)
		if not manor.is_free(target,0.0):
			continue
		fields.append(Vector3(foot.x,foot.y,34))
		var fade:=float(vine["fade"])
		var alpha:=1.0-clampf(fade/WOOD.FADE_TIME,0.0,1.0)
		var weights:=WOOD.visual_weights(age,fade,bool(vine["hit"]))
		var evolved:=bool(vine["evolved"])
		var rect:=WOOD.branch_rect(foot,vine["size"],age,fade,evolved)
		var tint:=Color(1.05,1.11,0.99,alpha) if evolved else Color(1.0,1.04,0.96,alpha)
		for stage in range(4):
			if weights[stage]<=0.001:
				continue
			var color:=tint
			color.a*=weights[stage]
			for rear in [true,false]:
				_piece(WOOD.BRANCH_ATLAS,WOOD.frame_region(stage,rear),rect,manor.depth(target.y+30.0)+(-2 if rear else 2),color)
	# Boss warnings remain readable under overhangs without drawing on roofs.
	for hazard in main_ref.boss_hazards:
		var center: Vector2=hazard.get("position",hazard.get("center",Vector2.ZERO))
		var radius:=float(hazard.get("radius",0))
		if radius>0:
			fields.append(Vector3(center.x,center.y,radius))
	manor.sync_skill_occlusion(fields)
	for i in range(used,slots.size()):
		slots[i].hide()
