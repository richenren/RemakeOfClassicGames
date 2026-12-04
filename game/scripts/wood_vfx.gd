extends Node2D
## Target-local, foot-anchored woody branches. Rear art is below actors;
## foreground branches cross the legs without obscuring the face.
const BRANCH_ATLAS: Texture2D = preload("res://assets/sprites/wood_branch_stages.png")
const LEAF: Texture2D = preload("res://assets/sprites/wood_leaf.png")
const ICON: Texture2D = preload("res://assets/sprites/wood_vine_icon.png")
const FRAME_SIZE := 192
const FOOT_PIVOT := Vector2(96.0, 160.0) / 192.0
const WINDUP_TIME := 0.15
const SPROUT_TIME := 0.10
const GROW_TIME := 0.30
const FADE_TIME := 0.28
const MAX_VINES := 24
var main_ref
var ground_layer := true

static func frame_region(stage: int, rear: bool) -> Rect2:
	return Rect2(stage * FRAME_SIZE, 0 if rear else FRAME_SIZE, FRAME_SIZE, FRAME_SIZE)

# Continuous blends between hand-painted growth keys, plus a short dry-wood transition.
static func visual_weights(age: float, fade: float, hit: bool) -> Vector4:
	if age < 0.0:
		return Vector4.ZERO
	var w := Vector4(1, 0, 0, 0)
	if age >= SPROUT_TIME and age < GROW_TIME:
		var step := (age - SPROUT_TIME) / (GROW_TIME - SPROUT_TIME) * 2.0
		if step < 1.0:
			var t := smoothstep(0.0, 1.0, step)
			w = Vector4(1.0 - t, t, 0, 0)
		else:
			var t := smoothstep(1.0, 2.0, step)
			w = Vector4(0, 1.0 - t, t, 0)
	elif age >= GROW_TIME:
		w = Vector4(0, 0, 1, 0)
	if fade > 0.0 and hit:
		w = w.lerp(Vector4(0, 0, 0, 1), smoothstep(0.0, 0.09, fade))
	return w

static func branch_rect(foot: Vector2, body_size: Vector2, age: float, fade: float, evolved: bool) -> Rect2:
	var extent := Vector2(minf(body_size.x * 1.36, 140.0), minf(body_size.y * 1.13, 148.0))
	if evolved:
		extent *= Vector2(1.18, 1.08)
	var sprout := smoothstep(0.0, SPROUT_TIME, maxf(0.0, age))
	extent *= Vector2(lerpf(0.84, 1.0, sprout), lerpf(0.35, 1.0, sprout))
	# Subtle movement during the intentional hold; the roots never translate.
	extent.y *= 1.0 + (sin((age - GROW_TIME) * 9.0) * 0.018 if age >= GROW_TIME else 0.0)
	extent *= lerpf(1.0, 0.85, clampf(fade / FADE_TIME, 0.0, 1.0))
	return Rect2(foot - extent * FOOT_PIVOT, extent)

func _draw() -> void:
	if not is_instance_valid(main_ref):
		return
	for vine in main_ref.wood_vines:
		var age := float(vine["age"])
		if age < 0.0:
			continue
		var fade := float(vine["fade"])
		var alpha := 1.0 - clampf(fade / FADE_TIME, 0.0, 1.0)
		var foot: Vector2 = vine["foot"]
		var size: Vector2 = vine["size"]
		var evolved := bool(vine["evolved"])
		var weights := visual_weights(age, fade, bool(vine["hit"]))
		var rect := branch_rect(foot, size, age, fade, evolved)
		var tint := Color(1.05, 1.11, 0.99, alpha) if evolved else Color(1.0, 1.04, 0.96, alpha)
		for stage in range(4):
			if weights[stage] <= 0.001:
				continue
			var color := tint
			color.a *= weights[stage]
			draw_texture_rect_region(BRANCH_ATLAS, rect, frame_region(stage, ground_layer), color)
		if ground_layer:
			continue
		# Jade motes on the two damage beats; no beam or travelling vine from the caster.
		if bool(vine["hit"]) and fade <= 0.0:
			var grow := float(vine["grow"])
			var second := grow + float(vine["bound"]) * 0.55
			var pulse := maxf(0.0, maxf(1.0 - absf(age - grow) / 0.12, 1.0 - absf(age - second) / 0.10))
			for i in range(5 if evolved else 3):
				var phase := float(i) * 2.4 + float(vine["seed"])
				var p := foot + Vector2(cos(phase) * rect.size.x * 0.31, -rect.size.y * (0.13 + float(i) * 0.067) - pulse * 3.0)
				draw_circle(p, 1.6 * pulse, Color(0.74, 0.87, 0.42, pulse * 0.75))
		if fade > 0.0 and bool(vine["hit"]):
			var t := fade / FADE_TIME
			for i in range(3):
				var phase := float(i) * 2.4 + float(vine["seed"])
				var p := foot + Vector2(cos(phase) * rect.size.x * (0.21 + t * 0.18), -rect.size.y * 0.30 + t * rect.size.y * 0.34 + sin(phase) * 9.0)
				draw_set_transform(p, phase + t * 2.0, Vector2.ONE)
				draw_texture_rect(LEAF, Rect2(-4, -4, 8, 8), false, Color(0.78, 0.68, 0.38, alpha))
				draw_set_transform(Vector2.ZERO)
