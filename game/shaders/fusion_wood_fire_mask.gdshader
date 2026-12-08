shader_type canvas_item;
render_mode unshaded;
uniform sampler2D walkable_mask : filter_linear, repeat_disable;
uniform sampler2D reach_mask : filter_linear, repeat_disable;
uniform vec2 field_top_left;
uniform vec2 field_size;
varying vec2 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX,0.0,1.0)).xy;
}
void fragment() {
	vec2 local = (world_pos-field_top_left)/field_size;
	float open = texture(walkable_mask,world_pos/vec2(2400.0,1600.0)).r;
	COLOR.a *= smoothstep(0.08,0.92,open)*smoothstep(0.5,0.98,texture(reach_mask,local).r);
}
