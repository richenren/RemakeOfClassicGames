shader_type canvas_item;
render_mode unshaded;
uniform sampler2D walkable_mask : filter_linear, repeat_disable;
uniform vec2 world_size = vec2(2400.0,1600.0);
uniform float foot_offset = 0.0;
varying vec2 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX,0.0,1.0)).xy;
}
void fragment() {
	vec2 foot = world_pos + vec2(0.0,foot_offset);
	float open = texture(walkable_mask,foot/world_size).r;
	COLOR.a *= smoothstep(0.08,0.92,open);
}
