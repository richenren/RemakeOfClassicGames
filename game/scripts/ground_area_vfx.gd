extends RefCounted
# Gameplay queries use Euclidean distance between world positions. Ground area
# visuals must use the same center and radius, independent of the sprite pivot.
static func diameter_rect(center: Vector2, radius: float) -> Rect2:
	var extent := Vector2.ONE * maxf(radius, 0.0)
	return Rect2(center - extent, extent * 2.0)

static func draw_footprint(canvas: CanvasItem, center: Vector2, radius: float, fill: Color, edge: Color) -> void:
	if radius <= 0.0:
		return
	# A restrained circular footprint, not a magical sigil; painted detail
	# is drawn over it. Keep the outer edge at the gameplay radius.
	canvas.draw_circle(center, radius, fill, true, -1.0, true)
	canvas.draw_arc(center, maxf(0.0, radius - 0.65), 0.0, TAU, 80, edge, 1.3, true)
